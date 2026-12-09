import Foundation
import Scan2CanonCore

public enum ScanStoreError: Error, LocalizedError {
    case invalidIdentifier, invalidTransition, missingModel, corruptRecord(String)

    public var errorDescription: String? {
        switch self {
        case .invalidIdentifier: "扫描标识或模型路径无效。"
        case .invalidTransition: "当前扫描状态不能执行这个操作。"
        case .missingModel: "模型文件不存在或不完整，未标记为保存成功。"
        case .corruptRecord(let id): "扫描记录无法读取：\(id)。原始文件仍然保留。"
        }
    }
}

public struct ReconstructionAttempt: Sendable {
    public let scanId: String
    public let revision: String
    public let modelURL: URL
    public let reportURL: URL
}

/// File-backed scan storage, isolated from the domain and Apple SDKs.
/// Each attempt has a fresh directory. Atomic manifests are the commit point.
public actor LocalScanStore {
    public let root: URL
    private let files = FileManager.default

    public init(root: URL) { self.root = root }

    public func createCapture(name: String, producerVersion: String) throws -> CaptureBundle {
        let id = UUID().uuidString
        let directory = try scanDirectory(id)
        try files.createDirectory(at: directory.appendingPathComponent("Images"), withIntermediateDirectories: true)
        try files.createDirectory(at: directory.appendingPathComponent("Checkpoints"), withIntermediateDirectories: true)
        let record = ScanRecord(id: id, name: name, producerVersion: producerVersion)
        try write(record)
        return try CaptureBundle(captureId: id, directory: directory, manifest: manifest(id))
    }

    public func captureBundle(id: String) throws -> CaptureBundle {
        _ = try read(id)
        return try CaptureBundle(captureId: id, directory: scanDirectory(id), manifest: manifest(id))
    }

    public func record(id: String) throws -> ScanRecord { try read(id) }

    /// Use a real capture as the card cover; never substitute a generated object image.
    public func coverPhotoURL(id: String) throws -> URL? {
        let directory = try scanDirectory(id).appendingPathComponent("Images")
        guard files.fileExists(atPath: directory.path) else { return nil }
        return try files.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
            .filter { ["heic", "heif", "jpg", "jpeg", "png"].contains($0.pathExtension.lowercased()) }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }.first
    }

    public func list() throws -> [ScanRecord] {
        guard files.fileExists(atPath: root.path) else { return [] }
        return try files.contentsOfDirectory(at: root, includingPropertiesForKeys: [.isDirectoryKey])
            .filter {
                guard $0.lastPathComponent.first != "." else { return false }
                return try $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory == true
            }
            .map { try read($0.lastPathComponent) }
            .sorted { $0.createdAt > $1.createdAt }
    }

    public func finishCapture(id: String, photoCount: Int) throws {
        var record = try read(id)
        guard record.state == .capturing, photoCount > 0 else { throw ScanStoreError.invalidTransition }
        record.captureComplete = true
        record.photoCount = photoCount
        record.state = .captured
        try write(record)
    }

    public func beginReconstruction(id: String) throws -> ReconstructionAttempt {
        var record = try read(id)
        guard record.canRetryReconstruction else { throw ScanStoreError.invalidTransition }
        let revision = UUID().uuidString
        let directory = try scanDirectory(id).appendingPathComponent("Models/\(revision)")
        try files.createDirectory(at: directory, withIntermediateDirectories: true)
        record.state = .reconstructing
        record.activeRevision = revision
        record.failure = nil
        try write(record)
        return ReconstructionAttempt(
            scanId: id, revision: revision,
            modelURL: directory.appendingPathComponent("model.usdz"),
            reportURL: directory.appendingPathComponent("quality.json")
        )
    }

    public func finishReconstruction(
        _ attempt: ReconstructionAttempt, report: Data
    ) throws -> ReconstructionResult {
        var record = try read(attempt.scanId)
        guard record.state == .reconstructing, record.activeRevision == attempt.revision else {
            throw ScanStoreError.invalidTransition
        }
        let relative = "Models/\(attempt.revision)/model.usdz"
        let expected = try scanDirectory(attempt.scanId).appendingPathComponent(relative)
        guard expected == attempt.modelURL,
              (try? expected.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true,
              ((try? files.attributesOfItem(atPath: expected.path)[.size] as? NSNumber)?.intValue ?? 0) > 0
        else { throw ScanStoreError.missingModel }
        try report.write(to: attempt.reportURL, options: .atomic)
        let asset = Asset(
            assetId: record.id, revision: attempt.revision, meshUri: relative,
            evidenceUris: ["Images", "Checkpoints", "scan.json"], metersPerUnit: nil
        )
        record.asset = asset
        record.state = .ready
        record.activeRevision = nil
        record.failure = nil
        try write(record)
        return ReconstructionResult(asset: asset, qualityReport: attempt.reportURL)
    }

    public func markFailure(id: String, message: String, interrupted: Bool = false) throws {
        var record = try read(id)
        guard record.state != .ready else { return }
        record.state = interrupted ? .interrupted : .failed
        record.failure = message
        try write(record)
    }

    public func recoverInterruptedScans() throws {
        for record in try list() where [.capturing, .reconstructing].contains(record.state) {
            try markFailure(id: record.id, message: "上次处理已中断。已完成的采集和模型文件仍保留。", interrupted: true)
        }
    }

    public func modelURL(id: String) throws -> URL {
        let record = try read(id)
        guard record.state == .ready, let asset = record.asset else { throw ScanStoreError.missingModel }
        guard UUID(uuidString: asset.revision) != nil,
              asset.meshUri == "Models/\(asset.revision)/model.usdz" else { throw ScanStoreError.invalidIdentifier }
        let url = try scanDirectory(id).appendingPathComponent(asset.meshUri)
        guard files.fileExists(atPath: url.path) else { throw ScanStoreError.missingModel }
        return url
    }

    private func scanDirectory(_ id: String) throws -> URL {
        guard UUID(uuidString: id) != nil else { throw ScanStoreError.invalidIdentifier }
        return root.appendingPathComponent(id, isDirectory: true)
    }

    private func manifest(_ id: String) throws -> URL {
        try scanDirectory(id).appendingPathComponent("scan.json")
    }

    private func read(_ id: String) throws -> ScanRecord {
        let url = try manifest(id)
        do {
            let record = try JSONDecoder().decode(ScanRecord.self, from: Data(contentsOf: url))
            guard record.id == id else { throw ScanStoreError.corruptRecord(id) }
            return record
        } catch { throw ScanStoreError.corruptRecord(id) }
    }

    private func write(_ record: ScanRecord) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(record).write(to: manifest(record.id), options: .atomic)
    }
}

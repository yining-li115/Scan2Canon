import ImageIO
import Scan2CanonCore
import Scan2CanonStorage
import SwiftUI

struct ScanCardView: View {
    let record: ScanRecord
    let store: LocalScanStore
    @State private var cover: UIImage?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Color(uiColor: .secondarySystemGroupedBackground)
                .aspectRatio(0.86, contentMode: .fit)
                .overlay {
                    if let cover {
                        Image(uiImage: cover).resizable().scaledToFill()
                    } else {
                        Image(systemName: record.state == .ready ? "cube.transparent" : "camera")
                            .font(.system(size: 36, weight: .light)).foregroundStyle(.secondary)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 24))
                .overlay(alignment: .bottomLeading) {
                    Label("\(record.photoCount)", systemImage: "photo.stack")
                        .font(.caption.weight(.semibold)).foregroundStyle(.white)
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(.black.opacity(0.55), in: Capsule()).padding(10)
                }
            Text(record.name).font(.headline).foregroundStyle(.primary).lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(record.state == .ready ? "模型已保存" : "待完成")
                .font(.caption.weight(.semibold)).foregroundStyle(ScanAppearance.accent)
                .padding(.horizontal, 10).padding(.vertical, 5)
                .overlay(Capsule().stroke(ScanAppearance.accent.opacity(0.6)))
        }
        .task(id: record.id) {
            guard let url = try? await store.coverPhotoURL(id: record.id) else { return }
            let data = await Task.detached(priority: .utility) { Self.thumbnailData(url) }.value
            guard !Task.isCancelled, let data else { return }
            cover = UIImage(data: data)
        }
    }

    nonisolated private static func thumbnailData(_ url: URL) -> Data? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                  kCGImageSourceCreateThumbnailFromImageAlways: true,
                  kCGImageSourceCreateThumbnailWithTransform: true,
                  kCGImageSourceThumbnailMaxPixelSize: 600
              ] as CFDictionary) else { return nil }
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, "public.jpeg" as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, image, nil)
        return CGImageDestinationFinalize(destination) ? data as Data : nil
    }
}

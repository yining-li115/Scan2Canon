import Scan2CanonCore
import Scan2CanonStorage
import SwiftUI

struct ScanDetailView: View {
    let record: ScanRecord
    let store: LocalScanStore
    @State private var modelURL: URL?
    @State private var error: String?
    @State private var loadAttempt = 0
    @State private var showInformation = false
    @State private var viewerID = UUID()
    @State private var showsTexture = true

    var body: some View {
        HStack(spacing: 0) {
            modelViewer
                .id(viewerID)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.leading, 16).padding(.vertical, 24)
            VStack {
                VStack(spacing: 22) {
                    Button { viewerID = UUID() } label: {
                        toolIcon("arrow.counterclockwise", title: "重置")
                    }
                    .foregroundStyle(ScanAppearance.accent)
                    .disabled(modelURL == nil)
                    .accessibilityLabel("重置模型视角")
                    Button { showsTexture.toggle() } label: {
                        toolIcon(showsTexture ? "circle.lefthalf.filled" : "circle.fill",
                                 title: showsTexture ? "纹理" : "纯色")
                    }
                    .foregroundStyle(ScanAppearance.accent)
                    .disabled(modelURL == nil)
                    .accessibilityLabel(showsTexture ? "切换为纯色模式" : "切换为纹理模式")
                    .accessibilityValue(showsTexture ? "当前为纹理模式" : "当前为纯色模式")
                    Button { showInformation = true } label: {
                        toolIcon("info", title: "信息")
                    }
                    .accessibilityLabel("查看物体信息")
                    Button {} label: {
                        toolIcon("viewfinder", title: "跟踪", subtitle: "未开放")
                    }
                    .disabled(true)
                    .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                Spacer()
            }
            .frame(width: 64).padding(.trailing, 12).padding(.top, 24)
        }
            .safeAreaInset(edge: .bottom, spacing: 0) { compactFooter }
            .background(ScanAppearance.canvas)
            .sheet(isPresented: $showInformation) { information }
            .task(id: loadAttempt) {
                error = nil
                do {
                    let url = try await store.modelURL(id: record.id)
                    try Task.checkCancellation()
                    modelURL = url
                } catch is CancellationError {
                    return
                } catch {
                    self.error = error.localizedDescription
                }
            }
    }

    @ViewBuilder private var modelViewer: some View {
        if let modelURL {
            AppleModelPreview(modelURL: modelURL, showsTexture: $showsTexture).id(modelURL)
        } else if let error {
            ContentUnavailableView {
                Label("无法读取模型", systemImage: "exclamationmark.triangle")
            } description: { Text(error) } actions: {
                Button("重新读取") { loadAttempt += 1 }.buttonStyle(.bordered)
            }
        } else {
            ProgressView("读取模型…")
        }
    }

    private var compactFooter: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(record.name)
                .font(.headline).lineLimit(1).truncationMode(.middle)
            if let modelURL {
                ShareLink(item: modelURL) {
                    Label("导出模型", systemImage: "square.and.arrow.up")
                        .font(.subheadline.bold())
                        .frame(maxWidth: .infinity).frame(minHeight: 44)
                        .foregroundStyle(.black)
                        .background(ScanAppearance.accent, in: RoundedRectangle(cornerRadius: 14))
                }
                .buttonStyle(.plain)
                .accessibilityHint("分享保存的原始 USDZ 模型")
            }
        }
        .padding(.horizontal, 24).padding(.vertical, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ScanAppearance.surface, in: UnevenRoundedRectangle(topLeadingRadius: 24, topTrailingRadius: 24))
    }

    private func toolIcon(_ icon: String, title: String, subtitle: String? = nil) -> some View {
        VStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 20, weight: .medium))
                .frame(width: 44, height: 44)
                .background(ScanAppearance.surface, in: Circle())
            Text(title).font(.caption)
            if let subtitle { Text(subtitle).font(.system(size: 10)) }
        }
    }

    private var information: some View {
        NavigationStack {
            List {
                Section("扫描信息") {
                    LabeledContent("名称", value: record.name)
                    LabeledContent("采集照片", value: "\(record.photoCount) 张")
                    LabeledContent("创建时间", value: record.createdAt.formatted(date: .abbreviated, time: .shortened))
                }
                Section("查看模型") {
                    Text("拖动旋转查看，侧边按钮重置视角。导出保留原始 USDZ。")
                    Text("侧边的纹理／纯色按钮切换查看方式。纯色使用受光照的灰色哑光材质，隐藏照片纹理以检查表面；不修改几何、原始文件或导出内容。")
                    Text("这是原始扫描，语义方向尚未确认。请检查背景残留、缺损和底部；完整性与尺寸精度尚未验证。")
                }
                Section("后续跟踪") {
                    Text("功能尚未开放。后续可在这个物体的详情页启动跟踪，让坐标轴和语义标签跟随它移动。")
                }
            }
            .scrollContentBackground(.hidden).background(ScanAppearance.canvas)
            .navigationTitle("物体信息").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) {
                Button("完成") { showInformation = false }
            } }
        }
        .tint(ScanAppearance.accent)
        .presentationDetents([.medium, .large])
    }

}

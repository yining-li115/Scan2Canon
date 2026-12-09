import SwiftUI

struct ScanHelpView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    Label("把一个物体，带进三维世界", systemImage: "viewfinder")
                        .font(.title2.bold())
                    step("01", "选好物体", "选择不透明、有纹理的刚性物体，放在光线均匀、方便绕行的位置。")
                    step("02", "框住目标", "对准物体后点击继续，调整包围框，让它只包含目标物体。")
                    step("03", "分三轮绕拍", "第一轮正常高度，第二轮抬高手机斜向下拍，第三轮降低手机拍下部。每轮绕一圈，物体始终保持不动。")
                    step("04", "完成并重建", "第三轮结束后点击完成并重建；若提前达到照片上限，也可直接结束。保持 App 在前台。三轮并不代表底部已经拍到。")
                }.padding(24)
            }
            .navigationTitle("扫描指南").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } } }
        }
    }

    private func step(_ number: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 16) {
            Text(number).font(.title3.monospacedDigit().bold()).foregroundStyle(ScanAppearance.accent)
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(.headline)
                Text(detail).font(.callout).foregroundStyle(.secondary)
            }
        }
    }
}

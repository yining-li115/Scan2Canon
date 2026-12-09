import RealityKit
import SwiftUI

struct ScanFlowView: View {
    @Bindable var model: ScanCoordinator
    @State private var confirmCancel = false
    @State private var showHelp = false
    @State private var showNext = false

    var body: some View {
        Group {
            if model.phase == .capturing {
                captureContent
            } else {
                NavigationStack {
                    stageContent
                        .navigationTitle(model.phase == .reconstructing ? "生成模型" : "物体扫描")
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button(model.busy ? "停止" : "完成") { close() }
                            }
                        }
                }
            }
        }
        .tint(ScanAppearance.accent)
        .preferredColorScheme(model.phase == .capturing ? .dark : nil)
        .confirmationDialog("停止本次处理？已有照片会保留。", isPresented: $confirmCancel, titleVisibility: .visible) {
            Button("停止并保留资料", role: .destructive) { model.cancel() }
        }
        .confirmationDialog(nextPassTitle, isPresented: $showNext, titleVisibility: .visible) {
            Button("开始第 \(model.capture.passGuide.height.rawValue + 1) / 3 轮") {
                model.capture.anotherPass()
            }
            Button("留在当前轮", role: .cancel) { }
        } message: {
            Text(model.capture.passGuide.height == .normal
                 ? "抬高手机，斜向下看物体顶部，再绕一圈。物体保持不动。"
                 : "降低手机，对准物体下部，再绕最后一圈。不要翻动物体。")
        }
        .sheet(isPresented: $showHelp) { ScanHelpView() }
        .onChange(of: showHelp) { _, shown in
            if shown { model.capture.pause() } else { model.capture.resume() }
        }
    }

    @ViewBuilder private var stageContent: some View {
        switch model.phase {
        case .preparing, .capturing: ProgressView("准备扫描…")
        case .reconstructing:
            VStack(spacing: 28) {
                ZStack {
                    Circle().stroke(ScanAppearance.accent.opacity(0.12), lineWidth: 9)
                    Circle().trim(from: 0, to: model.progress)
                        .stroke(ScanAppearance.accent, style: StrokeStyle(lineWidth: 9, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Text("\(Int(model.progress * 100))%")
                        .font(.system(size: 36, weight: .semibold, design: .rounded)).monospacedDigit()
                }.frame(width: 160, height: 160)
                Text("正在生成你的模型").font(.title2.bold())
                Text("请保持 App 在前台。\n照片已保留，中断后可以重新重建。")
                    .font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }.padding(32).frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(ScanAppearance.canvas)
        case .saved:
            if let record = model.savedRecord { ScanDetailView(record: record, store: model.store) }
        case .failed:
            ContentUnavailableView {
                Label("扫描未完成", systemImage: "exclamationmark.triangle")
            } description: { Text(model.message ?? "请返回草稿列表重试。") }
        }
    }

    private var captureContent: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let session = model.capture.session {
                ObjectCaptureView(session: session).ignoresSafeArea()
            }
            VStack(spacing: 0) {
                LinearGradient(colors: [.black.opacity(0.6), .clear], startPoint: .top, endPoint: .bottom)
                    .frame(height: 200)
                Spacer()
                LinearGradient(colors: [.clear, .black.opacity(0.8)], startPoint: .top, endPoint: .bottom)
                    .frame(height: 210)
            }.ignoresSafeArea().allowsHitTesting(false)
            VStack(spacing: 24) {
                topControls
                Text(instruction).font(.headline).multilineTextAlignment(.center)
                    .shadow(color: .black.opacity(0.6), radius: 5)
                    .padding(.horizontal, 22).allowsHitTesting(false)
                Spacer(minLength: 20)
                captureControls
            }
            .foregroundStyle(.white).padding(.horizontal, 24).padding(.top, 12).padding(.bottom, 20)
        }
    }

    private var topControls: some View {
        HStack {
            Button { close() } label: {
                Image(systemName: "xmark").font(.system(size: 23, weight: .medium))
                    .frame(width: 48, height: 48).background(.black.opacity(0.22), in: Circle())
            }.accessibilityLabel("取消扫描")
            Spacer()
            if model.capture.state == .capturing {
                Button(model.capture.passAction == .finish ? "完成并重建" : "下一轮") {
                    if model.capture.passAction == .finish { model.capture.finish() }
                    else { showNext = true }
                }
                    .font(.headline).padding(.horizontal, 20).padding(.vertical, 14)
                    .background(.black.opacity(0.3), in: RoundedRectangle(cornerRadius: 18))
                    .disabled(!canProceed).opacity(canProceed ? 1 : 0.45)
            } else {
                Button { showHelp = true } label: {
                    Image(systemName: "questionmark.circle").font(.system(size: 28))
                        .frame(width: 48, height: 48)
                }.accessibilityLabel("扫描帮助")
            }
        }.buttonStyle(.plain)
    }

    private var canProceed: Bool {
        model.capture.passAction != .wait
    }

    private var nextPassTitle: String {
        model.capture.passGuide.height == .normal ? "第 1 / 3 轮完成 · 接下来抬高手机" : "第 2 / 3 轮完成 · 接下来降低手机"
    }

    private var instruction: String {
        guard model.capture.session != nil else { return "正在准备相机…" }
        switch model.capture.state {
        case .ready: return "靠近并对准物体，然后点击继续"
        case .detecting: return "调整包围框，只保留你要扫描的物体"
        case .capturing:
            if model.capture.maximumShots > 0 && model.capture.shots >= model.capture.maximumShots {
                return "已达照片上限，点击完成并重建"
            }
            let round = model.capture.passGuide.height.rawValue
            if canProceed {
                return round == 3 ? "第 3 / 3 轮完成 · 可以生成模型了" : "第 \(round) / 3 轮完成 · 点击下一轮"
            }
            switch model.capture.passGuide.height {
            case .normal: return "第 1 / 3 轮 · 正常高度，绕物体一圈"
            case .high: return "第 2 / 3 轮 · 抬高手机，斜向下绕拍"
            case .low: return "第 3 / 3 轮 · 降低手机，绕拍物体下部"
            }
        case .finishing, .completed: return "正在保存采集资料…"
        case .initializing: return "正在初始化相机…"
        case .failed: return "采集已停止"
        @unknown default: return "请按屏幕引导操作"
        }
    }

    @ViewBuilder private var captureControls: some View {
        if model.capture.session == nil {
            ProgressView().tint(.white)
        } else {
            switch model.capture.state {
            case .ready:
                primaryButton("继续") { model.capture.detect() }
            case .detecting:
                VStack(spacing: 16) {
                    primaryButton("开始采集") { model.capture.startCapturing() }
                    Button("重新选择物体") { model.capture.resetDetection() }.font(.subheadline)
                }
            case .capturing:
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 7) {
                        Image(systemName: "photo.stack").font(.title3)
                        Text("\(model.capture.shots) / \(model.capture.maximumShots)")
                            .font(.headline.monospacedDigit())
                    }.accessibilityElement(children: .combine)
                    Spacer()
                    Text("自动采集").font(.subheadline.bold())
                        .foregroundStyle(.black).padding(.horizontal, 14).padding(.vertical, 10)
                        .background(.white.opacity(0.94), in: Capsule())
                    Button { model.capture.requestShot() } label: {
                        Circle().stroke(.white, lineWidth: 5).frame(width: 58, height: 58)
                            .overlay(Circle().fill(.white).padding(8))
                    }
                    .accessibilityLabel("补拍一张")
                    .disabled(!model.capture.canRequestShot)
                    .opacity(model.capture.canRequestShot ? 1 : 0.4)
                }
            case .initializing, .finishing, .completed: ProgressView().tint(.white)
            case .failed: EmptyView()
            @unknown default: EmptyView()
            }
        }
    }

    private func primaryButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.title3.bold()).foregroundStyle(.black)
                .frame(minWidth: 134).padding(.horizontal, 24).padding(.vertical, 18)
                .background(ScanAppearance.accent, in: Capsule())
        }.buttonStyle(.plain)
    }

    private func close() {
        if model.busy { confirmCancel = true } else { model.showingFlow = false }
    }
}

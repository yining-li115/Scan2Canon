import Scan2CanonCore
import SwiftUI

struct RegistrationView: View {
    let runtime: AppRuntime
    @Environment(\.scenePhase) private var scenePhase
    @State private var showDrafts = false
    @State private var showHelp = false
    @State private var showSearch = false
    @State private var search = ""

    private var visibleRecords: [ScanRecord] {
        runtime.registration.records.filter {
            ($0.state != .ready) == showDrafts &&
            (search.isEmpty || $0.name.localizedCaseInsensitiveContains(search))
        }
    }

    var body: some View {
        @Bindable var model = runtime.registration
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    header
                    if showSearch {
                        TextField("搜索物体名称", text: $search)
                            .textFieldStyle(.roundedBorder).submitLabel(.search)
                    }
                    if let error = model.libraryError {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(error).font(.callout).foregroundStyle(.red)
                            Button("重新读取") { Task { await model.loadLibrary() } }
                        }
                    }
                    if visibleRecords.isEmpty {
                        emptyLibrary
                    } else {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 155), spacing: 18)], alignment: .leading, spacing: 28) {
                            ForEach(visibleRecords) { record in
                                if record.state == .ready {
                                    NavigationLink {
                                        ScanDetailView(record: record, store: model.store)
                                            .toolbar(.visible, for: .navigationBar)
                                            .navigationTitle("模型").navigationBarTitleDisplayMode(.inline)
                                    } label: { ScanCardView(record: record, store: model.store) }
                                        .buttonStyle(.plain)
                                } else {
                                    VStack(alignment: .leading, spacing: 10) {
                                        ScanCardView(record: record, store: model.store)
                                        if record.canRetryReconstruction {
                                            Button("继续重建") { model.retry(record) }
                                                .font(.subheadline.bold())
                                                .disabled(model.busy || !AppleCaptureController.isSupported)
                                        }
                                        if let failure = record.failure {
                                            Text(failure).font(.caption).foregroundStyle(.secondary)
                                        }
                                    }
                                }
                            }
                        }
                    }
                    if !AppleCaptureController.isSupported {
                        Label("请在支持物体采集的 iPhone 上开始扫描。", systemImage: "info.circle")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 22).padding(.top, 20).padding(.bottom, 24)
            }
            .background(ScanAppearance.canvas)
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                bottomMenu
            }
            .task { await model.loadLibrary() }
            .refreshable { await model.loadLibrary() }
            .sheet(isPresented: $showHelp) { ScanHelpView() }
            .fullScreenCover(isPresented: $model.showingFlow) {
                ScanFlowView(model: model).interactiveDismissDisabled(model.busy)
            }
            .onChange(of: scenePhase) { _, value in
                if value == .background { model.enteredBackground() }
                if value == .active { model.becameActive() }
            }
        }
    }

    private var bottomMenu: some View {
        HStack(spacing: 12) {
            Button {
                showDrafts = false
                search = ""
                showSearch = false
            } label: {
                VStack(spacing: 5) {
                    Image(systemName: "cube.fill").font(.system(size: 23, weight: .medium))
                    Text("我的物体").font(.caption.weight(.semibold))
                }
                .foregroundStyle(ScanAppearance.accent)
                .frame(maxWidth: .infinity).frame(height: 58)
            }
            .accessibilityAddTraits(.isSelected)
            Button { runtime.registration.start() } label: {
                Label("新建扫描", systemImage: "plus")
                    .font(.headline).foregroundStyle(.black)
                    .frame(maxWidth: .infinity).frame(height: 58)
                    .background(ScanAppearance.accent, in: Capsule())
            }
            .disabled(!AppleCaptureController.isSupported || runtime.registration.busy)
            .opacity(AppleCaptureController.isSupported ? 1 : 0.45)
        }
        .buttonStyle(.plain)
        .padding(9)
        .background(ScanAppearance.surface, in: Capsule())
        .overlay(Capsule().stroke(.white.opacity(0.1), lineWidth: 1))
        .padding(.horizontal, 20).padding(.top, 12).padding(.bottom, 10)
        .background(ScanAppearance.canvas)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 26) {
            HStack {
                Text("我的物体").font(.largeTitle.bold())
                Spacer()
                Button { showSearch.toggle(); if !showSearch { search = "" } } label: {
                    Image(systemName: "magnifyingglass").font(.title3)
                }.accessibilityLabel("搜索物体")
                Button { showHelp = true } label: {
                    Image(systemName: "questionmark.circle").font(.title3)
                }.padding(.leading, 14).accessibilityLabel("扫描指南")
            }.foregroundStyle(.primary)
            HStack(spacing: 28) {
                filter("模型", drafts: false)
                filter("草稿", drafts: true)
            }
        }
    }

    private func filter(_ title: String, drafts: Bool) -> some View {
        let count = runtime.registration.records.filter { ($0.state != .ready) == drafts }.count
        return Button { showDrafts = drafts } label: {
            VStack(alignment: .leading, spacing: 10) {
                Text("\(title) \(count)").font(.title3.bold())
                    .foregroundStyle(showDrafts == drafts ? Color.primary : Color.secondary)
                Capsule().fill(showDrafts == drafts ? ScanAppearance.accent : .clear)
                    .frame(width: 22, height: 4)
            }
        }.buttonStyle(.plain)
    }

    private var emptyLibrary: some View {
        VStack(spacing: 16) {
            Image(systemName: showDrafts ? "tray" : "cube.transparent")
                .font(.system(size: 48, weight: .ultraLight)).foregroundStyle(ScanAppearance.accent)
            Text(search.isEmpty ? (showDrafts ? "还没有待完成的扫描" : "从第一个物体开始") : "没有找到匹配的物体")
                .font(.title3.weight(.semibold))
            Text(showDrafts ? "未完成的采集和重建会保留在这里。" : "轻点底部「新建扫描」，保存你的第一个三维模型。")
                .font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }.frame(maxWidth: .infinity).padding(.vertical, 100)
    }
}

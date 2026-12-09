import RealityKit
import SwiftUI

/// A non-AR inspection view. Display transforms never modify the saved asset.
struct AppleModelPreview: View {
    let modelURL: URL
    @Binding var showsTexture: Bool
    @State private var sceneID = UUID()
    @State private var error: String?
    @State private var materials = PreviewMaterials()

    var body: some View {
        ZStack {
            RealityView { content in
                content.camera = .virtual
                do {
                    let model = try await Entity(contentsOf: modelURL)
                    try Task.checkCancellation()
                    let bounds = model.visualBounds(relativeTo: nil)
                    let diameter = simd_length(bounds.extents)
                    guard diameter.isFinite, diameter > 0,
                          bounds.center.x.isFinite, bounds.center.y.isFinite, bounds.center.z.isFinite else {
                        throw PreviewError.invalidGeometry
                    }
                    materials.capture(from: model)
                    materials.apply(showsTexture: showsTexture)

                    // Center and fit only the preview hierarchy. Preserve original orientation,
                    // textures, file coordinates and metric scale in the exported USDZ.
                    let centered = Entity()
                    centered.addChild(model)
                    centered.position = -bounds.center
                    let display = Entity()
                    display.addChild(centered)
                    display.scale = SIMD3(repeating: 1 / diameter)
                    content.add(display)
                    content.cameraTarget = display

                    let camera = PerspectiveCamera()
                    camera.camera.fieldOfViewInDegrees = 45
                    camera.look(at: .zero, from: SIMD3<Float>(0, 0.15, 2), relativeTo: nil)
                    content.add(camera)
                } catch is CancellationError {
                    return
                } catch {
                    self.error = error.localizedDescription
                }
            } update: { _ in
                // Change only materials; keep the entity hierarchy and orbit camera intact.
                materials.apply(showsTexture: showsTexture)
            } placeholder: {
                ProgressView("加载 3D 模型…")
            }
            .realityViewCameraControls(.orbit)
            .id(sceneID)
            .accessibilityLabel("物体三维模型，拖动旋转查看")

            if let error {
                ContentUnavailableView {
                    Label("模型暂时无法显示", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(error)
                } actions: {
                    Button("重新加载", action: reset).buttonStyle(.bordered)
                }
                .background(ScanAppearance.canvas)
            }
        }
        .clipped()
    }

    private func reset() {
        error = nil
        materials = PreviewMaterials()
        sceneID = UUID()
    }

    private enum PreviewError: LocalizedError {
        case invalidGeometry
        var errorDescription: String? { "模型没有可显示的有效几何，请检查或重新扫描。" }
    }
}

/// Keeps each mesh's complete original material array, including all submesh slots.
/// Pure-color inspection removes texture/normal-map effects without editing mesh normals.
@MainActor
private final class PreviewMaterials {
    private var originals: [(entity: Entity, materials: [any RealityKit.Material])] = []
    private var appliedMode: Bool?
    private let inspection = SimpleMaterial(
        color: .init(white: 0.65, alpha: 1), roughness: 1, isMetallic: false
    )

    func capture(from root: Entity) {
        originals.removeAll()
        appliedMode = nil
        collect(root)
    }

    private func collect(_ entity: Entity) {
        if let model = entity.components[ModelComponent.self] {
            originals.append((entity, model.materials))
        }
        for child in entity.children { collect(child) }
    }

    func apply(showsTexture: Bool) {
        guard appliedMode != showsTexture else { return }
        for entry in originals {
            guard var model = entry.entity.components[ModelComponent.self] else { continue }
            model.materials = showsTexture ? entry.materials : entry.materials.map { _ in inspection }
            entry.entity.components.set(model)
        }
        appliedMode = showsTexture
    }
}

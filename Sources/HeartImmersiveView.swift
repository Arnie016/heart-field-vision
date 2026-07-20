import RealityKit
import SwiftUI
import UIKit

struct HeartImmersiveView: View {
    @EnvironmentObject private var experience: HeartExperienceState
    @EnvironmentObject private var shader: HeartPaperShaderModel
    @State private var gestureStartZoom = 1.0

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { timeline in
            RealityView { content, attachments in
                let root = await HeartSceneFactory.makeScene()
                content.add(root)

                if let field = attachments.entity(for: "heart-field-shader") {
                    field.name = "heart-field-shader"
                    field.position = [-1.10, 1.34, -1.66]
                    field.scale = [0.58, 0.58, 0.58]
                    content.add(field)
                }

                if let callout = attachments.entity(for: "heart-callout") {
                    callout.name = "heart-callout"
                    callout.position = [0.82, 1.18, -1.34]
                    callout.orientation = simd_quatf(angle: -0.22, axis: [0, 1, 0])
                    content.add(callout)
                }
            } update: { content, attachments in
                guard let root = content.entities.first(where: { $0.name == HeartSceneFactory.rootName }) else { return }
                HeartSceneFactory.update(
                    root: root,
                    experience: experience,
                    time: timeline.date.timeIntervalSinceReferenceDate
                )

                if let field = attachments.entity(for: "heart-field-shader"), field.parent == nil {
                    content.add(field)
                }
                if let callout = attachments.entity(for: "heart-callout"), callout.parent == nil {
                    content.add(callout)
                }
            } attachments: {
                Attachment(id: "heart-field-shader") {
                    HeartPaperShaderView(payload: shader.payload)
                        .frame(width: 1080, height: 1080)
                        .allowsHitTesting(false)
                }

                Attachment(id: "heart-callout") {
                    SpatialHeartCallout()
                        .environmentObject(experience)
                        .frame(width: 410)
                }
            }
            .gesture(
                MagnifyGesture()
                    .targetedToAnyEntity()
                    .onChanged { value in
                        experience.zoom = min(max(gestureStartZoom * value.magnification, 0.55), 2.2)
                    }
                    .onEnded { _ in
                        gestureStartZoom = experience.zoom
                    }
            )
            .gesture(
                SpatialTapGesture()
                    .targetedToAnyEntity()
                    .onEnded { value in
                        let name = value.entity.name.lowercased()
                        if name.contains("chamber") || name.contains("atrium") || name.contains("ventricle") {
                            experience.focus = .chambers
                        } else if name.contains("coronary") {
                            experience.focus = .coronary
                        } else if name.contains("flow") || name.contains("vessel") {
                            experience.focus = .circulation
                        } else if name.contains("electrical") {
                            experience.focus = .conduction
                        } else {
                            experience.focus = .all
                        }
                    }
            )
        }
    }
}

private struct SpatialHeartCallout: View {
    @EnvironmentObject private var experience: HeartExperienceState

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(experience.stage.shortTitle.uppercased())
                    .font(.caption.bold())
                    .tracking(1.6)
                    .foregroundStyle(.red)
                Spacer()
                Text("\(experience.metrics.heartRate) BPM")
                    .font(.caption.monospacedDigit().bold())
            }
            Text(experience.stage.title)
                .font(.title3.bold())
            HStack(spacing: 14) {
                Label("\(experience.metrics.coronaryFlow)% flow", systemImage: "drop.fill")
                Label(String(format: "%.2f× load", experience.metrics.workload), systemImage: "gauge.with.dots.needle.67percent")
            }
            .font(.caption)
            .foregroundStyle(.secondary)

            if experience.pathology == .stenosis {
                Label("Disturbed coronary flow", systemImage: "exclamationmark.triangle.fill")
                    .font(.caption.bold())
                    .foregroundStyle(.orange)
            }
        }
        .padding(18)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.white.opacity(0.12)))
    }
}

@MainActor
enum HeartSceneFactory {
    static let rootName = "heart-field-root"

    private static let chamberBases: [String: SIMD3<Float>] = [
        "chamber-left-atrium": [-0.065, 0.075, 0.015],
        "chamber-right-atrium": [0.065, 0.067, 0.008],
        "chamber-left-ventricle": [-0.052, -0.055, 0.012],
        "chamber-right-ventricle": [0.052, -0.045, 0.0]
    ]

    private static let arterialPath: [SIMD3<Float>] = [
        [-0.05, 0.04, 0.05], [-0.07, -0.05, 0.055], [-0.03, -0.14, 0.04],
        [0.04, -0.13, 0.035], [0.07, -0.045, 0.04], [0.045, 0.055, 0.055],
        [0.015, 0.15, 0.04], [0.06, 0.23, 0.015], [0.16, 0.20, -0.005],
        [0.24, 0.13, -0.02]
    ]

    private static let venousPath: [SIMD3<Float>] = [
        [0.24, 0.10, -0.04], [0.14, 0.07, -0.02], [0.07, 0.06, 0.03],
        [0.06, -0.04, 0.045], [0.03, -0.13, 0.04], [-0.04, -0.11, 0.035],
        [-0.07, -0.02, 0.04], [-0.065, 0.07, 0.04], [-0.12, 0.13, 0.0],
        [-0.22, 0.10, -0.02]
    ]

    private static let coronaryPath: [SIMD3<Float>] = [
        [-0.005, 0.095, 0.115], [-0.055, 0.065, 0.132], [-0.092, 0.015, 0.14],
        [-0.08, -0.045, 0.14], [-0.045, -0.105, 0.125], [0.005, -0.14, 0.10]
    ]

    private static let conductionPath: [SIMD3<Float>] = [
        [0.048, 0.105, 0.14], [0.015, 0.075, 0.145], [-0.02, 0.045, 0.148],
        [0.0, 0.005, 0.15], [0.0, -0.045, 0.145], [-0.045, -0.10, 0.13],
        [0.0, -0.145, 0.10], [0.055, -0.095, 0.125]
    ]

    static func makeScene() async -> Entity {
        let world = Entity()
        world.name = rootName
        // Stage the anatomy to the learner's left and the readout to the right.
        // This keeps the detailed heart fully visible beside—not on top of—the
        // control deck in the default mixed-immersion composition.
        world.position = [-0.82, 1.32, -1.24]

        let anatomy = Entity()
        anatomy.name = "anatomy-group"
        world.addChild(anatomy)

        if let url = Bundle.main.url(forResource: "Heart", withExtension: "usdz", subdirectory: "Models"),
           let shell = try? await Entity(contentsOf: url) {
            shell.name = "anatomical-heart-shell-detailed"
            shell.components.set(InputTargetComponent())
            shell.generateCollisionShapes(recursive: true)
            anatomy.addChild(shell)

            let contextShell = shell.clone(recursive: true)
            contextShell.name = "anatomical-heart-shell-context"
            contextShell.isEnabled = false
            applyMaterialRecursively(contextShell, material: material(.muted, opacity: 0.18))
            anatomy.addChild(contextShell)
        } else {
            anatomy.addChild(makeFallbackShell())
        }

        let chambers = Entity()
        chambers.name = "chambers-group"
        for (name, position) in chamberBases {
            let isLeft = name.contains("left")
            let isAtrium = name.contains("atrium")
            let chamber = ModelEntity(
                mesh: .generateSphere(radius: isAtrium ? 0.065 : 0.082),
                materials: [material(isLeft ? .arterial : .venous, opacity: 0.44)]
            )
            chamber.name = name
            chamber.position = position
            chamber.scale = isAtrium ? [0.76, 0.72, 0.64] : [0.88, 1.12, 0.68]
            chamber.components.set(InputTargetComponent())
            chamber.generateCollisionShapes(recursive: false)
            chambers.addChild(chamber)
        }
        world.addChild(chambers)

        let vessels = Entity()
        vessels.name = "vessels-group"
        addTube(path: arterialPath, radius: 0.012, style: .arterial, prefix: "arterial-vessel", to: vessels)
        addTube(path: venousPath, radius: 0.012, style: .venous, prefix: "venous-vessel", to: vessels)
        addTube(path: coronaryPath, radius: 0.006, style: .coronary, prefix: "coronary-vessel", to: vessels)
        world.addChild(vessels)

        let flow = Entity()
        flow.name = "flow-group"
        addBeads(count: 26, style: .arterial, prefix: "arterial-flow", to: flow)
        addBeads(count: 24, style: .venous, prefix: "venous-flow", to: flow)
        addBeads(count: 14, style: .coronary, prefix: "coronary-flow", radius: 0.006, to: flow)
        world.addChild(flow)

        let electrical = Entity()
        electrical.name = "electrical-group"
        addBeads(count: 12, style: .electrical, prefix: "electrical-wave", radius: 0.0065, to: electrical)
        world.addChild(electrical)

        let stenosis = ModelEntity(
            mesh: .generateCylinder(height: 0.006, radius: 0.013),
            materials: [material(.warning, opacity: 0.95)]
        )
        stenosis.name = "coronary-stenosis-marker"
        stenosis.position = coronaryPath[2]
        stenosis.orientation = simd_quatf(angle: .pi / 2, axis: [1, 0, 0])
        world.addChild(stenosis)

        let key = PointLight()
        key.name = "heart-key-light"
        key.light.intensity = 1_300
        key.light.color = UIColor(red: 1, green: 0.16, blue: 0.22, alpha: 1)
        key.light.attenuationRadius = 2.0
        key.position = [0.45, 0.35, 0.45]
        world.addChild(key)

        let fill = PointLight()
        fill.name = "heart-fill-light"
        fill.light.intensity = 900
        fill.light.color = UIColor(red: 0.18, green: 0.36, blue: 1, alpha: 1)
        fill.light.attenuationRadius = 2.0
        fill.position = [-0.5, 0.12, 0.25]
        world.addChild(fill)

        return world
    }

    static func update(root: Entity, experience: HeartExperienceState, time: TimeInterval) {
        let beatsPerSecond = Double(experience.metrics.heartRate) / 60
        let phase = time * beatsPerSecond * .pi * 2
        let systole = max(0, sin(phase))
        let modelScale = Float(experience.zoom)
        let radialContraction = Float(1 - systole * 0.035)
        let longitudinalShortening = Float(1 - systole * 0.055)
        root.scale = [
            modelScale * radialContraction,
            modelScale * longitudinalShortening,
            modelScale * radialContraction
        ]

        updateChambers(root: root, experience: experience, phase: phase)
        updateExplosion(root: root, experience: experience)
        updateFlow(root: root, experience: experience, time: time)
        updateFocus(root: root, experience: experience)

        if let marker = root.findEntity(named: "coronary-stenosis-marker") {
            marker.isEnabled = experience.pathology == .stenosis
            let beat = Float(1 + sin(phase * 2) * 0.18)
            marker.scale = [beat, beat, beat]
        }
    }

    private static func updateChambers(root: Entity, experience: HeartExperienceState, phase: Double) {
        for (name, base) in chamberBases {
            guard let chamber = root.findEntity(named: name) else { continue }
            let direction = simd_normalize(base + SIMD3<Float>(0.001, 0.001, 0.001))
            chamber.position = base + direction * Float(experience.explosion * 0.20)

            let isAtrium = name.contains("atrium")
            let contraction = isAtrium ? max(0, sin(phase + 1.55)) : max(0, sin(phase))
            let baseScale: SIMD3<Float> = isAtrium ? [0.76, 0.72, 0.64] : [0.88, 1.12, 0.68]
            chamber.scale = baseScale * Float(1 - contraction * 0.055)
        }
    }

    private static func updateExplosion(root: Entity, experience: HeartExperienceState) {
        let amount = Float(experience.explosion)
        root.findEntity(named: "anatomy-group")?.position = [0, 0, -0.08 * amount]
        root.findEntity(named: "vessels-group")?.position = [0.16 * amount, 0.01 * amount, 0.05 * amount]
        root.findEntity(named: "flow-group")?.position = [0.16 * amount, 0.01 * amount, 0.05 * amount]
        root.findEntity(named: "electrical-group")?.position = [-0.16 * amount, 0.06 * amount, 0.08 * amount]
        root.findEntity(named: "coronary-stenosis-marker")?.position = coronaryPath[2] + [0.16 * amount, 0.01 * amount, 0.05 * amount]
    }

    private static func updateFlow(root: Entity, experience: HeartExperienceState, time: TimeInterval) {
        let flowFactor = max(0.18, Double(experience.metrics.coronaryFlow) / 100)
        updateBeads(root: root, prefix: "arterial-flow", count: 26, path: arterialPath, time: time, speed: 0.22)
        updateBeads(root: root, prefix: "venous-flow", count: 24, path: venousPath, time: time, speed: 0.18)
        updateBeads(root: root, prefix: "coronary-flow", count: 14, path: coronaryPath, time: time, speed: 0.24 * flowFactor)
        updateBeads(root: root, prefix: "electrical-wave", count: 12, path: conductionPath, time: time, speed: 0.42)
    }

    private static func updateBeads(root: Entity, prefix: String, count: Int, path: [SIMD3<Float>], time: TimeInterval, speed: Double) {
        for index in 0..<count {
            guard let bead = root.findEntity(named: "\(prefix)-\(index)") else { continue }
            let t = (time * speed + Double(index) / Double(count)).truncatingRemainder(dividingBy: 1)
            bead.position = sample(path: path, t: Float(t))
            let glow = 0.76 + 0.24 * sin(Float(t) * .pi * 2)
            bead.scale = [glow, glow, glow]
        }
    }

    private static func updateFocus(root: Entity, experience: HeartExperienceState) {
        let chambers = root.findEntity(named: "chambers-group")
        let vessels = root.findEntity(named: "vessels-group")
        let flow = root.findEntity(named: "flow-group")
        let electrical = root.findEntity(named: "electrical-group")
        let anatomy = root.findEntity(named: "anatomy-group")
        let detailedShell = anatomy?.findEntity(named: "anatomical-heart-shell-detailed")
        let contextShell = anatomy?.findEntity(named: "anatomical-heart-shell-context")
        let showingRecap = experience.stage == .recap
        let needsContextShell = experience.focus != .all || experience.explosion > 0.06

        // Orientation is a clean anatomical read. Teaching overlays appear only
        // when the relevant system is selected or during the final recap.
        chambers?.isEnabled = experience.focus == .chambers || experience.explosion > 0.05 || showingRecap
        vessels?.isEnabled = experience.focus == .circulation || experience.focus == .coronary || experience.explosion > 0.05 || showingRecap
        flow?.isEnabled = experience.focus == .circulation || experience.focus == .coronary || showingRecap
        electrical?.isEnabled = experience.focus == .conduction || experience.stage == .conduction

        detailedShell?.isEnabled = !needsContextShell
        contextShell?.isEnabled = needsContextShell

        if let group = chambers {
            let highlighted = experience.focus == .chambers || showingRecap
            group.children.forEach { child in
                let style: VisualStyle = child.name.contains("left") ? .arterial : .venous
                applyMaterialRecursively(child, material: material(highlighted ? style : .muted, opacity: highlighted ? 0.56 : 0.13))
            }
        }

        if let group = vessels {
            group.children.forEach { child in
                let isCoronary = child.name.contains("coronary")
                let isRelevant = experience.focus == .circulation || experience.focus == .all || (experience.focus == .coronary && isCoronary)
                let style: VisualStyle = isCoronary ? .coronary : child.name.contains("arterial") ? .arterial : .venous
                applyMaterialRecursively(child, material: material(isRelevant ? style : .muted, opacity: isRelevant ? 0.82 : 0.12))
            }
        }
    }

    private static func makeFallbackShell() -> Entity {
        let root = Entity()
        root.name = "anatomical-heart-shell-fallback"
        for (name, position) in chamberBases {
            let lobe = ModelEntity(
                mesh: .generateSphere(radius: name.contains("atrium") ? 0.085 : 0.12),
                materials: [material(.myocardium, opacity: 0.9)]
            )
            lobe.position = position
            lobe.scale = name.contains("atrium") ? [0.8, 0.75, 0.75] : [0.84, 1.15, 0.72]
            root.addChild(lobe)
        }
        return root
    }

    private static func addTube(path: [SIMD3<Float>], radius: Float, style: VisualStyle, prefix: String, to root: Entity) {
        guard path.count >= 2 else { return }
        for index in 0..<(path.count - 1) {
            let start = path[index]
            let end = path[index + 1]
            let vector = end - start
            let length = simd_length(vector)
            let segment = ModelEntity(
                mesh: .generateCylinder(height: length, radius: radius),
                materials: [material(style, opacity: 0.84)]
            )
            segment.name = "\(prefix)-\(index)"
            segment.position = (start + end) * 0.5
            segment.orientation = simd_quatf(from: [0, 1, 0], to: simd_normalize(vector))
            segment.components.set(InputTargetComponent())
            segment.generateCollisionShapes(recursive: false)
            root.addChild(segment)
        }
    }

    private static func addBeads(count: Int, style: VisualStyle, prefix: String, radius: Float = 0.008, to root: Entity) {
        for index in 0..<count {
            let bead = ModelEntity(mesh: .generateSphere(radius: radius), materials: [material(style, opacity: 1)])
            bead.name = "\(prefix)-\(index)"
            root.addChild(bead)
        }
    }

    private static func sample(path: [SIMD3<Float>], t: Float) -> SIMD3<Float> {
        guard path.count > 1 else { return path.first ?? .zero }
        let clamped = min(max(t, 0), 0.999_999)
        let scaled = clamped * Float(path.count - 1)
        let index = min(Int(scaled), path.count - 2)
        let local = scaled - Float(index)
        let eased = local * local * (3 - 2 * local)
        return simd_mix(path[index], path[index + 1], SIMD3<Float>(repeating: eased))
    }

    private enum VisualStyle {
        case myocardium, arterial, venous, coronary, electrical, warning, muted
    }

    private static func material(_ style: VisualStyle, opacity: CGFloat) -> SimpleMaterial {
        let color: UIColor
        let metallic: Bool
        let roughness: Float
        switch style {
        case .myocardium:
            color = UIColor(red: 0.50, green: 0.018, blue: 0.045, alpha: opacity); metallic = false; roughness = 0.34
        case .arterial:
            color = UIColor(red: 1.0, green: 0.055, blue: 0.11, alpha: opacity); metallic = false; roughness = 0.24
        case .venous:
            color = UIColor(red: 0.18, green: 0.16, blue: 0.94, alpha: opacity); metallic = false; roughness = 0.24
        case .coronary:
            color = UIColor(red: 1.0, green: 0.23, blue: 0.12, alpha: opacity); metallic = true; roughness = 0.18
        case .electrical:
            color = UIColor(red: 1.0, green: 0.78, blue: 0.10, alpha: opacity); metallic = true; roughness = 0.12
        case .warning:
            color = UIColor(red: 1.0, green: 0.42, blue: 0.05, alpha: opacity); metallic = true; roughness = 0.16
        case .muted:
            color = UIColor(white: 0.42, alpha: opacity); metallic = false; roughness = 0.58
        }
        return SimpleMaterial(color: color, roughness: .float(roughness), isMetallic: metallic)
    }

    private static func applyMaterialRecursively(_ entity: Entity, material: any RealityKit.Material) {
        if var component = entity.components[ModelComponent.self] {
            component.materials = [material]
            entity.components.set(component)
        }
        entity.children.forEach { applyMaterialRecursively($0, material: material) }
    }
}

import SwiftUI

@main
struct HeartFieldVisionApp: App {
    @StateObject private var experience = HeartExperienceState()
    @StateObject private var shader = HeartPaperShaderModel()
    @StateObject private var tutor = OpenAIHeartTutor()
    @State private var immersionStyle: ImmersionStyle = .mixed

    var body: some Scene {
        WindowGroup {
            HeartControlDeck()
                .environmentObject(experience)
                .environmentObject(shader)
                .environmentObject(tutor)
                .onAppear {
                    tutor.bind(experience)
                    shader.sync(from: experience)
                }
                .onReceive(experience.objectWillChange) { _ in
                    Task { @MainActor in
                        shader.sync(from: experience)
                        tutor.refreshContext()
                    }
                }
        }
        .defaultSize(width: 1380, height: 820)

        ImmersiveSpace(id: HeartFieldSpace.immersive) {
            HeartImmersiveView()
                .environmentObject(experience)
                .environmentObject(shader)
        }
        .immersionStyle(selection: $immersionStyle, in: .mixed, .progressive, .full)
    }
}

enum HeartFieldSpace {
    static let immersive = "heart-field-immersive"
}

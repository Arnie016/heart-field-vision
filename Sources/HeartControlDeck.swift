import SwiftUI

struct HeartControlDeck: View {
    @EnvironmentObject private var experience: HeartExperienceState
    @EnvironmentObject private var tutor: OpenAIHeartTutor
    @Environment(\.openImmersiveSpace) private var openImmersiveSpace
    @Environment(\.dismissImmersiveSpace) private var dismissImmersiveSpace

    @State private var immersiveOpen = false
    @State private var showConnection = false
    @State private var handledProofLaunch = false

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 0.025, green: 0.035, blue: 0.065), Color(red: 0.015, green: 0.01, blue: 0.03)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 18) {
                header
                lessonRail

                HStack(alignment: .top, spacing: 18) {
                    lessonPanel
                    controlPanel
                    metricsPanel
                }

                bottomBar
            }
            .padding(24)
        }
        .sheet(isPresented: $showConnection) {
            TutorConnectionView()
                .environmentObject(tutor)
                .environmentObject(experience)
        }
        .task {
            await openProofSceneIfRequested()
        }
    }

    private var header: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle().fill(Color.red.opacity(0.15)).frame(width: 48, height: 48)
                Image(systemName: "heart.fill")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(.red, .pink)
                    .symbolEffect(.pulse, options: .repeating, value: experience.isPlaying)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("HEART FIELD")
                    .font(.system(size: 23, weight: .bold, design: .rounded))
                    .tracking(2.4)
                Text("A spatial lesson in circulation, conduction and consequence")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            statusPill(
                tutor.connectionState.rawValue,
                systemImage: tutor.connectionState == .live ? "waveform.circle.fill" : "waveform.circle",
                color: tutor.connectionState == .live ? .green : .cyan
            )
            statusPill("Educational model", systemImage: "checkmark.shield", color: .orange)
        }
    }

    private var lessonRail: some View {
        HStack(spacing: 8) {
            ForEach(HeartLessonStage.allCases) { stage in
                Button {
                    experience.apply(stage: stage, speak: false)
                } label: {
                    VStack(alignment: .leading, spacing: 5) {
                        HStack {
                            Text(String(format: "%02d", stage.rawValue + 1))
                                .font(.caption2.monospacedDigit().weight(.bold))
                            Spacer()
                            if stage.rawValue < experience.stage.rawValue {
                                Image(systemName: "checkmark")
                                    .font(.caption2.bold())
                            }
                        }
                        Text(stage.shortTitle)
                            .font(.caption.weight(.semibold))
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(stage == experience.stage ? Color.red.opacity(0.22) : Color.white.opacity(0.045))
                    .overlay(alignment: .bottom) {
                        Rectangle()
                            .fill(stage == experience.stage ? Color.red : Color.clear)
                            .frame(height: 2)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 11))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var lessonPanel: some View {
        panel(title: "GUIDED LESSON", systemImage: "quote.bubble") {
            VStack(alignment: .leading, spacing: 16) {
                Text(experience.stage.title)
                    .font(.system(size: 27, weight: .semibold, design: .rounded))
                    .fixedSize(horizontal: false, vertical: true)

                Text(experience.transcript)
                    .font(.system(size: 16, weight: .regular, design: .rounded))
                    .foregroundStyle(.secondary)
                    .lineSpacing(5)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Spacer(minLength: 8)

                HStack(spacing: 10) {
                    Button(action: experience.toggleLesson) {
                        Label(experience.isPlaying ? "Pause" : "Play from here", systemImage: experience.isPlaying ? "pause.fill" : "play.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.red)

                    Button(action: { experience.previous() }) {
                        Image(systemName: "chevron.left")
                    }
                    .disabled(!experience.canGoBack)

                    Button(action: { experience.next() }) {
                        Image(systemName: "chevron.right")
                    }
                    .disabled(!experience.canGoForward)
                }

                ProgressView(value: experience.progress)
                    .tint(.red)

                HStack {
                    Image(systemName: "sparkles")
                        .foregroundStyle(.yellow)
                    Text(experience.lastAction)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                }

                if let rejected = experience.rejectedAction {
                    Label(rejected, systemImage: "exclamationmark.triangle")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var controlPanel: some View {
        panel(title: "SPATIAL CONTROLS", systemImage: "view.3d") {
            VStack(alignment: .leading, spacing: 16) {
                controlLabel("Focus")
                Picker("Focus", selection: $experience.focus) {
                    ForEach(HeartFocus.allCases) { focus in
                        Text(focus.rawValue).tag(focus)
                    }
                }
                .pickerStyle(.menu)

                controlLabel("Condition")
                Picker("Condition", selection: $experience.pathology) {
                    ForEach(HeartPathology.allCases) { item in
                        Text(item.rawValue).tag(item)
                    }
                }
                .pickerStyle(.segmented)

                valueSlider(title: "Explode anatomy", value: $experience.explosion, range: 0...1, valueText: "\(Int(experience.explosion * 100))%")
                valueSlider(title: "Model scale", value: $experience.zoom, range: 0.55...2.2, valueText: String(format: "%.1f×", experience.zoom))

                Divider()

                Toggle(isOn: $experience.isMuted) {
                    Label("Mute local narration", systemImage: experience.isMuted ? "speaker.slash" : "speaker.wave.2")
                }

                Button {
                    showConnection = true
                } label: {
                    Label(tutor.connectionState == .live ? "Manage live tutor" : "Connect live tutor", systemImage: "waveform.and.mic")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.blue)

                Text("The tutor can move only the bounded controls shown here. It cannot diagnose or execute arbitrary code.")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(width: 360)
    }

    private var metricsPanel: some View {
        panel(title: "CAUSE → EFFECT", systemImage: "waveform.path.ecg") {
            let coronaryFlowDrop = max(0, 100 - experience.metrics.coronaryFlow)
            let pressureRise = max(0, experience.metrics.pressureGradient - 3)
            let workloadRise = max(0, experience.metrics.workload - 1.0)

            VStack(spacing: 12) {
                metric("Heart rate", value: "\(experience.metrics.heartRate)", unit: "bpm", color: .red)
                metric("Systemic O₂", value: "\(experience.metrics.systemicOxygen)", unit: "%", color: .cyan)
                metric("Coronary flow", value: "\(experience.metrics.coronaryFlow)", unit: "% baseline", color: experience.pathology == .stenosis ? .orange : .green)
                metric("LV workload", value: String(format: "%.2f", experience.metrics.workload), unit: "× baseline", color: .pink)
                metric("Pressure cue", value: "\(experience.metrics.pressureGradient)", unit: "relative", color: .purple)
                if experience.pathology == .stenosis {
                    Divider()
                    metric("Flow loss vs healthy", value: "\(coronaryFlowDrop)%", unit: "drop from healthy baseline", color: .orange)
                    metric("Pressure rise vs healthy", value: "+\(pressureRise)", unit: "relative", color: .purple)
                    metric("Workload rise", value: String(format: "%.2f", workloadRise), unit: "× baseline", color: .pink)
                }

                Divider()

                HStack(alignment: .top, spacing: 10) {
                    Circle().fill(Color.red).frame(width: 9, height: 9)
                    Text("Oxygenated flow")
                    Spacer()
                }
                HStack(alignment: .top, spacing: 10) {
                    Circle().fill(Color.indigo).frame(width: 9, height: 9)
                    Text("Deoxygenated flow")
                    Spacer()
                }
                HStack(alignment: .top, spacing: 10) {
                    Circle().fill(Color.yellow).frame(width: 9, height: 9)
                    Text("Conduction timing")
                    Spacer()
                }
                HStack(alignment: .top, spacing: 10) {
                    Circle().fill(Color.gray).frame(width: 9, height: 9)
                    Text("De-emphasized context")
                    Spacer()
                }
                .font(.caption)
                .foregroundStyle(.secondary)

                Spacer()
            }
        }
        .frame(width: 310)
    }

    private var bottomBar: some View {
        HStack {
            Button {
                Task {
                    if immersiveOpen {
                        await dismissImmersiveSpace()
                        immersiveOpen = false
                    } else {
                        immersiveOpen = await openImmersiveSpace(id: HeartFieldSpace.immersive) == .opened
                    }
                }
            } label: {
                Label(immersiveOpen ? "Close spatial model" : "Open spatial model", systemImage: immersiveOpen ? "xmark.circle" : "visionpro")
            }

            Spacer()
            Text("No patient data · No diagnosis · Deterministic educational state")
                .font(.caption)
                .foregroundStyle(.tertiary)
            Spacer()

            Button(role: .destructive, action: experience.reset) {
                Label("Reset baseline", systemImage: "arrow.counterclockwise")
            }
        }
    }

    /// Opens the real immersive scene only when a local proof run explicitly asks
    /// for it. Normal launches still begin on the control deck so the heart never
    /// appears in an unexplained or uncomfortable position.
    @MainActor
    private func openProofSceneIfRequested() async {
        guard !handledProofLaunch,
              ProcessInfo.processInfo.arguments.contains("--proof-spatial") else {
            return
        }

        handledProofLaunch = true
        try? await Task.sleep(for: .milliseconds(650))
        immersiveOpen = await openImmersiveSpace(id: HeartFieldSpace.immersive) == .opened
    }

    private func panel<Content: View>(title: String, systemImage: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 15) {
            Label(title, systemImage: systemImage)
                .font(.caption.weight(.bold))
                .tracking(1.6)
                .foregroundStyle(.secondary)
            content()
        }
        .padding(20)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 24))
        .overlay(RoundedRectangle(cornerRadius: 24).stroke(Color.white.opacity(0.08)))
    }

    private func statusPill(_ text: String, systemImage: String, color: Color) -> some View {
        Label(text, systemImage: systemImage)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .foregroundStyle(color)
            .background(color.opacity(0.12), in: Capsule())
    }

    private func controlLabel(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.caption2.weight(.bold))
            .tracking(1.3)
            .foregroundStyle(.secondary)
    }

    private func valueSlider(title: String, value: Binding<Double>, range: ClosedRange<Double>, valueText: String) -> some View {
        VStack(spacing: 6) {
            HStack {
                Text(title).font(.subheadline)
                Spacer()
                Text(valueText).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
            }
            Slider(value: value, in: range)
                .tint(.red)
        }
    }

    private func metric(_ title: String, value: String, unit: String, color: Color) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.caption).foregroundStyle(.secondary)
                Text(unit).font(.caption2).foregroundStyle(.tertiary)
            }
            Spacer()
            Text(value)
                .font(.system(size: 25, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(color)
        }
        .padding(12)
        .background(Color.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 14))
    }
}

private struct TutorConnectionView: View {
    @EnvironmentObject private var tutor: OpenAIHeartTutor
    @EnvironmentObject private var experience: HeartExperienceState
    @Environment(\.dismiss) private var dismiss
    @State private var key = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                VStack(alignment: .leading) {
                    Text("Interruptible tutor").font(.title2.bold())
                    Text("Realtime voice changes the same bounded state as the visible controls.")
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Done") { dismiss() }
            }

            SecureField("OpenAI API key", text: $key)
                .textContentType(.password)

            HStack {
                Button("Save locally") {
                    tutor.saveAPIKey(key)
                    key = ""
                }
                .disabled(key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                Button(tutor.connectionState == .live ? "Disconnect" : "Connect") {
                    if tutor.connectionState == .live {
                        tutor.disconnect()
                    } else {
                        tutor.connect()
                    }
                }
                .buttonStyle(.borderedProminent)
            }

            Button {
                tutor.requestDeepLessonPlan()
            } label: {
                Label(tutor.deepAnalysisRunning ? "Preparing explanation…" : "Ask GPT-5.6 Sol for this stage", systemImage: "brain.head.profile")
                    .frame(maxWidth: .infinity)
            }
            .disabled(tutor.deepAnalysisRunning || !tutor.hasSavedKey)

            Label(tutor.statusMessage, systemImage: tutor.connectionState == .live ? "checkmark.circle.fill" : "info.circle")
                .foregroundStyle(tutor.connectionState == .failed ? .orange : .secondary)

            Divider()
            Text("Try saying")
                .font(.caption.bold())
                .foregroundStyle(.secondary)
            Text("“Pause. Grey out everything except the coronary vessels and show me why the downstream flow changes.”")
                .font(.title3)
            Text("Your key is stored only in this device's Keychain. It is never added to source control. A live pass still requires your explicit microphone test.")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding(30)
        .frame(width: 660, height: 430)
    }
}

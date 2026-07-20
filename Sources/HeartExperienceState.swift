import AVFoundation
import Foundation
import SwiftUI

enum HeartFocus: String, CaseIterable, Identifiable, Codable {
    case all = "Whole heart"
    case chambers = "Chambers"
    case circulation = "Circulation"
    case conduction = "Electrical"
    case coronary = "Coronary"

    var id: String { rawValue }
}

enum HeartPathology: String, CaseIterable, Identifiable, Codable {
    case normal = "Normal"
    case stenosis = "70% stenosis"
    case repaired = "Restored"

    var id: String { rawValue }
}

enum TutorConnectionState: String {
    case offline = "Offline lesson"
    case connecting = "Connecting"
    case live = "Realtime live"
    case failed = "Realtime unavailable"
}

enum HeartLessonStage: Int, CaseIterable, Identifiable, Codable {
    case orientation
    case chambers
    case pulmonaryLoop
    case systemicLoop
    case conduction
    case stenosis
    case consequence
    case repair
    case recap

    var id: Int { rawValue }

    var shortTitle: String {
        switch self {
        case .orientation: "Orient"
        case .chambers: "Chambers"
        case .pulmonaryLoop: "To lungs"
        case .systemicLoop: "To body"
        case .conduction: "Signal"
        case .stenosis: "Narrow"
        case .consequence: "Consequence"
        case .repair: "Restore"
        case .recap: "Recap"
        }
    }

    var title: String {
        switch self {
        case .orientation: "A pump with two synchronized loops"
        case .chambers: "Four chambers, one coordinated cycle"
        case .pulmonaryLoop: "The right heart sends blood to the lungs"
        case .systemicLoop: "The left heart supplies the body"
        case .conduction: "Electricity sets the rhythm"
        case .stenosis: "A coronary artery narrows"
        case .consequence: "Flow falls where the muscle needs it"
        case .repair: "Restore the lumen and compare"
        case .recap: "Follow the complete causal loop"
        }
    }

    var narration: String {
        switch self {
        case .orientation:
            "This heart is shown larger than life so we can move through it. Red represents oxygen-rich systemic flow. Blue-violet represents blood returning for oxygen. The model is educational and simplified, but every visual change follows one shared state."
        case .chambers:
            "The atria receive blood. The ventricles generate the stronger pumping force. The right side feeds the pulmonary loop; the left side feeds the systemic loop. Watch their pulse remain coordinated rather than behaving as four independent balloons."
        case .pulmonaryLoop:
            "Deoxygenated blood enters the right atrium, passes into the right ventricle, and travels through the pulmonary artery toward the lungs. It returns oxygenated through the pulmonary veins."
        case .systemicLoop:
            "The left atrium receives oxygenated blood. The left ventricle contracts with a thicker muscular wall and sends blood through the aorta to the body. The coronary arteries branch early because the heart muscle must supply itself."
        case .conduction:
            "A simplified electrical wave begins near the sinoatrial node, crosses the atria, pauses near the atrioventricular node, and then coordinates ventricular contraction. The gold wave is timing, not blood."
        case .stenosis:
            "Now a coronary segment narrows to thirty percent of its original diameter. The amber field marks disturbed flow near the restriction. Systemic oxygen saturation can remain normal while local myocardial perfusion falls."
        case .consequence:
            "The causal chain is local: reduced coronary lumen, increased resistance, lower downstream perfusion, and higher workload for vulnerable muscle. This is not a patient-specific prediction and it is not computational fluid dynamics."
        case .repair:
            "The lumen is restored. Compare the same camera, scale, rhythm and measurement surface. Flow recovers and the amber turbulence cue resolves, making the intervention legible without changing unrelated variables."
        case .recap:
            "Trace it once more: body to right heart, right heart to lungs, lungs to left heart, left heart to body, with coronary branches feeding the pump itself. You can interrupt now and ask about any stage or isolate any system."
        }
    }

    var preferredFocus: HeartFocus {
        switch self {
        case .orientation, .recap: .all
        case .chambers: .chambers
        case .pulmonaryLoop, .systemicLoop: .circulation
        case .conduction: .conduction
        case .stenosis, .consequence, .repair: .coronary
        }
    }

    var preferredPathology: HeartPathology {
        switch self {
        case .stenosis, .consequence: .stenosis
        case .repair: .repaired
        default: .normal
        }
    }

    var preferredExplosion: Double {
        switch self {
        case .chambers: 0.72
        case .pulmonaryLoop, .systemicLoop: 0.34
        case .conduction: 0.18
        case .stenosis, .consequence, .repair: 0.25
        default: 0.0
        }
    }
}

struct HeartMetrics: Equatable {
    let heartRate: Int
    let systemicOxygen: Int
    let coronaryFlow: Int
    let workload: Double
    let stenosis: Int
    let pressureGradient: Int
}

enum HeartToolError: LocalizedError, Equatable {
    case unsupportedAction(String)
    case invalidValue(String)

    var errorDescription: String? {
        switch self {
        case .unsupportedAction(let name): "Unsupported heart action: \(name)"
        case .invalidValue(let value): "Invalid heart action value: \(value)"
        }
    }
}

@MainActor
final class HeartExperienceState: ObservableObject {
    @Published var stage: HeartLessonStage = .orientation
    @Published var focus: HeartFocus = .all
    @Published var pathology: HeartPathology = .normal
    @Published var explosion: Double = 0
    @Published var zoom: Double = 1
    @Published var isPlaying = false
    @Published var isMuted = false
    @Published var tutorState: TutorConnectionState = .offline
    @Published var transcript = HeartLessonStage.orientation.narration
    @Published var lastAction = "Ready for the complete lesson"
    @Published var rejectedAction: String?

    private var lessonTask: Task<Void, Never>?
    private var lessonGeneration = 0
    private let narrator = LocalHeartNarrator()

    deinit {
        lessonTask?.cancel()
    }

    var metrics: HeartMetrics {
        let stenosisPercent = pathology == .stenosis ? 70 : 0
        let fraction = Double(stenosisPercent) / 100
        let flow = Int(max(24, 100 - pow(fraction, 1.65) * 98).rounded())
        let workload = pathology == .stenosis ? 1.42 : pathology == .repaired ? 1.04 : 1.0
        let heartRate = pathology == .stenosis ? 92 : 72
        let gradient = pathology == .stenosis ? 31 : 3
        return HeartMetrics(
            heartRate: heartRate,
            systemicOxygen: 98,
            coronaryFlow: pathology == .repaired ? 96 : flow,
            workload: workload,
            stenosis: stenosisPercent,
            pressureGradient: gradient
        )
    }

    var progress: Double {
        Double(stage.rawValue + 1) / Double(HeartLessonStage.allCases.count)
    }

    var canGoBack: Bool { stage.rawValue > 0 }
    var canGoForward: Bool { stage.rawValue < HeartLessonStage.allCases.count - 1 }

    func startLesson(spoken: Bool = true) {
        lessonTask?.cancel()
        narrator.stop()
        lessonGeneration += 1
        isPlaying = true
        playCurrentStage(spoken: spoken, generation: lessonGeneration)
    }

    func pauseLesson() {
        isPlaying = false
        lessonGeneration += 1
        lessonTask?.cancel()
        lessonTask = nil
        narrator.stop()
        lastAction = "Lesson paused—ask a question or inspect the scene"
    }

    func toggleLesson() {
        isPlaying ? pauseLesson() : startLesson()
    }

    func next(spoken: Bool = true) {
        guard canGoForward, let next = HeartLessonStage(rawValue: stage.rawValue + 1) else { return }
        apply(stage: next, speak: spoken)
    }

    func previous(spoken: Bool = false) {
        guard canGoBack, let previous = HeartLessonStage(rawValue: stage.rawValue - 1) else { return }
        apply(stage: previous, speak: spoken)
    }

    func reset() {
        pauseLesson()
        stage = .orientation
        focus = .all
        pathology = .normal
        explosion = 0
        zoom = 1
        transcript = stage.narration
        rejectedAction = nil
        lastAction = "Healthy baseline restored"
    }

    func apply(stage newStage: HeartLessonStage, speak: Bool) {
        if isPlaying {
            pauseLesson()
        }
        configure(stage: newStage)
        if speak, !isMuted {
            narrator.speak(newStage.narration)
        }
    }

    private func configure(stage newStage: HeartLessonStage) {
        stage = newStage
        focus = newStage.preferredFocus
        pathology = newStage.preferredPathology
        explosion = newStage.preferredExplosion
        transcript = newStage.narration
        lastAction = newStage.title
        rejectedAction = nil
    }

    private func playCurrentStage(spoken: Bool, generation: Int) {
        configure(stage: stage)

        if spoken, !isMuted {
            let expectedStage = stage
            narrator.speak(stage.narration) { [weak self] in
                guard let self else { return }
                self.advanceLesson(after: expectedStage, spoken: spoken, generation: generation)
            }
            return
        }

        // Muted and agent-driven runs still progress at a narration-aware pace.
        // The spoken path advances from AVSpeechSynthesizer's real completion.
        let wordCount = max(1, stage.narration.split(whereSeparator: { $0.isWhitespace }).count)
        let estimatedSeconds = max(8, Double(wordCount) / 2.45 + 1.2)
        let expectedStage = stage
        lessonTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(estimatedSeconds))
            guard !Task.isCancelled, let self else { return }
            self.advanceLesson(after: expectedStage, spoken: spoken, generation: generation)
        }
    }

    private func advanceLesson(after expectedStage: HeartLessonStage, spoken: Bool, generation: Int) {
        guard isPlaying, lessonGeneration == generation, stage == expectedStage else { return }
        guard canGoForward, let nextStage = HeartLessonStage(rawValue: stage.rawValue + 1) else {
            pauseLesson()
            lastAction = "Lesson complete—ask about any system"
            return
        }
        stage = nextStage
        playCurrentStage(spoken: spoken, generation: generation)
    }

    @discardableResult
    func performTool(name: String, arguments: [String: Any]) throws -> String {
        rejectedAction = nil
        switch name {
        case "set_lesson_stage":
            guard let value = arguments["stage"] as? String,
                  let next = HeartLessonStage.allCases.first(where: {
                      $0.shortTitle.lowercased() == value.lowercased() || String(describing: $0).lowercased() == value.lowercased()
                  }) else {
                throw reject("stage must name one of the nine lesson stages")
            }
            apply(stage: next, speak: false)
        case "set_focus":
            guard let value = arguments["system"] as? String,
                  let next = HeartFocus.allCases.first(where: {
                      $0.rawValue.lowercased() == value.lowercased() || focusAlias($0) == value.lowercased()
                  }) else {
                throw reject("system must be whole heart, chambers, circulation, electrical, or coronary")
            }
            focus = next
            lastAction = "Focused \(next.rawValue)"
        case "set_stenosis":
            guard let raw = numeric(arguments["percent"]) else { throw reject("percent must be numeric") }
            let clamped = min(max(raw, 0), 90)
            pathology = clamped >= 30 ? .stenosis : clamped > 0 ? .stenosis : .normal
            lastAction = "Coronary narrowing set to \(Int(clamped.rounded()))% (visual model)"
        case "set_explosion":
            guard let raw = numeric(arguments["amount"]) else { throw reject("amount must be numeric from 0 to 1") }
            explosion = min(max(raw, 0), 1)
            lastAction = "Exploded anatomy \(Int(explosion * 100))%"
        case "set_zoom":
            guard let raw = numeric(arguments["amount"]) else { throw reject("amount must be numeric") }
            zoom = min(max(raw, 0.55), 2.2)
            lastAction = "Heart scale \(String(format: "%.1f", zoom))×"
        case "pause_lesson":
            pauseLesson()
        case "resume_lesson":
            startLesson(spoken: false)
        default:
            let error = HeartToolError.unsupportedAction(name)
            rejectedAction = error.localizedDescription
            throw error
        }
        return stateReceipt
    }

    var stateReceipt: String {
        "stage=\(stage.shortTitle); focus=\(focus.rawValue); pathology=\(pathology.rawValue); flow=\(metrics.coronaryFlow)%; workload=\(String(format: "%.2f", metrics.workload))x; explosion=\(String(format: "%.2f", explosion)); zoom=\(String(format: "%.2f", zoom))"
    }

    private func reject(_ message: String) -> HeartToolError {
        let error = HeartToolError.invalidValue(message)
        rejectedAction = error.localizedDescription
        return error
    }

    private func numeric(_ value: Any?) -> Double? {
        if let double = value as? Double { return double }
        if let int = value as? Int { return Double(int) }
        if let number = value as? NSNumber { return number.doubleValue }
        if let string = value as? String { return Double(string) }
        return nil
    }

    private func focusAlias(_ item: HeartFocus) -> String {
        switch item {
        case .all: "all"
        case .chambers: "chambers"
        case .circulation: "circulation"
        case .conduction: "electrical"
        case .coronary: "coronary"
        }
    }
}

@MainActor
private final class LocalHeartNarrator: NSObject, AVSpeechSynthesizerDelegate {
    private let synthesizer = AVSpeechSynthesizer()
    private var completion: (() -> Void)?

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    func speak(_ text: String, completion: (() -> Void)? = nil) {
        stop()
        self.completion = completion
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        try? session.setActive(true)
        let utterance = AVSpeechUtterance(string: text)
        utterance.rate = 0.47
        utterance.pitchMultiplier = 0.96
        utterance.postUtteranceDelay = 0.2
        utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
        synthesizer.speak(utterance)
    }

    func stop() {
        completion = nil
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            let completion = self.completion
            self.completion = nil
            completion?()
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in
            self?.completion = nil
        }
    }
}

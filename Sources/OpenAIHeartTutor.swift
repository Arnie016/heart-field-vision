import AVFoundation
import Foundation
import Security

@MainActor
final class OpenAIHeartTutor: ObservableObject {
    @Published private(set) var connectionState: TutorConnectionState = .offline
    @Published private(set) var statusMessage = "Offline lesson is ready. Add a key only when you want to test live voice."
    @Published private(set) var deepAnalysisRunning = false

    private weak var experience: HeartExperienceState?
    private var socket: URLSessionWebSocketTask?
    private var receiveTask: Task<Void, Never>?
    private var inputConverter: AVAudioConverter?
    private let audioEngine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let playbackFormat = AVAudioFormat(
        commonFormat: .pcmFormatInt16,
        sampleRate: 24_000,
        channels: 1,
        interleaved: true
    )!

    private let keyStore = OpenAIKeyStore()
    private let realtimeModel = "gpt-realtime-2.1"
    private let analysisModel = "gpt-5.6-sol"
    private var transcriptBuffer = ""
    private var lastContextReceipt = ""

    var hasSavedKey: Bool { keyStore.read() != nil }

    func bind(_ experience: HeartExperienceState) {
        self.experience = experience
        refreshContext()
    }

    func saveAPIKey(_ key: String) {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasPrefix("sk-"), trimmed.count > 20 else {
            statusMessage = "That does not look like an OpenAI API key. Nothing was saved."
            connectionState = .failed
            return
        }
        if keyStore.save(trimmed) {
            statusMessage = "Key saved in this device's Keychain. It is not in the project files."
            connectionState = .offline
        } else {
            statusMessage = "Keychain save failed. The key was not written elsewhere."
            connectionState = .failed
        }
    }

    func connect() {
        guard socket == nil else { return }
        guard let key = keyStore.read() else {
            connectionState = .failed
            statusMessage = "Add an API key first. The offline lesson remains available."
            return
        }
        guard let url = URL(string: "wss://api.openai.com/v1/realtime?model=\(realtimeModel)") else { return }

        connectionState = .connecting
        statusMessage = "Opening Realtime voice and microphone…"
        experience?.tutorState = .connecting

        var request = URLRequest(url: url)
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        request.setValue("realtime=v1", forHTTPHeaderField: "OpenAI-Beta")
        let task = URLSession.shared.webSocketTask(with: request)
        socket = task
        task.resume()

        receiveTask = Task { [weak self] in
            await self?.receiveLoop()
        }

        do {
            try startAudioCapture()
            sendSessionUpdate()
        } catch {
            fail("Microphone/audio engine failed: \(error.localizedDescription)")
        }
    }

    func disconnect() {
        receiveTask?.cancel()
        receiveTask = nil
        socket?.cancel(with: .normalClosure, reason: nil)
        socket = nil
        stopAudio()
        connectionState = .offline
        experience?.tutorState = .offline
        statusMessage = "Live tutor disconnected. Scene and lesson progress were preserved."
    }

    func refreshContext() {
        guard connectionState == .live, let receipt = experience?.stateReceipt, receipt != lastContextReceipt else { return }
        lastContextReceipt = receipt
        sendJSON([
            "type": "conversation.item.create",
            "item": [
                "type": "message",
                "role": "system",
                "content": [["type": "input_text", "text": "Visible heart state changed locally: \(receipt)"]]
            ]
        ])
    }

    func requestDeepLessonPlan() {
        guard !deepAnalysisRunning else { return }
        guard let key = keyStore.read(), let experience else {
            statusMessage = "Save an API key before asking GPT-5.6 Sol for a deep lesson plan."
            return
        }

        deepAnalysisRunning = true
        statusMessage = "GPT-5.6 Sol is preparing a concise causal explanation…"
        let state = experience.stateReceipt
        let prompt = """
        You are writing one segment of an interruptible spatial heart lesson.
        Current deterministic scene state: \(state)

        Produce 130-180 words that explain the visible anatomy and the causal change from lumen to flow to myocardial workload. Preserve these invariants:
        - educational visualization, not diagnosis or treatment advice
        - systemic oxygen saturation need not fall during a local coronary stenosis
        - amber turbulence is a qualitative cue, not CFD
        - refer only to controls and measurements present in the state receipt
        End with one short prediction question for the learner.
        """

        var request = URLRequest(url: URL(string: "https://api.openai.com/v1/responses")!)
        request.httpMethod = "POST"
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONSerialization.data(withJSONObject: [
            "model": analysisModel,
            "reasoning": ["effort": "medium"],
            "text": ["verbosity": "medium"],
            "input": prompt
        ])

        Task { [weak self] in
            do {
                let (data, response) = try await URLSession.shared.data(for: request)
                guard let http = response as? HTTPURLResponse, 200..<300 ~= http.statusCode else {
                    throw URLError(.badServerResponse)
                }
                guard let text = Self.extractResponseText(data), !text.isEmpty else {
                    throw URLError(.cannotParseResponse)
                }
                await MainActor.run {
                    self?.experience?.transcript = text
                    self?.experience?.lastAction = "GPT-5.6 Sol lesson plan loaded"
                    self?.statusMessage = "Deep explanation loaded. The local state engine remains authoritative."
                    self?.deepAnalysisRunning = false
                }
            } catch {
                await MainActor.run {
                    self?.statusMessage = "Deep explanation failed: \(error.localizedDescription). Offline lesson preserved."
                    self?.deepAnalysisRunning = false
                }
            }
        }
    }

    private func sendSessionUpdate() {
        let instructions = """
        You are the spoken guide inside Heart Field, an educational visionOS heart model.
        Explain the visible state in short, concrete turns. The learner may interrupt at any time.
        Never diagnose, recommend treatment, invent patient data, or call this CFD.
        When a requested visible change helps, use exactly one bounded function tool, then explain the resulting receipt.
        Preserve the distinction between systemic oxygen saturation and local coronary perfusion.
        If asked for unsupported anatomy or a value outside a tool schema, explain the boundary instead of improvising a control.
        Current state: \(experience?.stateReceipt ?? "baseline")
        """

        sendJSON([
            "type": "session.update",
            "session": [
                "type": "realtime",
                "model": realtimeModel,
                "output_modalities": ["audio"],
                "instructions": instructions,
                "audio": [
                    "input": [
                        "format": ["type": "audio/pcm", "rate": 24_000],
                        "turn_detection": ["type": "semantic_vad"]
                    ],
                    "output": [
                        "format": ["type": "audio/pcm"],
                        "voice": "marin"
                    ]
                ],
                "tools": Self.toolDefinitions,
                "tool_choice": "auto"
            ]
        ])
    }

    private func receiveLoop() async {
        guard let socket else { return }
        do {
            while !Task.isCancelled {
                let message = try await socket.receive()
                switch message {
                case .string(let text): handleEvent(text)
                case .data(let data):
                    if let text = String(data: data, encoding: .utf8) { handleEvent(text) }
                @unknown default: break
                }
            }
        } catch {
            if !Task.isCancelled {
                fail("Realtime disconnected: \(error.localizedDescription)")
            }
        }
    }

    private func handleEvent(_ text: String) {
        guard let data = text.data(using: .utf8),
              let event = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let type = event["type"] as? String else { return }

        switch type {
        case "session.updated":
            connectionState = .live
            experience?.tutorState = .live
            statusMessage = "Realtime voice is live. Speak naturally and interrupt whenever you need."
            refreshContext()
        case "input_audio_buffer.speech_started":
            player.stop()
            sendJSON(["type": "response.cancel"])
            statusMessage = "Listening—previous narration interrupted."
        case "response.output_audio.delta":
            if let base64 = event["delta"] as? String, let data = Data(base64Encoded: base64) {
                scheduleAudio(data)
            }
        case "response.output_audio_transcript.delta":
            if let delta = event["delta"] as? String {
                transcriptBuffer += delta
                experience?.transcript = transcriptBuffer
            }
        case "response.output_audio_transcript.done":
            transcriptBuffer = ""
            statusMessage = "Realtime tutor is ready for interruption or another question."
        case "response.function_call_arguments.done":
            handleFunctionCall(event)
        case "error":
            let message = ((event["error"] as? [String: Any])?["message"] as? String) ?? "Unknown Realtime error"
            fail(message)
        default:
            break
        }
    }

    private func handleFunctionCall(_ event: [String: Any]) {
        guard let name = event["name"] as? String,
              let callID = event["call_id"] as? String else { return }
        let argumentsText = event["arguments"] as? String ?? "{}"
        let arguments: [String: Any]
        if let data = argumentsText.data(using: .utf8),
           let parsed = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            arguments = parsed
        } else {
            arguments = [:]
        }

        let output: String
        do {
            output = try experience?.performTool(name: name, arguments: arguments) ?? "No scene is bound."
        } catch {
            output = "Tool rejected without changing scene: \(error.localizedDescription)"
        }

        sendJSON([
            "type": "conversation.item.create",
            "item": [
                "type": "function_call_output",
                "call_id": callID,
                "output": output
            ]
        ])
        sendJSON(["type": "response.create", "response": ["output_modalities": ["audio"]]])
    }

    private func startAudioCapture() throws {
        guard !audioEngine.isRunning else { return }

        audioEngine.attach(player)
        audioEngine.connect(player, to: audioEngine.mainMixerNode, format: playbackFormat)

        let input = audioEngine.inputNode
        let inputFormat = input.outputFormat(forBus: 0)
        guard let target = AVAudioFormat(
            commonFormat: .pcmFormatInt16,
            sampleRate: 24_000,
            channels: 1,
            interleaved: true
        ), let converter = AVAudioConverter(from: inputFormat, to: target) else {
            throw URLError(.cannotDecodeContentData)
        }
        inputConverter = converter

        input.installTap(onBus: 0, bufferSize: 2_048, format: inputFormat) { [weak self] buffer, _ in
            guard let self, let converter = self.inputConverter else { return }
            let ratio = target.sampleRate / inputFormat.sampleRate
            let capacity = AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 1
            guard let converted = AVAudioPCMBuffer(pcmFormat: target, frameCapacity: capacity) else { return }
            var supplied = false
            var conversionError: NSError?
            let status = converter.convert(to: converted, error: &conversionError) { _, outputStatus in
                if supplied {
                    outputStatus.pointee = .noDataNow
                    return nil
                }
                supplied = true
                outputStatus.pointee = .haveData
                return buffer
            }
            guard status != .error, conversionError == nil else { return }
            let audioBuffer = converted.audioBufferList.pointee.mBuffers
            guard let pointer = audioBuffer.mData, audioBuffer.mDataByteSize > 0 else { return }
            let data = Data(bytes: pointer, count: Int(audioBuffer.mDataByteSize))
            Task { @MainActor [weak self] in
                self?.sendJSON([
                    "type": "input_audio_buffer.append",
                    "audio": data.base64EncodedString()
                ])
            }
        }

        audioEngine.prepare()
        try audioEngine.start()
        player.play()
    }

    private func stopAudio() {
        if audioEngine.isRunning {
            audioEngine.inputNode.removeTap(onBus: 0)
            audioEngine.stop()
        }
        player.stop()
        audioEngine.disconnectNodeOutput(player)
        audioEngine.detach(player)
        inputConverter = nil
    }

    private func scheduleAudio(_ data: Data) {
        let bytesPerFrame = Int(playbackFormat.streamDescription.pointee.mBytesPerFrame)
        guard bytesPerFrame > 0 else { return }
        let frames = AVAudioFrameCount(data.count / bytesPerFrame)
        guard frames > 0, let buffer = AVAudioPCMBuffer(pcmFormat: playbackFormat, frameCapacity: frames) else { return }
        buffer.frameLength = frames
        let destination = buffer.mutableAudioBufferList.pointee.mBuffers
        guard let pointer = destination.mData else { return }
        data.copyBytes(to: pointer.assumingMemoryBound(to: UInt8.self), count: data.count)
        if !player.isPlaying { player.play() }
        player.scheduleBuffer(buffer)
    }

    private func sendJSON(_ object: [String: Any]) {
        guard let socket,
              JSONSerialization.isValidJSONObject(object),
              let data = try? JSONSerialization.data(withJSONObject: object),
              let text = String(data: data, encoding: .utf8) else { return }
        Task {
            do {
                try await socket.send(.string(text))
            } catch {
                await MainActor.run { [weak self] in self?.fail("Realtime send failed: \(error.localizedDescription)") }
            }
        }
    }

    private func fail(_ message: String) {
        connectionState = .failed
        experience?.tutorState = .failed
        statusMessage = message + " Offline lesson and current scene remain available."
        receiveTask?.cancel()
        receiveTask = nil
        socket?.cancel(with: .goingAway, reason: nil)
        socket = nil
        stopAudio()
    }

    nonisolated private static func extractResponseText(_ data: Data) -> String? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let output = root["output"] as? [[String: Any]] else { return nil }
        return output.compactMap { item in
            (item["content"] as? [[String: Any]])?.compactMap { $0["text"] as? String }.joined(separator: "\n")
        }.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    nonisolated private static let toolDefinitions: [[String: Any]] = [
        function("set_lesson_stage", "Move to one named stage of the visible lesson.", [
            "stage": stringEnum(["orient", "chambers", "to lungs", "to body", "signal", "narrow", "consequence", "restore", "recap"])
        ]),
        function("set_focus", "Highlight one heart system and grey out context.", [
            "system": stringEnum(["whole heart", "chambers", "circulation", "electrical", "coronary"])
        ]),
        function("set_stenosis", "Set the educational coronary narrowing cue.", [
            "percent": number(0, 90)
        ]),
        function("set_explosion", "Separate the controllable anatomy layers.", [
            "amount": number(0, 1)
        ]),
        function("set_zoom", "Scale the spatial heart model.", [
            "amount": number(0.55, 2.2)
        ]),
        function("pause_lesson", "Pause automatic lesson progression.", [:]),
        function("resume_lesson", "Resume automatic lesson progression.", [:])
    ]

    nonisolated private static func function(_ name: String, _ description: String, _ properties: [String: Any]) -> [String: Any] {
        [
            "type": "function",
            "name": name,
            "description": description,
            "parameters": [
                "type": "object",
                "properties": properties,
                "required": Array(properties.keys),
                "additionalProperties": false
            ]
        ]
    }

    nonisolated private static func stringEnum(_ values: [String]) -> [String: Any] {
        ["type": "string", "enum": values]
    }

    nonisolated private static func number(_ minimum: Double, _ maximum: Double) -> [String: Any] {
        ["type": "number", "minimum": minimum, "maximum": maximum]
    }
}

private final class OpenAIKeyStore {
    private let service = "com.arnav.HeartFieldVision"
    private let account = "openai-api-key"

    func save(_ key: String) -> Bool {
        guard let data = key.data(using: .utf8) else { return false }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
        var insert = query
        insert[kSecValueData as String] = data
        insert[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        return SecItemAdd(insert as CFDictionary, nil) == errSecSuccess
    }

    func read() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }
}

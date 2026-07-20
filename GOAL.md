# Goal

Objective:
Ship a judge-testable visionOS experience in which a realistic, pumping 3D heart can be zoomed, exploded, isolated and narrated from normal circulation through a reversible coronary-stenosis lesson. The experience must combine a Blender-authored anatomical shell, separately controllable chambers/vessels/flow, red-blue Paper Shader fields, and an interruptible OpenAI voice tutor without presenting itself as a diagnostic device.

Why now:
OpenAI Build Week closes July 21. The existing AshfallVision prototype already proves native RealityKit, immersive-space and Paper Shader bridging. The remaining opportunity is a focused spatial learning product whose implementation, visual design and causal interaction can each score above 9 rather than another broad feature collection.

Evidence:
- `/Users/arnav/demp/AshfallVision/Sources/PaperShaderWebView.swift`: working bundled Paper Shader-to-Swift bridge.
- `/Users/arnav/demp/AshfallVision/Sources/StormglassImmersiveView.swift`: working RealityKit immersive attachments.
- `Assets/Source/VH_M_Heart.stl`: complete NIH 3D public-domain heart source with major vessels, 149,992 triangles.
- Xcode 26.6, visionOS 26.5 simulator, XcodeGen and Blender 5.1 are installed locally.
- `Proof/simulator-spatial-composed.png` and `Proof/heart-field-spatial-motion.mp4`: verified current mixed-immersion composition and eight-second motion proof.
- `python3 Tests/verify_contract.py`: passes with nine stages, seven bounded tools and the 149,992-triangle source contract; live microphone remains explicitly not run.

Constraints:
- Keep AshfallVision unchanged; HeartFieldVision is a separate repository.
- No API keys, patient data or private transcripts in source control.
- Use `gpt-realtime-2.1` for low-latency spoken interaction and `gpt-5.6-sol` only for the quality-first lesson plan/explanation role.
- Preserve a deterministic offline lesson so judges can test without credits.
- Educational visualization only; no diagnosis, treatment recommendation or claim of CFD/clinical validation.
- Prefer one complete normal-to-stenosis-to-repair sequence over unfinished pathology breadth.

Next actions:
1. Human-test one complete offline narrated stage and confirm it advances only after speech finishes.
2. Human-test one authorized Realtime microphone turn, barge-in and bounded coronary-focus tool call.
3. Record the under-three-minute demo: clean deck → open spatial model → chambers → stenosis → repair → one tutor interruption.
4. Add the primary `/feedback` Session ID and founder-edited description, then submit only with explicit approval.

Verification:
- `python3 Tests/verify_contract.py`
- `xcodegen generate`
- `xcodebuild -project HeartFieldVision.xcodeproj -scheme HeartFieldVision -destination 'platform=visionOS Simulator,name=Apple Vision Pro' build`
- Simulator launch shows a visibly pumping heart, moving red/blue flow, working zoom/explode/focus/pathology controls and an offline full lesson.
- With a user-provided key, one authorized microphone session proves speech, interruption and at least one bounded tool-driven scene change.
- Git history contains only post-July-13 Build Week work and no secret scan findings.

Stop condition:
Stop only when the clean repository builds, the simulator proof and deterministic verifier pass, the public GitHub commit is pushed, setup/provenance are documented, and the live microphone gate is either human-verified or explicitly left as the sole human test—not silently claimed from source inspection.

# Heart Field (working title)

Heart Field is a spatial anatomy lesson for Apple Vision Pro. A learner can enlarge a beating heart, pull its systems apart, isolate chambers or circulation, and watch a reversible coronary-stenosis scenario while an interruptible tutor explains cause and effect.

This is an educational visualization, not a medical device. Its state model is intentionally deterministic and does not diagnose, estimate patient risk or recommend treatment.

![Heart Field lesson deck running cleanly in Apple Vision Pro Simulator](Proof/simulator-launch-clean.png)

![Heart Field spatial model staged beside the lesson deck](Proof/simulator-spatial-composed.png)

[Watch the 8-second current spatial motion proof](Proof/heart-field-spatial-motion.mp4)

## What is implemented

- Native SwiftUI + RealityKit visionOS app and immersive space.
- Blender-optimized NIH anatomical heart shell with visible attribution.
- Independently controllable chamber, vessel, blood-flow and conduction layers.
- Continuous pump, oxygenated/deoxygenated flow and electrical-wave animation.
- Physiological systolic motion: the shell narrows and shortens with the contracting chambers instead of expanding at peak systole.
- Zoom, explode, focus/grey-out, normal/stenosis/repair and cutaway controls.
- A complete offline lesson with local narration so the demo does not require credits.
- Narration-driven stage timing: a stage advances only after its spoken cue finishes.
- An explicit spatial-model launch so the anatomy never opens over the lesson deck by surprise.
- Secret-safe OpenAI configuration for `gpt-realtime-2.1` and `gpt-5.6-sol`.
- Paper Shader field driven by the same physiological state as the 3D scene.

## Build

Requirements: macOS, Xcode 26+, visionOS simulator and XcodeGen.

```bash
xcodegen generate
xcodebuild -project HeartFieldVision.xcodeproj \
  -scheme HeartFieldVision \
  -destination 'platform=visionOS Simulator,name=Apple Vision Pro' build
```

The app works offline. Live tutoring requires the judge to enter their own OpenAI API key inside the app; the key is stored in the local Keychain and is never written to the repository.

For repeatable simulator screenshots, launch the installed app with the opt-in
`--proof-spatial` argument. It opens the same `HeartImmersiveView` used by the
button; normal launches still begin on the lesson deck.

```bash
xcrun simctl launch --terminate-running-process booted \
  com.arnav.HeartFieldVision --proof-spatial
```

## Asset pipeline

```bash
/Applications/Blender.app/Contents/MacOS/Blender --background \
  --python Scripts/build_heart_asset.py
usdzip Resources/Models/Heart.usdz Resources/Models/Heart.usdc
```

The source anatomical mesh is from NIH 3D entry `3DPX-022787`, marked Public Domain. See [ATTRIBUTION.md](ATTRIBUTION.md).

## Verification

```bash
python3 Tests/verify_contract.py
git diff --check
```

The deterministic verifier also guards against the earlier fixed narration cutoff, accidental automatic immersive opening and flat four-sphere-only explosion. Live microphone/WebSocket behavior must still be tested by a human on an authorized account. A successful build alone is not recorded as a live Realtime pass.

See [Proof/BUILD_PROOF.md](Proof/BUILD_PROOF.md) for the verified build/install/launch boundary and [SUBMISSION_CHECKLIST.md](SUBMISSION_CHECKLIST.md) for the remaining human gates.

## Built with Codex and GPT-5.6

Codex was used as an engineering collaborator: it recovered an earlier Paper Shader/RealityKit experiment, rejected the temptation to keep extending its unrelated game logic, defined a testable goal, inspected the anatomical asset contract, wrote the Blender pipeline, built the spatial interaction state machine and maintained explicit proof gates. GPT-5.6 Sol is reserved for the quality-first lesson-planning path; the deterministic anatomy engine remains local and inspectable.

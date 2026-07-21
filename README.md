# Heart Field (working title)

Heart Field is a spatial anatomy lesson for Apple Vision Pro that helps judges follow one clean learning story: from normal circulation to coronary stenosis and repair, with explicit cause-and-effect cues in a deterministic stage flow.

The project is an educational visualization only (not a diagnosis tool). Its baseline lesson is deterministic and works without network calls.

![Heart Field lesson deck running cleanly in Apple Vision Pro Simulator](Proof/simulator-launch-clean.png)

![Heart Field spatial model staged beside the lesson deck](Proof/simulator-spatial-composed.png)

[Watch the 8-second current spatial motion proof](Proof/heart-field-spatial-motion.mp4)

## What judges should see first

1. The deck opens first (not the immersive scene), then the learner opens the heart in an explicit action.
2. Lesson stages are narrative/visual progression with a complete normal → stenosis → repair path.
3. Spatial controls are stable: zoom/explode/focus/grey-out/chamber and vessel layers.
4. The on-deck metrics panel updates with a cause/effect comparison when stenosis is active.

## Exact supported platform

- Required: visionOS Simulator (Apple Vision Pro profile).
- Supported app target: visionOS (local project target is `project.yml` visionOS).
- Offline judge path is simulator-first.
- Physical device review is optional for Build Week judges; if attempted, you must satisfy VisionOS signing and hardware prerequisites (developer account, provisioning, and the normal iOS-style device trust/certification path for your organization).

## Exact prerequisites

- macOS with Xcode installed and selected in command line (`xcode-select`).
- Xcode 26.6+ (matching this repository’s Build Week tooling profile).
- Apple Vision Pro visionOS 26.5 simulator target.
- XcodeGen (for project generation).
- Blender 5.1 for local model updates.

## Build and run on simulator

From repository root:

```bash
cd /Users/arnav/demp/HeartFieldVision
xcodegen generate
xcodebuild -project HeartFieldVision.xcodeproj \
  -scheme HeartFieldVision \
  -destination 'platform=visionOS Simulator,name=Apple Vision Pro' \
  build
```

Launch in an open booted simulator:

```bash
xcrun simctl launch --terminate-running-process booted com.arnav.HeartFieldVision
```

For repeatable screenshot coverage, use the same spatial scene used by the internal proof action:

```bash
xcrun simctl launch --terminate-running-process booted \
  com.arnav.HeartFieldVision --proof-spatial
```

## No-key deterministic lesson path

To keep judges from depending on credentials:

- Leave the tutor key empty.
- Build and launch the app.
- Start the lesson from the deck and let the local narration drive stage transitions.

This deterministic path is intended for scoreable judge evaluation because stage timing is tied to local speech completion, not third-party network completion.

## What changed from commit `3b17d6d`

The latest update introduced a healthy-vs-stenosis cause/effect block in `Sources/HeartControlDeck.swift`:

- `Flow loss vs healthy` (percent coronary-flow drop from healthy baseline)
- `Pressure rise vs healthy` (relative pressure cue rise)
- `Workload rise` (× baseline)

These rows are shown only during stenosis and are meant to make the pathology mechanism explicit to the learner.

## What Codex implemented

Codex was used to implement and harden the following:

- Deterministic anatomy lesson control and narration timing.
- Spatial model/controls contract stability (zoom, isolate, focus, grey-out, stenosis/repair sequence).
- Cause-and-effect metric reporting in the stenosis stage.
- Local Blender export/asset sanity work with project documentation updates.
- Realtime gating checks and explicit proof checkpoints.

## Optional live tutor path and boundaries (GPT-5.6)

- Realtime voice uses `gpt-realtime-2.1` and opens only after a judge saves a key.
- Deep-stage explanations use `gpt-5.6-sol` only when explicitly requested.
- Stored key is local-only (device Keychain); it is never committed.
- This optional path is additive: if not enabled, judges still have a full deterministic offline lesson.
- The experience explicitly stays an educational visualization; it does not diagnose, recommend treatment, or assert CFD certainty.

## Verification / judge checklist

```bash
python3 Tests/verify_contract.py
git diff --check
```

- Confirm offline lesson stages and contract invariants.
- Confirm simulator launch and deterministic render path.
- Confirm local proof media exists in `Proof/` and matches the current stage ordering.
- Confirm no API key is in source control.

## Human-only gates (not in static automation)

- Realtime microphone/barge-in and tool-driven scene change requires an authorized judge with a valid OpenAI key.
- Any hardware signing/device trust work for physical VisionOS devices is outside build-only simulation checks.
- Do not mark the build as live-realtime verified unless a human run confirms microphone and interruption behavior.

Use the **actual core-build `/feedback` session** when filling Devpost; do not invent or fabricate a feedback ID.

## Built with Codex and GPT-5.6

Codex handled implementation acceleration and guardrail writing, while GPT-5.6 was used only as an optional deep-explanation boundary for one stage at runtime (with judge-provided credentials).

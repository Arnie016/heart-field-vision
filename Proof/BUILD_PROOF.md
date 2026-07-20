# Build proof — July 20, 2026

## Verified

```text
xcodebuild ... -sdk xrsimulator ... build -quiet
exit_code=0

python3 Tests/verify_contract.py
HEART_FIELD_CONTRACT=PASS
lesson_stages=9
bounded_tools=7
source_triangles=149992
live_microphone=NOT_RUN

usdchecker Resources/Models/Heart.usdz
Success!

xcrun simctl launch ... com.arnav.HeartFieldVision
com.arnav.HeartFieldVision: 7225
```

The clean launch is visible in `simulator-launch-clean.png`: the readable lesson deck opens first. `simulator-spatial-composed.png` is a fresh capture from the opt-in `--proof-spatial` launch path and shows the complete anatomical heart to the left, the deck in the center and the compact physiological readout to the right with no overlap. `heart-field-spatial-motion.mp4` is the matching eight-second H.264 motion proof. This proves build, install, repeatable immersive launch and deterministic animation. It does **not** prove a paid OpenAI request or live microphone session.

The July 20 build also verifies three product corrections in source and contract tests:

- offline stages advance from the actual `AVSpeechSynthesizer` completion instead of a fixed 13-second cutoff;
- the detailed USDZ is the clean orientation surface, with teaching proxies shown only for the relevant focus/recap;
- exploded mode separates the anatomical shell, vessel/flow system and conduction system, while immersive presentation requires an explicit user action.
- the anatomical shell now narrows and shortens during systole, matching chamber contraction rather than visually expanding at peak systole;
- a local `--proof-spatial` launch argument reproduces the real immersive scene for judge screenshots without changing the normal deck-first launch.

## Human gate

Enter an authorized API key in the app, connect the tutor, interrupt it mid-sentence, and ask: “Narrow the coronary artery to 70 percent and show me why workload changes.” Record the spoken response, interruption and bounded scene change in `realtime-human-test.md`.

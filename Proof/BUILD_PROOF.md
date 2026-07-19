# Build proof — July 19, 2026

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

The simulator launch is visible in `simulator-app.png`; the continuing scene is visible in `heart-field-demo.mp4`. This proves build, install, launch and deterministic animation. It does **not** prove a paid OpenAI request or live microphone session.

## Human gate

Enter an authorized API key in the app, connect the tutor, interrupt it mid-sentence, and ask: “Narrow the coronary artery to 70 percent and show me why workload changes.” Record the spoken response, interruption and bounded scene change in `realtime-human-test.md`.

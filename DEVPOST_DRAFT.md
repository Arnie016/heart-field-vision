# Heart Field

## The story

I kept thinking about how anatomy diagrams flatten the exact thing I wanted to understand. A heart is not a labelled red object. It is timing, pressure, two synchronized loops, a changing electrical signal, and consequences that unfold when one local path narrows.

I wanted to stand in front of that system. I wanted to enlarge it beyond life size, pull it apart without losing the whole, grey out everything except the question I was asking, and interrupt the explanation when I stopped understanding. Apple Vision Pro finally makes that interaction feel natural, and OpenAI makes the lesson responsive instead of pre-recorded.

That became Heart Field: a one-sitting spatial lesson that moves from orientation to chambers, circulation, conduction, a reversible coronary-stenosis scenario, consequence, repair and recap.

## What it does

- Places a pumping anatomical heart in the learner's room.
- Separates its anatomical shell, chambers, vessels, oxygenated/deoxygenated flow and conduction wave into independently controllable layers.
- Lets the learner pinch to zoom, explode the model, or isolate chambers, circulation, conduction or coronary flow while the rest stays visible in grey.
- Shows a deterministic normal → 70% stenosis → restored sequence. Coronary flow and workload change while systemic oxygen stays normal, which is the misconception the lesson is designed to expose.
- Runs the full lesson offline with local narration, so judges are never blocked by credits.
- Optionally connects `gpt-realtime-2.1` for interruptible speech and bounded scene control. A quality-first `gpt-5.6-sol` action can generate a deeper explanation on demand.

## Why the visual language matters

The red and blue are not decoration. Red is oxygen-rich systemic flow; blue-violet is blood returning for oxygen; gold is conduction timing; grey is retained context; amber is the simplified disturbance around a stenosis. A Paper Shader field behind the heart uses the same state as the RealityKit scene, so the atmosphere, geometry, metrics and narration do not drift into four unrelated demos.

I deliberately avoided filling the interface with every possible pathology or medical dashboard. The experience is one causal story that can be completed, interrupted and replayed. It is an educational visualization, not diagnosis and not a claim of clinical CFD.

## How I built it

The anatomical source is a public-domain NIH 3D heart. A Blender 5.1 pipeline normalizes, reduces and shades the mesh, builds a proof stage, saves the editable `.blend`, and exports a validated USDZ. RealityKit adds interactive chambers, vessel paths, flow particles, electrical timing, collision targets and the pump loop. SwiftUI owns the lesson and cause/effect deck. A bundled Paper Shader runs through WKWebView and receives the same bounded state.

The OpenAI tutor cannot execute arbitrary code. It can only select a lesson stage, focus a named system, set a clamped stenosis/explosion/zoom value, or pause/resume. Speech interruption cancels playback immediately; rejected arguments leave the scene unchanged. The API key is supplied by the learner and stored in Keychain, never in the repository.

## How Codex and I worked

This did not begin as a clean heart app. I had an older Vision Pro experiment with Paper Shaders, immersive attachments and a lot of unrelated game logic. The useful move was not to pile more into that project. Codex helped me recover the two proven pieces, write a narrow contract, leave the old app untouched, and build a separate product around a single lesson.

We also failed in useful ways. The first heart source looked too generic. Blender's newer action and USD APIs broke the first export script. RealityKit's current material types and simulator startup exposed more false assumptions. One motion review caught something worse than a visual bug: the outer shell was expanding at systole while the chambers contracted. We fixed the motion so the shell narrows and shortens with the chambers, then moved the heart out of the center of the lesson window and captured the same real immersive scene again. Each failure became a smaller test: asset provenance, USD validation, bounded-state verification, a clean xrsimulator build, then a genuine simulator screenshot and motion capture. The proof folder shows those boundaries—including the Realtime microphone test that still requires a human and an authorized key.

## Potential impact

The first audience is anatomy, nursing, paramedic and patient-education settings where a flat diagram makes causal relationships hard to hold in memory. The larger opportunity is a reusable spatial lesson engine: a domain expert defines deterministic state and safe actions; OpenAI handles questions and pacing; spatial layers make the system inspectable. The same structure can teach a turbine, electric motor, rocket engine or fluid system without pretending a language model is the simulator.

## Try it

Build with Xcode 26+ and the visionOS Simulator. The complete offline lesson needs no account. Installation, model provenance, validation commands and the optional Realtime test are in the README and `Proof/BUILD_PROOF.md`.

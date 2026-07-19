# Technical contract

## One scene, one source of truth

`HeartExperienceState` is the authoritative physiological and lesson state. RealityKit geometry, Paper Shader uniforms, the control deck and the tutor all read or mutate this same bounded model.

## Bounded tutor actions

The model may request only:

- `set_lesson_stage(stage)`
- `set_focus(system)`
- `set_stenosis(percent)`
- `set_explosion(amount)`
- `set_zoom(amount)`
- `pause_lesson()` / `resume_lesson()`

Arguments are clamped locally. The model cannot execute arbitrary Swift, change medical facts, access files or perform external effects.

## Visual truth

- **Red flow**: oxygenated systemic circulation.
- **Blue-violet flow**: deoxygenated pulmonary return.
- **Gold wave**: simplified conduction timing.
- **Greyed anatomy**: context retained but intentionally de-emphasized.
- **Amber turbulence**: educational stenosis response, not CFD.

## Failure modes

- No key/network: complete deterministic lesson plus local system voice remains usable.
- Anatomical USDZ unavailable: procedural chamber/vessel model remains visible.
- Realtime disconnect: preserve current scene and expose reconnect; never reset learner progress.
- Unsupported tool argument: reject it, explain the valid range and leave state unchanged.

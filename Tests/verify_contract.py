#!/usr/bin/env python3
"""Deterministic repository checks; this does not claim a live microphone pass."""

from __future__ import annotations

import re
import struct
import sys
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
failures: list[str] = []


def require(condition: bool, message: str) -> None:
    if not condition:
        failures.append(message)


goal = (ROOT / "GOAL.md").read_text()
require(len(goal) < 4_000, f"GOAL.md must remain under 4,000 characters (got {len(goal)})")
for heading in ("Objective:", "Why now:", "Evidence:", "Constraints:", "Next actions:", "Verification:", "Stop condition:"):
    require(heading in goal, f"goal contract missing {heading}")

state = (ROOT / "Sources" / "HeartExperienceState.swift").read_text()
tutor = (ROOT / "Sources" / "OpenAIHeartTutor.swift").read_text()
scene = (ROOT / "Sources" / "HeartImmersiveView.swift").read_text()
deck = (ROOT / "Sources" / "HeartControlDeck.swift").read_text()
readme = (ROOT / "README.md").read_text()

stage_cases = re.findall(r"^\s{4}case ([A-Za-z][A-Za-z0-9]*)$", state, flags=re.MULTILINE)
expected_stages = {
    "orientation", "chambers", "pulmonaryLoop", "systemicLoop", "conduction",
    "stenosis", "consequence", "repair", "recap"
}
require(expected_stages.issubset(set(stage_cases)), "nine-stage beginning-to-end lesson contract changed")

for action in (
    "set_lesson_stage", "set_focus", "set_stenosis", "set_explosion",
    "set_zoom", "pause_lesson", "resume_lesson"
):
    require(action in tutor and action in state, f"bounded tool missing handler or descriptor: {action}")

require('"gpt-realtime-2.1"' in tutor, "current Realtime tutor model is not explicit")
require('"gpt-5.6-sol"' in tutor, "quality-first analysis model is not explicit")
require("response.output_audio.delta" in tutor, "Realtime audio output event is not handled")
require("input_audio_buffer.speech_started" in tutor and "response.cancel" in tutor, "barge-in interruption path is missing")
require("kSecClassGenericPassword" in tutor, "API key is not routed through Keychain")
require("systemic oxygen saturation" in tutor.lower(), "medical invariant is missing from tutor prompt")
require("didFinish utterance" in state, "offline narration does not advance from actual speech completion")
require("Double(wordCount) / 2.45" in state, "muted lesson fallback is not narration-aware")
require('contains("--proof-spatial")' in deck, "repeatable spatial proof launch is missing")
require("guard !handledProofLaunch" in deck, "spatial proof launch is not single-shot")
require("openProofSceneIfRequested()" in deck, "proof launch is not connected to the control deck")

for feature in (
    "MagnifyGesture", "explosion", "coronary-stenosis-marker", "arterial-flow", "venous-flow",
    "electrical-wave", "anatomical-heart-shell-detailed", "anatomical-heart-shell-context", "updateExplosion"
):
    require(feature in scene, f"spatial feature missing: {feature}")

require("world.position = [-0.82, 1.32, -1.24]" in scene, "heart is not staged beside the control deck")
require('callout.position = [0.82, 1.18, -1.34]' in scene, "spatial readout is not separated from the heart")
require("radialContraction = Float(1 - systole * 0.035)" in scene, "heart shell does not contract during systole")
require("longitudinalShortening = Float(1 - systole * 0.055)" in scene, "heart shell lacks longitudinal systolic shortening")

stl = ROOT / "Assets" / "Source" / "VH_M_Heart.stl"
require(stl.exists(), "source heart STL missing")
if stl.exists() and stl.stat().st_size >= 84:
    with stl.open("rb") as handle:
        header = handle.read(84)
    triangles = struct.unpack("<I", header[80:84])[0]
    require(stl.stat().st_size == 84 + triangles * 50, "source STL is truncated")
    require(triangles == 149_992, f"unexpected source triangle count: {triangles}")

for asset in (
    ROOT / "Assets" / "HeartField_Master.blend",
    ROOT / "Resources" / "Models" / "Heart.usdc",
    ROOT / "Resources" / "Models" / "Heart.usdz",
    ROOT / "Proof" / "heart_asset.png",
):
    require(asset.exists() and asset.stat().st_size > 1_000, f"generated asset missing or empty: {asset.relative_to(ROOT)}")

tracked_text = "\n".join(
    path.read_text(errors="ignore")
    for path in ROOT.rglob("*")
    if path.is_file() and path.suffix.lower() in {".swift", ".md", ".yml", ".json", ".js", ".css", ".html", ".py"}
)
secret_patterns = [r"sk-proj-[A-Za-z0-9_-]{20,}", r"sk-[A-Za-z0-9]{32,}"]
for pattern in secret_patterns:
    require(re.search(pattern, tracked_text) is None, "possible OpenAI secret found in repository text")

require("not a medical device" in readme.lower(), "README medical boundary missing")
require("live microphone" in readme.lower(), "README must preserve the live human-test gate")

if failures:
    print("HEART_FIELD_CONTRACT=FAIL")
    for failure in failures:
        print(f"- {failure}")
    sys.exit(1)

print("HEART_FIELD_CONTRACT=PASS")
print("lesson_stages=9")
print("bounded_tools=7")
print("source_triangles=149992")
print("live_microphone=NOT_RUN")

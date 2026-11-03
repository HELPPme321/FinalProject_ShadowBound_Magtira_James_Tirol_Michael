"""
SHADOW DELIVERY — synchronized cutscene narration generator.
The supplied ZIP contains this generator and the annotated script; it does not contain rendered WAV files.

Install:
    pip install kokoro soundfile numpy
Also install espeak-ng for the Kokoro phonemizer.

Run from any folder:
    python generate_narration.py

Creates audio/lines/line_001.wav ... line_056.wav, audio/sections/*.wav,
and audio/narration_full.wav. Godot plays the line cues as each matching
caption/scene beat is reached.
"""
from __future__ import annotations

import json
from pathlib import Path

import numpy as np
import soundfile as sf
from kokoro import KPipeline

HERE = Path(__file__).resolve().parent
AUDIO = HERE / "audio"
LINES = AUDIO / "lines"
SECTIONS_DIR = AUDIO / "sections"
MANIFEST = HERE / "narration_lines.json"
VOICE = "am_onyx"
BASE_SPEED = 0.85
SAMPLE_RATE = 24000
PAUSE = {"": 0.35, "pause": 1.1, "long pause": 2.0, "hold 2-3 seconds": 3.0}


def silence(seconds: float) -> np.ndarray:
    return np.zeros(int(SAMPLE_RATE * seconds), dtype=np.float32)


def speak(pipe: KPipeline, words: str, speed: float) -> np.ndarray:
    chunks = [np.asarray(audio, dtype=np.float32)
              for _, _, audio in pipe(words, voice=VOICE, speed=speed)]
    if not chunks:
        raise RuntimeError("Kokoro generated no audio for: " + words)
    return np.concatenate(chunks)


def main() -> None:
    if not MANIFEST.is_file():
        raise FileNotFoundError("Missing narration_lines.json beside this script.")
    data = json.loads(MANIFEST.read_text(encoding="utf-8"))
    LINES.mkdir(parents=True, exist_ok=True)
    SECTIONS_DIR.mkdir(parents=True, exist_ok=True)
    pipe = KPipeline(lang_code="a")
    full_parts = [silence(1.5)]
    line_count = 0

    for section in data["sections"]:
        print("Generating", section["title"])
        section_parts = []
        for line in section["lines"]:
            line_count += 1
            line_id = line["id"]
            words = line["voice"]
            speed = max(0.5, BASE_SPEED * section["speed_multiplier"]
                        * line["line_speed_multiplier"])
            audio = speak(pipe, words, speed)
            sf.write(LINES / (line_id + ".wav"), audio, SAMPLE_RATE, subtype="PCM_16")
            section_parts.append(audio)
            full_parts.append(audio)

            gap = silence(PAUSE[line["pause"]])
            section_parts.append(gap)
            full_parts.append(gap)

        sf.write(SECTIONS_DIR / (section["id"] + ".wav"),
                 np.concatenate(section_parts), SAMPLE_RATE, subtype="PCM_16")
        full_parts.append(silence(1.2))

    full_parts.append(silence(2.5))
    full = np.concatenate(full_parts)
    peak = float(np.max(np.abs(full))) or 1.0
    full = full / peak * 0.9
    sf.write(AUDIO / "narration_full.wav", full, SAMPLE_RATE, subtype="PCM_16")
    print("Done:", line_count, "synchronized line cues")
    print("Cue files:", LINES)
    print("Full narration:", AUDIO / "narration_full.wav")


if __name__ == "__main__":
    main()

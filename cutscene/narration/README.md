# Synchronized cutscene narration

This folder contains the cue manifest and the Kokoro generator from the supplied narration ZIP.

## Generate the voice files

The uploaded ZIP includes the annotated script and generator instructions, but it does **not** contain rendered narration WAVs. Generate them once on a computer with Python and Kokoro installed:

```bash
pip install kokoro soundfile numpy
python cutscene/narration/generate_narration.py
```

Install `espeak-ng` as required by Kokoro's phonemizer. The generator uses the specified American English voice `am_onyx`, base speed `0.85`, and the section-specific pacing in the supplied script.

It writes 56 individual files to `cutscene/narration/audio/lines/`, seven section WAVs to `cutscene/narration/audio/sections/`, and a complete narration render to `cutscene/narration/audio/narration_full.wav`.

Reopen or rescan the Godot project after generation. The cutscene loads each line cue immediately before its matching shot/dialogue beat. If the WAVs are not present yet, the cutscene uses timed subtitles and the existing rain/city ambience without crashing.

## Cinematic direction

- Sections 1–2: low rain/city atmosphere under restrained narration.
- Before “Something awakens.”: ambience fades almost to silence; the annotated 3-second hold is preserved.
- “A SHADOW-BOUND.” and “IS SHADOW DELIVERY.”: low impact accents, title emphasis, and held visual reveals.
- The narration's original line wording, section order, pace multipliers and pauses are retained.

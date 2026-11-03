# Opening cutscene integration

This folder contains the supplied opening cutscene, integrated into the current SHADOW DELIVERY project.

- The existing main_menu.tscn and scripts/main_menu.gd remain the game's entry point.
- START plays res://cutscene/cutscene.tscn unless the player has already seen it and checks Skip cutscene.
- REPLAY INTRO always replays the opening cutscene.
- Enter, Space, or a mouse click advances dialogue. Escape skips to Level 1.
- The completion flag is saved in user://settings.cfg under progress/cutscene_seen.
- Existing cutscene shots remain in the supplied order. Only resource paths, input handling, scaling, and the end transition were adapted.

## Narrated cinematic cutscene update

- The narration ZIP's exact 56 story lines are now called in story order across the existing shots.
- Each line loads its matching `cutscene/narration/audio/lines/line_NNN.wav` cue when generated with the included Kokoro script.
- Captions reveal while the corresponding voice line plays; annotated silence/pause lengths are honored before the next beat.
- Chapter markers, slow camera pushes, rain/city ambience, a near-silent awakening beat, and impact accents heighten the key reveals.
- The ZIP did not include rendered WAV narration, so run `python cutscene/narration/generate_narration.py` once to create the actual voice audio. Before that, timed-subtitle fallback remains available.

# Opening cutscene integration

This folder contains the supplied opening cutscene, integrated into the current SHADOW DELIVERY project.

- The existing main_menu.tscn and scripts/main_menu.gd remain the game's entry point.
- START plays res://cutscene/cutscene.tscn unless the player has already seen it and checks Skip cutscene.
- REPLAY INTRO always replays the opening cutscene.
- Enter, Space, or a mouse click advances dialogue. Escape skips to Level 1.
- The completion flag is saved in user://settings.cfg under progress/cutscene_seen.
- Existing cutscene shots remain in the supplied order. Only resource paths, input handling, scaling, and the end transition were adapted.

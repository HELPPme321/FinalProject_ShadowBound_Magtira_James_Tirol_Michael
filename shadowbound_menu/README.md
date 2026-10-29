# Shadowbound animated menu — integrated overlay

This folder contains the animated menu from the supplied `Shadowbound_Animated_Menu_Godot.zip`, adapted to run as part of the existing Shadowman Godot 4 project.

## Integration

- Existing project startup remains `res://main_menu.tscn`.
- The root `main_menu.tscn` now instances `res://shadowbound_menu/scenes/main_menu.tscn`.
- The source menu assets, scenes, scripts and shaders live under `res://shadowbound_menu/` to avoid colliding with existing project files.
- Start fades out and loads the existing `res://cutscene/cutscene.tscn` scene; it no longer points at the absent game-scene placeholder from the standalone source ZIP.
- Add `GameSettings="*res://shadowbound_menu/scripts/settings.gd"` to the root project's `[autoload]` section. Preserve its existing `SceneTransition` and `PauseManager` entries.

## Features preserved from the supplied menu

- Camera drift and subtle breathing zoom with parallax depth groups.
- Animated clouds, mid/foreground fog, rain, lightning flashes, neon flicker, window twinkle and wet-street shimmer.
- Separate pixel-art logo, glow, tagline, three-state Play/Settings/Quit and Back button textures.
- Hover/pressed/focus animations, audio feedback, looping rain/city/music, a fade-to-black start transition, and an options panel with volume/fullscreen settings.

## Testing

Static file/reference checks were run on the integrated package. Godot was not installed in the execution environment, so this should be opened and run in the Godot editor before a release build. The source ZIP's preview screenshot/video are included separately in the delivery, and were not captured from a new runtime test.

# Shadowbound animated menu integration — verification

## Source
Integrated from the supplied `Shadowbound_Animated_Menu_Godot.zip`. Original art, audio, scenes, scripts and shaders are retained under `shadowbound_menu/`; project-level configuration from the standalone ZIP is not copied over the existing game project.

## Integration points
- The existing project startup remains `res://main_menu.tscn`.
- Root `main_menu.tscn` instances `res://shadowbound_menu/scenes/main_menu.tscn`.
- `GameSettings` is added as an autoload pointing to `res://shadowbound_menu/scripts/settings.gd`; existing `SceneTransition` and `PauseManager` autoloads remain.
- The menu Play transition uses `res://cutscene/cutscene.tscn`, which exists in the existing project. The missing standalone placeholder `res://scenes/game.tscn` is not used.
- The settings file uses `user://shadowbound_menu_settings.cfg` to avoid replacing the existing project's settings file.

## Static verification
- All 57 resource references in the supplied menu source were reviewed. The single source-only missing target (`res://scenes/game.tscn`) was replaced by the existing cutscene scene; package-local assets, scenes, scripts and shaders resolve in the integrated tree.
- Scene resource counts match: `scenes/main_menu.tscn` = 46 load steps; `scenes/options_panel.tscn` = 15 load steps.
- Startup scene and three autoload script paths exist.
- Integration commit only adds the menu folder and changes the root menu scene plus the `GameSettings` autoload. Player, shadow, level, HUD and cutscene files are not changed.

## Runtime limitation
Godot is not installed in the execution environment, and downloading the engine was unavailable. Therefore no Godot editor/parser/runtime launch is claimed. The screenshot and video in the delivery are the original preview files supplied inside the ZIP, not captures from a fresh runtime test. Please run the project in your installed Godot 4.7 editor before release.

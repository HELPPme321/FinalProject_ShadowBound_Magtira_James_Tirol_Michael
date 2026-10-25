# Shadowbound main menu integration (Godot Walker cutscene project)

This folder contains only the newly added menu assets, scene, scripts, shader, and Theme.

## Run

Open the `project.godot` file in this project folder with Godot 4.3. The startup scene is configured to `res://shadowbound_menu/ShadowboundMenu.tscn`.

The Start button fades to black and loads `res://cutscene.tscn`, the cutscene scene in this project. The original cutscene source is retained in this project folder.

## Menu files

- `ShadowboundMenu.tscn`: full-screen menu root and AnimationPlayer.
- `menu_main.gd`: builds menu UI and cinematic effects.
- `shadowbound_theme.tres`: shared control Theme.
- `living_bg.gdshader`, `menu_bg.png`, `menu_masks.png`: animated background and shader masks.
- `shadow_button.gd`, `shadow_options_panel.gd`, `shadow_style.gd`, `shadow_birds.gd`: custom buttons, options, style helpers, and ambient birds.

The menu uses Tweens for button entrance/hover/press effects, supports keyboard/controller focus navigation, and includes Master/Music/Effects sliders, fullscreen, credits, and version label.

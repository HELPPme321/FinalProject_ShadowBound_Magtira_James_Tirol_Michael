# Shadowman Main Menu — setup and testing

## Files
- `main_menu.tscn` — startup UI and popup panels.
- `scripts/main_menu.gd` — menu buttons, transitions, audio hooks, and persistent settings.
- `scripts/menu_background_fx.gd` — dust, fog, moon/lamp pulse, title smoke, parallax, and fallback background.
- `themes/shadowman_menu_theme.tres` — shared colors and reusable UI styles.
- `assets/menu/shadowman_menu_bg.png` — the supplied full-screen background (add this file locally).

## Add the supplied background
1. Download the image supplied in chat.
2. In the Godot project folder, create `assets/menu` if it doesn't exist.
3. Save the image as `assets/menu/shadowman_menu_bg.png`.
4. Let Godot import it. `main_menu.gd` loads this exact path automatically and displays it using KEEP_ASPECT_COVERED, preserving proportions while filling the window.
5. To use different artwork later, assign `Background Art` in the MainMenu Inspector or replace the image at that path.

The background already contains the character and smoke-shadow, so separate sprite overlays are deliberately not added; this avoids drawing the characters twice.

## Scene tree
```text
MainMenu (Control) [main_menu.gd, Shadowman theme]
├── Background (TextureRect; full screen, keep aspect covered)
├── BackgroundEffects (Control; menu_background_fx.gd)
├── MainUI (Control)
│   ├── TitleGlow / TitleLabel
│   ├── Tagline
│   ├── TitleDivider
│   ├── MenuButtons
│   │   ├── PlayButton
│   │   ├── HowToButton
│   │   ├── SettingsButton
│   │   └── QuitButton
│   └── VersionLabel
├── Panels (Control)
│   ├── HowToPanel (instructions + Close button)
│   └── SettingsPanel (master/music/SFX sliders, fullscreen + Back)
├── MusicPlayer (AudioStreamPlayer)
├── SFXPlayer (AudioStreamPlayer)
└── FadeOverlay (ColorRect)
```

## How it works
- PLAY fades into `res://level_1.tscn`.
- HOW TO PLAY describes movement, TAB, shadow visibility, lighting, and shadow-only switches.
- SETTINGS has master, music, and sound-effect volume and fullscreen.
- Settings persist in `user://shadowman_settings.cfg` on this computer.
- Assign audio files to the MainMenu root's `Menu Music`, `Hover Sound`, and `Click Sound` Inspector properties when ready.

## Test checklist
1. Download the image and save it at `assets/menu/shadowman_menu_bg.png`.
2. Run `main_menu.tscn` or press F5.
3. Confirm the art fills the window without distortion and the title/buttons sit in the dark right-hand space.
4. Try both popups, the panel animations, and the menu-to-level fade.
5. Change all sliders, toggle fullscreen, return to settings, and verify settings persist after restarting.
6. Check Godot's Output panel for the first error if anything fails.

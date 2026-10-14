# Shadowman main menu setup

## Files added
- `main_menu.tscn` — menu screen and node tree.
- `scripts/main_menu.gd` — background drawing, menu actions, panels, audio hooks, animations, and saved settings.

## Scene tree
```text
MainMenu (Control) [scripts/main_menu.gd]
├── MainUI (Control)
│   ├── ShadowSprite (TextureRect)
│   ├── PlayerSprite (TextureRect)
│   ├── TitleGlow (Label)
│   ├── TitleLabel (Label)
│   ├── Tagline (Label)
│   ├── TitleDivider (ColorRect)
│   ├── MenuButtons (VBoxContainer)
│   │   ├── PlayButton (Button)
│   │   ├── HowToButton (Button)
│   │   ├── SettingsButton (Button)
│   │   └── QuitButton (Button)
│   └── VersionLabel (Label)
├── Panels (Control)
│   ├── HowToPanel (PanelContainer)
│   │   └── HowToMargin
│   │       └── HowToContent
│   │           ├── PanelTitle
│   │           ├── PanelSubtitle
│   │           ├── HowToSeparator
│   │           ├── HowToBody
│   │           └── CloseButton
│   └── SettingsPanel (PanelContainer)
│       └── SettingsMargin
│           └── SettingsContent
│               ├── PanelTitle
│               ├── SettingsSubtitle
│               ├── SettingsSeparator
│               ├── MasterRow (MasterLabel + MasterSlider)
│               ├── MusicRow (MusicLabel + MusicSlider)
│               ├── SFXRow (SFXLabel + SFXSlider)
│               ├── FullscreenToggle
│               ├── SettingsSpacer
│               └── BackButton
├── MusicPlayer (AudioStreamPlayer)
├── SFXPlayer (AudioStreamPlayer)
└── FadeOverlay (ColorRect)
```

## Sprite and audio hooks
Select the `MainMenu` root node. Its Inspector exposes:
- `Player Sprite Texture` — assign a transparent single-frame player PNG.
- `Shadow Sprite Texture` — assign the shadow image.
- `Menu Music`, `Hover Sound`, and `Click Sound` — assign audio files when available.

The illustrated character and stretched shadow are generated placeholders until the textures are assigned. For a spritesheet, first create a cropped `AtlasTexture` or export a separate transparent PNG for the menu.

## Settings storage
Settings are saved locally to `user://shadowman_settings.cfg` by Godot's `ConfigFile`. This path belongs to the user's Godot application data folder, not the Git repository.

## Testing checklist
1. Run `main_menu.tscn` directly.
2. Click PLAY: it should fade into `level_1.tscn`.
3. Open HOW TO PLAY, check the instructions, then close it.
4. Change all three sliders and toggle fullscreen; close and reopen Settings.
5. Quit returns control to the desktop.
6. If anything errors, check the Godot Output panel for the first red error before making further changes.

# Updated Shadowbound main menu

This integration uses the uploaded pixel-art menu assets and five independent parallax layers. The original `res://main_menu.tscn` entry path and root project display settings remain in place. Start fades through the existing `SceneTransition` autoload into `res://cutscene/cutscene.tscn`.

## Included
- Supplied logo, divider, textured PLAY / OPTIONS / QUIT buttons, and normal / hover / pressed states.
- Five seamless city layers with different parallax rates, auto-drift, slow vertical camera breathing, shader fog, and cyan shimmer.
- Staggered Tween button entrances, logo fade / scale / pulsing glow, hover/focus/pressed animations, keyboard/controller focus routing, and a black intro/quit fade managed by AnimationPlayer/Tween.
- CONTINUE and CREDITS controls to complete the requested five-button menu.
- Master, Music, Effects volume sliders and a saved fullscreen toggle.
- Credits: James G. Magtira and Micael Nicholaide Tirol.
- Runtime scaling of the 384x216 menu canvas to the current viewport without changing global project resolution.

Only the root `main_menu.tscn` and new `ui/` files are changed by this menu integration. Gameplay, player, shadow, level, HUD, pause-menu, project settings, and cutscene scene/script files are preserved.

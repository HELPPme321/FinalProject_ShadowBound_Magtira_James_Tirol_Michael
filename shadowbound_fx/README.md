# Shadowbound Gameplay FX Integration

The original selected gameplay effects from the supplied shadowbound_fx.zip are retained in this folder. Paths are namespaced under res://shadowbound_fx/ so they do not collide with the project's existing files.

- Heal: 8 frames at 12 FPS with plus particles and a soft light.
- Transformation: 12-frame out/in sequences at 14 FPS with feet-up dissolve, cyan/violet sparks and a pulse light. The existing Courier/Shadow sprites are used; no character artwork is replaced.
- HUD: original ready/pressed/used keycaps and green/violet 9-patch bars; two compact indicators appear directly under the HP panel.

The supplied background/weather assets are not overlaid onto the existing gameplay level because it already has an authored rainy city backdrop. Keeping that layer intact avoids unnecessary scene redesign and preserves gameplay readability.

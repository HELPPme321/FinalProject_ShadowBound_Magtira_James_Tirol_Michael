# Shadowbound gameplay environment integration

This folder contains the original transparent pixel-art layers and FX sheets from the supplied
`shadowman_game_project.zip`, adapted for the existing SHADOWBOUND repository.

## Background

- `background/layer_sky.png`, `layer_far.png`, `layer_mid.png`, `layer_near.png`,
  `layer_foreground.png`, and `layer_props.png` are the six original 640x360 layers.
- Layers are drawn with nearest-neighbour filtering and scaled with a cover fit for the current
  viewport. Five horizontal copies keep the view filled while the existing Camera2D moves.
- The mid/near neon glows flicker, the two original street lamps have soft PointLight2D
  illumination, and rain/fog are camera-centered particle systems.
- Lamp restriction zones are Area2D nodes with disabled physics monitoring; `level_1.gd`
  queries their actual world positions before allowing TAB to enter Shadow form.

## Healing and transformation

The original 8-frame `heal_sheet_8x1.png` plays only after the existing H-key health and
cooldown checks succeed. The original 8-frame `transform_sheet_8x1.png` is layered over the
existing two-way ShadowSwitchFX dissolve, so the existing Courier/Shadow character sprites,
movement, timer, cooldown, and distance clamp remain intact.

## Controls and HUD

The supplied H and TAB key images are used for the existing compact ability bars. The H icon
shows the used state during healing cooldown; TAB shows the cooldown state after returning
to the Courier.

No TileMap, level layout, player/shadow scene, project settings, or unrelated gameplay system
is replaced by this integration.

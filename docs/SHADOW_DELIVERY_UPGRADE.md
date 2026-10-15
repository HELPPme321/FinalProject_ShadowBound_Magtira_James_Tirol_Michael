# SHADOW DELIVERY — Upgrade Notes

## Preserved project structure

The upgrade builds on the existing main menu, level 1, player and shadow scenes, pause menu, scene transitions, doors, switches, walls, and saved audio/display settings. The main branch is not changed.

## Included upgrades

- The main menu is branded SHADOW DELIVERY and has custom cyan neon button rails and sheen, hover/click motion, corner-frame detail, and drifting particles.
- Level 1 draws a procedural nighttime skyline, lit windows, street lamps, neon reflections, fog, and rain/dust so an extra city-art pack is not required.
- The gameplay HUD displays health, shadow-link duration/cooldown, healing cooldown, and short feedback messages.
- TAB enters shadow form for a configurable duration. Control returns automatically at expiry, and another transformation is blocked while cooldown runs. TAB again returns early and also starts cooldown.
- SPACE produces a procedural shadow-attack effect and calls take_damage on nearby nodes in the enemy group that implement that method.
- H heals up to the maximum health and starts a configurable cooldown. Level 1 exposes take_damage(amount) for future hazard/enemy scripts to call.
- Procedural effects cover attack, healing, damage, transformation, and return. Optional custom animation clips are checked before playback, so their absence won't crash gameplay.
- Optional AudioStream exports are available on Level 1 for shadow entering/returning, attack, and healing.
- The earlier empty-tween transition path is fixed.

## Tune in the Level 1 Inspector

Shadow form: transformation_duration, transformation_cooldown, shadow_follow_offset, shadow_return_speed, maximum_shadow_distance, shadow_enter_sound, shadow_return_sound.

Combat: attack_damage, attack_range, attack_cooldown, attack_sound.

Healing: max_health, starting_health, healing_amount, healing_cooldown, healing_sound.

Camera: camera_speed.

## Controls

- WASD or arrow keys: move the active character.
- TAB: enter shadow form; press again to return early.
- SPACE: attack during shadow form.
- H: heal when health is below maximum.
- ESC: pause.

## Sprite sheets

The controllers look for res://sprites/human_idle_strip_8x1.png and either res://sprites/shadow_idle_sheet_6x2.png or res://sprites/shadow_idle_strip_12x1.png. Human sheets need eight 96x96 frames; shadow sheets need twelve 96x96 frames. Without these images, the human keeps the animation already in its scene and the shadow displays a procedural silhouette. Add the PNG files to the repository if collaborators need the exact same characters.

## Verification

The repository and scene references were inspected, but this environment cannot launch the Godot editor. After checking out this branch, import the project and run the main menu with F5. Test F6 on level_1.tscn, TAB entry and automatic timeout, cooldown blocking, SPACE attack feedback, and H healing after calling take_damage(20) once from a test script or hazard. Check the Godot Output panel before merging.
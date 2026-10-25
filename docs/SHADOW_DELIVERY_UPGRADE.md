# SHADOW DELIVERY — Visual and Gameplay Upgrade

## Art direction

The existing human and shadow silhouettes are the visual anchors. The UI and world use a restrained night palette: ink blue-black, stone blue, a muted moonlit cyan, and a small amount of warm window light. The shadow sprite is not recolored; only its existing transparency is applied. Active control uses a small marker rather than a large glow.

## Visual changes

- The existing main menu illustration remains the source artwork. The texture is now fit without cropping the high moon and is given only a slight parallax, subdued lamp haze, a few dust flecks, and low fog.
- Main menu buttons use a quiet left rail, thin low-contrast borders, a special-but-muted Play button, a small hover arrow, and short hover/click movement. Large neon shadows and bright scan effects were removed.
- scripts/city_backdrop.gd draws a deliberately uneven alley: distinct roof profiles, sparse warm/cool windows, stepped side facades, a service shutter, curb, pavement seams, shallow puddles, a drain, two lamps, slow steam, and very light rain. The city is still code-drawn, so it does not require a new background pack.
- The HUD and pause screen use the same restrained frame and panel palette. Health, link duration/cooldown, and healing status remain readable and use color only as status feedback.
- Temporary effects for attacks, healing, damage, entering shadow form, and returning were reduced to small, short marks rather than broad rings and particle bursts.

## Gameplay systems retained

- TAB (also the existing switch_control action) enters shadow form; pressing it again returns early. When transformation_duration expires, control returns automatically and transformation_cooldown must finish before the next activation.
- The shadow is clamped to maximum_shadow_distance. Follow offset/speed, duration, and cooldown are configurable in the Level 1 Inspector.
- SPACE triggers the attack effect and checks nodes in the enemy group. A target can implement take_damage(amount) to receive attack_damage.
- H restores up to healing_amount, capped by max_health, and starts healing_cooldown. take_damage(amount) is available for a future hazard or enemy to call.
- Optional sounds are exposed as shadow_enter_sound, shadow_return_sound, attack_sound, and healing_sound; empty fields are ignored.
- Future animation clips are optional. The controller only plays enter_shadow, return_from_shadow, attack, or heal when a matching animation exists; otherwise it emits the animation hook and uses a restrained procedural effect.
- The transition code no longer creates an empty tween when a scene change has no opening animation.

## Character sprite sheets

The controllers look for these files and build looping idle animations automatically:

- res://sprites/human_idle_strip_8x1.png — eight 96×96 frames, 6 FPS.
- res://sprites/shadow_idle_strip_12x1.png — twelve 96×96 frames, 10 FPS.

Only the idle strips were supplied. The walk animation cycles the same frames; attack and heal use short visual effects until dedicated pose frames are authored.

The reference sheets are 768×96 (human) and 1152×96 (shadow strip). The downloadable visual asset pack contains both exact frame layouts plus the background JPG. Extract the pack into the project root, then commit the assets to the feature branch if collaborators need the same art. Missing sheets still do not break loading: the human uses its scene animation and the shadow uses a temporary silhouette.

## Controls

- WASD / arrow keys: move the active character.
- TAB: enter shadow form, or return early.
- SPACE: attack while controlling the shadow.
- H: heal when health is below maximum.
- ESC: pause.

## Verification status

The existing project files and node paths were inspected before edits. The visual code was reviewed for consistency, but Godot is not installed in the editing environment, so the game could not be launched for an in-engine art pass here. After pulling the branch, run F5 and inspect the main menu; run level_1.tscn with F6 to check city layering, collision readability, HUD spacing, transformation timeout/cooldown, attack feedback, healing, and the Output panel before merging.
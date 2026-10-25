extends Control
## Cinematic Shadowbound main menu. Built around the supplied Godot Walker cutscene project.

@export_file("*.tscn") var start_scene: String = "res://cutscene.tscn"
@export_file("*.tscn") var continue_scene: String = ""
@export var save_path := "user://savegame.save"
@export var game_version := "v0.1.0"
@export var authors := "James G. Magtira  &  Micael Nicholaide Tirol"

const BG_PATH := "res://shadowbound_menu/menu_bg.png"
const MASK_PATH := "res://shadowbound_menu/menu_masks.png"
const SHADER_PATH := "res://shadowbound_menu/living_bg.gdshader"

var _stage: Control
var _bg: TextureRect
var _bg_base := Vector2.ZERO
var _bg_size := Vector2(1024, 572)
var _ui: Control
var _buttons: Array[ShadowButton] = []
var _options: ShadowOptionsPanel
var _credits: PanelContainer
var _fade: ColorRect
var _anim: AnimationPlayer
var _version_label: Label
var _title_label: Label
var _elapsed := 0.0
var _busy := true
var _active_panel: Control


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	ShadowOptionsPanel.ensure_buses()
	_build_background()
	_build_particles()
	_build_ui()
	_build_panels()
	_build_fade()
	_configure_intro_animation()
	get_viewport().size_changed.connect(_layout)
	_layout()
	_play_intro()


func _build_background() -> void:
	_stage = Control.new()
	_stage.name = "BackgroundStage"
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_stage)
	move_child(_stage, 0)

	_bg = TextureRect.new()
	_bg.name = "BackgroundArt"
	_bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_SCALE
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(BG_PATH):
		_bg.texture = load(BG_PATH) as Texture2D
		_bg_size = _bg.texture.get_size()
	else:
		push_warning("Shadowbound menu: background art not found: " + BG_PATH)
	_stage.add_child(_bg)
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg.offset_left = -36.0
	_bg.offset_top = -26.0
	_bg.offset_right = 36.0
	_bg.offset_bottom = 26.0

	if _bg.texture and ResourceLoader.exists(SHADER_PATH) and ResourceLoader.exists(MASK_PATH):
		var material := ShaderMaterial.new()
		material.shader = load(SHADER_PATH) as Shader
		material.set_shader_parameter("masks", load(MASK_PATH) as Texture2D)
		material.set_shader_parameter("aspect", _bg_size.x / _bg_size.y)
		_bg.material = material

	var darken := ColorRect.new()
	darken.name = "Atmosphere"
	darken.color = Color(0.008, 0.015, 0.035, 0.28)
	darken.mouse_filter = Control.MOUSE_FILTER_IGNORE
	darken.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage.add_child(darken)

	var birds := ShadowBirds.new()
	birds.name = "AmbientBirds"
	birds.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage.add_child(birds)


func _build_particles() -> void:
	var fog := GPUParticles2D.new()
	fog.name = "DriftingFog"
	fog.amount = 30
	fog.lifetime = 13.0
	fog.preprocess = 8.0
	fog.emitting = true
	fog.position = Vector2(320.0, 180.0)
	fog.visibility_rect = Rect2(-420.0, -280.0, 1480.0, 920.0)
	fog.texture = ShadowStyle.radial(96, Color(0.16, 0.42, 0.62, 0.20))
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(360.0, 180.0, 0.0)
	mat.direction = Vector3(1.0, -0.04, 0.0)
	mat.spread = 8.0
	mat.initial_velocity_min = 5.0
	mat.initial_velocity_max = 17.0
	mat.gravity = Vector3.ZERO
	mat.scale_min = 0.5
	mat.scale_max = 1.65
	mat.color = Color(0.54, 0.82, 1.0, 0.18)
	fog.process_material = mat
	add_child(fog)
	move_child(fog, 1)

	var dust := GPUParticles2D.new()
	dust.name = "FloatingParticles"
	dust.amount = 48
	dust.lifetime = 7.0
	dust.emitting = true
	dust.position = Vector2(320.0, 180.0)
	dust.visibility_rect = Rect2(-360.0, -260.0, 1360.0, 880.0)
	dust.texture = ShadowStyle.dot_texture(3, Color(0.55, 0.9, 1.0, 0.8))
	var dmat := ParticleProcessMaterial.new()
	dmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	dmat.emission_box_extents = Vector3(340.0, 190.0, 0.0)
	dmat.direction = Vector3(-0.15, -0.25, 0.0)
	dmat.spread = 180.0
	dmat.initial_velocity_min = 2.0
	dmat.initial_velocity_max = 9.0
	dmat.gravity = Vector3.ZERO
	dmat.scale_min = 0.45
	dmat.scale_max = 1.35
	dust.process_material = dmat
	add_child(dust)
	move_child(dust, 2)


func _build_ui() -> void:
	_ui = Control.new()
	_ui.name = "MainUI"
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_ui)

	var eyebrow := Label.new()
	eyebrow.text = "A CITY THAT FEARS THE DARK"
	eyebrow.anchor_left = 0.57
	eyebrow.anchor_top = 0.11
	eyebrow.anchor_right = 0.95
	eyebrow.anchor_bottom = 0.17
	eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	eyebrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	eyebrow.add_theme_font_size_override("font_size", 10)
	eyebrow.add_theme_color_override("font_color", Color(0.35, 0.78, 0.94, 0.88))
	_ui.add_child(eyebrow)

	_title_label = Label.new()
	_title_label.name = "Logo"
	_title_label.text = "SHADOWBOUND"
	_title_label.anchor_left = 0.54
	_title_label.anchor_top = 0.155
	_title_label.anchor_right = 0.97
	_title_label.anchor_bottom = 0.29
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 35)
	_title_label.add_theme_color_override("font_color", Color(0.92, 0.98, 1.0))
	_title_label.add_theme_color_override("font_outline_color", Color(0.12, 0.72, 1.0, 0.85))
	_title_label.add_theme_constant_override("outline_size", 3)
	_ui.add_child(_title_label)

	var tagline := Label.new()
	tagline.text = "EMBRACE THE SHADOW"
	tagline.anchor_left = 0.59
	tagline.anchor_top = 0.285
	tagline.anchor_right = 0.92
	tagline.anchor_bottom = 0.33
	tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tagline.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tagline.add_theme_font_size_override("font_size", 10)
	tagline.add_theme_color_override("font_color", Color(0.7, 0.82, 0.93, 0.9))
	_ui.add_child(tagline)

	var divider := ColorRect.new()
	divider.anchor_left = 0.66
	divider.anchor_top = 0.345
	divider.anchor_right = 0.88
	divider.anchor_bottom = 0.35
	divider.color = Color(0.22, 0.72, 0.98, 0.75)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(divider)

	var menu := VBoxContainer.new()
	menu.name = "MenuButtons"
	menu.anchor_left = 0.625
	menu.anchor_top = 0.375
	menu.anchor_right = 0.925
	menu.anchor_bottom = 0.87
	menu.add_theme_constant_override("separation", 5)
	menu.mouse_filter = Control.MOUSE_FILTER_PASS
	_ui.add_child(menu)

	_add_button(menu, "START", ShadowButton.Icon.PLAY, _on_start)
	_add_button(menu, "CONTINUE", ShadowButton.Icon.CONTINUE, _on_continue)
	_add_button(menu, "OPTIONS", ShadowButton.Icon.GEAR, _on_options)
	_add_button(menu, "CREDITS", ShadowButton.Icon.STAR, _on_credits)
	_add_button(menu, "QUIT", ShadowButton.Icon.QUIT, _on_quit)

	_version_label = Label.new()
	_version_label.text = game_version
	_version_label.anchor_left = 0.84
	_version_label.anchor_top = 0.94
	_version_label.anchor_right = 0.97
	_version_label.anchor_bottom = 0.985
	_version_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_version_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_version_label.add_theme_font_size_override("font_size", 9)
	_version_label.add_theme_color_override("font_color", Color(0.62, 0.74, 0.88, 0.7))
	_ui.add_child(_version_label)


func _add_button(parent: VBoxContainer, label_text: String, icon_kind: ShadowButton.Icon, callback: Callable) -> void:
	var button := ShadowButton.new()
	button.text = label_text
	button.icon_kind = icon_kind
	button.font_size = 17
	button.custom_minimum_size = Vector2(0.0, 39.0)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_neighbor_top = NodePath("..")
	button.modulate.a = 0.0
	button.pressed.connect(callback)
	parent.add_child(button)
	_buttons.append(button)


func _build_panels() -> void:
	_options = ShadowOptionsPanel.new()
	_options.name = "OptionsPanel"
	_options.visible = false
	_options.anchor_left = 0.5
	_options.anchor_right = 0.5
	_options.anchor_top = 0.5
	_options.anchor_bottom = 0.5
	_options.offset_left = -230.0
	_options.offset_right = 230.0
	_options.offset_top = -145.0
	_options.offset_bottom = 145.0
	_options.ui_font = ThemeDB.fallback_font
	_options.title_font = ThemeDB.fallback_font
	_options.back_requested.connect(_close_panel)
	add_child(_options)

	_credits = PanelContainer.new()
	_credits.name = "CreditsPanel"
	_credits.visible = false
	_credits.anchor_left = 0.5
	_credits.anchor_right = 0.5
	_credits.anchor_top = 0.5
	_credits.anchor_bottom = 0.5
	_credits.offset_left = -205.0
	_credits.offset_right = 205.0
	_credits.offset_top = -112.0
	_credits.offset_bottom = 112.0
	_credits.add_theme_stylebox_override("panel", ShadowStyle.panel())
	add_child(_credits)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 15)
	_credits.add_child(col)
	var title := Label.new()
	title.text = "CREDITS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color(0.88, 0.97, 1.0))
	col.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "SHADOWBOUND"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 13)
	subtitle.add_theme_color_override("font_color", ShadowStyle.CYAN)
	col.add_child(subtitle)
	for name in ["James G. Magtira", "Micael Nicholaide Tirol"]:
		var author := Label.new()
		author.text = name
		author.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		author.add_theme_font_size_override("font_size", 18)
		col.add_child(author)
	var back := ShadowButton.new()
	back.text = "BACK"
	back.icon_kind = ShadowButton.Icon.BACK
	back.font_size = 18
	back.custom_minimum_size = Vector2(0, 42)
	back.pressed.connect(_close_panel)
	col.add_child(back)


func _build_fade() -> void:
	_fade = ColorRect.new()
	_fade.name = "FadeOverlay"
	_fade.color = Color(0.005, 0.01, 0.025, 1.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	_fade.z_index = 100
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_fade)


func _configure_intro_animation() -> void:
	_anim = get_node_or_null("AnimationPlayer") as AnimationPlayer
	if _anim == null:
		return
	var animation := Animation.new()
	animation.length = 1.0
	var track := animation.add_track(Animation.TYPE_VALUE)
	animation.track_set_path(track, NodePath("FadeOverlay:color"))
	animation.track_insert_key(track, 0.0, Color(0.005, 0.01, 0.025, 1.0))
	animation.track_insert_key(track, 1.0, Color(0.005, 0.01, 0.025, 0.0))
	var library := AnimationLibrary.new()
	library.add_animation("intro", animation)
	_anim.add_animation_library("", library)
	_anim.animation_finished.connect(_on_animation_finished)


func _play_intro() -> void:
	var entrance_delay := 0.15
	for button in _buttons:
		var tw := create_tween()
		tw.tween_interval(entrance_delay)
		tw.tween_property(button, "modulate:a", 1.0, 0.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(button, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		entrance_delay += 0.11
	if _anim:
		_anim.play("intro")
	else:
		var tw := create_tween()
		tw.tween_property(_fade, "color:a", 0.0, 0.9)
		tw.finished.connect(func() -> void:
			_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_busy = false
		)


func _on_animation_finished(animation_name: StringName) -> void:
	if animation_name == "intro":
		_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_busy = false
		$AnimationPlayer.stop()


func _process(delta: float) -> void:
	_elapsed += delta
	if _bg:
		var target := (get_local_mouse_position() - size * 0.5) * 0.012
		_bg.offset_left = -36.0 + sin(_elapsed * 0.18) * 5.0 + target.x
		_bg.offset_right = 36.0 + sin(_elapsed * 0.18) * 5.0 + target.x
		_bg.offset_top = -26.0 + cos(_elapsed * 0.15) * 4.0 + target.y
		_bg.offset_bottom = 26.0 + cos(_elapsed * 0.15) * 4.0 + target.y
	if _title_label:
		_title_label.modulate.a = 0.94 + sin(_elapsed * 1.1) * 0.045


func _layout() -> void:
	# All main UI uses anchors, so it adapts to the current viewport automatically.
	if _bg:
		_bg_size = _bg.texture.get_size() if _bg.texture else Vector2(1024, 572)


func _on_start() -> void:
	_transition_to(start_scene)


func _on_continue() -> void:
	if continue_scene != "" and ResourceLoader.exists(continue_scene):
		_transition_to(continue_scene)
	elif FileAccess.file_exists(save_path):
		# Save format is project-specific; avoid guessing a scene path from unknown data.
		_show_notice("SAVE FOUND — CONTINUE SCENE NOT CONFIGURED")
	else:
		_show_notice("NO SAVE DATA FOUND")


func _on_options() -> void:
	_open_panel(_options)
	_options.back_button.grab_focus()


func _on_credits() -> void:
	_open_panel(_credits)


func _open_panel(panel: Control) -> void:
	if _busy:
		return
	_active_panel = panel
	panel.visible = true
	panel.modulate.a = 0.0
	_ui.modulate.a = 0.22
	var tw := create_tween().set_parallel(true)
	tw.tween_property(panel, "modulate:a", 1.0, 0.22)
	tw.tween_property(_ui, "modulate:a", 0.22, 0.22)
	if panel == _credits:
		var back := panel.find_child("ShadowButton", true, false) as Button
		if back:
			back.grab_focus()


func _close_panel() -> void:
	if _active_panel:
		_active_panel.visible = false
	_active_panel = null
	_ui.modulate.a = 1.0
	var first := _buttons[0] if not _buttons.is_empty() else null
	if first:
		first.grab_focus()


func _show_notice(message: String) -> void:
	var notice := Label.new()
	notice.text = message
	notice.anchor_left = 0.57
	notice.anchor_right = 0.96
	notice.anchor_top = 0.88
	notice.anchor_bottom = 0.93
	notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice.add_theme_font_size_override("font_size", 10)
	notice.add_theme_color_override("font_color", ShadowStyle.CYAN)
	_ui.add_child(notice)
	var tw := create_tween()
	tw.tween_interval(2.0)
	tw.tween_property(notice, "modulate:a", 0.0, 0.35)
	tw.tween_callback(notice.queue_free)


func _transition_to(scene_path: String) -> void:
	if _busy:
		return
	if scene_path.is_empty() or not ResourceLoader.exists(scene_path):
		push_error("Shadowbound menu cannot find scene: " + scene_path)
		_show_notice("SCENE NOT FOUND")
		return
	_busy = true
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_fade, "color:a", 1.0, 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(_ui, "modulate:a", 0.0, 0.45)
	tw.chain().tween_callback(func() -> void:
		var err := get_tree().change_scene_to_file(scene_path)
		if err != OK:
			push_error("Shadowbound menu failed to load scene: " + scene_path)
			_busy = false
	)


func _on_quit() -> void:
	if _busy:
		return
	_busy = true
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.35)
	tw.tween_callback(get_tree().quit)

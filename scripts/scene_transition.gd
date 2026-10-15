extends CanvasLayer
## Reusable full-screen cinematic transition for any scene change.

signal transition_started
signal transition_finished

var is_transitioning := false
var _overlay: ColorRect


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 100

	_overlay = ColorRect.new()
	_overlay.name = "TransitionOverlay"
	_overlay.color = Color(0.0, 0.0, 0.015, 0.0)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.z_index = 100
	add_child(_overlay)


func transition_to_scene(
	scene_path: String,
	background_to_zoom: Control = null,
	menu_ui_to_fade: Control = null,
	zoom_focus: Vector2 = Vector2(0.24, 0.66),
	zoom_amount: float = 1.2
) -> void:
	if is_transitioning:
		return
	if not ResourceLoader.exists(scene_path):
		push_error("SceneTransition cannot find scene: " + scene_path)
		return

	is_transitioning = true
	get_tree().paused = false
	transition_started.emit()
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.color.a = 0.0

	var old_background_scale := Vector2.ONE
	var old_background_pivot := Vector2.ZERO
	var old_ui_alpha := 1.0
	var has_opening_track := is_instance_valid(background_to_zoom) or is_instance_valid(menu_ui_to_fade)
	if has_opening_track:
		var opening := create_tween().set_parallel(true)

		if is_instance_valid(background_to_zoom):
			old_background_scale = background_to_zoom.scale
			old_background_pivot = background_to_zoom.pivot_offset
			background_to_zoom.pivot_offset = background_to_zoom.size * zoom_focus
			opening.tween_property(
				background_to_zoom,
				"scale",
				old_background_scale * zoom_amount,
				0.92
			).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)

		if is_instance_valid(menu_ui_to_fade):
			old_ui_alpha = menu_ui_to_fade.modulate.a
			opening.tween_property(menu_ui_to_fade, "modulate:a", 0.0, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)

		await opening.finished
	else:
		# Pause-menu transitions have no opening UI/background animation.
		await get_tree().create_timer(0.22).timeout

	var darken := create_tween()
	darken.tween_property(_overlay, "color:a", 1.0, 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await darken.finished

	var change_result := get_tree().change_scene_to_file(scene_path)
	if change_result != OK:
		push_error("SceneTransition failed to change to: " + scene_path)
		var recover := create_tween().set_parallel(true)
		recover.tween_property(_overlay, "color:a", 0.0, 0.35)
		if is_instance_valid(background_to_zoom):
			recover.tween_property(background_to_zoom, "scale", old_background_scale, 0.35)
		if is_instance_valid(menu_ui_to_fade):
			recover.tween_property(menu_ui_to_fade, "modulate:a", old_ui_alpha, 0.35)
		await recover.finished
		if is_instance_valid(background_to_zoom):
			background_to_zoom.pivot_offset = old_background_pivot
		_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		is_transitioning = false
		transition_finished.emit()
		return

	# Allow the new scene's _ready methods and camera to finish.
	await get_tree().process_frame
	await get_tree().process_frame

	var camera := _find_camera(get_tree().current_scene)
	var target_zoom := Vector2.ONE
	if camera != null:
		target_zoom = camera.zoom
		camera.make_current()
		camera.zoom = target_zoom * 1.16

	# Gameplay fades in while the camera gently settles back to its normal zoom.
	var reveal := create_tween().set_parallel(true)
	reveal.tween_property(_overlay, "color:a", 0.0, 0.82).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if camera != null:
		reveal.tween_property(camera, "zoom", target_zoom, 0.82).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await reveal.finished

	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	is_transitioning = false
	transition_finished.emit()


func quit_game() -> void:
	if is_transitioning:
		return
	is_transitioning = true
	get_tree().paused = false
	transition_started.emit()
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	var tween := create_tween()
	tween.tween_property(_overlay, "color:a", 1.0, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await tween.finished
	get_tree().quit()


func _find_camera(root: Node) -> Camera2D:
	if root == null:
		return null
	if root is Camera2D:
		return root as Camera2D
	for child in root.get_children():
		var found := _find_camera(child)
		if found != null:
			return found
	return null

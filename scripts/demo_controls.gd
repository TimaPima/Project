class_name RadiationControls
extends Node

var lab: Node3D
var session: RadiationSession
var camera: Camera3D
var drag_id: StringName
var drag_plane: Plane
var drag_offset := Vector3.ZERO

func _ready() -> void:
	session.scene_changed.connect(func(_index: int) -> void: drag_id = &"")

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		keyboard(event)
	elif event is InputEventMouseButton:
		mouse_button(event)
	elif event is InputEventMouseMotion and drag_id != &"":
		var point: Variant = cursor_plane(event.position)
		if point is Vector3:
			session.set_object(drag_id, {"position": point + drag_offset})

func keyboard(event: InputEventKey) -> void:
	match event.physical_keycode:
		KEY_1, KEY_2, KEY_3:
			session.load_scene(event.physical_keycode - KEY_1)
		KEY_SPACE:
			session.set_paused(not session.simulation.paused)
		KEY_R:
			session.reset()
		KEY_BRACKETLEFT:
			session.set_speed(session.simulation.time_scale * 0.8)
		KEY_BRACKETRIGHT:
			session.set_speed(session.simulation.time_scale * 1.25)
		KEY_M:
			session.set_source({"shape": (int(session.simulation.source.shape) + 1) % 3})
		KEY_ESCAPE:
			drag_id = &""
			session.select(&"")

func mouse_button(event: InputEventMouseButton) -> void:
	if event.button_index == MOUSE_BUTTON_LEFT:
		if not event.pressed:
			drag_id = &""
			return
		var id: StringName = lab.pick(camera.project_ray_origin(event.position), camera.project_ray_normal(event.position))
		session.select(id)
		if id == &"":
			return
		var position: Vector3 = session.object_state(id).position
		var normal := Vector3.UP
		if event.shift_pressed:
			var view := camera.global_basis.z
			normal = Vector3(view.x, 0, view.z).normalized()
		drag_plane = Plane(normal, position)
		var point: Variant = cursor_plane(event.position)
		if point is Vector3:
			drag_id = id
			drag_offset = position - point

func cursor_plane(point: Vector2) -> Variant:
	return drag_plane.intersects_ray(camera.project_ray_origin(point), camera.project_ray_normal(point))

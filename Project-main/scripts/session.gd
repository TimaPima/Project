class_name RadiationSession
extends Node

signal scene_changed(index: int)
signal objects_changed
signal selection_changed(id: StringName)
signal object_changed(id: StringName)
signal source_changed
signal telemetry_changed(snapshot: Dictionary)

const SCENES := RadiationPresets.NAMES
const SOURCE_ID := &"emitter"
const SPEED_RANGE := Vector2(0.1, 2.0)
var current_scene := 0
var simulation: RadiationSimulation
var selected_id: StringName
var physics_ms := 0.0
var render_cpu_ms := 0.0
var render_gpu_ms := -1.0
var render_timing_available := false
var telemetry_time := 0.0

func _ready() -> void:
	load_scene(0)

func _process(delta: float) -> void:
	if simulation == null:
		return
	var before := Time.get_ticks_usec()
	simulation.advance(delta)
	physics_ms = lerpf(physics_ms, (Time.get_ticks_usec() - before) / 1000.0, 0.12)
	telemetry_time += delta
	if telemetry_time >= 0.25:
		telemetry_time = 0.0
		telemetry_changed.emit(telemetry())

func load_scene(index: int) -> void:
	if index < 0 or index >= SCENES.size():
		return
	current_scene = index
	simulation = RadiationPresets.build(index)
	selected_id = &""
	scene_changed.emit(index)
	objects_changed.emit()
	selection_changed.emit(selected_id)
	source_changed.emit()

func reset() -> void:
	load_scene(current_scene)

func set_paused(paused: bool) -> void:
	simulation.paused = paused

func set_speed(multiplier: float) -> void:
	if is_finite(multiplier):
		simulation.time_scale = clampf(multiplier, SPEED_RANGE.x, SPEED_RANGE.y)

func select(id: StringName) -> void:
	if id != &"" and id != SOURCE_ID and object_by_id(id) == null:
		return
	if selected_id != id:
		selected_id = id
		selection_changed.emit(id)

func object_by_id(id: StringName) -> RadiationObject:
	for object in simulation.objects:
		if object.id == id:
			return object
	return null

func telemetry() -> Dictionary:
	return {
		"fps": Engine.get_frames_per_second(),
		"physics_ms": physics_ms,
		"render_cpu_ms": render_cpu_ms,
		"render_gpu_ms": render_gpu_ms,
		"render_timing_available": render_timing_available,
		"active_particles": simulation.particles.size(),
		"objects": simulation.objects.size() + 1,
		"simulation_seconds": simulation.time,
		"paused": simulation.paused,
		"time_scale": simulation.time_scale,
	}

func source_state() -> Dictionary:
	var source := simulation.source
	return {
		"position": source.position, "direction": source.direction, "shape": source.shape,
		"particles_per_second": source.particles_per_second, "speed": source.speed,
		"half_angle_degrees": source.half_angle_degrees,
		"beam_half_angle_degrees": source.beam_half_angle_degrees,
		"min_lifetime": source.min_lifetime, "max_lifetime": source.max_lifetime,
		"charge": source.charge,
	}

func set_source(updates: Dictionary) -> void:
	var source := simulation.source
	source.position = bounded_position(updates.get("position"), source.position)
	var direction: Variant = updates.get("direction")
	if direction is Vector3 and direction.is_finite() and direction.length_squared() > 0.000001:
		source.direction = direction.normalized()
	source.shape = int(number(updates.get("shape"), source.shape, 0.0, 2.0)) as RadiationEmitter.Shape
	source.particles_per_second = number(updates.get("particles_per_second"), source.particles_per_second, 0.0, 2500.0)
	source.speed = number(updates.get("speed"), source.speed, 0.1, 30.0)
	source.charge = number(updates.get("charge"), source.charge, -4.0, 4.0)
	source.half_angle_degrees = number(updates.get("half_angle_degrees"), source.half_angle_degrees, 0.25, 89.0)
	source.beam_half_angle_degrees = number(updates.get("beam_half_angle_degrees"), source.beam_half_angle_degrees, 0.05, 8.0)
	var minimum := number(updates.get("min_lifetime"), source.min_lifetime, 0.05, 19.95)
	var maximum := number(updates.get("max_lifetime"), source.max_lifetime, 0.1, 20.0)
	source.min_lifetime = minf(minimum, maximum - 0.05)
	source.max_lifetime = maximum
	source_changed.emit()

func object_state(id: StringName) -> Dictionary:
	if id == SOURCE_ID:
		return source_state()
	var object := object_by_id(id)
	if object == null:
		return {}
	var snapshot := {"id": id, "model": object.model, "position": object.position, "size": object.size, "yaw": object.yaw}
	if object is RadiationObjects.Shield:
		snapshot.merge({"density": object.density, "mass_attenuation": object.mass_attenuation})
	elif object is RadiationObjects.Magnet:
		snapshot.merge({"strength": object.strength, "radius": object.radius})
	elif object is RadiationObjects.Moderator:
		snapshot["drag"] = object.drag
	elif object is RadiationObjects.Dosimeter:
		snapshot.merge({"dose": object.dose, "hits": object.hits, "saturation": object.saturation})
	elif object is RadiationObjects.Graphite:
		snapshot.merge({"dose": object.dose, "threshold": object.threshold, "active": object.local_source() != null})
	return snapshot

func set_object(id: StringName, updates: Dictionary) -> void:
	if id == SOURCE_ID:
		set_source(updates)
		return
	var object := object_by_id(id)
	if object == null:
		return
	object.position = bounded_position(updates.get("position"), object.position)
	object.yaw = number(updates.get("yaw"), object.yaw, -TAU, TAU)
	var size: Variant = updates.get("size")
	if size is Vector3 and size.is_finite():
		object.size = size.clamp(Vector3.ONE * 0.05, Vector3.ONE * 16.0)
		if object is RadiationObjects.Dosimeter:
			object.size = Vector3.ONE * object.size.x
	if object is RadiationObjects.Shield:
		object.density = number(updates.get("density"), object.density, 0.0, 10.0)
		object.mass_attenuation = number(updates.get("mass_attenuation"), object.mass_attenuation, 0.0, 10.0)
	elif object is RadiationObjects.Magnet:
		object.strength = number(updates.get("strength"), object.strength, -12.0, 12.0)
		object.radius = number(updates.get("radius"), object.radius, 0.1, 10.0)
	elif object is RadiationObjects.Moderator:
		object.drag = number(updates.get("drag"), object.drag, 0.0, 15.0)
	elif object is RadiationObjects.Dosimeter:
		object.saturation = number(updates.get("saturation"), object.saturation, 0.1, 100000.0)
	elif object is RadiationObjects.Graphite:
		object.threshold = number(updates.get("threshold"), object.threshold, 1.0, 100000.0)
	object_changed.emit(id)

func set_dosimeter_layout(count: int, diameter: float, spacing: float, center: Vector3) -> void:
	if not is_finite(diameter) or not is_finite(spacing) or not center.is_finite():
		return
	var old_objects := simulation.objects.duplicate()
	for object in old_objects:
		if object is RadiationObjects.Dosimeter:
			if selected_id == object.id:
				select(&"")
			simulation.remove_object(object)
	var total := clampi(count, 0, 48)
	var actual_spacing := clampf(spacing, 0.05, 8.0)
	var actual_diameter := clampf(diameter, 0.05, 5.0)
	for index in total:
		var offset := (float(index) - (float(total) - 1.0) * 0.5) * actual_spacing
		RadiationPresets.detector(simulation, "custom_detector_%d" % index, center + Vector3(0, 0, offset), actual_diameter)
	objects_changed.emit()

func _record_render_timing(cpu_ms: float, gpu_ms: float, available: bool) -> void:
	render_cpu_ms = cpu_ms
	render_gpu_ms = gpu_ms if available else -1.0
	render_timing_available = available

static func number(value: Variant, fallback: float, low: float, high: float) -> float:
	if (value is int or value is float) and is_finite(float(value)):
		return clampf(float(value), low, high)
	return fallback

static func bounded_position(value: Variant, fallback: Vector3) -> Vector3:
	if value is Vector3 and value.is_finite():
		return value.clamp(Vector3(-16, 0.12, -16), Vector3(16, 8, 16))
	return fallback

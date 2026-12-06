class_name RadiationObject
extends RefCounted

var id: StringName
var model: StringName
var position := Vector3.ZERO
var size := Vector3.ONE
var yaw := 0.0

func orientation() -> Basis:
	return Basis(Vector3.UP, yaw)

func transform() -> Transform3D:
	return Transform3D(orientation().scaled_local(size), position)

# Объёмные эффекты вызываются на пройденном отрезке, поверхность — в первой точке удара.
func provides_field() -> bool:
	return false

func affects_path() -> bool:
	return true

func near_segment(start: Vector3, end: Vector3) -> bool:
	var reach := size.length_squared() * 0.25
	var midpoint := start.lerp(end, 0.5)
	return midpoint.distance_squared_to(position) <= 2.0 * reach + 0.5 * start.distance_squared_to(end)

func field_at(_point: Vector3) -> Vector3:
	return Vector3.ZERO

func blocks_path() -> bool:
	return false

func traverse(_particle: RadiationParticle, _start: Vector3, _end: Vector3, _rng: RandomNumberGenerator) -> void:
	pass

func impact(particle: RadiationParticle, _normal: Vector3) -> void:
	particle.alive = false

func local_source() -> RadiationEmitter:
	return null

# t — параметр на отрезке [0, 1]. Размеры задают полный габарит OBB.
func box_segment(start: Vector3, end: Vector3) -> Dictionary:
	var inverse := orientation().transposed()
	var offset := inverse * (start - position)
	var movement := inverse * (end - start)
	var entry := 0.0
	var exit := 1.0
	var normal := Vector3.ZERO
	for axis in 3:
		var half := size[axis] * 0.5
		if absf(movement[axis]) < 0.000001:
			if absf(offset[axis]) > half:
				return {}
			continue
		var first := (-half - offset[axis]) / movement[axis]
		var second := (half - offset[axis]) / movement[axis]
		var near := minf(first, second)
		var far := maxf(first, second)
		if near > entry:
			entry = near
			normal = Vector3.ZERO
			normal[axis] = -signf(movement[axis])
		exit = minf(exit, far)
		if entry > exit:
			return {}
	return {"entry": entry, "exit": exit, "normal": orientation() * normal}

func path_inside(start: Vector3, end: Vector3) -> float:
	if not near_segment(start, end):
		return 0.0
	var hit := box_segment(start, end)
	if hit.is_empty():
		return 0.0
	return start.distance_to(end) * (float(hit.exit) - float(hit.entry))

func sphere_entry(start: Vector3, end: Vector3) -> bool:
	var relative := start - position
	var movement := end - start
	var radius := size.x * 0.5
	var a := movement.length_squared()
	var c := relative.length_squared() - radius * radius
	if c <= 0.0 or a < 0.00000001:
		return false
	var b := relative.dot(movement)
	var discriminant := b * b - a * c
	if discriminant < 0.0:
		return false
	var entry := (-b - sqrt(discriminant)) / a
	return entry >= 0.0 and entry <= 1.0

class_name RadiationObjects
extends RefCounted

class Solid extends RadiationObject:
	func affects_path() -> bool:
		return false

	func blocks_path() -> bool:
		return true

class Mirror extends Solid:
	func impact(particle: RadiationParticle, normal: Vector3) -> void:
		if normal.is_zero_approx():
			particle.alive = false
			return
		particle.velocity = particle.velocity.bounce(normal)

class Shield extends RadiationObject:
	var density := 1.0
	var mass_attenuation := 0.9

	func traverse(particle: RadiationParticle, start: Vector3, end: Vector3, rng: RandomNumberGenerator) -> void:
		var length := path_inside(start, end)
		if length > 0.0 and rng.randf() >= exp(-mass_attenuation * density * length):
			particle.alive = false

class Moderator extends RadiationObject:
	var drag := 1.6

	func traverse(particle: RadiationParticle, start: Vector3, end: Vector3, _rng: RandomNumberGenerator) -> void:
		var length := path_inside(start, end)
		if length > 0.0:
			var speed := particle.velocity.length()
			particle.velocity *= maxf(0.15, exp(-drag * length / maxf(speed, 0.1)))

class Magnet extends RadiationObject:
	var strength := 0.0
	var radius := 2.0

	func provides_field() -> bool:
		return true

	func affects_path() -> bool:
		return false

	func field_at(point: Vector3) -> Vector3:
		if is_zero_approx(strength):
			return Vector3.ZERO
		var fraction_squared := position.distance_squared_to(point) / (radius * radius)
		var falloff := maxf(0.0, 1.0 - fraction_squared)
		return Vector3.UP * strength * falloff

class Dosimeter extends RadiationObject:
	var dose := 0.0
	var saturation := 90.0
	var hits := 0

	func traverse(_particle: RadiationParticle, start: Vector3, end: Vector3, _rng: RandomNumberGenerator) -> void:
		if sphere_entry(start, end):
			hits += 1
			var radius := size.x * 0.5
			dose += 1.0 / (PI * radius * radius)

	func color_level() -> float:
		return clampf(dose / saturation, 0.0, 1.0)

class Graphite extends RadiationObject:
	var dose := 0.0
	var threshold := 26.0
	var source := RadiationEmitter.new()

	func _init() -> void:
		source.shape = RadiationEmitter.Shape.OMNI
		source.particles_per_second = 245.0
		source.speed = 4.6
		source.min_lifetime = 1.1
		source.max_lifetime = 2.6
		source.charge = 0.0
		source.secondary = true

	func traverse(particle: RadiationParticle, start: Vector3, end: Vector3, _rng: RandomNumberGenerator) -> void:
		if particle.secondary:
			return
		if path_inside(start, end) > 0.0:
			dose += 1.0
			particle.alive = false

	func local_source() -> RadiationEmitter:
		source.position = position
		return source if dose >= threshold else null

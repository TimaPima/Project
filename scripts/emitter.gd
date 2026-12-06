class_name RadiationEmitter
extends RefCounted

enum Shape { OMNI, CONE, BEAM }

var position := Vector3.ZERO
var direction := Vector3.RIGHT
var shape := Shape.CONE
var particles_per_second := 550.0
var half_angle_degrees := 16.0
var beam_half_angle_degrees := 1.5
var speed := 8.0
var min_lifetime := 2.5
var max_lifetime := 4.5
var charge := 1.0
var credit := 0.0
var secondary := false

func emit(delta: float, rng: RandomNumberGenerator, particles: Array[RadiationParticle], cap: int) -> void:
	credit += particles_per_second * delta
	var count := floori(credit)
	credit -= count
	count = mini(count, cap - particles.size())
	if count <= 0:
		return
	var angle := half_angle_degrees if shape == Shape.CONE else beam_half_angle_degrees
	var min_cos := -1.0 if shape == Shape.OMNI else cos(deg_to_rad(angle))
	var axis := direction.normalized()
	var reference := Vector3.UP if absf(axis.y) < 0.99 else Vector3.RIGHT
	var tangent := reference.cross(axis).normalized()
	var bitangent := axis.cross(tangent)
	for index in count:
		var cosine := rng.randf_range(min_cos, 1.0)
		var azimuth := rng.randf_range(0.0, TAU)
		var radial := sqrt(maxf(0.0, 1.0 - cosine * cosine))
		var unit := axis * cosine + radial * (tangent * cos(azimuth) + bitangent * sin(azimuth))
		var particle := RadiationParticle.new()
		particle.position = position
		particle.velocity = unit * speed
		particle.lifetime = rng.randf_range(min_lifetime, max_lifetime)
		particle.charge = charge
		particle.secondary = secondary
		particles.append(particle)

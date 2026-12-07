class_name RadiationSimulation
extends RefCounted

const STEP := 1.0 / 120.0
const MAX_PARTICLES := 8000
const WORLD_LIMIT_SQUARED := 48.0 * 48.0
const CONTACT_OFFSET := 0.001
const MAX_IMPACTS_PER_STEP := 4

var source := RadiationEmitter.new()
var objects: Array[RadiationObject] = []
var particles: Array[RadiationParticle] = []
var paused := false
var time_scale := 1.0
var accumulator := 0.0
var time := 0.0
var rng := RandomNumberGenerator.new()
var magnetic_objects: Array[RadiationObject] = []
var volume_objects: Array[RadiationObject] = []
var surfaces: Array[RadiationObject] = []

func add_object(object: RadiationObject) -> void:
	objects.append(object)
	if object.provides_field():
		magnetic_objects.append(object)
	if object.blocks_path():
		surfaces.append(object)
	if object.affects_path():
		volume_objects.append(object)

func remove_object(object: RadiationObject) -> void:
	objects.erase(object)
	magnetic_objects.erase(object)
	surfaces.erase(object)
	volume_objects.erase(object)

func advance(real_delta: float) -> void:
	if paused:
		return
	accumulator += minf(real_delta, 0.1) * time_scale
	while accumulator >= STEP:
		accumulator -= STEP
		step()

func step() -> void:
	time += STEP
	source.emit(STEP, rng, particles, MAX_PARTICLES)
	for object in volume_objects:
		var secondary := object.local_source()
		if secondary != null:
			secondary.emit(STEP, rng, particles, MAX_PARTICLES)
	var index := 0
	while index < particles.size():
		var particle := particles[index]
		integrate(particle, minf(STEP, particle.lifetime))
		particle.lifetime -= STEP
		if particle.lifetime <= 0.0 or not particle.alive or particle.position.length_squared() > WORLD_LIMIT_SQUARED:
			var last := particles.size() - 1
			particles[index] = particles[last]
			particles.pop_back()
		else:
			index += 1

func integrate(particle: RadiationParticle, delta: float) -> void:
	if not is_zero_approx(particle.charge):
		var field := Vector3.ZERO
		var midpoint := particle.position + particle.velocity * (0.5 * delta)
		for object in magnetic_objects:
			field += object.field_at(midpoint)
		var magnitude := field.length()
		if magnitude > 0.00001:
			particle.velocity = particle.velocity.rotated(field / magnitude, -particle.charge * magnitude * delta)
	var remaining := delta
	for collision_index in MAX_IMPACTS_PER_STEP:
		var start := particle.position
		var target := start + particle.velocity * remaining
		var nearest := 1.0
		var surface: RadiationObject
		var normal := Vector3.ZERO
		for candidate in surfaces:
			if not candidate.near_segment(start, target):
				continue
			var hit := candidate.box_segment(start, target)
			if not hit.is_empty() and float(hit.entry) <= nearest:
				nearest = hit.entry
				surface = candidate
				normal = hit.normal
		var end := start.lerp(target, nearest)
		for object in volume_objects:
			object.traverse(particle, start, end, rng)
			if not particle.alive:
				return
		particle.position = end
		if surface == null:
			return
		surface.impact(particle, normal)
		if not particle.alive:
			return
		particle.position += normal * CONTACT_OFFSET
		remaining *= 1.0 - nearest
		if remaining < 0.000001:
			return

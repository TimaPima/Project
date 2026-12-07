class_name RadiationPresets
extends RefCounted

const NAMES := ["Бетонные экраны", "Зеркало и магнит", "Вторичная эмиссия"]

static func build(index: int) -> RadiationSimulation:
	var sim := RadiationSimulation.new()
	sim.rng.seed = 81739
	match index:
		0: attenuation(sim)
		1: reflection(sim)
		2: activation(sim)
	return sim

static func attenuation(sim: RadiationSimulation) -> void:
	sim.source.position = Vector3(-7.0, 0.9, 0.0)
	sim.source.particles_per_second = 950.0
	sim.source.half_angle_degrees = 22.0
	for index in 3:
		var lane := float(index - 1)
		var shield := RadiationObjects.Shield.new()
		place(sim, shield, "shield_%d" % index, &"shield", Vector3(-0.2, 0.9, lane * 1.65), Vector3([0.24, 0.62, 1.2][index], 1.6, 1.55))
		var z := lane * 2.45
		var x := sqrt(10.0 * 10.0 - z * z) - 7.0
		detector(sim, "lane_%d" % index, Vector3(x, 0.9, z), 0.88)
	place(sim, RadiationObjects.Solid.new(), &"stop", &"wall", Vector3(6, 0.9, 0), Vector3(0.35, 1.8, 7.5))

static func reflection(sim: RadiationSimulation) -> void:
	sim.source.position = Vector3(-7.0, 0.9, -3.0)
	sim.source.shape = RadiationEmitter.Shape.BEAM
	sim.source.beam_half_angle_degrees = 0.75
	sim.source.particles_per_second = 480.0
	place(sim, RadiationObjects.Mirror.new(), &"mirror", &"mirror", Vector3(-1, 0.9, -3), Vector3(0.10, 1.8, 2.0), PI / 4.0)
	magnet(sim, &"magnet_main", Vector3(-1, 0.9, 0.8), -3.1)
	magnet(sim, &"magnet_spare_a", Vector3(-4.3, 0.9, 3.2), 0.0)
	magnet(sim, &"magnet_spare_b", Vector3(0.3, 0.9, 4.6), 0.0)
	var center := Vector3(4.4, 0.9, 2.44)
	var yaw := deg_to_rad(-17.0)
	var frame := Basis(Vector3.UP, yaw)
	for side in [-1, 1]:
		var suffix := str(side)
		place(sim, RadiationObjects.Solid.new(), "side_" + suffix, &"wall", center + frame * Vector3(0.0, 0.0, side * 0.94), Vector3(2.9, 1.38, 0.15), yaw)
		place(sim, RadiationObjects.Solid.new(), "port_" + suffix, &"wall", center + frame * Vector3(-1.38, 0.0, side * 0.67), Vector3(0.16, 1.38, 0.55), yaw)
	place(sim, RadiationObjects.Solid.new(), &"rear", &"wall", center + frame * Vector3(1.38, 0, 0), Vector3(0.16, 1.38, 2.0), yaw)
	place(sim, RadiationObjects.Solid.new(), &"floor", &"wall", center + Vector3.DOWN * 0.73, Vector3(2.9, 0.12, 2.0), yaw)
	place(sim, RadiationObjects.Solid.new(), &"lid", &"lid", center + Vector3.UP * 0.73, Vector3(2.9, 0.12, 2.0), yaw)
	detector(sim, &"receiver", center, 0.80)

static func activation(sim: RadiationSimulation) -> void:
	sim.source.position = Vector3(-7.0, 0.9, 0.0)
	sim.source.shape = RadiationEmitter.Shape.BEAM
	sim.source.beam_half_angle_degrees = 2.4
	sim.source.particles_per_second = 170.0
	sim.source.speed = 6.7
	place(sim, RadiationObjects.Moderator.new(), &"gas", &"gas", Vector3(-3.55, 0.9, 0), Vector3(2.2, 1.6, 2.0))
	place(sim, RadiationObjects.Graphite.new(), &"carbon", &"graphite", Vector3(0, 0.9, 0), Vector3(0.64, 1.6, 0.64))
	for index in 8:
		var angle := TAU * index / 8.0
		detector(sim, "ring_%d" % index, Vector3(cos(angle) * 2.2, 0.9, sin(angle) * 2.2), 0.68)

static func detector(sim: RadiationSimulation, id: StringName, position: Vector3, diameter: float) -> void:
	place(sim, RadiationObjects.Dosimeter.new(), id, &"dosimeter", position, Vector3.ONE * diameter)

static func magnet(sim: RadiationSimulation, id: StringName, position: Vector3, strength: float) -> void:
	var object := RadiationObjects.Magnet.new()
	object.strength = strength
	object.radius = 3.0
	place(sim, object, id, &"magnet", position, Vector3(1.6, 1.75, 1.5))

static func place(sim: RadiationSimulation, object: RadiationObject, id: StringName, model: StringName, position: Vector3, size: Vector3, yaw := 0.0) -> void:
	object.id = id
	object.model = model
	object.position = position
	object.size = size
	object.yaw = yaw
	sim.add_object(object)

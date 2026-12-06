extends SceneTree

var failures := 0

func _initialize() -> void:
	exercise_attenuation()
	exercise_reflection()
	exercise_activation()
	exercise_source_and_controls()
	print("Проверка ядра: %d ошибок" % failures)
	quit(failures)

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func detector(sim: RadiationSimulation, id: StringName) -> RadiationObjects.Dosimeter:
	for object in sim.objects:
		if object.id == id:
			return object as RadiationObjects.Dosimeter
	return null

func exercise_attenuation() -> void:
	var sim := RadiationPresets.build(0)
	for frame in 1200:
		sim.step()
	var a := detector(sim, &"lane_0").hits
	var b := detector(sim, &"lane_1").hits
	var c := detector(sim, &"lane_2").hits
	print("Экраны, попадания: %d, %d, %d" % [a, b, c])
	check(a > b and b > c and c > 0, "Экраны должны снижать поток пропорционально толщине")
	var shield := RadiationObjects.Shield.new()
	shield.size = Vector3(1.0, 3.0, 3.0)
	shield.density = 1.0
	shield.mass_attenuation = 0.9
	var count := 0
	sim.rng.seed = 111
	for index in 10000:
		var particle := RadiationParticle.new()
		shield.traverse(particle, Vector3.LEFT, Vector3.RIGHT, sim.rng)
		if particle.alive:
			count += 1
	check(absf(float(count) / 10000.0 - exp(-0.9)) < 0.018, "Коэффициент прохождения должен соответствовать exp(-μρL)")

func exercise_reflection() -> void:
	var sim := RadiationPresets.build(1)
	var enabled := 0
	for object in sim.objects:
		if object is RadiationObjects.Magnet and absf(object.strength) > 0.0:
			enabled += 1
	check(sim.magnetic_objects.size() == 3 and enabled == 1, "В начальной сцене один из трёх магнитов включён")
	for frame in 480:
		sim.step()
	var with_field := detector(sim, &"receiver").hits
	var no_field := RadiationPresets.build(1)
	var no_mirror := RadiationPresets.build(1)
	for object in no_field.magnetic_objects:
		object.strength = 0.0
	for object in no_mirror.surfaces.duplicate():
		if object is RadiationObjects.Mirror:
			no_mirror.remove_object(object)
	for frame in 480:
		no_field.step()
		no_mirror.step()
	print("Камера, попадания: %d, без магнита: %d, без зеркала: %d" % [with_field, detector(no_field, &"receiver").hits, detector(no_mirror, &"receiver").hits])
	check(with_field > 100, "Отражённый и отклонённый пучок должен достигать дозиметра в камере")
	check(detector(no_field, &"receiver").hits == 0, "Без поля пучок должен промахнуться")
	check(detector(no_mirror, &"receiver").hits == 0, "Без зеркала пучок должен промахнуться")

func exercise_activation() -> void:
	var sim := RadiationPresets.build(2)
	var graphite := sim.objects[1] as RadiationObjects.Graphite
	check(graphite.local_source() == null, "Графит запускает эмиссию после достижения порога")
	for frame in 840:
		sim.step()
	var secondary := 0
	for particle in sim.particles:
		if particle.secondary:
			secondary += 1
	print("Графит, доза: %.0f, активные вторичные частицы: %d" % [graphite.dose, secondary])
	check(graphite.local_source() != null and secondary > 0, "Пресет должен запускать вторичную эмиссию")
	var moderator := sim.objects[0] as RadiationObjects.Moderator
	var probe := RadiationParticle.new()
	probe.velocity = Vector3.RIGHT * 6.7
	moderator.traverse(probe, moderator.position - Vector3.RIGHT * 2.0, moderator.position + Vector3.RIGHT * 2.0, sim.rng)
	check(probe.velocity.length() < 6.7, "Газ должен снижать скорость частицы")

func exercise_source_and_controls() -> void:
	var session := RadiationSession.new()
	session.load_scene(0)
	var sim := session.simulation
	session.set_paused(true)
	sim.advance(0.1)
	check(is_zero_approx(sim.time), "Пауза должна остановить шаги ядра")
	session.set_source({"shape": RadiationEmitter.Shape.OMNI, "direction": Vector3.UP, "min_lifetime": 0.1, "max_lifetime": 0.5})
	session.set_paused(false)
	sim.advance(0.1)
	check(sim.particles.size() > 0, "После снятия паузы возобновляется эмиссия")
	var lifetimes := {}
	for particle in sim.particles:
		lifetimes[particle.lifetime] = true
	check(lifetimes.size() > 1, "Время жизни частиц должно варьироваться")
	session.set_dosimeter_layout(4, 0.5, 1.2, Vector3(0, 0.9, 0))
	var first := detector(sim, &"custom_detector_0")
	var second := detector(sim, &"custom_detector_1")
	check(is_equal_approx(first.position.distance_to(second.position), 1.2), "Интервал дозиметров должен соответствовать запросу")
	session.set_object(first.id, {"position": Vector3.ONE, "size": Vector3(0.8, 0.1, 0.1)})
	check(first.position == Vector3.ONE and first.size.is_equal_approx(Vector3.ONE * 0.8), "Параметры дозиметра применяются во время симуляции")
	session.free()

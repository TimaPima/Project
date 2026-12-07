extends Node3D

const PARTICLE_CAP := RadiationSimulation.MAX_PARTICLES
const EMITTER_SIZE := Vector3(1.7, 1.8, 1.55)
const START_COLOR := Color(0.07, 0.39, 0.77)
const MIDDLE_COLOR := Color(0.23, 0.94, 0.55)
const END_COLOR := Color(1.0, 0.19, 0.04)

var session := RadiationSession.new()
var camera := Camera3D.new()
var hardware := Node3D.new()
var particle_cloud := MultiMesh.new()
var models: Dictionary[StringName, Node3D] = {}
var model_cache: Dictionary[StringName, PackedScene] = {}
var pick_meshes: Dictionary[StringName, Array] = {}
var lenses: Dictionary[StringName, StandardMaterial3D] = {}
var outline := ShaderMaterial.new()

func _ready() -> void:
	session.name = "Simulation"
	outline.shader = preload("res://scripts/outline.gdshader")
	create_stage()
	create_cloud()
	hardware.name = "Equipment"
	add_child(hardware)
	var ui_scene := preload("res://UI/lab_ui.tscn").instantiate()
	add_child(ui_scene)
	session.objects_changed.connect(rebuild_hardware)
	session.object_changed.connect(sync_object)
	session.source_changed.connect(sync_source)
	session.selection_changed.connect(sync_selection)
	add_child(session)
	var controls := RadiationControls.new()
	controls.name = "DemoControls"
	controls.lab = self
	controls.session = session
	controls.camera = camera
	add_child(controls)

func _process(_delta: float) -> void:
	if session.simulation == null:
		return
	var particles := session.simulation.particles
	for index in particles.size():
		var particle := particles[index]
		particle_cloud.set_instance_transform(index, Transform3D(Basis.IDENTITY, particle.position))
		var color := Color(1.0, 0.57, 0.15) if particle.secondary else Color(0.39, 0.95, 1.0)
		particle_cloud.set_instance_color(index, color)
	particle_cloud.visible_instance_count = particles.size()
	for id in lenses:
		var object := session.object_by_id(id)
		var material := lenses[id]
		if object is RadiationObjects.Dosimeter:
			var level: float = object.color_level()
			var color := START_COLOR.lerp(MIDDLE_COLOR, level * 2.0) if level < 0.5 else MIDDLE_COLOR.lerp(END_COLOR, level * 2.0 - 1.0)
			material.albedo_color = color
			material.emission = color
		elif object is RadiationObjects.Graphite:
			var enabled: bool = object.local_source() != null
			material.albedo_color = Color(1.0, 0.47, 0.10) if enabled else Color(0.20, 0.15, 0.08)
			material.emission = material.albedo_color
		elif object is RadiationObjects.Magnet:
			var enabled: bool = not is_zero_approx(object.strength)
			material.albedo_color = Color(0.15, 0.9, 1.0) if enabled else Color(0.21, 0.26, 0.30)
			material.emission = material.albedo_color
	var viewport_rid := get_viewport().get_viewport_rid()
	var cpu := RenderingServer.viewport_get_measured_render_time_cpu(viewport_rid)
	var gpu := RenderingServer.viewport_get_measured_render_time_gpu(viewport_rid)
	session._record_render_timing(cpu, gpu, gpu > 0.0)

func create_stage() -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.035, 0.06, 0.076)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.73, 0.88, 1.0)
	environment.ambient_light_energy = 0.70
	world.environment = environment
	add_child(world)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-54, -24, 0)
	key.light_color = Color(0.81, 0.92, 1.0)
	key.light_energy = 1.40
	key.shadow_enabled = true
	add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-30, 147, 0)
	fill.light_color = Color(1.0, 0.82, 0.61)
	fill.light_energy = 0.52
	add_child(fill)
	camera.name = "FixedCamera"
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 17.0
	camera.position = Vector3(9.0, 15.0, 19.0)
	add_child(camera)
	camera.look_at(Vector3(-0.2, 0.55, 0.1))
	camera.make_current()
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(40, 40)
	var floor_material := StandardMaterial3D.new()
	floor_material.albedo_color = Color(0.055, 0.088, 0.107)
	floor_material.roughness = 0.9
	floor_mesh.material = floor_material
	var floor_node := MeshInstance3D.new()
	floor_node.mesh = floor_mesh
	add_child(floor_node)
	var grid_material := StandardMaterial3D.new()
	grid_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	grid_material.albedo_color = Color(0.10, 0.16, 0.19)
	var grid := ImmediateMesh.new()
	grid.surface_begin(Mesh.PRIMITIVE_LINES, grid_material)
	for line in range(-16, 17):
		grid.surface_add_vertex(Vector3(line, 0.005, -16))
		grid.surface_add_vertex(Vector3(line, 0.005, 16))
		grid.surface_add_vertex(Vector3(-16, 0.005, line))
		grid.surface_add_vertex(Vector3(16, 0.005, line))
	grid.surface_end()
	var grid_node := MeshInstance3D.new()
	grid_node.mesh = grid
	grid_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(grid_node)

func create_cloud() -> void:
	var ball := SphereMesh.new()
	ball.radius = 0.047
	ball.height = 0.094
	ball.radial_segments = 8
	ball.rings = 4
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	ball.material = material
	particle_cloud.transform_format = MultiMesh.TRANSFORM_3D
	particle_cloud.use_colors = true
	particle_cloud.mesh = ball
	particle_cloud.instance_count = PARTICLE_CAP
	particle_cloud.visible_instance_count = 0
	particle_cloud.custom_aabb = AABB(Vector3(-48, -48, -48), Vector3(96, 96, 96))
	var cloud := MultiMeshInstance3D.new()
	cloud.name = "ParticleInstances"
	cloud.multimesh = particle_cloud
	cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(cloud)

func rebuild_hardware() -> void:
	for child in hardware.get_children():
		hardware.remove_child(child)
		child.queue_free()
	models.clear()
	pick_meshes.clear()
	lenses.clear()
	add_model(RadiationSession.SOURCE_ID, &"emitter")
	sync_source()
	for object in session.simulation.objects:
		add_model(object.id, object.model)
		sync_object(object.id)
	sync_selection(session.selected_id)

func add_model(id: StringName, kind: StringName) -> void:
	if not model_cache.has(kind):
		model_cache[kind] = load("res://models/%s.glb" % kind) as PackedScene
	var model := model_cache[kind].instantiate() as Node3D
	model.name = id
	hardware.add_child(model)
	models[id] = model
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	pick_meshes[id] = meshes
	for mesh: MeshInstance3D in meshes:
		var mesh_name := String(mesh.name).to_lower()
		if "doselens" in mesh_name or "activation" in mesh_name or "pole_marker" in mesh_name:
			if not lenses.has(id):
				var color_material := StandardMaterial3D.new()
				color_material.emission_enabled = true
				color_material.emission_energy_multiplier = 0.36
				color_material.roughness = 0.32
				lenses[id] = color_material
			mesh.material_override = lenses[id]

func sync_object(id: StringName) -> void:
	if models.has(id):
		var object := session.object_by_id(id)
		models[id].transform = object.transform()

func sync_source() -> void:
	if models.has(RadiationSession.SOURCE_ID):
		var source := session.simulation.source
		var forward := source.direction.normalized()
		var reference := Vector3.UP if absf(forward.y) < 0.99 else Vector3.FORWARD
		var side := forward.cross(reference).normalized()
		var up := side.cross(forward).normalized()
		models[RadiationSession.SOURCE_ID].transform = Transform3D(Basis(forward, up, side).scaled_local(EMITTER_SIZE), source.position)

func sync_selection(id: StringName) -> void:
	for key in pick_meshes:
		for mesh: MeshInstance3D in pick_meshes[key]:
			mesh.material_overlay = outline if key == id else null

func pick(origin: Vector3, direction: Vector3) -> StringName:
	var nearest := INF
	var id := &""
	for key in pick_meshes:
		for mesh: MeshInstance3D in pick_meshes[key]:
			var inverse := mesh.global_transform.affine_inverse()
			var local_origin := inverse * origin
			var local_direction := inverse.basis * direction
			var point: Variant = mesh.get_aabb().intersects_ray(local_origin, local_direction)
			if point == null:
				continue
			var distance := (mesh.global_transform * Vector3(point)).distance_squared_to(origin)
			if distance < nearest:
				nearest = distance
				id = key
	return id

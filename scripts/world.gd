class_name World
extends RefCounted
## Shared scene setup: desert sky, dust fog, sun.


const CLOUDS := preload("res://art/sky/clouds.png")
const SKY_SHADER := preload("res://shaders/desert_sky.gdshader")


## Returns the Environment, so a mission can change the fog (e.g. a sandstorm).
static func add_environment(parent: Node) -> Environment:
	var sky_material := ShaderMaterial.new()
	sky_material.shader = SKY_SHADER
	sky_material.set_shader_parameter("clouds", CLOUDS)
	var sky := Sky.new()
	sky.sky_material = sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_64

	set_sky_colors(sky_material, Color("a8916e"), Art.SKY, Art.SAND.darkened(0.3))
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true                 # Desert dust haze.
	env.fog_light_color = Art.SKY
	env.fog_density = 0.006
	env.fog_sky_affect = 0.15              # Clouds and sun show through the haze.
	env.glow_enabled = true                # Lets the neon accents bloom.
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	parent.add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.light_color = Color(1.0, 0.92, 0.8)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 80.0
	parent.add_child(sun)
	return env


## Recolour the sky (shaders/desert_sky.gdshader). Ground horizon = sky horizon.
static func set_sky_colors(sky: Material, top: Color, horizon: Color, ground_bottom: Color) -> void:
	var m := sky as ShaderMaterial
	if m == null:
		return
	m.set_shader_parameter("top_color", top)
	m.set_shader_parameter("horizon_color", horizon)
	m.set_shader_parameter("ground_horizon_color", horizon)
	m.set_shader_parameter("ground_bottom_color", ground_bottom)


## Distant silhouettes all round (see Horizon); its colours follow the sky.
static func add_horizon(parent: Node, env: Environment, style: String = "mesas") -> Horizon:
	var h := Horizon.new()
	h.name = "Horizon"
	h.style = style
	h.environment = env
	parent.add_child(h)
	return h


const GROUND_SHADER := preload("res://shaders/ground.gdshader")
const GROUND_STYLES := ["sand", "rubble", "glass", "slag", "silt"]


## The open ground (shaders/ground.gdshader). style: sand, rubble, glass, slag, silt.
static func add_ground(parent: Node, center: Vector3, extent: float, style: String = "sand", color: Color = Art.SAND) -> void:
	var ground := StaticBody3D.new()
	ground.name = "Ground"
	ground.position = Vector3(center.x, 0, center.z)
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(extent, 2.0, extent)
	shape.shape = box_shape
	shape.position = Vector3(0, -1, 0)
	ground.add_child(shape)
	var plane := PlaneMesh.new()
	plane.size = Vector2(extent, extent)
	var mesh := MeshInstance3D.new()
	mesh.name = "Surface"
	mesh.mesh = plane
	ground.add_child(mesh)
	parent.add_child(ground)
	set_ground(parent, color, style)


## Repaint the ground: its colour, style and shine. The road edges take the
## same colour (the global shader parameter `ground_tint`), so blown-in sand
## matches the verge.
static func set_ground(parent: Node, color: Color, style: String = "sand", roughness: float = 1.0) -> void:
	var ground := parent.get_node_or_null("Ground")
	if ground == null:
		return
	var m := ShaderMaterial.new()
	m.shader = GROUND_SHADER
	m.set_shader_parameter("base_color", color)
	m.set_shader_parameter("style", maxi(GROUND_STYLES.find(style), 0))
	m.set_shader_parameter("roughness", roughness)
	for c in ground.get_children():
		if c is MeshInstance3D:
			((c as MeshInstance3D).mesh as PlaneMesh).material = m
	# Globals skip the sRGB conversion that source_color uniforms get.
	var lin := color.srgb_to_linear()
	RenderingServer.global_shader_parameter_set("ground_tint", Vector3(lin.r, lin.g, lin.b))

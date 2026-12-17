class_name World
extends RefCounted
## Shared scene setup: desert sky, dust fog, sun.


const CLOUDS := preload("res://art/sky/clouds.png")
const SKY_SHADER := preload("res://shaders/desert_sky.gdshader")
## Groups of the WorldEnvironment and the sun, so a change of graphics level
## (GraphicsSettings) reaches a running mission.
const ENV_GROUP := "world_environment"
const SUN_GROUP := "world_sun"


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
	grade(env)
	env.fog_enabled = true                 # Desert dust haze.
	env.fog_light_color = Art.SKY
	env.fog_density = 0.0048
	env.fog_sky_affect = 0.15              # Clouds and sun show through the haze.
	env.fog_sun_scatter = 0.2              # The haze glows towards the sun.
	env.glow_enabled = true                # Lets the neon accents bloom.
	apply_quality(env)
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	world_env.add_to_group(ENV_GROUP)
	parent.add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.light_color = SUN_COLOR
	sun.light_energy = SUN_ENERGY
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 80.0
	apply_sun_quality(sun)
	sun.add_to_group(SUN_GROUP)
	parent.add_child(sun)
	return env


## Graphics level (GraphicsSettings) for the environment: High keeps the full
## look; Medium uses fewer glow passes; Low drops glow, the colour curve
## (contrast and saturation stay) and the haze's glow towards the sun.
static func apply_quality(env: Environment) -> void:
	if env == null:
		return
	var level := GraphicsSettings.level
	if not env.has_meta("gfx_glow"):
		env.set_meta("gfx_glow", env.glow_enabled)
		env.set_meta("gfx_sun_scatter", env.fog_sun_scatter)
	env.glow_enabled = bool(env.get_meta("gfx_glow")) and level != GraphicsSettings.LOW
	# Glow blurs down a chain of ever smaller images; Medium stops one level sooner.
	env.set_glow_level(3, 1.0)
	env.set_glow_level(4, 0.6 if level == GraphicsSettings.MEDIUM else 0.0)
	env.set_glow_level(5, 0.0 if level == GraphicsSettings.MEDIUM else 1.0)
	env.fog_sun_scatter = 0.0 if level == GraphicsSettings.LOW else float(env.get_meta("gfx_sun_scatter"))
	if env.has_meta("gfx_curve"):
		env.adjustment_color_correction = null if level == GraphicsSettings.LOW else env.get_meta("gfx_curve")


## Graphics level for the sun's shadows: full on High, shorter with two
## cascades and a smaller shadow map on Medium, none on Low.
static func apply_sun_quality(sun: DirectionalLight3D) -> void:
	var level := GraphicsSettings.level
	if not sun.has_meta("gfx_shadow"):
		sun.set_meta("gfx_shadow", sun.shadow_enabled)
		sun.set_meta("gfx_distance", sun.directional_shadow_max_distance)
	sun.shadow_enabled = bool(sun.get_meta("gfx_shadow")) and level != GraphicsSettings.LOW
	var full: float = sun.get_meta("gfx_distance")
	match level:
		GraphicsSettings.HIGH:
			sun.directional_shadow_max_distance = full
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		_:
			sun.directional_shadow_max_distance = minf(full, GraphicsSettings.SHADOW_DISTANCE[GraphicsSettings.MEDIUM])
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS


## Lighting and colour grading (docs/art-style.md). Daylight: a warm sun
## against cool shade, ACES tone mapping so bright sand and sky roll off
## instead of washing out, a little more contrast and saturation, and a split
## tone (cool shadows, warm highlights) from a per-channel curve.
## `dusk` (the Slag Run's smoke, Chrome Scar's dusk): ACES would crush their
## dark roads to black, so Filmic, gentler contrast, and shade in the sky's colour.
const SUN_COLOR := Color(1.0, 0.87, 0.7)
const SUN_ENERGY := 1.55
const AMBIENT_COOL := Color("7f93ad")


static func grade(env: Environment, dusk: bool = false) -> void:
	# Shade: daylight mixes a cool blue into the sky's light; dusk keeps the
	# sky's own colour (the smoke's brown, the violet dusk).
	env.ambient_light_color = AMBIENT_COOL
	env.ambient_light_sky_contribution = 1.0 if dusk else 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC if dusk else Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0 if dusk else 0.92
	env.tonemap_white = 1.0 if dusk else 6.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.04 if dusk else 1.1
	env.adjustment_saturation = 1.1 if dusk else 1.15
	var curve := Gradient.new()
	curve.offsets = PackedFloat32Array([0.0, 0.25, 0.75, 1.0])
	curve.colors = PackedColorArray([Color(0.03, 0.04, 0.06), Color(0.245, 0.27, 0.295), Color(0.775, 0.75, 0.71), Color(1, 0.99, 0.96)])
	var tex := GradientTexture1D.new()
	tex.gradient = curve
	tex.width = 256
	env.set_meta("gfx_curve", tex)
	env.adjustment_color_correction = null if GraphicsSettings.level == GraphicsSettings.LOW else tex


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

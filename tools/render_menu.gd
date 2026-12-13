extends Node3D
## Renders the title picture behind the main menu (art/menu/title.jpg): the
## Boilerback on the old road at dusk, a sandstorm wall rolling in from the
## west, mesas on the horizon, a rust town's neon in the distance. Built from
## the game's own pieces: CarVisuals, the enemies (EnemyKit), the mission sky,
## Horizon, the road and ground shaders, the lighting and colour grading. Two
## raiders chase the Boilerback; its gun beam fires back. From the repo root,
## with the game's own (mobile) renderer:
##   xvfb-run -a godot --rendering-driver vulkan --rendering-method mobile --path . \
##       --resolution 1920x1080 res://tools/render_menu.tscn
## (A scene, not a -s script: the car needs the game's autoloads.)
## The menu's buttons sit in the middle: keep the interest at the sides.

const W := 1920
const H := 1080
const OUT := "res://art/menu/title.jpg"

const SAND := Color("b47a4c")
const ROAD_YAW := 0.1
const DUST_SHADER := preload("res://shaders/dust_cloud.gdshader")

var _scene: Node3D
var _frame := 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	get_window().size = Vector2i(W, H)
	_rng.seed = 21
	_scene = self
	_build()


func _process(_d: float) -> void:
	_frame += 1
	if _frame != 40:   # let the horizon build, particles and glow settle
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://art/menu"))
	get_viewport().get_texture().get_image().save_jpg(ProjectSettings.globalize_path(OUT), 0.9)
	print("saved ", OUT)
	get_tree().quit(0)


func _build() -> void:
	var env := World.add_environment(_scene)
	World.grade(env, true)   # dusk: Filmic keeps the dark road readable against the low sun
	World.set_sky_colors(env.sky.sky_material, Color("3c3250"), Color("e0905c"), Color("3a2a22"))
	env.fog_light_color = Color("b77a58")
	env.fog_density = 0.0022   # thin: the storm front far out must still read as a dark wall
	env.fog_sun_scatter = 0.0   # the sun-glow in the haze bleached the storm front
	env.ambient_light_energy = 0.6
	env.glow_intensity = 1.0
	env.glow_bloom = 0.1
	var sun: DirectionalLight3D
	for c in _scene.get_children():
		if c is DirectionalLight3D:
			sun = c
	sun.rotation_degrees = Vector3(-9, 200, 0)   # low, ahead of the camera, right
	sun.light_color = Color(1.0, 0.62, 0.36)
	sun.light_energy = 1.4
	sun.directional_shadow_max_distance = 120.0
	World.add_horizon(_scene, env, "mesas")

	# Sand (the ground shader, with wind ripples), and dunes rolling away on
	# both sides of the road in the same sand.
	World.add_ground(_scene, Vector3(0, 0, -600), 3000.0, "sand", SAND)
	var dune: Material = ((_scene.get_node("Ground/Surface") as MeshInstance3D).mesh as PlaneMesh).material
	for i in 40:
		var side := -1.0 if i % 2 == 0 else 1.0
		var z := -_rng.randf_range(5.0, 260.0)
		var x := side * _rng.randf_range(9.0, 60.0) + z * 0.1
		var r := _rng.randf_range(5.0, 16.0)
		var d := Art.lumpy_sphere(_scene, r, r * 0.5, Vector3(x, -r * 0.08, z), dune)
		d.scale = Vector3(1.6, 0.35, 1.0)

	# The old road, cracked, towards the vanishing point left of centre: the
	# road shader (worn wheel paths, cracks, patches, sand blown in).
	var paint := Art.mat(Color("c9a24a"), 0.8)
	var road := Node3D.new()
	road.rotation.y = ROAD_YAW
	_scene.add_child(road)
	_road_mesh(road)
	for k in 70:
		Art.box(road, Vector3(0.2, 0.02, 2.6), Vector3(0, 0.03, 12.0 - k * 9.0), paint)

	# The Boilerback, right third, coming at us with its lamps lit.
	var car := CarVisuals.new()
	_scene.add_child(car)
	car.position = Vector3(1.9, 1.0, 0.6)
	car.rotation_degrees.y = 145.0
	car.set_upgrade_look({"armour": 2, "engine": 3, "gun": 2, "spikes": 2, "cargo": 1}, "steam")
	car.set_crates(4)
	var neon := OmniLight3D.new()
	neon.light_color = Art.NEON_CYAN
	neon.light_energy = 1.2
	neon.omni_range = 4.0
	neon.position = Vector3(1.9, 0.3, 0.6)
	_scene.add_child(neon)

	_build_chase(road)

	# The storm wall on the left: a dark rolling front of dust billows, the
	# low sun glowing through their edges, brighter at the crest.
	var storm := ShaderMaterial.new()
	storm.shader = DUST_SHADER
	storm.set_shader_parameter("dust_color", Color("3e2418"))
	storm.set_shader_parameter("lit_color", Color("c86a36"))
	storm.set_shader_parameter("backlight", 0.35)
	storm.set_shader_parameter("density", 0.97)
	var crest: ShaderMaterial = storm.duplicate()
	crest.set_shader_parameter("dust_color", Color("5e3826"))
	crest.set_shader_parameter("backlight", 0.6)
	for i in 90:
		var t := float(i) / 89.0
		# Close enough (150-350 m) that the haze doesn't bleach it.
		var x := lerpf(-300.0, -55.0, t) + _rng.randf_range(-12, 12)
		var z := lerpf(-140.0, -260.0, t) + _rng.randf_range(-16, 16)
		var r := _rng.randf_range(16.0, 38.0)
		var y := _rng.randf_range(0.0, 95.0) * (1.0 - t * 0.75)
		Art.lumpy_sphere(_scene, r, r * 1.3, Vector3(x, y, z), crest if y > 62.0 else storm)

	# A rust town far down the road on the right: stacks, a water tower, neon.
	var rust := Art.mat(Color("4a3026"), 0.9, 0.3)
	var town := Vector3(70.0, 0.0, -330.0)
	for i in 9:
		var p := town + Vector3(_rng.randf_range(-40, 40), 0, _rng.randf_range(-25, 25))
		var h := _rng.randf_range(10.0, 34.0)
		Art.box(_scene, Vector3(_rng.randf_range(6, 14), h, _rng.randf_range(6, 12)), p + Vector3(0, h * 0.5, 0), rust)
	for i in 3:
		var p := town + Vector3(-30.0 + i * 11.0, 0, -20)
		Art.cylinder(_scene, 1.6, 46.0, p + Vector3(0, 23, 0), rust, 8)
	Art.box(_scene, Vector3(16, 3.0, 0.6), town + Vector3(-6, 30, 30), Art.neon(Art.NEON_MAGENTA, 3.5))
	Art.box(_scene, Vector3(0.8, 10.0, 0.6), town + Vector3(22, 22, 32), Art.neon(Art.NEON_CYAN, 3.0))
	for i in 12:
		var p := town + Vector3(_rng.randf_range(-40, 40), _rng.randf_range(4, 24), 34)
		Art.box(_scene, Vector3(1.2, 1.2, 0.3), p, Art.neon(Color("ffb060"), 2.5))

	# Roadside wreckage and a leaning sign.
	var wreck := Art.mat(Color("5a3424"), 0.8, 0.4)
	var a := Art.box(_scene, Vector3(2.2, 1.2, 4.0), Vector3(-9.0, 0.5, -16.0), wreck)
	a.rotation = Vector3(0.1, 0.7, 0.35)
	var b := Art.box(_scene, Vector3(1.6, 0.9, 2.6), Vector3(10.5, 0.4, -34.0), wreck)
	b.rotation = Vector3(0.0, -0.4, -0.25)
	var post := Art.cylinder(_scene, 0.12, 4.2, Vector3(-11.2, 2.0, -4.0), rust, 6)
	post.rotation.z = 0.12
	var plate := Art.box(_scene, Vector3(2.2, 0.8, 0.1), Vector3(-11.0, 3.8, -4.0), Art.mat(Art.BRASS.darkened(0.3), 0.6, 0.6))
	plate.rotation = Vector3(0.0, 0.3, 0.12)
	var words := Label3D.new()
	words.text = "CINDER CROSS  12"
	words.font_size = 64
	words.pixel_size = 0.0028
	words.modulate = Color("2a1c14")
	words.outline_size = 0
	words.position = Vector3(0, 0, 0.06)
	plate.add_child(words)

	var cam := Camera3D.new()
	cam.fov = 60.0
	cam.far = 4000.0
	_scene.add_child(cam)
	cam.look_at_from_position(Vector3(-3.6, 1.6, 9.5), Vector3(-3.7, 3.0, -20.0))
	cam.current = true


## The road surface as Track builds it: UV = (metres right of the centre,
## metres along), UV2.x = half width; strips every 10 m.
func _road_mesh(road: Node3D) -> void:
	var half := 4.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 72
	for i in rows + 1:
		var z := 20.0 - i * 10.0
		for x: float in [-half, half]:
			st.set_uv(Vector2(x, -z))
			st.set_uv2(Vector2(half, 0.0))
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(x, 0.02, z))
	for i in rows:
		var a := i * 2
		st.add_index(a)
		st.add_index(a + 1)
		st.add_index(a + 2)
		st.add_index(a + 1)
		st.add_index(a + 3)
		st.add_index(a + 2)
	var m := ShaderMaterial.new()
	m.shader = Track.ROAD_SHADER
	m.set_shader_parameter("base_color", Color("3a302c"))
	m.set_shader_parameter("surface", 0)
	m.set_shader_parameter("drift", 1.4)
	st.set_material(m)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	road.add_child(mi)


## Two Rustborn raiders down the road behind the Boilerback, coming at us in
## its dust: a bike close behind, a buggy further back. The Boilerback's gun
## has swung round and its beam is on the bike.
func _build_chase(road: Node3D) -> void:
	var bike := RaiderBike.new()
	bike.max_health = 10.0          # no health bar in the picture
	bike.position = Vector3(-1.0, 0.9, -11.0)   # before add_child: the body keeps it
	bike.rotation.y = PI + 0.08
	road.add_child(bike)
	var buggy := ClanBuggy.new()
	buggy.max_health = 10.0
	buggy.position = Vector3(-2.4, 0.9, -24.0)
	buggy.rotation.y = PI - 0.05
	road.add_child(buggy)
	# Dust trails behind all three, drifting back down the road.
	for c in _scene.get_children():
		if c is CarVisuals:
			_dust_trail(_scene, (c as Node3D).global_transform * Vector3(0, -0.6, 1.9), 1.3, (c as Node3D).global_basis.z)
	_dust_trail(road, Vector3(-1.0, 0.3, -10.0), 0.7)
	_dust_trail(road, Vector3(-2.4, 0.3, -22.5), 1.1)
	_car_gun_at(bike.global_position + Vector3.UP * 0.6)


## Dust kicked up behind a vehicle, blowing back along `back` (default: down
## the road, away from us).
func _dust_trail(parent: Node3D, at: Vector3, size: float, back: Vector3 = Vector3.FORWARD) -> void:
	var dust := ShaderMaterial.new()
	dust.shader = DUST_SHADER
	dust.set_shader_parameter("dust_color", Color("c09068"))
	dust.set_shader_parameter("lit_color", Color("e0a070"))
	dust.set_shader_parameter("backlight", 0.4)
	dust.set_shader_parameter("density", 0.4)
	dust.set_shader_parameter("softness", 0.9)
	var p := EnemyKit.particles(Color.WHITE, 0.45 * size, 60, 2.4, dust)
	parent.add_child(p)
	p.position = at
	p.direction = (back.normalized() + Vector3(0, 0.12, 0)) * (parent.global_basis.inverse() if parent != _scene else Basis())
	p.spread = 18.0
	p.initial_velocity_min = 5.0
	p.initial_velocity_max = 9.0
	p.gravity = Vector3(0, -0.3, 0)
	p.damping_min = 1.5
	p.damping_max = 2.5
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.8 * size, 0.1, 0.4)
	p.preprocess = 3.0
	p.emitting = true


## Swing the Boilerback's turret round at `target` and draw the auto-gun
## beam (as CarWeapons does: a hot core and an additive glow).
func _car_gun_at(target: Vector3) -> void:
	var car: CarVisuals = null
	for c in _scene.get_children():
		if c is CarVisuals:
			car = c
	if car == null or car.turret == null:
		return
	var dir := target - car.turret.global_position
	var local := car.global_basis.inverse() * dir
	car.turret.rotation.y = atan2(-local.x, -local.z)
	var from := car.muzzle.global_position
	var core := StandardMaterial3D.new()
	core.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core.albedo_color = Color(1.0, 0.93, 0.8)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.albedo_color = Color(CarWeapons.BEAM_COLOR, 0.55)
	var xf := Transform3D.IDENTITY.looking_at(target - from, Vector3.UP)
	xf.origin = (from + target) * 0.5
	var length := from.distance_to(target)
	for part: Array in [[core, 0.06], [glow, 0.3]]:
		var mesh := BoxMesh.new()
		mesh.size = Vector3.ONE
		mesh.material = part[0]
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_scene.add_child(mi)
		mi.global_transform = xf.scaled_local(Vector3(part[1], part[1], length))

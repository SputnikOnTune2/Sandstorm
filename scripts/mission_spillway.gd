class_name MissionSpillway
extends Mission
## Zone 2, "The Spillway" (docs/zone2.md): from the Sunrise Gate down the dry
## riverbed to Holdfast Dam. At GO you blow the old weir that starves Holdfast's
## reservoir, and the flood wave comes down the riverbed behind you. Tests the
## engine: the water is faster than a maxed zone 1 car without nitro, and the
## mudflats drag you back unless you dodge the mud or burn through it.
## Mudlark bikes (scavengers) harass you on the way. Fixed difficulty (no Heat
## yet: zone 2 Heat starts with the new car, docs/zone2.md).
## Win: reach the dam. Lose: wrecked (the water does 14 armour a second).
## Stars by time: ★ through · ★★ under STAR_2_TIME · ★★★ under STAR_3_TIME.

const FLOOD_START := -50.0           ## Track metres; the player starts at 8.
const FLOOD_SPEED_START := 37.0
const FLOOD_SPEED_END := 46.5
const FLOOD_RAMP_TIME := 25.0
## The water catches up when the player gets far ahead, so it stays a threat.
const FLOOD_CATCHUP_GAP := 100.0
const FLOOD_CATCHUP_PER_M := 0.08
const FLOOD_CATCHUP_MAX := 10.0
const FLOOD_DAMAGE_PER_SEC := 14.0
## Once the water has caught you it loses its push (changed 2026-12-06, playtest:
## without nitro nobody got out again). Inside, the front moves at this share of
## your own speed, so driving on always gets you out, nitro or not...
const FLOOD_SLOW_INSIDE := 0.75
const FLOOD_CRAWL := 8.0             ## ...but it never quite stops.
## After it lets go, the wave has spent itself: it starts again at this speed and
## builds back to full over FLOOD_RECOVER_TIME (no catching up meanwhile).
const FLOOD_SPENT_SPEED := 30.0
const FLOOD_RECOVER_TIME := 8.0
const ARRIVE_MARGIN := 25.0
const STAR_2_TIME := 63.0
const STAR_3_TIME := 57.0
## XMR: every win, plus the stars; the first win (Holdfast's favour) pays extra.
const BONUS_XMR := 120
const STAR_XMR := {2: 40, 3: 80}
const FAVOUR_XMR := 200
const HEALTH := {"bike": 45.0}
const SCRAP := {"bike": 8}
const BIKE_GUN_DAMAGE_FACTOR := 0.5
## Mudlark bike waves (player progress in metres) and how many bikes.
const BIKE_WAVES := [[300.0, 3], [850.0, 4], [1450.0, 3], [2000.0, 4]]
const WATER := Color(0.36, 0.42, 0.42)
const FOAM := Color(0.86, 0.88, 0.84)

var flood_progress: float = FLOOD_START
var flood_speed: float = FLOOD_SPEED_START
var in_flood: bool = false
var in_mud: bool = false
var bikes: Array[RaiderBike] = []
var mud: Array[MudPatch] = []
## The first win is Holdfast's favour (decided when the road starts).
var favour_run: bool = false

var _flood_wall: Node3D
var _wave: Node3D                  # the wave and its debris (hidden while you're in it)
var _debris: Array[Node3D] = []
var _torrent: MeshInstance3D       # the water around a caught car
var _torrent_mat: ShaderMaterial
var _spray: CPUParticles3D
var _base_fog_density: float = 0.006
var _base_fog_color: Color
var _next_wave: int = 0
var _roar: AudioStreamPlayer
var _recover: float = 0.0          # > 0: the wave is building back up after catching you


func _init() -> void:
	zone2 = true   # zone 2 Heat (starts with the Boilerback)


func _build_level() -> void:
	favour_run = not GameState.favours.has("holdfast_dam")
	_build_track()
	World.add_ground(self, Vector3(30, 0, -1200), 3200.0, "silt", Color("b49a6c"))
	_decorate()
	_build_weir()
	_build_dam()
	_build_flood_wall()
	_base_fog_density = environment.fog_density
	_base_fog_color = environment.fog_light_color
	music = "storm"
	_roar = Sfx.loop_2d("wind_loop", self, -30.0)


func _go_text() -> String:
	return "GO! The weir is down: outrun the flood!"


func _set_running(running: bool) -> void:
	super(running)
	if running and elapsed < 0.1:
		Sfx.play("explosion_big", _flood_wall.global_position)
	for b in bikes:
		b.active = running


func _update_running(delta: float) -> void:
	var s := player_progress()
	_update_flood(delta, s)
	_update_mud(s)
	_bike_waves(s)
	if s >= track.length - ARRIVE_MARGIN:
		_finish(true, "You beat the flood to Holdfast Dam. The reservoir is filling.")


## The flood wave speeds up over time and catches up when you're far ahead. Once
## it has caught you it slows to below your speed, and after you're out it needs
## a few seconds to build up again: fast for a driver who keeps the nitro going,
## forgiving for one who got caught.
func _update_flood(delta: float, s: float) -> void:
	var full := lerpf(FLOOD_SPEED_START, FLOOD_SPEED_END, clampf(elapsed / FLOOD_RAMP_TIME, 0.0, 1.0)) + TradeData.PACE_FLOOD * pace()
	if in_flood:
		flood_speed = minf(full, maxf(car.get_speed() * FLOOD_SLOW_INSIDE, FLOOD_CRAWL))
	elif _recover > 0.0:
		_recover = maxf(_recover - delta, 0.0)
		flood_speed = lerpf(FLOOD_SPENT_SPEED, full, 1.0 - _recover / FLOOD_RECOVER_TIME)
	else:
		flood_speed = full + clampf((flood_gap() - FLOOD_CATCHUP_GAP) * FLOOD_CATCHUP_PER_M, 0.0, FLOOD_CATCHUP_MAX)
	flood_progress += flood_speed * delta
	_flood_wall.global_transform = _flood_transform()
	var was_in := in_flood
	in_flood = s < flood_progress
	if was_in and not in_flood:
		_recover = FLOOD_RECOVER_TIME
		banner.emit("Out of the water!", Art.NEON_CYAN)
	_sweep_bikes()
	var closeness := clampf(1.0 - flood_gap() / 120.0, 0.0, 1.0)
	environment.fog_density = 0.03 if in_flood else lerpf(_base_fog_density, 0.015, closeness * closeness)
	environment.fog_light_color = _base_fog_color.lerp(WATER, closeness)
	_roar.volume_db = Sfx.base_db("wind_loop") + linear_to_db(1.0 if in_flood else 0.08 + 0.7 * closeness)
	_roar.pitch_scale = 0.7
	_wave.visible = not in_flood
	_spray.visible = not in_flood   # inside, the foam would fill the whole screen
	_animate_flood(delta, s)
	if in_flood:
		car.take_damage(FLOOD_DAMAGE_PER_SEC * delta, "flood")
		car.external_accel += track.right_at(s) * randf_range(-4.0, 4.0)


## Bikes the water catches are swept away (they can't chase you through it).
func _sweep_bikes() -> void:
	for b in bikes:
		if b.is_alive() and b.progress < flood_progress - 4.0:
			b.take_hit(1000.0, b.global_position)


## Mud drags the car back (half as much while the nitro burns).
func _update_mud(s: float) -> void:
	in_mud = false
	var pos := car.model.global_position
	for m in mud:
		if absf(track.closest_offset(m.global_position) - s) > 12.0:
			continue
		if m.contains(pos):
			in_mud = true
			break
	if not in_mud:
		return
	var v := car.ball.linear_velocity
	v.y = 0.0
	if v.length() > 4.0:
		var drag := MudPatch.DRAG * (MudPatch.BOOST_FACTOR if car.is_boosting else 1.0)
		car.external_accel -= v.normalized() * drag


func _bike_waves(s: float) -> void:
	if _next_wave >= BIKE_WAVES.size() or s < float(BIKE_WAVES[_next_wave][0]):
		return
	var count := int(BIKE_WAVES[_next_wave][1]) + TradeData.PACE_BIKES * pace()
	_next_wave += 1
	for i in count:
		var lane := -7.0 + 14.0 * float(i) / maxf(count - 1, 1)
		var bike := _make_bike(s + 60.0 + 6.0 * i, lane, 28.0, HEALTH["bike"], SCRAP["bike"], BIKE_GUN_DAMAGE_FACTOR)
		bike.active = true
		bike.release()
		bikes.append(bike)
	banner.emit("Mudlarks! Scavenger bikes out of the ruins!", Art.RUSTBORN_RED.lightened(0.3))


func _compute_rewards() -> void:
	stars = 1
	if elapsed < STAR_2_TIME:
		stars = 2
	if elapsed < STAR_3_TIME:
		stars = 3
	xmr_bonus = BONUS_XMR + int(STAR_XMR.get(stars, 0)) + (FAVOUR_XMR if favour_run else 0)


func flood_gap() -> float:
	return player_progress() - flood_progress


# --- HUD ----------------------------------------------------------------------

func hud_markers() -> Array[Dictionary]:
	var markers: Array[Dictionary] = []
	markers.append({"t": clampf(flood_progress / track.length, 0.0, 1.0), "color": WATER.lightened(0.3), "r": 10.0, "ring": false})
	for b in bikes:
		if b.is_alive():
			markers.append({"t": clampf(b.progress / track.length, 0.0, 1.0), "color": Art.RUSTBORN_RED, "r": 5.0, "ring": false})
	return markers


func hud_info() -> String:
	return "Holdfast Dam in %d m   ·   flood %d m behind" % [int(maxf(track.length - player_progress(), 0.0)), int(maxf(flood_gap(), 0.0))]


func hud_timer_text() -> String:
	return MissionHud.format_time(elapsed) + "   (2 stars: under %s · 3: under %s)" % [MissionHud.format_time(STAR_2_TIME), MissionHud.format_time(STAR_3_TIME)] + heat_text()


func hud_health_bar() -> Dictionary:
	return {"label": "FLOOD GAP", "value": clampf(flood_gap() / 150.0, 0.0, 1.0), "color": WATER.lightened(0.25)}


func hud_alert() -> String:
	return "IN THE FLOOD!  GET OUT!" if in_flood and state == State.RUNNING else ""


func hud_warning() -> String:
	if in_mud:
		return "MUD! NITRO PUSHES THROUGH"
	if flood_gap() < 40.0:
		return "THE FLOOD IS RIGHT BEHIND YOU!"
	return ""


func star_rules() -> String:
	return "1 star: reach the dam  ·  2: under %s  ·  3: under %s" % [MissionHud.format_time(STAR_2_TIME), MissionHud.format_time(STAR_3_TIME)] + heat_text()


# --- Building the level -----------------------------------------------------

func _build_track() -> void:
	var points := PackedVector3Array([
		# The gorge below the old weir
		Vector3(0, 0, 0), Vector3(0, 0, -180), Vector3(30, 0, -360),
		# The drowned town: an old river town, dry for twenty years
		Vector3(80, 0, -560), Vector3(80, 0, -760), Vector3(30, 0, -960), Vector3(30, 0, -1160),
		# The mudflats
		Vector3(-30, 0, -1360), Vector3(-30, 0, -1560), Vector3(20, 0, -1760), Vector3(60, 0, -1940),
		# Up to the dam
		Vector3(60, 0, -2140), Vector3(60, 0, -2420),
	])
	var sections: Array[Dictionary] = [
		{"name": "gorge", "until": 2, "wall_height": 14.0,
			"wall_color": Color("6e5a48"), "road_color": Color("8a7356")},
		{"name": "drowned_town", "until": 6, "wall_height": 2.5,
			"wall_color": Color("7a6a55"), "road_color": Color("80694f"), "surface": "mud"},
		{"name": "mudflats", "until": 10, "wall_height": 1.2,
			"wall_color": Color("6a5a46"), "road_color": Color("76604a"), "surface": "mud"},
		{"name": "dam_approach", "until": 12, "wall_height": 5.0,
			"wall_color": Color("8d8a80"), "road_color": Color("5f5b55"), "stripes": true},
	]
	track = Track.new()
	track.name = "Track"
	add_child(track)
	track.setup(points, sections, [])


func _decorate() -> void:
	var rock := Art.mat(Color("7a6450"), 1.0)
	var brick := Art.mat(Color("8a5a40"), 0.95)
	var roof := Art.mat(Art.RUST.darkened(0.1), 0.8, 0.3)
	var reeds := Art.mat(Color("6b6a3a"), 1.0)
	var s := 25.0
	while s < track.length - 60.0:
		var section := track.section_at(s)
		var side := -1.0 if _rng.randf() < 0.5 else 1.0
		var pos := track.beside(s, side, _rng.randf_range(4.0, 16.0))
		match section["name"]:
			"gorge":
				var r := _rng.randf_range(2.0, 5.0)
				Art.lumpy_sphere(self, r, r * 1.4, pos + Vector3(0, r * 0.5, 0), rock)
			"drowned_town":
				# Silted-up houses with a waterline stain.
				var h := _rng.randf_range(5.0, 10.0)
				var house := Art.box(self, Vector3(8, h, 7), pos + Vector3(0, h * 0.5, 0), brick)
				house.rotation.y = _rng.randf() * TAU
				Art.box(self, Vector3(8.4, 0.5, 7.4), pos + Vector3(0, h * 0.55, 0), Art.mat(Color("4e4436")))
				if _rng.randf() < 0.5:
					var top := Art.box(self, Vector3(9, 0.6, 8), pos + Vector3(0, h + 0.3, 0), roof)
					top.rotation = Vector3(0, house.rotation.y, 0.12)
			"mudflats":
				Art.cone(self, 0.8, _rng.randf_range(1.5, 3.0), pos, reeds)
			_:
				# Concrete spillway blocks and brass gauge posts.
				Art.box(self, Vector3(4, 3, 4), pos + Vector3(0, 1.5, 0), Art.mat(Color("8d8a80")))
				if _rng.randf() < 0.4:
					Art.cylinder(self, 0.3, 6.0, pos + Vector3(0, 3, 0), Art.mat(Art.BRASS, 0.4, 0.7))
		s += _rng.randf_range(22.0, 38.0)
	# Wrecks of cars swept down in the last flood, in the drowned town.
	var town_section := track.sections[1]
	for i in 8:
		var ws := _rng.randf_range(float(town_section["start"]) + 40.0, float(town_section["end"]) - 20.0)
		var wreck := Obstacle.new()
		wreck.kind = "wreck"
		wreck.lifetime = 1.0e9
		add_child(wreck)
		wreck.global_transform = track.transform_at(ws, _rng.randf_range(-8.0, 8.0), 0.0)
	# Mud on the flats: staggered so there's always a way round, if you look ahead.
	var flats := track.sections[2]
	var ms := float(flats["start"]) + 40.0
	var lane_side := 1.0
	while ms < float(flats["end"]) - 30.0:
		var patch := MudPatch.new()
		patch.half_length = _rng.randf_range(6.0, 9.0)
		patch.half_width = _rng.randf_range(4.0, 6.0)
		add_child(patch)
		patch.global_transform = track.transform_at(ms, lane_side * _rng.randf_range(2.0, 6.5), 0.0)
		mud.append(patch)
		lane_side = -lane_side
		ms += _rng.randf_range(55.0, 85.0)
	_start_line()


## The old weir behind the start: broken concrete, blown at GO.
func _build_weir() -> void:
	var weir := Node3D.new()
	weir.name = "OldWeir"
	add_child(weir)
	var xf := track.transform_at(0.0, 0.0, 0.0)
	xf.origin += track.forward_at(0.0) * -70.0
	weir.global_transform = xf
	var concrete := Art.mat(Color("8d8a80"), 0.95)
	for x: float in [-26.0, -15.0, 15.0, 26.0]:
		Art.box(weir, Vector3(10, 16, 6), Vector3(x, 8, 0), concrete)
	for i in 6:
		var chunk := Art.box(weir, Vector3(4, 3, 4), Vector3(_rng.randf_range(-10, 10), 1.5, _rng.randf_range(-6, 6)), concrete)
		chunk.rotation = Vector3(_rng.randf(), _rng.randf(), _rng.randf())


## Holdfast Dam across the end of the road: a concrete wall with a lit sluice
## gate where the road goes in, gauge towers and brass pipes.
func _build_dam() -> void:
	build_holdfast_dam(self, track)


## Holdfast Dam's wall across the end of `track` (shared with the Smelter's Grudge).
static func build_holdfast_dam(parent: Node3D, track: Track) -> void:
	build_holdfast_dam_at(parent, track.transform_at(track.length, 0.0, 0.0))


## The dam's wall facing the road at `xf` (the wall stands 6 m ahead of it;
## shared with the Road Home, which starts at the dam).
static func build_holdfast_dam_at(parent: Node3D, xf: Transform3D) -> void:
	var dam := StaticBody3D.new()
	dam.name = "HoldfastDam"
	parent.add_child(dam)
	dam.global_transform = xf
	var concrete := Art.mat(Color("9a968c"), 0.95)
	var brass := Art.mat(Art.BRASS, 0.4, 0.7)
	var wall_size := Vector3(Track.WIDTH + 160.0, 42.0, 8.0)
	Art.box(dam, wall_size, Vector3(0, 21, -6), concrete)
	Art.box(dam, Vector3(Track.WIDTH + 4.0, 12.0, 1.0), Vector3(0, 6, -1.6), Art.mat(Art.OIL, 0.6, 0.5))   # the sluice gate
	Art.box(dam, Vector3(Track.WIDTH + 6.0, 1.0, 1.2), Vector3(0, 12.5, -1.4), Art.neon(Color(1.0, 0.75, 0.3), 2.0))
	for x: float in [-30.0, 30.0]:
		Art.box(dam, Vector3(6, 54, 6), Vector3(x, 27, -2), concrete)            # gauge towers
		Art.cylinder(dam, 2.2, 1.0, Vector3(x, 46, 1.2), brass).rotation.x = PI * 0.5
	for x: float in [-60.0, -48.0, 48.0, 60.0]:
		Art.cylinder(dam, 1.4, 40.0, Vector3(x, 20, -1), brass)                  # pipes down the face
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = wall_size
	shape.shape = box
	shape.position = Vector3(0, 21, -6)
	dam.add_child(shape)


## The flood wave that follows the riverbed: a breaking wall of muddy water
## with a foaming crest, flood water behind it, and wreckage riding the crest.
## Plus the torrent shown round the car while the water has it.
func _build_flood_wall() -> void:
	_flood_wall = Node3D.new()
	_flood_wall.name = "FloodWall"
	add_child(_flood_wall)
	_wave = Node3D.new()
	_flood_wall.add_child(_wave)
	var mat := ShaderMaterial.new()
	mat.shader = FLOOD_SHADER
	mat.set_shader_parameter("water", Color("3c4038"))
	mat.set_shader_parameter("silt", Color("594a32"))
	mat.set_shader_parameter("foam", Color("f2f0e8"))
	var wave := MeshInstance3D.new()
	wave.mesh = _wave_mesh(mat)
	wave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wave.add_child(wave)
	_build_debris()
	var foam := Art.mat(FOAM, 0.8)
	_torrent_mat = mat.duplicate()
	_torrent_mat.set_shader_parameter("swell", 0.5)
	_torrent_mat.set_shader_parameter("flow_speed", 4.0)
	_torrent = MeshInstance3D.new()
	_torrent.name = "Torrent"
	_torrent.mesh = _flat_water(90.0, 90.0, 3.0, _torrent_mat)
	_torrent.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_torrent.visible = false
	add_child(_torrent)
	var spray := CPUParticles3D.new()
	spray.amount = 70
	spray.lifetime = 1.4
	spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	spray.emission_box_extents = Vector3(30, 2, 2)
	spray.direction = Vector3(0, 1, -1)
	spray.spread = 30.0
	spray.initial_velocity_min = 6.0
	spray.initial_velocity_max = 12.0
	spray.gravity = Vector3(0, -9, 0)
	spray.scale_amount_min = 1.0
	spray.scale_amount_max = 2.5
	var drop := SphereMesh.new()
	drop.radius = 0.6
	drop.height = 1.2
	drop.radial_segments = 6
	drop.rings = 3
	drop.material = foam
	spray.mesh = drop
	spray.emission_box_extents = Vector3(60, 1.5, 2)
	spray.amount = 160
	spray.scale_amount_min = 0.35
	spray.scale_amount_max = 1.0
	spray.position = Vector3(0, WAVE_HEIGHT - 1.0, 8)
	_flood_wall.add_child(spray)
	_spray = spray
	_flood_wall.global_transform = _flood_transform()


## The wave's side profile (z behind the front, height): the toe 8-9 m behind
## the front (+Z is behind it, like the storm wall, so the chase camera only
## goes under when you're caught), up a steep face to a curling crest, then
## the flood water stretching back up the riverbed. Index of the crest point.
const WAVE_PROFILE := [
	Vector2(9.2, -0.3), Vector2(8.6, 1.5), Vector2(8.0, 4.0), Vector2(7.4, 6.8),
	Vector2(6.9, 9.2), Vector2(6.7, 11.0), Vector2(7.1, 12.3), Vector2(8.2, 13.1),
	Vector2(9.8, 13.2), Vector2(12.0, 12.6), Vector2(15.5, 11.6), Vector2(21.0, 10.7),
	Vector2(30.0, 10.1), Vector2(50.0, 9.8), Vector2(90.0, 9.6), Vector2(160.0, 9.5),
	Vector2(260.0, 9.5)]
const WAVE_FACE_END := 6       ## Points up to here are the front face.
const WAVE_CREST := [5, 10]    ## Points from..to that are crest foam.
const WAVE_HEIGHT := 13.2
const WAVE_WIDTH := 260.0
const WAVE_TAPER := 50.0       ## The wave sinks to a quarter over the last metres each side.
const FLOOD_SHADER := preload("res://shaders/flood_water.gdshader")


func _wave_mesh(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols := int(WAVE_WIDTH / 3.0)
	var arcs: Array[float] = [0.0]
	for i in range(1, WAVE_PROFILE.size()):
		arcs.append(arcs[i - 1] + (WAVE_PROFILE[i] as Vector2).distance_to(WAVE_PROFILE[i - 1]))
	for i in WAVE_PROFILE.size():
		var p: Vector2 = WAVE_PROFILE[i]
		var face := 1.0 if i <= WAVE_FACE_END else 0.0
		var crest := 1.0 if i >= WAVE_CREST[0] and i <= WAVE_CREST[1] else 0.0
		for c in cols + 1:
			var x := -WAVE_WIDTH * 0.5 + WAVE_WIDTH * float(c) / cols
			var mid := clampf((WAVE_WIDTH * 0.5 - absf(x)) / WAVE_TAPER, 0.0, 1.0)
			mid = mid * mid * (3.0 - 2.0 * mid)
			var y := p.y * lerpf(0.25, 1.0, mid)
			st.set_color(Color(face, crest, mid))
			st.set_uv(Vector2(x, arcs[i]))
			st.add_vertex(Vector3(x, y, p.x))
	for i in WAVE_PROFILE.size() - 1:
		for c in cols:
			var a := i * (cols + 1) + c
			var b := a + cols + 1
			st.add_index(a)
			st.add_index(b)
			st.add_index(a + 1)
			st.add_index(a + 1)
			st.add_index(b)
			st.add_index(b + 1)
	st.generate_normals()
	st.set_material(mat)
	return st.commit()


## A flat grid of water `w` x `l` metres, centred, facing up.
func _flat_water(w: float, l: float, step: float, mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := int(w / step)
	var nz := int(l / step)
	for j in nz + 1:
		for i in nx + 1:
			var x := -w * 0.5 + w * float(i) / nx
			var z := -l * 0.5 + l * float(j) / nz
			var edge := clampf(minf(w * 0.5 - absf(x), l * 0.5 - absf(z)) / 10.0, 0.0, 1.0)
			st.set_color(Color(0.0, 0.0, edge))
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(x, z))
			st.add_vertex(Vector3(x, 0.0, z))
	for j in nz:
		for i in nx:
			var a := j * (nx + 1) + i
			var b := a + nx + 1
			st.add_index(a)
			st.add_index(a + 1)
			st.add_index(b)
			st.add_index(a + 1)
			st.add_index(b + 1)
			st.add_index(b)
	st.set_material(mat)
	return st.commit()


## Wreckage riding the crest: planks, barrels, a door, tyres, a fence panel.
func _build_debris() -> void:
	var wood := Art.mat(Color("6b5138"), 0.95)
	var rust := Art.mat(Art.RUST, 0.8, 0.3)
	var tyre := Art.mat(Color("231d1a"), 1.0)
	var door := Art.mat(Color("5f7a76"), 0.9)
	for i in 16:
		var piece := Node3D.new()
		_wave.add_child(piece)
		match i % 5:
			0:
				Art.box(piece, Vector3(_rng.randf_range(2.5, 4.0), 0.12, 0.35), Vector3.ZERO, wood)
			1:
				Art.cylinder(piece, 0.4, 1.1, Vector3.ZERO, rust, 8)
			2:
				Art.box(piece, Vector3(1.0, 0.1, 2.0), Vector3.ZERO, door)
			3:
				var t := Art.cylinder(piece, 0.5, 0.3, Vector3.ZERO, tyre, 8)
				t.rotation.x = PI / 2.0
			_:
				for k in 3:
					Art.box(piece, Vector3(0.12, 0.1, 2.2), Vector3(-0.6 + k * 0.6, 0, 0), wood)
				Art.box(piece, Vector3(1.6, 0.1, 0.15), Vector3(0, 0.05, 0.5), wood)
		piece.position = Vector3(_rng.randf_range(-70.0, 70.0), 0.0, _rng.randf_range(8.0, 16.0))
		piece.rotation = Vector3(_rng.randf() * TAU, _rng.randf() * TAU, _rng.randf() * TAU)
		piece.set_meta("spin", Vector3(_rng.randf_range(-1.5, 1.5), _rng.randf_range(-0.8, 0.8), _rng.randf_range(-1.5, 1.5)))
		_debris.append(piece)


## Debris tumbles over the crest; the torrent follows a caught car.
func _animate_flood(delta: float, s: float) -> void:
	if _wave.visible:
		for d in _debris:
			d.rotation += (d.get_meta("spin") as Vector3) * delta
			# Ride the water: drift forward over the crest, then start again behind.
			d.position.z -= 2.5 * delta
			if d.position.z < 7.5:
				d.position.z = _rng.randf_range(16.0, 20.0)
			d.position.y = _wave_height_at(d.position.z) * lerpf(0.25, 1.0, clampf((WAVE_WIDTH * 0.5 - absf(d.position.x)) / WAVE_TAPER, 0.0, 1.0)) + 0.1
	_torrent.visible = in_flood
	if in_flood:
		var xf := track.transform_at(s, 0.0, 0.0)
		xf.origin += xf.basis.y * 0.85
		_torrent.global_transform = xf
		_torrent_mat.set_shader_parameter("offset", Vector2(0.0, -s))


## The water's height on top of the wave `z` metres behind the front.
func _wave_height_at(z: float) -> float:
	for i in range(WAVE_CREST[0], WAVE_PROFILE.size() - 1):
		var a: Vector2 = WAVE_PROFILE[i]
		var b: Vector2 = WAVE_PROFILE[i + 1]
		if z >= a.x and z <= b.x:
			return lerpf(a.y, b.y, (z - a.x) / maxf(b.x - a.x, 0.001))
	return WAVE_HEIGHT if z < 10.0 else 9.5


## Where the flood front is; before the start of the track it's extended straight back.
func _flood_transform() -> Transform3D:
	if flood_progress >= 0.0:
		return track.transform_at(flood_progress, 0.0, 0.0)
	var xf := track.transform_at(0.0, 0.0, 0.0)
	xf.origin += track.forward_at(0.0) * flood_progress
	return xf


func _spawn_enemies() -> void:
	# The wrecks were placed before the car existed: give them the car now.
	for o in get_tree().get_nodes_in_group("obstacles"):
		(o as Obstacle).car = car

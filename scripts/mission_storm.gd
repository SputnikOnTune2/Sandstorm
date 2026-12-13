class_name MissionStorm
extends Mission
## Mission 3 – "Escape the Sandstorm" (see docs/gdd.md, docs/mission3.md).
## The road from Static Mile back to Cinder Cross. A sandstorm wall chases you
## and keeps getting faster; inside it you can barely see, gusts push you
## around and you lose armour every second. Ghost Drones fly out of the storm
## and drop charges ahead of you; crosswinds in the open desert.
## Win: reach Cinder Cross. Lose: your car is wrecked (restart the whole mission).
## Stars by time: ★ escape · ★★ under STAR_2_TIME · ★★★ under STAR_3_TIME.

const STORM_START := -60.0           ## Track metres; the player starts at 8.
const STORM_SPEED_START := 26.0
const STORM_SPEED_END := 33.0
const STORM_RAMP_TIME := 50.0        ## Seconds until the storm reaches full speed.
## The storm closes in faster when the player gets far ahead, so it stays a threat.
const STORM_CATCHUP_GAP := 110.0
const STORM_CATCHUP_PER_M := 0.08
const STORM_CATCHUP_MAX := 10.0
const STORM_DAMAGE_PER_SEC := 8.0
const ARRIVE_MARGIN := 25.0
## Placeholders, set from autopilot runs (docs/mission3.md).
const STAR_2_TIME := 70.0
const STAR_3_TIME := 60.0
const BONUS_XMR := {2: 25, 3: 50}
const HEALTH := {"drone": 60.0}
const SCRAP := {"drone": 8}
const DRONE_GUN_DAMAGE_FACTOR := 0.4
## Drone waves, by how far the player has come (0..1).
const WAVES := [
	{"at": 0.10, "drones": 2},
	{"at": 0.38, "drones": 3},
	{"at": 0.66, "drones": 3},
]
const CROSSWIND_WARNING := 1.0
const CROSSWIND_TIME := 1.6
const CROSSWIND_ACCEL := 14.0
const SAND := Color("b08a58")

var storm_progress: float = STORM_START
var storm_speed: float = STORM_SPEED_START
var drones: Array[GhostDrone] = []
var in_storm: bool = false

var _storm_wall: Node3D
var _storm_layers: Array[MeshInstance3D] = []
var _base_fog_density: float = 0.006
var _base_fog_color: Color
var _next_wave: int = 0
var _gust_timer: float = 0.0
var _crosswind_timer: float = 6.0
var _crosswind_left: float = 0.0     # >0: blowing now; time left
var _crosswind_warn: float = 0.0     # >0: warning shown; time left
var _crosswind_side: float = 1.0
var _wind: AudioStreamPlayer


func _build_level() -> void:
	_build_track()
	World.add_ground(self, Vector3(40, 0, -900), 3000.0)
	_decorate()
	_build_gate()
	_build_storm_wall()
	_base_fog_density = environment.fog_density
	_base_fog_color = environment.fog_light_color
	music = "storm"
	_wind = Sfx.loop_2d("wind_loop", self, -30.0)


func _go_text() -> String:
	return "GO! Outrun the storm!"


func _update_running(delta: float) -> void:
	# The storm speeds up over time.
	storm_speed = lerpf(STORM_SPEED_START, STORM_SPEED_END, clampf(elapsed / STORM_RAMP_TIME, 0.0, 1.0))
	storm_speed += clampf((storm_gap() - STORM_CATCHUP_GAP) * STORM_CATCHUP_PER_M, 0.0, STORM_CATCHUP_MAX)
	storm_progress += storm_speed * delta
	_storm_wall.global_transform = _storm_transform()

	var s := player_progress()
	in_storm = s < storm_progress
	_storm_effects(delta)
	_crosswinds(delta, s)
	_run_waves(s)

	if s >= track.length - ARRIVE_MARGIN:
		_finish(true, "You made it to Cinder Cross ahead of the storm.")


## Fog closes in near and inside the storm; inside, gusts and armour loss.
func _storm_effects(delta: float) -> void:
	var gap := player_progress() - storm_progress     # > 0: ahead of the storm
	var closeness := clampf(1.0 - gap / 120.0, 0.0, 1.0)
	# Outside the storm the haze only thickens a little, so the road ahead stays readable;
	# inside it you can barely see.
	var density := lerpf(_base_fog_density, 0.018, closeness * closeness)
	if in_storm:
		density = 0.055
	environment.fog_density = density
	_wind.volume_db = Sfx.base_db("wind_loop") + linear_to_db(1.0 if in_storm else 0.08 + 0.7 * closeness)
	_wind.pitch_scale = 1.15 if in_storm else 1.0
	environment.fog_light_color = _base_fog_color.lerp(SAND, closeness)
	# Inside, the wall layers would hide the car completely: leave it to the fog and dust.
	for layer in _storm_layers:
		layer.visible = not in_storm
	if not in_storm:
		return
	car.take_damage(STORM_DAMAGE_PER_SEC * delta, "storm")
	_gust_timer -= delta
	if _gust_timer <= 0.0:
		_gust_timer = randf_range(0.5, 0.9)
		var right := track.right_at(player_progress())
		car.shove(right * randf_range(-3.0, 3.0))


## In the open desert: a warning, then a sideways push for a moment.
func _crosswinds(delta: float, s: float) -> void:
	var open_desert := String(track.section_at(s)["name"]) == "open_desert"
	if _crosswind_left > 0.0:
		_crosswind_left -= delta
		car.external_accel += track.right_at(s) * _crosswind_side * CROSSWIND_ACCEL
		return
	if _crosswind_warn > 0.0:
		_crosswind_warn -= delta
		if _crosswind_warn <= 0.0:
			_crosswind_left = CROSSWIND_TIME
		return
	if not open_desert:
		return
	_crosswind_timer -= delta
	if _crosswind_timer <= 0.0:
		_crosswind_timer = randf_range(5.0, 8.0)
		_crosswind_side = -1.0 if randf() < 0.5 else 1.0
		_crosswind_warn = CROSSWIND_WARNING


func _run_waves(s: float) -> void:
	if _next_wave >= WAVES.size():
		return
	var wave: Dictionary = WAVES[_next_wave]
	if s / track.length < float(wave["at"]):
		return
	_next_wave += 1
	# Heat: the first `heat` waves bring one more drone each.
	for i in int(wave["drones"]) + (1 if _next_wave <= heat else 0):
		var drone := GhostDrone.new()
		drone.track = track
		drone.car = car
		drone.progress = maxf(storm_progress, s - 60.0) - i * 10.0
		drone.lane = (-6.0 if i % 2 == 0 else 6.0)
		drone.max_health = HEALTH["drone"]
		drone.scrap_value = SCRAP["drone"]
		drone.gun_damage_factor = DRONE_GUN_DAMAGE_FACTOR
		drone.active = true
		_add_enemy(drone)
		drones.append(drone)
	banner.emit("Ghost Drones out of the storm!", Color(1.0, 0.35, 0.3))


func _set_running(running: bool) -> void:
	super(running)
	for d in drones:
		d.active = running


func _compute_rewards() -> void:
	stars = 1
	if elapsed < STAR_2_TIME:
		stars = 2
	if elapsed < STAR_3_TIME:
		stars = 3
	xmr_bonus = int(BONUS_XMR.get(stars, 0))


func storm_gap() -> float:
	return player_progress() - storm_progress


# --- HUD ----------------------------------------------------------------------

func hud_markers() -> Array[Dictionary]:
	var markers: Array[Dictionary] = []
	markers.append({"t": clampf(storm_progress / track.length, 0.0, 1.0), "color": SAND.darkened(0.2), "r": 10.0, "ring": false})
	for d in drones:
		if d.is_alive():
			markers.append({"t": d.progress / track.length, "color": Color(1.0, 0.3, 0.25), "r": 5.0, "ring": false})
	return markers


func hud_info() -> String:
	return "Cinder Cross in %d m   ·   storm %d m behind" % [int(maxf(track.length - player_progress(), 0.0)), int(maxf(storm_gap(), 0.0))]


func hud_timer_text() -> String:
	return MissionHud.format_time(elapsed) + "   (2 stars: under %s · 3: under %s)" % [MissionHud.format_time(STAR_2_TIME), MissionHud.format_time(STAR_3_TIME)] + heat_text()


func hud_health_bar() -> Dictionary:
	return {"label": "STORM GAP", "value": clampf(storm_gap() / 150.0, 0.0, 1.0), "color": SAND}


func hud_alert() -> String:
	return "IN THE STORM!  GET OUT!" if in_storm and state == State.RUNNING else ""


func hud_warning() -> String:
	if _crosswind_warn > 0.0 or _crosswind_left > 0.0:
		return "CROSSWIND FROM THE %s!" % ("LEFT" if _crosswind_side > 0.0 else "RIGHT")
	for c in get_tree().get_nodes_in_group("charges"):
		var charge := c as DroneCharge
		if charge != null and charge.is_armed() and charge.global_position.distance_to(car.model.global_position) < 12.0:
			return "DRONE CHARGE - GET OUT OF THE RING!"
	if storm_gap() < 40.0:
		return "THE STORM IS RIGHT BEHIND YOU!"
	return ""


func star_rules() -> String:
	return "1 star: escape  ·  2: under %s  ·  3: under %s" % [MissionHud.format_time(STAR_2_TIME), MissionHud.format_time(STAR_3_TIME)]


func result_stats() -> String:
	var line := "Time %s     %s" % [MissionHud.format_time(elapsed), scrap_text()]
	if state == State.WON:
		line += "     XMR +%d" % xmr_bonus
	return line


# --- Building the level -----------------------------------------------------

func _build_track() -> void:
	var points := PackedVector3Array([
		# Corporate ruins (leaving Static Mile)
		Vector3(0, 0, 0), Vector3(0, 0, -200), Vector3(-40, 0, -380), Vector3(-40, 0, -560),
		# Open desert: crosswinds and wrecks
		Vector3(20, 0, -760), Vector3(120, 0, -940), Vector3(120, 0, -1140), Vector3(60, 0, -1320),
		# The burnt-out highway into Cinder Cross
		Vector3(60, 0, -1500), Vector3(100, 0, -1680), Vector3(100, 0, -1860),
	])
	var sections: Array[Dictionary] = [
		{"name": "corporate_ruins", "until": 3, "wall_height": 9.0,
			"wall_color": Color("4a4552"), "road_color": Color("2f2a33"), "surface": "asphalt"},
		{"name": "open_desert", "until": 7, "wall_height": 1.0,
			"wall_color": Art.SAND.darkened(0.25), "road_color": Art.SAND.darkened(0.12)},
		{"name": "burnt_highway", "until": 10, "wall_height": 2.5,
			"wall_color": Color("6b5d4f"), "road_color": Color("3a3430"), "stripes": true},
	]
	track = Track.new()
	track.name = "Track"
	add_child(track)
	track.setup(points, sections, [])


func _decorate() -> void:
	var chrome := Art.mat(Color("3a3542"), 0.3, 0.8)
	var rock := Art.mat(Art.RUST.lerp(Art.SAND, 0.4), 1.0)
	var s := 25.0
	while s < track.length - 40.0:
		var section := track.section_at(s)
		var side := -1.0 if _rng.randf() < 0.5 else 1.0
		var pos := track.beside(s, side, _rng.randf_range(4.0, 14.0))
		match section["name"]:
			"corporate_ruins":
				var h := _rng.randf_range(12.0, 30.0)
				var tower := Art.box(self, Vector3(6, h, 6), pos + Vector3(0, h * 0.5, 0), chrome)   # broken towers
				tower.rotation = Vector3(0, _rng.randf() * TAU, _rng.randf_range(-0.08, 0.08))
				if _rng.randf() < 0.4:
					Art.box(self, Vector3(6.2, 0.25, 6.2), pos + Vector3(0, h * 0.7, 0), Art.neon(Art.NEON_CYAN if _rng.randf() < 0.5 else Art.NEON_MAGENTA, 2.0))
			"open_desert":
				var r := _rng.randf_range(1.5, 3.5)
				Art.lumpy_sphere(self, r, r * 1.3, pos, rock)
			_:
				Art.box(self, Vector3(4, 0.6, 8), pos + Vector3(0, 6, 0), Art.mat(Color("6b5d4f")))   # broken overpass slab
				Art.box(self, Vector3(1.2, 6, 1.2), pos + Vector3(0, 3, 0), Art.mat(Color("6b5d4f")))
		s += _rng.randf_range(24.0, 40.0)
	# Wrecks blown onto the road in the open desert (solid; hitting one fast hurts).
	var desert := track.sections[1]
	for i in 10:
		var ws := _rng.randf_range(float(desert["start"]) + 40.0, float(desert["end"]) - 20.0)
		var wreck := Obstacle.new()
		wreck.kind = "wreck"
		wreck.lifetime = 1.0e9
		add_child(wreck)
		wreck.global_transform = track.transform_at(ws, _rng.randf_range(-8.0, 8.0), 0.0)
	_start_line()


## Cinder Cross: a market gate under shade nets, with the dead signal tower.
func _build_gate() -> void:
	var gate := StaticBody3D.new()
	gate.name = "CinderCrossGate"
	add_child(gate)
	gate.global_transform = track.transform_at(track.length, 0.0, 0.0)
	var wood := Art.mat(Color("6b4a2f"), 1.0)
	var net := Art.mat(Color("8a6c48"), 1.0)
	var wall_size := Vector3(Track.WIDTH + 40.0, 6.0, 2.0)
	Art.box(gate, wall_size, Vector3(0, 3, -2), wood)
	Art.box(gate, Vector3(Track.WIDTH + 10.0, 0.2, 10.0), Vector3(0, 8, 2), net)     # shade net over the road
	for x: float in [-14.0, 14.0]:
		Art.box(gate, Vector3(0.6, 8.0, 0.6), Vector3(x, 4, 6), wood)
	Art.box(gate, Vector3(1.4, 40.0, 1.4), Vector3(-24, 20, -6), Art.mat(Art.OIL, 0.6, 0.5))   # dead signal tower
	Art.box(gate, Vector3(6.0, 1.0, 1.0), Vector3(-24, 38, -6), Art.mat(Art.OIL, 0.6, 0.5))
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = wall_size
	shape.shape = box
	shape.position = Vector3(0, 3, -2)
	gate.add_child(shape)


## A huge wall of dust that follows the track behind the player.
func _build_storm_wall() -> void:
	_storm_wall = Node3D.new()
	_storm_wall.name = "StormWall"
	add_child(_storm_wall)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(SAND.r, SAND.g, SAND.b, 0.85)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in 3:
		# Layers start 8 m behind the storm line (+Z is behind it): the chase camera trails
		# the car by up to ~14 m at speed, and should only enter the wall when you're caught.
		var layer := Art.box(_storm_wall, Vector3(160, 70, 2), Vector3(0, 35, 8.0 + i * 6.0), mat)
		layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_storm_layers.append(layer)
	var dust := CPUParticles3D.new()
	dust.amount = 60
	dust.lifetime = 2.0
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(30, 8, 3)
	dust.direction = Vector3(0, 0.3, -1)
	dust.spread = 25.0
	dust.initial_velocity_min = 8.0
	dust.initial_velocity_max = 16.0
	dust.gravity = Vector3.ZERO
	dust.scale_amount_min = 2.0
	dust.scale_amount_max = 5.0
	var puff := SphereMesh.new()
	puff.radius = 0.8
	puff.height = 1.6
	puff.radial_segments = 6
	puff.rings = 3
	puff.material = Art.mat(SAND.darkened(0.1))
	dust.mesh = puff
	dust.position = Vector3(0, 8, 9)
	_storm_wall.add_child(dust)
	_storm_wall.global_transform = _storm_transform()


## Where the storm wall stands; before the start of the track it's extended straight back.
func _storm_transform() -> Transform3D:
	if storm_progress >= 0.0:
		return track.transform_at(storm_progress, 0.0, 0.0)
	var xf := track.transform_at(0.0, 0.0, 0.0)
	xf.origin += track.forward_at(0.0) * storm_progress
	return xf


func _spawn_enemies() -> void:
	# The wrecks were placed before the car existed: give them the car now.
	for o in get_tree().get_nodes_in_group("obstacles"):
		(o as Obstacle).car = car

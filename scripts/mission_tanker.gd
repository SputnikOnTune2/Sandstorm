class_name MissionTanker
extends Mission
## Mission 2 – "Protect the Water Tanker" (see docs/gdd.md).
## The road from Sump City to Static Mile. Clerk Ordway sends a Brass Covenant
## water tanker to Static Mile; the Rustborn want the water. Escort it.
## Win: the tanker reaches Static Mile. Lose: the tanker is destroyed, or your
## car is wrecked (restart the whole mission).
## Stars (tanker health on arrival): ★ arrives · ★★ above 50% · ★★★ above 80%.

const TANKER_START := 30.0
const ARRIVE_MARGIN := 30.0
const TANKER_HEALTH := 300.0
const STAR_2_HEALTH := 0.5
const STAR_3_HEALTH := 0.8
## Covenant delivery fee: a base plus a share for the water that arrives (placeholder values).
const FEE_BASE := 40
const FEE_PER_HEALTH := 60
const HEALTH := {"bike": 35.0, "siphon": 70.0}
const SCRAP := {"bike": 5, "siphon": 12}
const BIKE_GUN_DAMAGE_FACTOR := 0.5
const SIPHON_GUN_DAMAGE_FACTOR := 0.6
## Waves, by how far the tanker has come (0..1): siphon raiders or released bikes.
const WAVES := [
	{"at": 0.08, "siphons": 1},
	{"at": 0.22, "bikes": true},
	{"at": 0.32, "siphons": 2},
	{"at": 0.50, "siphons": 2},
	{"at": 0.66, "siphons": 2},
	{"at": 0.82, "siphons": 2},
]
const WATER := Color("4fa3c7")

var tanker: WaterTanker
var siphons: Array[SiphonRaider] = []
var bikes: Array[RaiderBike] = []

var _next_wave: int = 0
var _siphon_side: float = 1.0
var _arrival_warning_given: bool = false


func _build_level() -> void:
	music = "tanker"
	_build_track()
	World.add_ground(self, Vector3(20, 0, -800), 2600.0)
	_decorate()
	_build_gate()


func _go_text() -> String:
	return "GO! Keep the tanker safe!"


func _spawn_enemies() -> void:
	tanker = WaterTanker.new()
	tanker.name = "WaterTanker"
	tanker.track = track
	tanker.car = car
	tanker.progress = TANKER_START
	tanker.max_health = TANKER_HEALTH
	add_child(tanker)
	# Bikes wait up the road, riding at the tanker's pace until their wave.
	var bike_lanes: Array[float] = [-5.0, 5.0, 0.0]
	for i in bike_lanes.size():
		bikes.append(_make_bike(TANKER_START + 140.0 + i * 8.0, bike_lanes[i], WaterTanker.BASE_SPEED,
			HEALTH["bike"], SCRAP["bike"], BIKE_GUN_DAMAGE_FACTOR))


func _set_running(running: bool) -> void:
	super(running)
	tanker.active = running
	for s in siphons:
		s.active = running
	for bike in bikes:
		bike.active = running
		bike.car = car if running else null
		if not running:
			bike.state = RaiderBike.State.WITH_CONVOY


func _update_running(_delta: float) -> void:
	_run_waves()
	if not tanker.is_alive():
		_finish(false, "The tanker was destroyed.")
	elif tanker.progress >= track.length - ARRIVE_MARGIN:
		_finish(true, "The water reached Static Mile.")
	elif not _arrival_warning_given and track.length - tanker.progress < 300.0:
		_arrival_warning_given = true
		banner.emit("Static Mile ahead!", Art.NEON_MAGENTA)


func _run_waves() -> void:
	if _next_wave >= WAVES.size():
		return
	var wave: Dictionary = WAVES[_next_wave]
	if tanker.progress / track.length < float(wave["at"]):
		return
	_next_wave += 1
	if wave.get("bikes", false):
		for bike in bikes:
			if bike.is_alive():
				bike.release()
		banner.emit("Raider bikes!", Art.RUSTBORN_RED.lightened(0.3))
	var count: int = wave.get("siphons", 0)
	# Heat: the last `heat` siphon waves bring one more siphon each.
	if count > 0 and _next_wave > WAVES.size() - heat:
		count += 1
	if count > 0:
		for i in count:
			_spawn_siphon(i)
		banner.emit("Siphon raiders incoming!" if count > 1 else "Siphon raider incoming!", Art.RUSTBORN_RED.lightened(0.3))


## Siphons come from behind the player, alternating sides.
func _spawn_siphon(index: int) -> void:
	var siphon := SiphonRaider.new()
	siphon.track = track
	siphon.tanker = tanker
	# Random side, but a pair always splits up (one left, one right).
	siphon.side = (-1.0 if randf() < 0.5 else 1.0) if index == 0 else -_siphon_side
	_siphon_side = siphon.side
	siphon.progress = maxf(player_progress() - 50.0 - index * 12.0, 0.0)
	siphon.lane = siphon.side * (Track.WIDTH * 0.5 - 3.0)
	siphon.max_health = HEALTH["siphon"]
	siphon.scrap_value = SCRAP["siphon"]
	siphon.gun_damage_factor = SIPHON_GUN_DAMAGE_FACTOR
	siphon.active = true
	_add_enemy(siphon)
	siphon.latched.connect(func() -> void:
		if state == State.RUNNING:
			banner.emit("A siphon latched onto the tanker!", Art.NEON_MAGENTA))
	siphon.knocked_off.connect(func() -> void:
		if state == State.RUNNING:
			banner.emit("Knocked it off!", Art.NEON_CYAN))
	siphons.append(siphon)


func latched_siphons() -> int:
	var n := 0
	for s in siphons:
		if s.is_alive() and s.state == SiphonRaider.State.LATCHED:
			n += 1
	return n


func _compute_rewards() -> void:
	var h := tanker.health_fraction()
	stars = 1
	if h > STAR_2_HEALTH:
		stars = 2
	if h > STAR_3_HEALTH:
		stars = 3
	xmr_bonus = FEE_BASE + int(round(FEE_PER_HEALTH * h))


# --- HUD ----------------------------------------------------------------------

func hud_markers() -> Array[Dictionary]:
	var markers: Array[Dictionary] = []
	for s in siphons:
		if s.is_alive():
			var c := Art.NEON_MAGENTA if s.state == SiphonRaider.State.LATCHED else Art.RUSTBORN_RED
			markers.append({"t": s.progress / track.length, "color": c, "r": 5.0, "ring": false})
	markers.append({"t": tanker.progress / track.length, "color": WATER if tanker.is_alive() else Color(0.3, 0.3, 0.3), "r": 9.0, "ring": true})
	return markers


func hud_info() -> String:
	return "Static Mile in %d m   ·   tanker %d%%" % [int(maxf(track.length - tanker.progress, 0.0)), int(round(tanker.health_fraction() * 100.0))]


func hud_health_bar() -> Dictionary:
	return {"label": "TANKER", "value": tanker.health_fraction(), "color": WATER}


func hud_warning() -> String:
	var n := latched_siphons()
	if n > 0:
		return "SIPHON ON THE TANKER - RAM IT OFF!" if n == 1 else "%d SIPHONS ON THE TANKER - RAM THEM OFF!" % n
	match tanker.waiting_for:
		"behind":
			return "THE TANKER IS WAITING - CATCH UP!"
		"ahead":
			return "TOO FAR AHEAD - STAY WITH THE TANKER!"
	return ""


func star_rules() -> String:
	return "1 star: tanker arrives  ·  2: above %d%%  ·  3: above %d%%" % [int(STAR_2_HEALTH * 100), int(STAR_3_HEALTH * 100)]


func result_stats() -> String:
	var line := "Tanker %d%%     Time %s     %s" % [int(round(tanker.health_fraction() * 100.0)), MissionHud.format_time(elapsed), scrap_text()]
	if state == State.WON:
		line += "     Fee +%d XMR" % xmr_bonus
	return line


# --- Building the level -----------------------------------------------------

func _build_track() -> void:
	var points := PackedVector3Array([
		# Salt flats
		Vector3(0, 0, 0), Vector3(0, 0, -250), Vector3(40, 0, -450), Vector3(40, 0, -600),
		# Dune pass
		Vector3(-20, 0, -750), Vector3(-80, 0, -880), Vector3(-40, 0, -1020), Vector3(30, 0, -1120),
		# Old corporate causeway into Static Mile
		Vector3(60, 0, -1300), Vector3(60, 0, -1500), Vector3(40, 0, -1650),
	])
	var sections: Array[Dictionary] = [
		{"name": "salt_flats", "until": 3, "wall_height": 0.8,
			"wall_color": Color("e3dccb"), "road_color": Color("cfc6b0"), "surface": "salt"},
		{"name": "dune_pass", "until": 7, "wall_height": 6.0,
			"wall_color": Art.SAND.darkened(0.1), "road_color": Art.SAND.darkened(0.2)},
		{"name": "causeway", "until": 10, "wall_height": 1.3,
			"wall_color": Color("6f6a73"), "road_color": Color("2f2a33"), "stripes": true},
	]
	track = Track.new()
	track.name = "Track"
	add_child(track)
	track.setup(points, sections, [])


func _decorate() -> void:
	var salt := Art.mat(Color("eee8d8"), 1.0)
	var sand := Art.mat(Art.SAND.darkened(0.05), 1.0)
	var dark := Art.mat(Art.OIL, 0.6, 0.4)
	var s := 25.0
	while s < track.length - 40.0:
		var section := track.section_at(s)
		var side := -1.0 if _rng.randf() < 0.5 else 1.0
		var pos := track.beside(s, side, _rng.randf_range(4.0, 16.0))
		match section["name"]:
			"salt_flats":
				var r := _rng.randf_range(0.8, 2.2)
				Art.lumpy_sphere(self, r, r * 2.6, pos + Vector3.UP * r * 0.6, salt)   # salt pillars
			"dune_pass":
				var r := _rng.randf_range(6.0, 12.0)
				Art.lumpy_sphere(self, r, r * 0.9, pos + track.right_at(s) * side * r * 0.6, sand)   # dunes
			_:
				_neon_post(pos, dark)
		s += _rng.randf_range(22.0, 40.0)
	_start_line()


## A corporate lamp post with a thin neon strip (cyan or magenta).
func _neon_post(pos: Vector3, dark: Material) -> void:
	Art.box(self, Vector3(0.5, 7.0, 0.5), pos + Vector3(0, 3.5, 0), dark)
	var color := Art.NEON_CYAN if _rng.randf() < 0.5 else Art.NEON_MAGENTA
	Art.box(self, Vector3(0.15, 4.0, 0.15), pos + Vector3(0.3, 4.0, 0), Art.neon(color, 2.5))


## Static Mile: neon towers either side of a chrome gate.
func _build_gate() -> void:
	var gate := StaticBody3D.new()
	gate.name = "StaticMileGate"
	add_child(gate)
	gate.global_transform = track.transform_at(track.length, 0.0, 0.0)
	var chrome := Art.mat(Color("3a3542"), 0.3, 0.8)
	var wall_size := Vector3(Track.WIDTH + 40.0, 10.0, 3.0)
	Art.box(gate, wall_size, Vector3(0, 5, -2), chrome)
	Art.box(gate, Vector3(12.0, 0.4, 0.4), Vector3(0, 9.5, -0.4), Art.neon(Art.NEON_CYAN, 3.0))
	for x: float in [-18.0, 18.0]:
		Art.box(gate, Vector3(7.0, 34.0, 7.0), Vector3(x, 17, -4), chrome)
		var color := Art.NEON_MAGENTA if x < 0.0 else Art.NEON_CYAN
		for y: float in [8.0, 16.0, 24.0, 32.0]:
			Art.box(gate, Vector3(7.2, 0.3, 7.2), Vector3(x, y, -4), Art.neon(color, 2.5))
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = wall_size
	shape.shape = box
	shape.position = Vector3(0, 5, -2)
	gate.add_child(shape)

class_name MissionGlassRoad
extends Mission
## Zone 2, "The Glass Road" (docs/zone2.md): from Holdfast Dam across a plain
## of fused sand to Lumen Vault, the Neon Remnant's sealed bunker. All of it is
## "company property": relay pylons along the road wake up as you pass and
## launch swarms of wasps (small Ghost Drones) that circle you beside and behind,
## where the auto-gun can't reach, and dive in for zaps. Tests the special
## weapon: one steam blast clears a swarm, rockets break the pylons. Big Ghost
## Drones drop charges, and sheets of glass take the grip away.
## Win: reach Lumen Vault. Lose: wrecked. Fixed difficulty (no Heat yet).
## Stars by time: ★ through · ★★ under STAR_2_TIME · ★★★ under STAR_3_TIME.

const ARRIVE_MARGIN := 25.0
const STAR_2_TIME := 61.0
const STAR_3_TIME := 57.0
## XMR: every win, plus the stars, plus each pylon broken; the first win
## (Lumen Vault's favour) pays extra.
const BONUS_XMR := 120
const STAR_XMR := {2: 40, 3: 80}
const PYLON_XMR := 15
const FAVOUR_XMR := 200
const HEALTH := {"wasp": 30.0, "pylon": 65.0, "drone": 60.0}
const SCRAP := {"wasp": 3, "pylon": 12, "drone": 8}
const WASP_GUN_DAMAGE_FACTOR := 0.5
const PYLON_GUN_DAMAGE_FACTOR := 0.25
const DRONE_GUN_DAMAGE_FACTOR := 0.6
## At most this many wasps in the air at once (all pylons together).
const MAX_WASPS := 14
## Big Ghost Drone waves: player progress in metres, and how many.
const DRONE_WAVES := [[450.0, 2], [1150.0, 2], [1800.0, 3]]
const NEON := Color(0.2, 0.95, 1.0)
const MAGENTA := Art.NEON_MAGENTA

var pylons: Array[RelayPylon] = []
var wasps: Array[SwarmDrone] = []
var drones: Array[GhostDrone] = []
var glass: Array[GlassSheet] = []
var pylons_broken: int = 0
var on_glass: bool = false
## The first win is Lumen Vault's favour (decided when the road starts).
var favour_run: bool = false

var _next_wave: int = 0


func _init() -> void:
	zone2 = true   # zone 2 Heat (starts with the Boilerback)


func _build_level() -> void:
	favour_run = not GameState.favours.has("lumen_vault")
	_build_track()
	World.add_ground(self, Vector3(10, 0, -1200), 3200.0)
	_glass_sky()
	_decorate()
	_build_glass()
	build_lumen_vault(self, track)
	music = "storm"


func _go_text() -> String:
	return "GO! Cross the Glass Road to Lumen Vault!"


func _set_running(running: bool) -> void:
	super(running)
	for p in pylons:
		p.active = running
	for w in wasps:
		w.active = running
	for d in drones:
		d.active = running


func _update_running(_delta: float) -> void:
	var s := player_progress()
	_update_glass(s)
	_drone_waves(s)
	wasps = wasps.filter(func(w: SwarmDrone) -> bool: return is_instance_valid(w) and w.is_alive())
	if s >= track.length - ARRIVE_MARGIN:
		_finish(true, "You crossed the Glass Road. Lumen Vault opens its doors a crack.")


## Glass sheets take the grip away (like an oil slick).
func _update_glass(s: float) -> void:
	on_glass = false
	var pos := car.model.global_position
	for g in glass:
		if absf(track.closest_offset(g.global_position) - s) > 14.0:
			continue
		if g.contains(pos):
			on_glass = true
			car.oil_timer = maxf(car.oil_timer, GlassSheet.SLIDE_TIME)
			return


func _on_pylon_launch(pylon: RelayPylon, count: int) -> void:
	var first := pylon.swarm.is_empty()
	for i in count:
		if wasps.size() >= MAX_WASPS + 2 * pace():
			break
		var w := SwarmDrone.new()
		w.car = car
		w.max_health = HEALTH["wasp"]
		w.scrap_value = SCRAP["wasp"]
		w.gun_damage_factor = WASP_GUN_DAMAGE_FACTOR
		w.position = pylon.global_position + Vector3(randf_range(-1.5, 1.5), 5.0, randf_range(-1.5, 1.5))
		_add_enemy(w)
		w.active = state == State.RUNNING
		wasps.append(w)
		pylon.swarm.append(w)
	if first:
		banner.emit("A relay pylon wakes up: wasps!", Color(1.0, 0.35, 0.3))


func _drone_waves(s: float) -> void:
	if _next_wave >= DRONE_WAVES.size() or s < float(DRONE_WAVES[_next_wave][0]):
		return
	var count := int(DRONE_WAVES[_next_wave][1])
	_next_wave += 1
	for i in count:
		var drone := GhostDrone.new()
		drone.track = track
		drone.car = car
		drone.progress = s - 50.0 - i * 10.0
		drone.lane = -6.0 if i % 2 == 0 else 6.0
		drone.max_health = HEALTH["drone"]
		drone.scrap_value = SCRAP["drone"]
		drone.gun_damage_factor = DRONE_GUN_DAMAGE_FACTOR
		drone.active = true
		_add_enemy(drone)
		drones.append(drone)
	banner.emit("Ghost Drones! Watch for the red rings!", Color(1.0, 0.35, 0.3))


func _enemy_destroyed(enemy: Enemy) -> void:
	if enemy is RelayPylon:
		pylons_broken += 1
		banner.emit("Pylon down! (%d / %d)" % [pylons_broken, pylons.size()], NEON)
		# Its wasps lose the signal and fall out of the sky.
		for w in (enemy as RelayPylon).swarm:
			if is_instance_valid(w) and w.is_alive():
				w.take_hit(1000.0, w.global_position)


func _compute_rewards() -> void:
	stars = 1
	if elapsed < STAR_2_TIME:
		stars = 2
	if elapsed < STAR_3_TIME:
		stars = 3
	xmr_bonus = BONUS_XMR + int(STAR_XMR.get(stars, 0)) + PYLON_XMR * pylons_broken + (FAVOUR_XMR if favour_run else 0)


func wasps_near() -> int:
	var n := 0
	for w in wasps:
		if is_instance_valid(w) and w.is_alive() and w.global_position.distance_to(car.model.global_position) < 25.0:
			n += 1
	return n


# --- HUD ----------------------------------------------------------------------

func hud_markers() -> Array[Dictionary]:
	var markers: Array[Dictionary] = []
	for p in pylons:
		markers.append({"t": clampf(p.progress / track.length, 0.0, 1.0), "color": Color(1.0, 0.2, 0.15) if p.is_alive() else Color(0.35, 0.35, 0.35), "r": 6.0, "ring": true})
	for d in drones:
		if d.is_alive():
			markers.append({"t": clampf(d.progress / track.length, 0.0, 1.0), "color": Color(0.95, 0.9, 0.8), "r": 5.0, "ring": false})
	return markers


func hud_info() -> String:
	return "Lumen Vault in %d m   ·   pylons broken %d / %d" % [int(maxf(track.length - player_progress(), 0.0)), pylons_broken, pylons.size()]


func hud_timer_text() -> String:
	return MissionHud.format_time(elapsed) + "   (2 stars: under %s · 3: under %s)" % [MissionHud.format_time(STAR_2_TIME), MissionHud.format_time(STAR_3_TIME)] + heat_text()


func hud_alert() -> String:
	if state == State.RUNNING and wasps_near() >= 4:
		return "SWARM! %s!" % ("ROCKET THE PYLON" if car.weapons.special_kind == "rockets" else "STEAM BLAST")
	return ""


func hud_warning() -> String:
	if on_glass:
		return "GLASS! NO GRIP"
	for w in wasps:
		if is_instance_valid(w) and w.is_alive() and w.mode == SwarmDrone.Mode.WARN:
			return "A WASP IS DIVING!"
	return ""


func star_rules() -> String:
	return "1 star: reach Lumen Vault  ·  2: under %s  ·  3: under %s" % [MissionHud.format_time(STAR_2_TIME), MissionHud.format_time(STAR_3_TIME)] + heat_text()


# --- Building the level -----------------------------------------------------

func _build_track() -> void:
	track = Track.new()
	track.name = "Track"
	add_child(track)
	track.setup(_track_points(), _track_sections(), [])


func _track_points() -> PackedVector3Array:
	return PackedVector3Array([
		# The company fence: where the Glass Road starts
		Vector3(0, 0, 0), Vector3(0, 0, -200),
		# The glass plain, wide open
		Vector3(40, 0, -400), Vector3(40, 0, -600), Vector3(-10, 0, -800), Vector3(-10, 0, -1000),
		# The relay field: pylons close together
		Vector3(30, 0, -1200), Vector3(60, 0, -1400), Vector3(30, 0, -1600), Vector3(-10, 0, -1800), Vector3(-10, 0, -2000),
		# Up to the Vault: chrome ruins
		Vector3(20, 0, -2200), Vector3(20, 0, -2420),
	])


func _track_sections() -> Array[Dictionary]:
	return [
		{"name": "fence", "until": 1, "wall_height": 1.6,
			"wall_color": Color("9a9a96"), "road_color": Color("b8ab90")},
		{"name": "glass_plain", "until": 5, "wall_height": 0.6, "width": 30.0,
			"wall_color": Color("9fb0b3"), "road_color": Color("b3a88e"), "surface": "glass"},
		{"name": "relay_field", "until": 10, "wall_height": 0.6, "width": 30.0,
			"wall_color": Color("94a5a8"), "road_color": Color("aca287"), "surface": "glass"},
		{"name": "vault", "until": 12, "wall_height": 4.0,
			"wall_color": Color("6a6e74"), "road_color": Color("5c5f64"), "stripes": true},
	]


## Fused sand: pale and glassy under a hard white sky.
func _glass_sky() -> void:
	horizon.style = "spires"
	World.set_ground(self, Color("8c836e"), "glass", 0.8)
	World.set_sky_colors(environment.sky.sky_material, Color("7f95a0"), Color("c9c4b4"), Art.SAND.darkened(0.3))
	environment.fog_light_color = Color("b9b6aa")
	environment.fog_density = 0.0045


func _decorate() -> void:
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.65, 0.82, 0.86, 0.75)
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.metallic = 0.5
	glass_mat.roughness = 0.05
	var post := Art.mat(Color("8a8a86"), 0.6, 0.5)
	var chrome := Art.mat(Color("b4b8bc"), 0.15, 0.9)
	var s := 20.0
	while s < track.length - 60.0:
		var section := track.section_at(s)
		var side := -1.0 if _rng.randf() < 0.5 else 1.0
		var pos := track.beside(s, side, _rng.randf_range(3.0, 20.0))
		match section["name"]:
			"fence":
				# The company fence and its signs.
				for sd: float in [-1.0, 1.0]:
					var p := track.beside(s, sd, 2.0)
					Art.box(self, Vector3(0.2, 3.0, 0.2), p + Vector3(0, 1.5, 0), post)
				if _rng.randf() < 0.5:
					_sign(track.beside(s, side, 3.0) + Vector3(0, 2.4, 0), s)
			"glass_plain", "relay_field":
				# Glass spires where lightning (or something) hit the sand.
				var h := _rng.randf_range(2.0, 7.0)
				var spire := Art.cone(self, _rng.randf_range(0.6, 1.4), h, pos + Vector3(0, h * 0.5, 0), glass_mat)
				spire.rotation = Vector3(_rng.randf_range(-0.2, 0.2), 0, _rng.randf_range(-0.2, 0.2))
				if _rng.randf() < 0.12:
					_sign(track.beside(s, side, 2.5) + Vector3(0, 2.0, 0), s)
			_:
				# Chrome ruins: broken company towers.
				var h := _rng.randf_range(10.0, 26.0)
				var tower := Art.box(self, Vector3(6, h, 6), pos + Vector3(0, h * 0.5, 0), chrome)
				tower.rotation.y = _rng.randf() * TAU
				Art.box(self, Vector3(6.2, 0.4, 6.2), pos + Vector3(0, h * 0.6, 0), Art.neon(NEON if _rng.randf() < 0.5 else MAGENTA, 1.5)).rotation.y = tower.rotation.y
		s += _rng.randf_range(18.0, 32.0)
	_start_line()


func _sign(at: Vector3, s: float) -> void:
	var board := Node3D.new()
	add_child(board)
	board.global_position = at
	board.look_at(at - track.forward_at(s), Vector3.UP)
	Art.box(board, Vector3(3.2, 1.2, 0.1), Vector3.ZERO, Art.mat(Color("d8d4c8"), 0.7))
	var text := Label3D.new()
	text.text = "COMPANY PROPERTY\nNO TRESPASSING"
	text.font_size = 40
	text.pixel_size = 0.01
	text.modulate = Color(0.75, 0.1, 0.08)
	text.position = Vector3(0, 0, 0.07)
	board.add_child(text)


## Glass sheets on the plain, and the relay pylons along the road.
func _build_glass() -> void:
	for idx: int in [1, 2]:
		var section := track.sections[idx]
		var s := float(section["start"]) + 60.0
		while s < float(section["end"]) - 40.0:
			var sheet := GlassSheet.new()
			sheet.half_length = _rng.randf_range(6.0, 10.0)
			sheet.half_width = _rng.randf_range(4.0, 6.5)
			add_child(sheet)
			sheet.global_transform = track.transform_at(s, _rng.randf_range(-8.0, 8.0), 0.0)
			glass.append(sheet)
			s += _rng.randf_range(80.0, 130.0)
	# Pylons: sparse on the plain, close together in the relay field.
	var ps := float(track.sections[1]["start"]) + 120.0
	var side := 1.0
	while ps < float(track.sections[2]["end"]) - 40.0:
		var p := RelayPylon.new()
		p.track = track
		p.progress = ps
		p.max_health = HEALTH["pylon"]
		p.scrap_value = SCRAP["pylon"]
		p.gun_damage_factor = PYLON_GUN_DAMAGE_FACTOR
		p.swarm_size = RelayPylon.SWARM + TradeData.PACE_SWARM * pace()
		p.transform = track.transform_at(ps, side * (track.width_at(ps) * 0.5 - 2.0), RelayPylon.MID_HEIGHT)
		pylons.append(p)
		side = -side
		var in_field := ps > float(track.sections[2]["start"])
		ps += _rng.randf_range(160.0, 200.0) if in_field else _rng.randf_range(260.0, 320.0)


## Lumen Vault: a sealed bunker in a hill of fused sand: a huge door with neon
## edges, a holo-screen of the board above it, cooling towers breathing blue.
## At the end of `track` (Chrome Scar's way back ends here too), or behind
## its start (`at_start`: the Glass Road's way back starts at the door).
static func build_lumen_vault(parent: Node3D, track: Track, at_start: bool = false) -> void:
	var vault := StaticBody3D.new()
	vault.name = "LumenVault"
	parent.add_child(vault)
	vault.global_transform = track.transform_at(track.length, 0.0, 0.0)
	if at_start:
		var t := track.transform_at(0.0, 0.0, 0.0)
		vault.global_transform = Transform3D(t.basis.rotated(Vector3.UP, PI), t.origin)
	var concrete := Art.mat(Color("6e7176"), 0.9)
	var wall_size := Vector3(Track.WIDTH + 150.0, 30.0, 10.0)
	Art.box(vault, wall_size, Vector3(0, 15, -7), concrete)
	Art.lumpy_sphere(vault, 60.0, 30.0, Vector3(0, 0, -40), Art.mat(Color("c9c0a8"), 0.5))   # the hill
	Art.box(vault, Vector3(Track.WIDTH, 14.0, 0.8), Vector3(0, 7, -1.8), Art.mat(Color("3a3d42"), 0.3, 0.8))   # the door
	for x: float in [-Track.WIDTH * 0.5 - 0.6, Track.WIDTH * 0.5 + 0.6]:
		Art.box(vault, Vector3(0.6, 15.0, 0.6), Vector3(x, 7.5, -1.4), Art.neon(MAGENTA, 3.0))
	Art.box(vault, Vector3(Track.WIDTH + 1.8, 0.6, 0.6), Vector3(0, 14.8, -1.4), Art.neon(MAGENTA, 3.0))
	# The holo-screen: the board is in session.
	var holo := StandardMaterial3D.new()
	holo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	holo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	holo.albedo_color = Color(NEON.r, NEON.g, NEON.b, 0.25)
	Art.box(vault, Vector3(16, 7, 0.1), Vector3(0, 21, -1.0), holo)
	var text := Label3D.new()
	text.text = "LUMEN VAULT\nTHE BOARD IS IN SESSION"
	text.font_size = 96
	text.pixel_size = 0.02
	text.modulate = NEON
	text.position = Vector3(0, 21, -0.9)
	vault.add_child(text)
	for x: float in [-40.0, 40.0]:
		Art.cylinder(vault, 5.0, 26.0, Vector3(x, 13, -12), concrete, 12)          # cooling towers
		Art.cylinder(vault, 4.6, 0.4, Vector3(x, 26.2, -12), Art.neon(NEON, 2.0), 12)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = wall_size
	shape.shape = box
	shape.position = Vector3(0, 15, -7)
	vault.add_child(shape)


func _spawn_enemies() -> void:
	for p in pylons:
		p.car = car
		_add_enemy(p)
		p.launch.connect(_on_pylon_launch)

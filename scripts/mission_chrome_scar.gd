class_name MissionChromeScar
extends Mission
## Zone 2, "Chrome Scar" (docs/zone2.md): from Lumen Vault along the old
## corporate road to Rustcradle. A robbery: the Neon Remnant's armoured hauler,
## the Strongbox, carries the Vault's coolant out to the Remnant checkpoint.
## Shoot off its four chrome locks before it gets there and the strongbox is
## yours. Tests the auto-gun: the locks shrug off steam and rockets
## (LOCK_SPECIAL_FACTOR), Sentinel escort cars hold station ahead of you and
## shoot back, and the hull discharges if you hug it.
## Win: crack the strongbox, then reach Rustcradle. Lose: wrecked, or the
## strongbox reaches the checkpoint (or you reach Rustcradle without it).
## Fixed difficulty (zone 2 Heat starts with the new car).
## Stars by how fast you crack it: ★ win · ★★ under STAR_2_TIME · ★★★ under STAR_3_TIME.

const BOX_SPEED := 32.0
const BOX_HEAD_START := 60.0
const ARRIVE_MARGIN := 25.0
## The Remnant checkpoint: this far before Rustcradle.
const CHECKPOINT_BEFORE_END := 600.0
const STAR_2_TIME := 42.0
const STAR_3_TIME := 35.0
## XMR: every win, plus the stars, plus the loot; the first arrival in
## Rustcradle (its favour, if the Slag Run hasn't done it) pays extra.
const BONUS_XMR := 120
const STAR_XMR := {2: 40, 3: 80}
const LOOT_XMR := 100
const FAVOUR_XMR := 200
## Coolant crates from the strongbox, as many as fit.
const LOOT_CRATES := 2
const LOOT_GOOD := "coolant"
const HEALTH := {"lock": 360.0, "sentinel": 80.0}
const SCRAP := {"lock": 15, "sentinel": 12}
const LOCK_SPECIAL_FACTOR := 0.25
const SENTINEL_GUN_DAMAGE_FACTOR := 0.8
const SENTINEL_BOLT_DAMAGE := 3.0
const MAX_SENTINELS := 3
## While the strongbox is sealed, SENTINEL_WAVE more Sentinels come up from
## behind every SENTINEL_EVERY seconds (the first at FIRST_WAVE), up to MAX_SENTINELS.
const FIRST_WAVE := 8.0
const SENTINEL_EVERY := 10.0
const SENTINEL_WAVE := 2
## Where the locks sit on the hauler (its local space) and which way they face.
const LOCK_PLACES := [
	[Vector3(-1.0, 0.5, 6.95), Vector3.BACK], [Vector3(1.0, 0.5, 6.95), Vector3.BACK],
	[Vector3(-2.35, 0.9, 1.5), Vector3.LEFT], [Vector3(2.35, 0.9, 1.5), Vector3.RIGHT],
]
const NEON := Color(0.2, 0.95, 1.0)
const MAGENTA := Art.NEON_MAGENTA

var strongbox: Strongbox
var locks: Array[ChromeLock] = []
var sentinels: Array[Sentinel] = []
var checkpoint: float = 0.0
var cracked_at: float = -1.0
var loot_crates: int = 0
## The first win is Rustcradle's favour, if the Slag Run hasn't done it.
var favour_run: bool = false

var _next_wave: float = FIRST_WAVE
var _wrecks: Array[Obstacle] = []


func _init() -> void:
	zone2 = true   # zone 2 Heat (starts with the Boilerback)


func _build_level() -> void:
	favour_run = not GameState.favours.has("rustcradle")
	_build_track()
	checkpoint = track.length - CHECKPOINT_BEFORE_END
	World.add_ground(self, Vector3(0, 0, -1250), 3300.0)
	_dusk_sky()
	_decorate()
	_build_checkpoint()
	MissionSlagRun.build_rustcradle_gate(self, track, _rng)
	music = "convoy"


func _go_text() -> String:
	return "GO! Crack the strongbox before the checkpoint!"


func _set_running(running: bool) -> void:
	super(running)
	if strongbox:
		strongbox.active = running
	for s in sentinels:
		s.active = running


func _update_running(_delta: float) -> void:
	var s := player_progress()
	_sentinel_waves(s)
	sentinels = sentinels.filter(func(e: Sentinel) -> bool: return is_instance_valid(e) and (e.is_alive() or e.progress > s - 80.0))
	if not strongbox.is_cracked and strongbox.progress >= checkpoint:
		_finish(false, "The strongbox reached the Remnant checkpoint. The chrome stays with the board.")
		return
	if s >= track.length - ARRIVE_MARGIN:
		if strongbox.is_cracked:
			_finish(true, "You rolled into Rustcradle with the Remnant's coolant. The clans cheer the chrome.")
		else:
			_finish(false, "You reached Rustcradle empty-handed: the strongbox got away.")


func _sentinel_waves(s: float) -> void:
	if strongbox.is_cracked or elapsed < _next_wave:
		return
	_next_wave += SENTINEL_EVERY
	var added := 0
	for i in SENTINEL_WAVE:
		if _alive_sentinels() >= MAX_SENTINELS:
			break
		_add_sentinel(s - 50.0 - i * 12.0, -7.0 if i % 2 == 0 else 7.0)
		added += 1
	if added > 0:
		banner.emit("Remnant Sentinels coming up behind!", Color(1.0, 0.35, 0.3))


func _add_sentinel(progress: float, lane: float) -> Sentinel:
	var e := Sentinel.new()
	e.track = track
	e.car = car
	e.progress = progress
	e.lane = lane
	e.slot_ahead = _rng.randf_range(14.0, 30.0)
	e.slot_lane = signf(lane) * _rng.randf_range(4.0, 8.0)
	e.bolt_damage = SENTINEL_BOLT_DAMAGE
	e.max_health = HEALTH["sentinel"]
	e.scrap_value = SCRAP["sentinel"]
	e.gun_damage_factor = SENTINEL_GUN_DAMAGE_FACTOR
	e.active = state == State.RUNNING
	_add_enemy(e)
	sentinels.append(e)
	return e


func _alive_sentinels() -> int:
	var n := 0
	for e in sentinels:
		if is_instance_valid(e) and e.is_alive():
			n += 1
	return n


func _enemy_destroyed(enemy: Enemy) -> void:
	if enemy is ChromeLock and not strongbox.is_cracked:
		banner.emit("Lock off! (%d / %d)" % [locks.size() - strongbox.locks_left(), locks.size()], MAGENTA)


func _on_cracked() -> void:
	cracked_at = elapsed
	var free := GameState.cargo_slots
	for good in trade_cargo:
		free -= int(trade_cargo[good])
	loot_crates = clampi(free, 0, LOOT_CRATES)
	if loot_crates > 0:
		trade_cargo[LOOT_GOOD] = int(trade_cargo.get(LOOT_GOOD, 0)) + loot_crates
		var total := 0
		for good in trade_cargo:
			total += int(trade_cargo[good])
		car.set_crates(total)
	var text := "Strongbox cracked! +%d XMR" % LOOT_XMR
	if loot_crates > 0:
		text += " and %d crate%s of coolant" % [loot_crates, "s" if loot_crates > 1 else ""]
	banner.emit(text + ". On to Rustcradle!", Art.BRASS)


func _compute_rewards() -> void:
	stars = 1
	if cracked_at >= 0.0 and cracked_at < STAR_2_TIME:
		stars = 2
	if cracked_at >= 0.0 and cracked_at < STAR_3_TIME:
		stars = 3
	xmr_bonus = BONUS_XMR + int(STAR_XMR.get(stars, 0)) + LOOT_XMR + (FAVOUR_XMR if favour_run else 0)


## How far the strongbox is from the checkpoint (m).
func box_to_checkpoint() -> float:
	return checkpoint - strongbox.progress


# --- HUD ----------------------------------------------------------------------

func hud_markers() -> Array[Dictionary]:
	var markers: Array[Dictionary] = []
	markers.append({"t": clampf(checkpoint / track.length, 0.0, 1.0), "color": MAGENTA, "r": 7.0, "ring": true})
	markers.append({"t": clampf(strongbox.progress / track.length, 0.0, 1.0), "color": Art.BRASS if strongbox.is_cracked else MAGENTA, "r": 7.0, "ring": false})
	for e in sentinels:
		if is_instance_valid(e) and e.is_alive():
			markers.append({"t": clampf(e.progress / track.length, 0.0, 1.0), "color": NEON, "r": 4.0, "ring": false})
	return markers


func hud_info() -> String:
	if strongbox.is_cracked:
		return "Strongbox cracked at %s   ·   Rustcradle in %d m" % [MissionHud.format_time(cracked_at), int(maxf(track.length - player_progress(), 0.0))]
	return "Strongbox %d m ahead   ·   checkpoint in %d m" % [int(strongbox.progress - player_progress()), int(maxf(box_to_checkpoint(), 0.0))]


func hud_timer_text() -> String:
	return MissionHud.format_time(elapsed) + "   (crack it: 2 stars under %s · 3: under %s)" % [MissionHud.format_time(STAR_2_TIME), MissionHud.format_time(STAR_3_TIME)] + heat_text()


func hud_health_bar() -> Dictionary:
	if strongbox == null or strongbox.is_cracked:
		return {}
	return {"label": "STRONGBOX LOCKS %d / %d" % [strongbox.locks_left(), locks.size()], "value": float(strongbox.locks_left()) / float(locks.size()), "color": MAGENTA}


func hud_alert() -> String:
	if state == State.RUNNING and not strongbox.is_cracked and box_to_checkpoint() < 300.0:
		return "CRACK IT BEFORE THE CHECKPOINT!"
	return ""


func hud_warning() -> String:
	if strongbox.arc_warning():
		return "HULL CHARGING! BACK OFF!"
	for e in sentinels:
		if is_instance_valid(e) and e.is_alive() and e.is_winding_up():
			return "SENTINEL FIRING!"
	return ""


func star_rules() -> String:
	return "1 star: crack the strongbox and reach Rustcradle  ·  2: cracked under %s  ·  3: under %s" % [MissionHud.format_time(STAR_2_TIME), MissionHud.format_time(STAR_3_TIME)] + heat_text()


# --- Building the level -----------------------------------------------------

func _build_track() -> void:
	track = Track.new()
	track.name = "Track"
	add_child(track)
	track.setup(_track_points(), _track_sections(), [])


func _track_points() -> PackedVector3Array:
	return PackedVector3Array([
		# Out of Lumen Vault: the custody road
		Vector3(0, 0, 0), Vector3(0, 0, -200),
		# The corporate road: wide, sweeping, lit
		Vector3(30, 0, -400), Vector3(70, 0, -600), Vector3(50, 0, -800), Vector3(0, 0, -1000),
		# The Scar: the highway torn open, wrecks on the road
		Vector3(-40, 0, -1180), Vector3(-50, 0, -1360), Vector3(-10, 0, -1540), Vector3(30, 0, -1720),
		# The checkpoint stretch
		Vector3(30, 0, -1900), Vector3(10, 0, -2080), Vector3(0, 0, -2240),
		# The run in to Rustcradle
		Vector3(0, 0, -2400), Vector3(0, 0, -2520),
	])


func _track_sections() -> Array[Dictionary]:
	return [
		{"name": "custody", "until": 1, "wall_height": 3.0,
			"wall_color": Color("8a8e94"), "road_color": Color("4a4c50"), "stripes": true},
		{"name": "corporate", "until": 5, "wall_height": 1.0, "width": 28.0,
			"wall_color": Color("9aa0a6"), "road_color": Color("45474b"), "stripes": true},
		{"name": "scar", "until": 9, "wall_height": 0.8, "width": 28.0,
			"wall_color": Color("5a5552"), "road_color": Color("3e3b39"), "surface": "asphalt"},
		{"name": "checkpoint", "until": 12, "wall_height": 3.5,
			"wall_color": Color("7e8288"), "road_color": Color("47484c"), "stripes": true},
		{"name": "camp_run", "until": 14, "wall_height": 3.5,
			"wall_color": Color("7a5a3e"), "road_color": Color("6a5a48")},
	]


## Dusk over the old corporate road: a violet sky, a copper horizon.
func _dusk_sky() -> void:
	horizon.style = "ruins"
	World.set_ground(self, Color("3e3836"), "rubble")
	World.set_sky_colors(environment.sky.sky_material, Color("262a4a"), Color("9a6a74"), Color("2a2628"))
	environment.fog_light_color = Color("5e5068")
	environment.fog_density = 0.0035
	environment.ambient_light_energy = 0.7
	World.grade(environment, true)


func _decorate() -> void:
	var chrome := Art.mat(Strongbox.CHROME, 0.3, 0.45)
	var dark := Art.mat(Color("2c2c30"), 0.7, 0.4)
	var scorch := Art.mat(Color("1e1a18"), 1.0)
	var lamp := Art.neon(NEON, 2.5)
	var s := 20.0
	while s < track.length - 40.0:
		var section := track.section_at(s)
		var side := -1.0 if _rng.randf() < 0.5 else 1.0
		var pos := track.beside(s, side, _rng.randf_range(4.0, 18.0))
		match section["name"]:
			"custody", "corporate":
				# Chrome lamp posts on both sides; now and then a board billboard.
				for sd: float in [-1.0, 1.0]:
					var p := track.beside(s, sd, 1.5)
					Art.cylinder(self, 0.15, 7.0, p + Vector3(0, 3.5, 0), chrome, 6)
					Art.box(self, Vector3(0.5, 0.25, 0.5), p + Vector3(0, 7.1, 0), lamp)
				if _rng.randf() < 0.2:
					_billboard(track.beside(s, side, 10.0), s)
			"scar":
				# The scar itself: a scorched trench beside the road, burnt chrome shells.
				var t := Art.box(self, Vector3(_rng.randf_range(6, 12), 0.05, _rng.randf_range(18, 30)), pos + Vector3(0, 0.03, 0), scorch)
				t.rotation.y = _rng.randf_range(-0.4, 0.4)
				t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if _rng.randf() < 0.5:
					var shell := Art.box(self, Vector3(2.4, 1.0, 4.4), track.beside(s, -side, _rng.randf_range(3.0, 12.0)) + Vector3(0, 0.5, 0), dark)
					shell.rotation = Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf() * TAU, _rng.randf_range(-0.5, 0.5))
				if _rng.randf() < 0.25:
					# A fallen overpass pillar.
					var h := _rng.randf_range(8.0, 14.0)
					var pillar := Art.box(self, Vector3(3, h, 3), pos + Vector3(0, h * 0.5, 0), Art.mat(Color("8a8680"), 0.9))
					pillar.rotation.z = _rng.randf_range(-0.5, 0.5)
			"checkpoint":
				# Remnant blast walls with neon trim.
				var wall := Art.box(self, Vector3(1.2, 5.0, 9.0), pos + Vector3(0, 2.5, 0), chrome)
				wall.look_at(wall.global_position + track.forward_at(s), Vector3.UP)
				Art.box(self, Vector3(1.3, 0.3, 9.1), pos + Vector3(0, 4.6, 0), Art.neon(MAGENTA, 2.0)).rotation.y = wall.rotation.y
			_:
				# Stacks of wrecked cars: Rustcradle's scrap.
				for k in _rng.randi_range(2, 4):
					var w := Art.box(self, Vector3(2.2, 1.3, 4.2), pos + Vector3(_rng.randf_range(-0.4, 0.4), 0.65 + k * 1.3, 0),
						Art.mat([Art.RUST, Color("d8862a").darkened(0.3), Color("5a5a52"), Art.RUSTBORN_RED][_rng.randi() % 4], 0.9, 0.2))
					w.rotation.y = _rng.randf_range(-0.5, 0.5)
		s += _rng.randf_range(22.0, 34.0)
	_start_line()
	_build_wrecks()


## Wrecks on the road in the Scar: steer round them (hitting one fast hurts).
func _build_wrecks() -> void:
	var section := track.sections[2]
	var s := float(section["start"]) + 60.0
	while s < float(section["end"]) - 40.0:
		var o := Obstacle.new()
		o.kind = "wreck"
		o.lifetime = 100000.0
		add_child(o)
		var side := -1.0 if _rng.randf() < 0.5 else 1.0
		o.global_transform = track.transform_at(s, side * _rng.randf_range(5.0, 10.0), 0.0)
		_wrecks.append(o)
		s += _rng.randf_range(110.0, 170.0)


func _billboard(at: Vector3, s: float) -> void:
	var board := Node3D.new()
	add_child(board)
	board.global_position = at
	board.look_at(at - track.forward_at(s), Vector3.UP)
	Art.box(board, Vector3(0.4, 9.0, 0.4), Vector3(0, 4.5, 0.3), Art.mat(Color("5a5c60"), 0.6, 0.6))
	var holo := StandardMaterial3D.new()
	holo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	holo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	holo.albedo_color = Color(MAGENTA.r, MAGENTA.g, MAGENTA.b, 0.22)
	Art.box(board, Vector3(8.0, 4.0, 0.1), Vector3(0, 9.5, 0), holo)
	var text := Label3D.new()
	text.text = ["LUMEN CUSTODY\nYOUR ASSETS, OUR VAULT", "THE BOARD\nTHANKS YOU", "COOLANT IS\nA PRIVILEGE"][_rng.randi() % 3]
	text.font_size = 64
	text.pixel_size = 0.02
	text.modulate = MAGENTA
	text.position = Vector3(0, 9.5, 0.1)
	board.add_child(text)


## The Remnant checkpoint across the road: two chrome towers and a neon beam.
## Open: the strongbox drives through (and you lose it, uncracked).
func _build_checkpoint() -> void:
	var gate := Node3D.new()
	gate.name = "Checkpoint"
	add_child(gate)
	gate.global_transform = track.transform_at(checkpoint, 0.0, 0.0)
	var chrome := Art.mat(Strongbox.CHROME, 0.3, 0.45)
	var half := track.width_at(checkpoint) * 0.5
	for x: float in [-half - 2.0, half + 2.0]:
		Art.box(gate, Vector3(3.0, 12.0, 3.0), Vector3(x, 6.0, 0), chrome)
		Art.box(gate, Vector3(3.1, 0.4, 3.1), Vector3(x, 11.0, 0), Art.neon(MAGENTA, 3.0))
	Art.box(gate, Vector3(half * 2.0 + 4.0, 0.5, 0.5), Vector3(0, 11.5, 0), Art.neon(MAGENTA, 3.0))
	var text := Label3D.new()
	text.text = "REMNANT CUSTODY CHECKPOINT"
	text.font_size = 96
	text.pixel_size = 0.02
	text.modulate = MAGENTA
	text.position = Vector3(0, 13.0, 0)
	gate.add_child(text)


func _spawn_enemies() -> void:
	for o in _wrecks:
		o.car = car
	strongbox = Strongbox.new()
	strongbox.name = "Strongbox"
	strongbox.track = track
	strongbox.car = car
	strongbox.progress = PLAYER_START + BOX_HEAD_START
	strongbox.speed = BOX_SPEED + TradeData.PACE_BOX * pace()
	add_child(strongbox)
	strongbox.cracked.connect(_on_cracked)
	for place in LOCK_PLACES:
		var lock := ChromeLock.new()
		lock.box = strongbox
		lock.offset = place[0]
		lock.facing = place[1]
		lock.max_health = HEALTH["lock"]
		lock.scrap_value = SCRAP["lock"]
		lock.special_damage_factor = LOCK_SPECIAL_FACTOR
		lock.ram_damage_factor = LOCK_SPECIAL_FACTOR   # chrome: the Boilerback's hub blades barely scratch it
		_add_enemy(lock)
		locks.append(lock)
		strongbox.locks.append(lock)
	# Two Sentinels ride with the strongbox from the start.
	for i in 2:
		_add_sentinel(strongbox.progress - 10.0, -7.0 if i == 0 else 7.0)

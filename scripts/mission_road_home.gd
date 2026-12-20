class_name MissionRoadHome
extends Mission
## "The Road Home" (docs/zone2.md): from Holdfast Dam back to zone 1. Out
## through the dam's sluice road, up the river bank past the refilled Spillway
## (mud, Mudlark bikes), through the gorge under the blown weir and the Sunrise
## Gate, then west along the Iron Mile to Gearjaw's broken back gate, and on to
## Cinder Cross.
## The twist: Warlord Hinge survived Gearjaw. He waits beyond the Sunrise Gate in
## the Tender (HingeRig), Old Mother's coal tender rebuilt as a war rig, and he
## wants her boiler back: it's in your Boilerback. He pulls out behind you as you
## pass, hunts you like the Smelter and harpoons you to reel you in (nitro breaks
## the line). His riders join him on the Iron Mile.
## Win: reach Gearjaw's back gate. Lose: wrecked, or Hinge gets there first (he
## shuts the gate). Wrecking the Tender pays extra; Hinge bails out (he'll be back).
## Only open in the Boilerback (TradeData.MAP_ROADS "needs"). Stars by time.
## Hinge's grudge (GameState.hinge_grudge, TradeData.HINGE_GRUDGE) goes up each
## time you win this road; each level adds one trick: 1 the coal mortar (burning
## coal lobbed onto your line from behind), 2 armour (+ARMOUR_HEALTH) and a
## quicker harpoon, 3 outriders (bikes that ride out with him). Wins pay
## GRUDGE_XMR more per level.

const IRON_MILE_WIDTH := Track.WIDTH * 2.0
## The Tender waits beside the road this far past the Sunrise Gate, and pulls out
## once you're RELEASE_PAST metres past it.
const RIG_WAIT := 30.0
const RIG_WAIT_LANE := -15.0
const RELEASE_PAST := 6.0
const RIG_SPEED := 32.0
## Hinge hunts faster than the Smelter: a Boilerback without nitro gets caught
## slowly, and a hooked one fast.
const HUNT_BONUS := 3.0
const BACK_GATE_BEFORE_END := 40.0
## The finish line, this far past the back gate (for you and for Hinge).
const FINISH_PAST_GATE := 15.0
const STAR_2_TIME := 90.0
const STAR_3_TIME := 82.0
## XMR: every win, plus the stars; the first trip home and wrecking the Tender pay extra.
const BONUS_XMR := 150
const STAR_XMR := {2: 40, 3: 80}
const WRECK_XMR := 200
const FIRST_XMR := 250
const HEALTH := {"rig": 1200.0, "bike": 45.0}
const SCRAP := {"rig": 70, "bike": 8}
const RIG_GUN_DAMAGE_FACTOR := 0.3
const BIKE_GUN_DAMAGE_FACTOR := 0.5
## Bike waves: [player progress in metres, how many]. Mudlarks on the bank;
## Hinge's riders on the Iron Mile (counted from the gate: "mile").
const BIKE_WAVES := [[350.0, 3, false], [1000.0, 3, false], [350.0, 3, true], [1000.0, 4, true]]
const WATER := Color(0.3, 0.38, 0.4)
const HINGE := Color("e0503a")
## Hinge's grudge: the coal mortar (level 1+). From behind, LOB_MIN..LOB_MAX m,
## every LOB_INTERVAL s, aimed where you'll be after LOB_FUSE (orange ring: steer out).
const LOB_MIN := 15.0
const LOB_MAX := 120.0
const LOB_INTERVAL := 5.0
const LOB_FUSE := 1.6
const LOB_RADIUS := 4.0
const LOB_DAMAGE := 12.0
const LOB_WARN_TIME := 1.5
const COAL_GLOW := Color(1.0, 0.4, 0.1)
## Level 2+: the Tender's health times this.
const ARMOUR_HEALTH := 1.25
## Level 3: bikes riding out with him.
const OUTRIDERS := 3
const GRUDGE_XMR := 50
## What Hinge shouts as he pulls out, by grudge level.
const TAUNTS := [
	"HINGE: \"That's my boiler you're wearing, Gearbreaker!\"",
	"HINGE: \"Mk II, Gearbreaker! Got a little something for you in the coal!\"",
	"HINGE: \"New plates, new hook! Mother's coming home today!\"",
	"HINGE: \"Ride, boys! Whoever brings me that boiler keeps the car!\"",
]

var rig: HingeRig
var rig_released: bool = false
var rig_wrecked: bool = false
var gate_s: float = 0.0          ## Where the Sunrise Gate stands.
var back_gate_s: float = 0.0     ## Gearjaw's back gate (the finish).
var bikes: Array[RaiderBike] = []
var mud: Array[MudPatch] = []
var in_mud: bool = false
var hooks: int = 0               ## Times the harpoon hooked you.
var first_trip: bool = false
var grudge: int = 0              ## Hinge's grudge for this run.
var lobs: int = 0

var _lob_timer: float = 2.0
var _lob_warn: float = 0.0

var _next_wave: int = 0


func _init() -> void:
	zone2 = true   # zone 2 Heat (the road needs the Boilerback)


func _build_level() -> void:
	first_trip = int(GameState.best_stars.get("road_home", 0)) == 0
	grudge = GameState.hinge_grudge
	_build_track()
	gate_s = float(track.sections[2]["end"])
	back_gate_s = track.length - BACK_GATE_BEFORE_END
	World.add_ground(self, Vector3(20, 0, -1800), 4400.0, "silt", Color("a89068"))
	_decorate()
	_build_river()
	_build_weir_ruins()
	var dam := track.transform_at(0.0, 0.0, 0.0)
	dam.basis = dam.basis.rotated(Vector3.UP, PI)
	dam.origin -= track.forward_at(0.0) * 12.0
	MissionSpillway.build_holdfast_dam_at(self, dam)   # behind you at the start
	_build_sunrise_gate()
	_build_back_gate()
	music = "convoy"


func _go_text() -> String:
	return "GO! Home to Cinder Cross!"


func _set_running(running: bool) -> void:
	super(running)
	if rig != null:
		rig.active = running and rig_released
	for b in bikes:
		b.active = running


func _update_running(delta: float) -> void:
	var s := player_progress()
	_update_mud(s)
	_bike_waves(s)
	if not rig_released and s >= rig.progress + RELEASE_PAST:
		rig_released = true
		rig.active = true
		rig.current_speed = 24.0
		banner.emit(TAUNTS[clampi(grudge, 0, TAUNTS.size() - 1)], HINGE)
		if grudge >= 3:
			_send_outriders()
	if rig.is_alive():
		rig.home_lane = sin(rig.progress / 110.0) * 8.0
		if rig_released and grudge >= 1:
			_lob_coal(delta, s)
	_lob_warn = maxf(_lob_warn - delta, 0.0)
	if s >= back_gate_s + FINISH_PAST_GATE:
		if rig_wrecked:
			_finish(true, "Through Gearjaw's broken gate and home to Cinder Cross. Hinge is walking.")
		elif not rig_released:
			_finish(true, "Through Gearjaw's broken gate and home to Cinder Cross.")
		else:
			_finish(true, "Home to Cinder Cross ahead of Hinge. He turns back at the gate, swearing.")
	elif rig.is_alive() and rig_released and rig.progress >= back_gate_s + FINISH_PAST_GATE:
		_finish(false, "Hinge reached Gearjaw first and shut the back gate on you.")


## Mud on the bank drags the car back (half as much while the nitro burns).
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
	if _next_wave >= BIKE_WAVES.size():
		return
	var wave: Array = BIKE_WAVES[_next_wave]
	var mile: bool = wave[2]
	var at := float(wave[0]) + (gate_s if mile else 0.0)
	if s < at:
		return
	_next_wave += 1
	var count := int(wave[1]) + TradeData.PACE_BIKES * pace()
	var half := track.width_at(s + 60.0) * 0.5 - 4.0
	for i in count:
		var lane := -half + 2.0 * half * float(i) / maxf(count - 1, 1)
		var bike := _make_bike(s + 60.0 + 6.0 * i, lane, 28.0, HEALTH["bike"], SCRAP["bike"], BIKE_GUN_DAMAGE_FACTOR)
		bike.active = true
		bike.release()
		bikes.append(bike)
	if mile:
		banner.emit("Hinge's riders! Rustborn bikes on the Iron Mile!", Art.RUSTBORN_RED.lightened(0.3))
	else:
		banner.emit("Mudlarks! Scavenger bikes off the river bank!", Art.RUSTBORN_RED.lightened(0.3))


## Grudge 3: his last loyal riders pull out beside the Tender.
func _send_outriders() -> void:
	for i in OUTRIDERS:
		var lane := -14.0 + 14.0 * float(i)
		var bike := _make_bike(rig.progress - 6.0 - 4.0 * i, lane, 30.0, HEALTH["bike"], SCRAP["bike"], BIKE_GUN_DAMAGE_FACTOR)
		bike.active = true
		bike.release()
		bikes.append(bike)


## Grudge 1+: from behind, the Tender's mortar lobs burning coal onto your line.
func _lob_coal(delta: float, s: float) -> void:
	var behind := s - rig.progress
	if behind < LOB_MIN or behind > LOB_MAX:
		return
	_lob_timer -= delta
	if _lob_timer > 0.0:
		return
	_lob_timer = LOB_INTERVAL
	var ahead := s + maxf(car.get_speed(), 15.0) * LOB_FUSE
	if ahead > back_gate_s:
		return
	var half := track.width_at(ahead) * 0.5 - 2.0
	var lane := clampf(track.lane_of(car.model.global_position, s) + randf_range(-1.5, 1.5), -half, half)
	var charge := DroneCharge.new()
	charge.car = car
	charge.fuse = LOB_FUSE
	charge.radius = LOB_RADIUS
	charge.damage = LOB_DAMAGE
	charge.source = "coal"
	charge.ring_color = COAL_GLOW
	add_child(charge)
	charge.arm(track.point_at(ahead) + track.right_at(ahead) * lane, rig.mortar_mouth())
	lobs += 1
	_lob_warn = LOB_WARN_TIME


func _enemy_destroyed(enemy: Enemy) -> void:
	if enemy == rig:
		rig_wrecked = true
		banner.emit("HINGE: \"This isn't over!\" He bails out of the wreck.", HINGE)


func _on_harpoon_hit() -> void:
	hooks += 1
	banner.emit("HOOKED! Burn nitro to break the line!", Art.NEON_MAGENTA)
	if hooks == 1:
		banner.emit("HINGE: \"Come back to Mother!\"", HINGE)


func _on_harpoon_released(broke_free: bool) -> void:
	if broke_free:
		banner.emit("You broke the line!", Art.NEON_CYAN)


func _compute_rewards() -> void:
	stars = 1
	if elapsed < STAR_2_TIME:
		stars = 2
	if elapsed < STAR_3_TIME:
		stars = 3
	xmr_bonus = BONUS_XMR + int(STAR_XMR.get(stars, 0)) + (WRECK_XMR if rig_wrecked else 0) + (FIRST_XMR if first_trip else 0) + GRUDGE_XMR * grudge


## > 0: the Tender is ahead of you.
func rig_lead() -> float:
	return rig.progress - player_progress()


# --- HUD ----------------------------------------------------------------------

func hud_markers() -> Array[Dictionary]:
	var markers: Array[Dictionary] = []
	markers.append({"t": clampf(gate_s / track.length, 0.0, 1.0), "color": Art.BRASS, "r": 6.0, "ring": true})
	markers.append({"t": clampf(rig.progress / track.length, 0.0, 1.0), "color": HINGE if rig.is_alive() else Color(0.35, 0.3, 0.28), "r": 9.0, "ring": true})
	for b in bikes:
		if b.is_alive():
			markers.append({"t": clampf(b.progress / track.length, 0.0, 1.0), "color": Art.RUSTBORN_RED, "r": 5.0, "ring": false})
	return markers


func hud_info() -> String:
	var s := player_progress()
	if s < gate_s:
		return "the Sunrise Gate in %d m   ·   Gearjaw in %d m" % [int(gate_s - s), int(maxf(back_gate_s - s, 0.0))]
	var left := "Gearjaw's back gate in %d m" % int(maxf(back_gate_s - s, 0.0))
	if not rig.is_alive():
		return left + "   ·   the Tender is wrecked"
	if not rig_released:
		return left
	var lead := rig_lead()
	if lead > 0.0:
		return left + "   ·   Hinge %d m ahead" % int(lead)
	return left + "   ·   Hinge %d m behind" % int(-lead)


func hud_timer_text() -> String:
	return MissionHud.format_time(elapsed) + "   (2 stars: under %s · 3: under %s)" % [MissionHud.format_time(STAR_2_TIME), MissionHud.format_time(STAR_3_TIME)] + heat_text()


func hud_health_bar() -> Dictionary:
	if rig == null or not rig_released:
		return {}
	var tender := String(TradeData.HINGE_GRUDGE[clampi(grudge, 0, TradeData.HINGE_GRUDGE.size() - 1)]["name"]).trim_prefix("the ")
	return {"label": "HINGE'S " + tender.to_upper(), "value": rig.health / rig.max_health, "color": HINGE}


func hud_alert() -> String:
	if state != State.RUNNING or not rig.is_alive():
		return ""
	if rig.is_hooked():
		return "HOOKED!  NITRO TO BREAK FREE!"
	if rig.swing_warning():
		return "HINGE SWINGS!"
	return ""


func hud_warning() -> String:
	if rig.is_alive() and rig.is_aiming():
		return "HARPOON AIMED AT YOU! STEER OUT OF THE RED LINE"
	if _lob_warn > 0.0:
		return "BURNING COAL INCOMING! STEER OUT OF THE RING"
	if in_mud:
		return "MUD! NITRO PUSHES THROUGH"
	if rig.is_alive() and rig_released and rig_lead() < 0.0 and rig_lead() > -25.0:
		return "HINGE IS ON YOUR TAIL!"
	return ""


func hud_edge_glow() -> Dictionary:
	if not rig_released or not rig.is_alive():
		return {}
	var behind := -rig_lead()
	if behind < 0.0 or behind > 70.0:
		return {}
	return {"color": HINGE, "strength": clampf(1.0 - behind / 70.0, 0.0, 1.0) * 0.8, "sides": rig.is_hooked()}


func star_rules() -> String:
	return "1 star: reach Gearjaw ahead of Hinge  ·  2: under %s  ·  3: under %s" % [MissionHud.format_time(STAR_2_TIME), MissionHud.format_time(STAR_3_TIME)] + heat_text()


# --- Building the level -----------------------------------------------------

func _build_track() -> void:
	var points := PackedVector3Array([
		# Out of Holdfast along the dam road
		Vector3(0, 0, 0), Vector3(0, 0, -200), Vector3(30, 0, -380),
		# The river bank: the Spillway's riverbed full again, on your right
		Vector3(60, 0, -560), Vector3(60, 0, -760), Vector3(20, 0, -960), Vector3(-20, 0, -1160), Vector3(-20, 0, -1300),
		# The gorge under the blown weir, up to the Sunrise Gate
		Vector3(0, 0, -1450), Vector3(30, 0, -1600), Vector3(30, 0, -1740),
		# The Iron Mile, west to Gearjaw
		Vector3(40, 0, -1900), Vector3(40, 0, -2300), Vector3(0, 0, -2700), Vector3(0, 0, -3100), Vector3(30, 0, -3450),
		# Gearjaw's back gate
		Vector3(30, 0, -3580),
	])
	var sections: Array[Dictionary] = [
		{"name": "dam_road", "until": 2, "wall_height": 5.0,
			"wall_color": Color("8d8a80"), "road_color": Color("5f5b55"), "stripes": true},
		{"name": "river_bank", "until": 7, "wall_height": 1.2,
			"wall_color": Color("6a5a46"), "road_color": Color("7a644c"), "surface": "mud"},
		{"name": "gorge", "until": 10, "wall_height": 14.0,
			"wall_color": Color("6e5a48"), "road_color": Color("8a7356")},
		{"name": "iron_mile", "until": 15, "wall_height": 1.5, "width": IRON_MILE_WIDTH,
			"wall_color": Color("6e5f50"), "road_color": Color("5a4a3c")},
		{"name": "back_gate", "until": 16, "wall_height": 14.0,
			"wall_color": Art.RUST.darkened(0.25), "road_color": Color("3b302a"), "surface": "asphalt"},
	]
	track = Track.new()
	track.name = "Track"
	add_child(track)
	track.setup(points, sections, [])


func _decorate() -> void:
	var rock := Art.mat(Color("7a6450"), 1.0)
	var brick := Art.mat(Color("8a5a40"), 0.95)
	var reeds := Art.mat(Color("6b6a3a"), 1.0)
	var wood := Art.mat(Color("4a3a2c"), 1.0)
	var concrete := Art.mat(Color("8d8a80"))
	var s := 25.0
	while s < track.length - 60.0:
		var section := String(track.section_at(s)["name"])
		var side := -1.0 if _rng.randf() < 0.5 else 1.0
		var pos := track.beside(s, side, _rng.randf_range(4.0, 14.0))
		match section:
			"dam_road":
				Art.box(self, Vector3(4, 3, 4), pos + Vector3(0, 1.5, 0), concrete)
				if _rng.randf() < 0.4:
					Art.cylinder(self, 0.3, 6.0, pos + Vector3(0, 3, 0), Art.mat(Art.BRASS, 0.4, 0.7))
			"river_bank":
				if side > 0.0:   # the river side: reeds at the water's edge
					Art.cone(self, 0.8, _rng.randf_range(1.5, 3.0), track.beside(s, 1.0, 1.5), reeds)
				else:            # the old river town's top floors, dry again
					var h := _rng.randf_range(4.0, 8.0)
					var house := Art.box(self, Vector3(8, h, 7), pos + Vector3(0, h * 0.5, 0), brick)
					house.rotation.y = _rng.randf() * TAU
					Art.box(self, Vector3(8.4, 0.5, 7.4), pos + Vector3(0, h * 0.4, 0), Art.mat(Color("4e4436")))
			"gorge":
				var r := _rng.randf_range(2.0, 5.0)
				Art.lumpy_sphere(self, r, r * 1.4, pos + Vector3(0, r * 0.5 + 10.0, 0), rock)
			"iron_mile":
				Art.box(self, Vector3(0.4, 7.0, 0.4), pos + Vector3(0, 3.5, 0), wood)   # telegraph poles
				Art.box(self, Vector3(2.4, 0.2, 0.2), pos + Vector3(0, 6.6, 0), wood)
		s += _rng.randf_range(22.0, 38.0)
	# Rail sleepers along the Iron Mile.
	var mile := track.sections[3]
	var sleeper := Art.mat(Color("3a2e25"), 1.0)
	var ss := float(mile["start"]) + 4.0
	while ss < float(mile["end"]) - 10.0:
		var b := Art.box(self, Vector3(5.0, 0.12, 0.6), Vector3.ZERO, sleeper)
		b.global_transform = track.transform_at(ss, 0.0, 0.08)
		ss += 6.0
	# Wrecks left by the flood on the bank, and Old Mother's wreck on the Iron Mile.
	var bank := track.sections[1]
	for i in 5:
		var ws := _rng.randf_range(float(bank["start"]) + 60.0, float(bank["end"]) - 30.0)
		var wreck := Obstacle.new()
		wreck.kind = "wreck"
		wreck.lifetime = 1.0e9
		add_child(wreck)
		wreck.global_transform = track.transform_at(ws, _rng.randf_range(-8.0, 8.0), 0.0)
	_build_old_mother_wreck(float(mile["start"]) + 700.0)
	# Mud on the bank: staggered so there's always a way round.
	var ms := float(bank["start"]) + 50.0
	var lane_side := -1.0
	while ms < float(bank["end"]) - 40.0:
		var patch := MudPatch.new()
		patch.half_length = _rng.randf_range(6.0, 9.0)
		patch.half_width = _rng.randf_range(4.0, 6.0)
		add_child(patch)
		patch.global_transform = track.transform_at(ms, lane_side * _rng.randf_range(2.0, 6.5), 0.0)
		mud.append(patch)
		lane_side = -lane_side
		ms += _rng.randf_range(60.0, 90.0)
	_start_line()


## The refilled river beside the bank (right side): flat water out to the far bank.
func _build_river() -> void:
	var water := Art.mat(WATER, 0.15, 0.3)
	var bank := track.sections[1]
	var s := float(bank["start"]) - 20.0
	var end := float(bank["end"]) + 40.0
	while s < end:
		var sn := minf(s + 40.0, end)
		var lane := Track.WIDTH * 0.5 + 22.0
		var a := track.point_at(s) + track.right_at(s) * lane
		var b := track.point_at(sn) + track.right_at(sn) * lane
		var strip := Art.box(self, Vector3(40.0, 0.1, a.distance_to(b) + 6.0), Vector3.ZERO, water)
		strip.global_transform = Transform3D(Basis.looking_at((b - a).normalized()), (a + b) * 0.5 + Vector3.UP * 0.1)
		strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s = sn


## The weir you blew on the Spillway: broken concrete piers beside the gorge road.
func _build_weir_ruins() -> void:
	var concrete := Art.mat(Color("8d8a80"), 0.95)
	var at := float(track.sections[2]["start"]) + 120.0
	var weir := Node3D.new()
	weir.name = "BlownWeir"
	add_child(weir)
	weir.global_transform = track.transform_at(at, 0.0, 0.0)
	for x: float in [-26.0, -18.0, 18.0, 26.0]:
		Art.box(weir, Vector3(6, 16, 6), Vector3(x, 8, 0), concrete)
	for i in 6:
		var chunk := Art.box(weir, Vector3(3, 2.5, 3), Vector3(_rng.randf_range(-24, 24), 13.0, _rng.randf_range(-6, 6)), concrete)
		chunk.rotation = Vector3(_rng.randf(), _rng.randf(), _rng.randf())


## What's left of Old Mother where you wrecked her, off the side of the Iron Mile:
## no boiler (it's in your car), no tender (Hinge took it).
func _build_old_mother_wreck(at: float) -> void:
	var wreck := Node3D.new()
	wreck.name = "OldMotherWreck"
	add_child(wreck)
	wreck.global_transform = track.transform_at(at, -(IRON_MILE_WIDTH * 0.5 + 9.0), 0.0)
	var burnt := Art.mat(Color("2a2320"), 1.0, 0.3)
	var rust := Art.mat(Art.RUST.darkened(0.3), 1.0)
	var frame := Art.box(wreck, Vector3(3.6, 1.6, 12.0), Vector3(0, 0.6, 0), burnt)
	frame.rotation = Vector3(0.05, 0.3, 0.35)
	Art.box(wreck, Vector3(3.0, 2.4, 2.6), Vector3(0.4, 1.4, 4.0), rust).rotation = Vector3(0.1, 0.3, 0.4)   # the cab
	for z: float in [-4.0, -1.0, 2.0]:
		var w := Art.cylinder(wreck, 1.0, 0.4, Vector3(2.4, 0.4, z), burnt, 10)
		w.rotation.z = PI / 2.0 + 0.3


## The Sunrise Gate from the other side: the stone arch with the brass sun, open.
func _build_sunrise_gate() -> void:
	var gate := Node3D.new()
	gate.name = "SunriseGate"
	add_child(gate)
	gate.global_transform = track.transform_at(gate_s, 0.0, 0.0)
	var gate_w := track.width_at(gate_s - 10.0)
	var stone := Art.mat(Color("8a7a62"), 1.0)
	var brass := Art.mat(Art.BRASS, 0.35, 0.85)
	for x: float in [-1.0, 1.0]:
		Art.box(gate, Vector3(6.0, 24.0, 6.0), Vector3(x * (gate_w * 0.5 + 4.0), 12, 0), stone)
		Art.box(gate, Vector3(60.0, 10.0, 3.0), Vector3(x * (gate_w * 0.5 + 36.0), 5, 0), stone)
	Art.box(gate, Vector3(gate_w + 14.0, 4.0, 6.0), Vector3(0, 26, 0), stone)
	var sun := Art.cylinder(gate, 6.0, 0.6, Vector3(0, 34, 0), Art.neon(Color(1.0, 0.7, 0.25), 2.0), 20)
	sun.rotation.x = PI / 2.0
	for i in 8:
		var ray := Art.box(gate, Vector3(0.6, 5.0, 0.3), Vector3.ZERO, brass)
		var ang := i * TAU / 8.0
		ray.position = Vector3(sin(ang) * 9.0, 34 + cos(ang) * 9.0, 0)
		ray.rotation.z = -ang


## Gearjaw's back gate, still broken open since you broke out, with the fortress
## wall to either side and a barricade behind (nobody drives off the world).
func _build_back_gate() -> void:
	var gate := StaticBody3D.new()
	gate.name = "BackGate"
	add_child(gate)
	gate.global_transform = track.transform_at(back_gate_s, 0.0, 0.0)
	var w := track.width_at(back_gate_s)
	var rust := Art.mat(Art.RUST.darkened(0.2), 1.0)
	var brass := Art.mat(Art.BRASS, 0.4, 0.8)
	for x: float in [-1.0, 1.0]:
		Art.cylinder(gate, 3.5, 22.0, Vector3(x * (w * 0.5 + 3.0), 11, 0), rust, 8)
		Art.cone(gate, 4.2, 5.0, Vector3(x * (w * 0.5 + 3.0), 24.5, 0), brass)
		Art.box(gate, Vector3(60.0, 18.0, 4.0), Vector3(x * (w * 0.5 + 34.0), 9, 0), rust)          # the wall
		var door := Art.box(gate, Vector3(12.0, 10.0, 0.6), Vector3(x * (w * 0.5 - 1.0), 5, -5.0), Art.mat(Art.RUSTBORN_RED.darkened(0.2)))
		door.rotation.y = -x * 0.9   # flung open inwards
	Art.box(gate, Vector3(w + 8.0, 4.0, 3.0), Vector3(0, 20, 0), rust)
	# Furnace halls inside, glowing.
	for x: float in [-1.0, 1.0]:
		Art.box(gate, Vector3(14, 26, 14), Vector3(x * (w * 0.5 + 12.0), 13, -40), rust)
		Art.box(gate, Vector3(0.4, 3.0, 8.0), Vector3(x * (w * 0.5 + 4.8), 16, -40), Art.neon(Color(1.0, 0.45, 0.1), 2.5))
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(w + 40.0, 10.0, 2.0)
	shape.shape = box
	shape.position = Vector3(0, 5, -BACK_GATE_BEFORE_END - 20.0)
	gate.add_child(shape)


func _spawn_enemies() -> void:
	for o in get_tree().get_nodes_in_group("obstacles"):
		(o as Obstacle).car = car
	rig = HingeRig.new()
	rig.name = "TheTender"
	rig.track = track
	rig.car = car
	rig.progress = gate_s + RIG_WAIT
	rig.lane = RIG_WAIT_LANE
	rig.home_lane = RIG_WAIT_LANE
	rig.speed = RIG_SPEED + TradeData.PACE_RIG * pace()
	rig.hunt_bonus = HUNT_BONUS + TradeData.PACE_RIG * pace()
	rig.grudge = grudge
	rig.max_health = HEALTH["rig"] * (ARMOUR_HEALTH if grudge >= 2 else 1.0)
	rig.scrap_value = SCRAP["rig"]
	rig.gun_damage_factor = RIG_GUN_DAMAGE_FACTOR
	rig.transform = track.transform_at(rig.progress, rig.lane, WarRig.HEIGHT)
	_add_enemy(rig)
	rig.harpoon_hit.connect(_on_harpoon_hit)
	rig.harpoon_released.connect(_on_harpoon_released)

extends SceneTree
## Headless autopilot run of the Road Home (docs/zone2.md). From the repo root:
##   godot --headless --path . --fixed-fps 60 -s tools/road_home_test.gd
## A bot drives the Boilerback from Holdfast Dam back through the Sunrise Gate
## and along the Iron Mile to Gearjaw: full throttle, nitro on the straights and
## whenever Hinge's harpoon has it, steering round mud and away from the Tender,
## special weapon at bikes and the Tender.
## Also checks the map rules: the road is shut in the old car, open in the Boilerback.
## Prints a timeline, the result and damage per source. Exit code 0 = it ran to
## an end without script errors (winning is not required). Environment variables:
##   SEED=<n>             random seed (default 1)
##   UPGRADES=start|max|<n>  as in slag_run_test (default start: as Gristle hands it over)
##   HEAT=<n>             zone 2 Heat n (0-3)
##   GRUDGE=<n>           Hinge's grudge n (0-3): mortar, armour, outriders
##   SPECIAL=rockets      rocket launcher instead of the steam blast
##   NO_NITRO=1           never use the nitro
##   SCREENSHOTS=<dir>    save a screenshot every SHOT_EVERY frames (default 600)

const MAX_SECONDS := 240.0

var _mission
var _input: Node
var _gs: Node
var _save_backup := ""
var _frame := 0
var _shot_dir := ""
var _shot_every := 600
var _min_lead := 999.0   # closest the rig got to beating you (its lead at most)
var _max_lead := -999.0
var _failed := false
var _grudge_before := 0


func _initialize() -> void:
	_gs = root.get_node("GameState")
	if FileAccess.file_exists(_gs.save_path()):
		_save_backup = FileAccess.get_file_as_string(_gs.save_path())


## Set up on the first frame: GameState loads the save in its _ready, after _initialize.
func _setup() -> void:
	var seed_text := OS.get_environment("SEED")
	seed(int(seed_text) if seed_text != "" else 1)
	_gs.new_game(false)
	_gs.trophies.append("old_mother")
	_gs.cargo = {"glowchips": 4}
	if OS.get_environment("SPECIAL") == "rockets":
		_gs.owned_specials.append("rockets")
		_gs.equipped_special = "rockets"
	_gs.town = "holdfast_dam"
	_check(not _gs.map_road_open("road_home", "holdfast_dam") and _gs.map_road_lock("road_home") != "", "the Road Home is shut in the old car")
	_gs.car_model = "boilerback"
	_check(_gs.map_road_open("road_home", "holdfast_dam"), "the Road Home is open in the Boilerback")
	_check(not TradeData.map_roads_from("cinder_cross").has("road_home"), "the Road Home is one-way")
	var up_text := OS.get_environment("UPGRADES")
	if up_text == "":
		up_text = "start"
	if up_text == "start":
		# The Boilerback as Gristle hands it over (or the old car maxed).
		for id in ["armour", "engine", "gun", "steam"]:
			_gs.upgrades[id] = 3
		if _gs.is_boilerback():
			_gs.upgrades["spikes"] = 1
	elif up_text != "0":
		for id in TradeData.UPGRADES:
			_gs.upgrades[id] = _gs.upgrade_max_level(id) if up_text == "max" else mini(int(up_text), _gs.upgrade_max_level(id))
		if _gs.is_boilerback() and up_text != "max":
			# Spikes and the boiler come later than the four main lines.
			_gs.upgrades["spikes"] = clampi(int(up_text) - 2, 1, 3)
			_gs.upgrades["boiler"] = clampi(int(up_text) - 3, 0, 3)
	_gs.cargo_slots = _gs.CARGO_SLOTS + _gs.upgrade_level("racks")
	_gs.car_health = _gs.max_health()
	if OS.get_environment("HEAT") != "":
		_gs.zone2_heat = int(OS.get_environment("HEAT"))
	if OS.get_environment("GRUDGE") != "":
		_gs.hinge_grudge = int(OS.get_environment("GRUDGE"))
	_grudge_before = _gs.hinge_grudge
	_gs.select_map_road("road_home", "holdfast_dam")
	_mission = load(_gs.current_road()["scene"]).instantiate()
	root.add_child(_mission)
	current_scene = _mission
	_input = root.get_node("PlayerInput")
	_shot_dir = OS.get_environment("SCREENSHOTS")
	if OS.get_environment("SHOT_EVERY") != "":
		_shot_every = int(OS.get_environment("SHOT_EVERY"))
	_mission.banner.connect(func(text: String, _c: Color) -> void: print("[%6.1fs] banner: %s" % [_mission.elapsed, text]))
	_mission.state_changed.connect(_on_state)


func _on_state(state: int) -> void:
	if state != 2 and state != 3:
		return
	var car = _mission.car
	print("")
	print("RESULT: %s – %s" % ["WON" if state == 2 else "LOST", _mission.result_reason])
	print("time %.1f s, stars %d, car health %.0f / %.0f, scrap %d, xmr bonus %d, rig health %.0f, rig lead max %.0f m, rig at end %.0f m, track resets %d" % [
		_mission.elapsed, _mission.stars, car.health, car.max_health, _mission.scrap, _mission.xmr_bonus, _mission.rig.health, _max_lead, _mission.rig_lead(), _mission.track_resets])
	print("damage by source: %s, dealt: %s" % [car.damage_by_source, car.damage_dealt])
	print("grudge %d, harpoons fired %d, hooked %d, coal lobbed %d, rig wrecked %s, kills %s" % [_mission.grudge, _mission.rig.harpoons_fired, _mission.hooks, _mission.lobs, _mission.rig_wrecked, _mission.kills])
	if state == 2:
		_check(_gs.town == "cinder_cross" and _gs.zone() == 1, "arrived in Cinder Cross (zone 1)")
		_check(int(_gs.best_stars.get("road_home", 0)) >= 1, "best stars kept for road_home")
		_check(_gs.hinge_grudge == mini(_grudge_before + 1, 3), "Hinge's grudge %d -> %d" % [_grudge_before, _gs.hinge_grudge])
	if _shot_dir != "":
		await process_frame
		_screenshot("result")
	_end(1 if _failed else 0)


func _check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		_failed = true


func _process(_delta: float) -> bool:
	_frame += 1
	if _mission == null:
		_setup()
		return false
	if _shot_dir != "" and _frame % _shot_every == 0:
		_screenshot("t%05.1f" % _mission.elapsed)
	if _mission.state != 1:
		return false
	if _mission.elapsed > MAX_SECONDS:
		print("TIMEOUT")
		_end(1)
		return false
	var car = _mission.car
	var track = _mission.track
	var pos: Vector3 = car.model.global_position
	var s: float = track.closest_offset(pos)
	var my_lane: float = track.lane_of(pos, s)
	var speed: float = car.get_speed()
	var rig = _mission.rig
	var lead: float = _mission.rig_lead() if rig.is_alive() else -999.0
	_max_lead = maxf(_max_lead, lead)

	var lane := 0.0
	var boost: bool = car.boost_meter > 30.0 and (lead > -40.0 or car.boost_meter > 85.0)
	# Pass the rig on the side it isn't on.
	if rig.is_alive() and lead > -8.0 and lead < 40.0:
		lane = rig.lane + (-8.0 if rig.lane > 0.0 else 8.0)
	# Steer round mud ahead.
	for m in _mission.mud:
		var ms: float = track.closest_offset(m.global_position)
		var ahead := ms - s
		if ahead > -m.half_length and ahead < 45.0:
			var mlane: float = track.lane_of(m.global_position, ms)
			var reach: float = m.half_width + 2.0
			if absf(mlane - lane) < reach:
				lane = mlane + (reach + 1.0 if mlane <= my_lane else -reach - 1.0)
	# Steer out of burning coal rings ahead.
	for c in get_nodes_in_group("charges"):
		if c.is_armed():
			var cs: float = track.closest_offset(c.global_position)
			var ca := cs - s
			if ca > -c.radius and ca < 70.0:
				var clane: float = track.lane_of(c.global_position, cs)
				var creach: float = c.radius + 2.0
				if absf(clane - lane) < creach:
					lane = clane + (creach + 1.0 if clane <= my_lane else -creach - 1.0)
	var half: float = track.width_at(s + 24.0) * 0.5 - 2.5
	lane = clampf(lane, -half, half)
	if _mission.in_mud:
		boost = car.boost_meter > 5.0
	if rig.is_alive() and rig.is_hooked():
		boost = car.boost_meter > 1.0
	# Stuck right behind the rig in its lane: lift off rather than ram it.
	var lift := false
	if rig.is_alive() and lead > 0.0 and lead < 10.0 and absf(rig.lane - my_lane) < 4.5:
		lift = true
		boost = false

	var aim_s := s + 24.0
	var target: Vector3 = track.point_at(aim_s) + track.right_at(aim_s) * lane
	var fwd: Vector3 = car.get_forward()
	fwd.y = 0.0
	var to := target - pos
	to.y = 0.0
	var angle := fwd.normalized().signed_angle_to(to.normalized(), Vector3.UP)
	_input.set("touch_steer", clampf(-angle * 2.5, -1.0, 1.0))
	var sharp: bool = absf(angle) > 0.5 and speed > 18.0
	_input.set("touch_gas", not sharp and not lift)
	_input.set("touch_brake", sharp)
	if OS.get_environment("NO_NITRO") != "":
		boost = false
	_input.set("touch_boost", boost and (absf(angle) < 0.15 or (rig.is_alive() and rig.is_hooked())) and car.boost_meter > 1.0)

	if car.weapons.special_remaining <= 0.0:
		if car.weapons.special_kind == "rockets":
			var t = car.weapons.current_target
			if t != null and t.is_alive() and t.global_position.distance_to(pos) < 55.0:
				_input.call("queue_special")
		else:
			for e in get_nodes_in_group("enemies"):
				if e.is_alive() and e.global_position.distance_to(pos) < 13.0:
					_input.call("queue_special")
					break

	if _frame % (120 if OS.get_environment("VERBOSE") != "" else 600) == 0:
		print("[%6.1fs] progress %.0f / %.0f m, speed %.0f m/s, car %.0f hp, rig lead %.0f m (%.1f m/s, %.0f hp), nitro %.0f" % [
			_mission.elapsed, s, track.length, speed, car.health, lead, rig.current_speed, rig.health, car.boost_meter])
	return false


func _screenshot(name: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	if img != null:
		img.save_png("%s/%s.png" % [_shot_dir, name])


func _end(code: int) -> void:
	if _save_backup != "":
		var f := FileAccess.open(_gs.save_path(), FileAccess.WRITE)
		f.store_string(_save_backup)
		f.close()
	elif FileAccess.file_exists(_gs.save_path()):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_gs.save_path()))
	quit(code)

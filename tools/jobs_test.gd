extends SceneTree
## Headless test of the job boards (TradeData.JOBS, GameState jobs):
##   godot --headless --path . -s tools/jobs_test.gd
## Which jobs a board posts, taking and dropping one, paying it on the right
## road only, a failed try keeping it, deliveries, the board refilling once
## every job is done, saving, and the town screen's JOBS tab.
## Restores the player's save afterwards.

var _gs: Node
var _save_backup := ""
var _failures: Array[String] = []
var _f := 0


func _initialize() -> void:
	_gs = root.get_node("GameState")
	if FileAccess.file_exists(_gs.save_path()):
		_save_backup = FileAccess.get_file_as_string(_gs.save_path())


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		_failures.append(what)


func _process(_d: float) -> bool:
	_f += 1
	if _f == 1:
		_test_board()
		_test_paying()
		_test_zone2()
		_test_saving()
		_gs.new_game(false)
		_gs.town = "sump_city"
		change_scene_to_file("res://scenes/town.tscn")
	elif _f == 5:
		current_scene._show_tab(3)
	elif _f == 7:
		_test_screen()
		_end()
		return true
	return false


## Drive a won road with this result (on the road from the current town).
func _arrive(result: Dictionary) -> void:
	var r := {"scrap": 0, "xmr_bonus": 0, "stars": 1, "time": 80.0, "car_health": 50.0, "cargo": {}, "crates_lost": [], "kills": {}, "armour_share": 0.5}
	r.merge(result, true)
	_gs.complete_road(r)


func _test_board() -> void:
	_gs.new_game(false)
	var posted: Array = _gs.jobs_posted("cinder_cross")
	_check(posted == ["cc_bikes", "cc_jerky", "cc_trucks"], "Cinder Cross posts 3 jobs, Gearjaw's not before Heat 1 (%s)" % [posted])
	_check(not _gs.job_road_open("cc_gearjaw"), "the Gearjaw job waits for Heat 1")
	_gs.heat = 1
	_check(_gs.job_road_open("cc_gearjaw"), "the Gearjaw job opens with the road")
	_gs.heat = 0
	_check(_gs.jobs_posted("sump_city").size() == 3 and _gs.jobs_posted("static_mile").size() == 3, "Sump City and Static Mile post 3 each")
	for id in TradeData.JOBS:
		var j: Dictionary = TradeData.JOBS[id]
		_check(TradeData.TOWNS.has(j["town"]) and _gs.job_road_name(id) != String(j["road"]), "%s: a town and a known road (%s)" % [id, _gs.job_road_name(id)])
	_gs.take_job("cc_bikes")
	_check(_gs.active_job == "cc_bikes", "taking a job")
	_gs.drop_job()
	_check(_gs.active_job == "", "dropping it")


func _test_paying() -> void:
	_gs.new_game(false)
	_gs.take_job("cc_bikes")
	var xmr: int = _gs.xmr
	_check(_gs.job_on_road("cinder_cross"), "the job is on Mission 1's road")
	_check(_gs.job_progress({"RaiderBike": 2}) == "2 / 4", "progress while driving")
	_arrive({"kills": {"RaiderBike": 3}})
	_check(_gs.active_job == "cc_bikes" and _gs.xmr == xmr, "3 of 4 bikes: not done, still taken, not paid")
	_check(_gs.last_arrival["job"].get("done", true) == false, "the arrival says it wasn't done")
	_gs.town = "cinder_cross"
	_arrive({"kills": {"RaiderBike": 4}})
	_check(_gs.active_job == "" and _gs.xmr == xmr + 80, "4 bikes: done and paid 80")
	_check(_gs.last_arrival["job"].get("done", false) and _gs.jobs_done.has("cc_bikes"), "the arrival says done; the board marks it")
	_check(not _gs.jobs_posted("cinder_cross").has("cc_bikes"), "a done job leaves the board")
	# Only on its own road.
	_gs.town = "sump_city"
	_gs.take_job("cc_jerky")
	_arrive({"cargo": {"jerky": 4}})
	_check(_gs.active_job == "cc_jerky" and _gs.last_arrival["job"].is_empty(), "a job doesn't count on another road")
	# Deliveries: enough crates, and nothing broken.
	_gs.town = "cinder_cross"
	_arrive({"cargo": {"jerky": 4}, "crates_lost": ["jerky"]})
	_check(_gs.active_job == "cc_jerky", "a broken crate fails a delivery")
	_gs.town = "cinder_cross"
	_arrive({"cargo": {"jerky": 4}})
	_check(_gs.active_job == "", "4 whole crates deliver it")
	# Every job here done: the board fills up again.
	_gs.jobs_done.append("cc_trucks")
	var posted: Array = _gs.jobs_posted("cinder_cross")
	_check(posted.size() == 3 and posted.has("cc_bikes"), "all done: the board starts again (%s)" % [posted])
	_check(not _gs.jobs_done.has("cc_bikes"), "and forgets the done ones")
	# Time, armour and stars.
	_check(_gs.job_goal_met({"under": 55.0}, {"time": 54.0}) and not _gs.job_goal_met({"under": 55.0}, {"time": 56.0}), "time goal")
	_check(_gs.job_goal_met({"armour": 0.5}, {"armour_share": 0.5}) and not _gs.job_goal_met({"armour": 0.7}, {"armour_share": 0.6}), "armour goal")
	_check(_gs.job_goal_met({"stars": 3}, {"stars": 3}) and not _gs.job_goal_met({"stars": 3}, {"stars": 2}), "stars goal")


func _test_zone2() -> void:
	_gs.new_game(false)
	_gs.trophies.append("old_mother")
	_gs.town = "rustcradle"
	var posted: Array = _gs.jobs_posted("rustcradle")
	_check(posted.size() == 3 and posted.has("rc_cutters"), "Rustcradle posts its jobs (%s)" % [posted])
	_gs.take_job("rc_smelter")
	_gs.select_map_road("slag_run", "rustcradle")
	_check(_gs.current_road_key() == "slag_run_back" and _gs.job_on_road("slag_run_back"), "the job is on the Smelter's Grudge")
	var xmr: int = _gs.xmr
	_arrive({"kills": {"WarRig": 1}})
	_check(_gs.xmr == xmr + 250 and _gs.town == "holdfast_dam", "wrecking the Smelter pays 250 in Holdfast")


func _test_saving() -> void:
	_gs.new_game(false)
	_gs.take_job("sc_water")
	_gs.jobs_done.append("sc_siphons")
	_gs.save_game()
	_gs.active_job = ""
	_gs.jobs_done.clear()
	_gs.load_game()
	_check(_gs.active_job == "sc_water" and _gs.jobs_done == ["sc_siphons"], "the job and the done ones are saved")


func _test_screen() -> void:
	var take: Button = null
	for b in current_scene.find_children("*", "Button", true, false):
		if (b as Button).text == "TAKE JOB" and (b as Button).is_visible_in_tree():
			take = b
			break
	_check(take != null, "the JOBS tab shows TAKE JOB")
	if take != null:
		take.pressed.emit()
		_check(_gs.active_job == "sc_siphons", "pressing it takes Sump City's first job (%s)" % _gs.active_job)


func _end() -> void:
	if _save_backup != "":
		var f := FileAccess.open(_gs.save_path(), FileAccess.WRITE)
		f.store_string(_save_backup)
		f.close()
	elif FileAccess.file_exists(_gs.save_path()):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_gs.save_path()))
	print("\njobs: %s" % ("ALL PASSED" if _failures.is_empty() else "%d FAILED: %s" % [_failures.size(), ", ".join(_failures)]))

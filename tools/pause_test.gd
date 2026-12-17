extends SceneTree
## Headless test of the pause menu in a mission road (Mission 1):
##   godot --headless --path . --fixed-fps 60 -s tools/pause_test.gd
## The II button and Esc pause (the game and the clock stand still) and
## resume; RESTART ROAD and BACK TO <town> need a second press, keep the scrap
## collected and leave the cargo as it set off; the game is never left paused.
## Restores the player's save afterwards.

var _gs: Node
var _save_backup := ""
var _failures: Array[String] = []
var _step := 0
var _wait := 0
var _mission
var _elapsed := 0.0
var _first_mission


func _initialize() -> void:
	_gs = root.get_node("GameState")
	if FileAccess.file_exists(_gs.save_path()):
		_save_backup = FileAccess.get_file_as_string(_gs.save_path())


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		_failures.append(what)


func _touch(pos: Vector2) -> void:
	for pressed in [true, false]:
		var ev := InputEventScreenTouch.new()
		ev.index = 0
		ev.position = root.get_final_transform() * pos   # push_input wants window positions
		ev.pressed = pressed
		root.push_input(ev)


func _key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = true
	root.push_input(ev)


func _process(_d: float) -> bool:
	if _wait > 0:
		_wait -= 1
		return false
	_step += 1
	match _step:
		1:
			_gs.new_game(false)
			_gs.cargo = {"jerky": 4}
			_mission = load("res://scenes/mission1.tscn").instantiate()
			root.add_child(_mission)
			current_scene = _mission
			_first_mission = _mission
			_wait = 240   # countdown, then a second of driving
		2:
			_check(_mission.state == 1, "the road is running")
			_touch(_mission.hud._pause_center())
			_wait = 2
		3:
			_check(paused and _mission.pause_menu.visible, "the II button pauses")
			_elapsed = _mission.elapsed
			_wait = 30
		4:
			_check(_mission.elapsed == _elapsed, "the clock stands still while paused")
			_mission.pause_menu.find_children("*", "Button", true, false)[0].pressed.emit()
			_wait = 30
		5:
			_check(not paused and not _mission.pause_menu.visible, "RESUME goes on")
			_check(_mission.elapsed > _elapsed, "the clock runs again")
			_key(KEY_ESCAPE)
			_wait = 2
		6:
			_check(paused and _mission.pause_menu.visible, "Esc pauses")
			_key(KEY_ESCAPE)
			_wait = 2
		7:
			_check(not paused, "Esc resumes")
			_mission.scrap = 7
			_elapsed = _gs.scrap
			_mission.pause()
			_mission.pause_menu._restart.pressed.emit()
			_wait = 2
		8:
			_check(current_scene == _first_mission and paused, "RESTART ROAD needs a second press")
			_check(_mission.pause_menu._restart.text.begins_with("SURE"), "it asks first")
			_mission.pause_menu._restart.pressed.emit()
			_wait = 10
		9:
			_check(current_scene != _first_mission and current_scene.has_method("give_up"), "RESTART ROAD starts the road again")
			_check(not paused, "not paused after the restart")
			_check(_gs.scrap == _elapsed + 7, "the scrap collected is kept")
			_mission = current_scene
			_wait = 220
		10:
			_check(_mission.state == 1, "the restarted road runs")
			_mission.pause()
			_mission.pause_menu._back.pressed.emit()
			_mission.pause_menu._back.pressed.emit()
			_wait = 10
		11:
			_check(current_scene != null and current_scene.scene_file_path == "res://scenes/town.tscn", "BACK TO TOWN goes to the town")
			_check(not paused, "not paused in town")
			_check(_gs.town == "cinder_cross" and _gs.cargo == {"jerky": 4}, "still in Cinder Cross with the cargo")
			_end()
			return true
	return false


func _end() -> void:
	if _save_backup != "":
		var f := FileAccess.open(_gs.save_path(), FileAccess.WRITE)
		f.store_string(_save_backup)
		f.close()
	elif FileAccess.file_exists(_gs.save_path()):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_gs.save_path()))
	print("\npause: %s" % ("ALL PASSED" if _failures.is_empty() else "%d FAILED: %s" % [_failures.size(), ", ".join(_failures)]))

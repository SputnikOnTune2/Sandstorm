extends SceneTree
## Screenshots of every road section from the chase camera, to check the road
## and ground shaders (shaders/road.gdshader, shaders/ground.gdshader):
##   xvfb-run -a godot --rendering-driver opengl3 --path . --resolution 1280x720 -s tools/render_roads.gd -- <out dir> [mission ...]
## Missions are scene names without .tscn (default: all roads). One picture per
## section, taken in its middle: <out dir>/<mission>_<section>.png.
## CLOSE=1 looks down at the road from 6 m up instead (to judge the patterns).

const MISSIONS := ["mission1", "mission_tanker", "mission_storm", "mission_gearjaw", "mission_spillway",
	"mission_slag_run", "mission_glass_road", "mission_chrome_scar"]
const SETTLE := 40

var _gs: Node
var _backup := ""
var _out := ""
var _queue: Array[String] = []
var _mission: Node
var _sections: Array = []
var _wait := 0
var _f := 0


func _process(_d: float) -> bool:
	_f += 1
	if _f == 1:
		var args := OS.get_cmdline_user_args()
		_out = args[0] if args.size() > 0 else "/tmp"
		for i in range(1, args.size()):
			_queue.append(args[i])
		if _queue.is_empty():
			_queue.assign(MISSIONS)
		_gs = root.get_node("GameState")
		if FileAccess.file_exists(_gs.save_path()):
			_backup = FileAccess.get_file_as_string(_gs.save_path())
		_gs.new_game(false)
		return false
	if _wait > 0:
		_wait -= 1
		return false
	if _mission != null and not _sections.is_empty():
		_shoot()
		return false
	if _mission != null:
		_mission.queue_free()
		_mission = null
		_wait = 2
		return false
	if _queue.is_empty():
		_finish()
		return true
	var name: String = _queue.pop_front()
	_mission = load("res://scenes/%s.tscn" % name).instantiate()
	_mission.name = name
	root.add_child(_mission)
	current_scene = _mission
	_wait = 4
	_sections = ["__setup__"]
	return false


## Park at the next section's middle (or take the picture of the last one).
func _shoot() -> void:
	var track = _mission.track
	var item = _sections.pop_front()
	if item is String and item == "__setup__":
		for sec in track.sections:
			_sections.append(sec)
			_sections.append("__shot__" + String(sec["name"]))
		_sections.pop_front()   # first section: park now
		_park(track.sections[0])
		return
	if item is String:
		var img := root.get_viewport().get_texture().get_image()
		var path := "%s/%s_%s.png" % [_out, _mission.name, (item as String).trim_prefix("__shot__")]
		img.save_png(path)
		print("saved ", path)
		return
	_park(item)


func _park(sec: Dictionary) -> void:
	var track = _mission.track
	var car = _mission.car
	car.controls_enabled = false
	var s := (float(sec["start"]) + float(sec["end"])) * 0.5
	var pos: Vector3 = track.point_at(s) + track.right_at(s) * 2.0 + Vector3.UP * 1.0
	var facing: Vector3 = track.forward_at(s)
	car.reset_to(Transform3D(Basis.looking_at(facing, Vector3.UP), pos), 0.0)
	var cam := root.get_viewport().get_camera_3d()
	if cam != null and cam.has_method("snap"):
		cam.call("snap")
	if OS.get_environment("CLOSE") == "1":
		var close := _mission.get_node_or_null("CloseCamera") as Camera3D
		if close == null:
			close = Camera3D.new()
			close.name = "CloseCamera"
			_mission.add_child(close)
		var eye: Vector3 = track.point_at(s - 4.0) - track.right_at(s) * 3.0 + Vector3.UP * 6.0
		close.look_at_from_position(eye, track.point_at(s + 6.0) + track.right_at(s) * 1.0, Vector3.UP)
		close.current = true
	_wait = SETTLE


func _finish() -> void:
	if _backup != "":
		var f := FileAccess.open(_gs.save_path(), FileAccess.WRITE)
		f.store_string(_backup)
		f.close()

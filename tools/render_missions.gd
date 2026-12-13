extends Node
## Pictures of every mission road, for judging the lighting and colour grading
## (docs/art-style.md, "Lighting and colour grading"):
##   xvfb-run -a godot --rendering-driver vulkan --rendering-method mobile --path . --resolution 960x540 res://tools/render_missions.tscn -- <out dir> [mission ...]
## (A scene, not a -s script: the missions need the game's autoloads.)
## Missions: mission1, storm, tanker, gearjaw, spillway, glass_road, slag_run,
## chrome_scar (default: all). For each it waits through part of the countdown,
## hides the HUD and saves <mission>_chase.png (the player's view) and
## <mission>_wide.png (from up and beside the road, looking ahead).

const ALL := ["mission1", "storm", "tanker", "gearjaw", "spillway", "glass_road", "slag_run", "chrome_scar"]
## [scene, town, map road or ""]
const SETUP := {
	"mission1": ["res://scenes/mission1.tscn", "cinder_cross", ""],
	"storm": ["res://scenes/mission_storm.tscn", "static_mile", ""],
	"tanker": ["res://scenes/mission_tanker.tscn", "sump_city", ""],
	"gearjaw": ["res://scenes/mission_gearjaw.tscn", "cinder_cross", ""],
	"spillway": ["res://scenes/mission_spillway.tscn", "", "spillway"],
	"glass_road": ["res://scenes/mission_glass_road.tscn", "holdfast_dam", "glass_road"],
	"slag_run": ["res://scenes/mission_slag_run.tscn", "rustcradle", "slag_run"],
	"chrome_scar": ["res://scenes/mission_chrome_scar.tscn", "lumen_vault", "chrome_scar"],
}
const SETTLE := 40     ## Frames before the first shot.

var _out := ""
var _queue: Array[String] = []
var _mission: Node
var _name := ""
var _frame := 0
var _camera: Camera3D


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if args.size() > 0 else "/tmp"
	for i in range(1, args.size()):
		_queue.append(args[i])
	if _queue.is_empty():
		_queue.assign(ALL)


func _process(_d: float) -> void:
	_frame += 1
	if _mission == null:
		if _queue.is_empty():
			get_tree().quit()
			return
		_name = _queue.pop_front()
		var setup: Array = SETUP[_name]
		GameState.new_game(false)
		if setup[1] != "":
			GameState.town = setup[1]
		if setup[2] != "":
			GameState.select_map_road(setup[2], setup[1] if setup[1] != "" else TradeData.ENTRY_NODE)
		_mission = load(setup[0]).instantiate()
		get_tree().root.add_child.call_deferred(_mission)
		_frame = 0
		return
	if _frame == SETTLE:
		for c in _mission.find_children("*", "CanvasLayer", true, false):
			(c as CanvasLayer).visible = false
	elif _frame == SETTLE + 4:
		_save("chase")
		var track: Track = _mission.track
		var s := 40.0
		var at := track.transform_at(s, 0.0, 0.0).origin
		_camera = Camera3D.new()
		_camera.fov = 60.0
		_mission.add_child(_camera)
		_camera.look_at_from_position(at - track.forward_at(s) * 14.0 + track.right_at(s) * 3.0 + Vector3.UP * 7.0,
			at + track.forward_at(s) * 40.0 + Vector3.UP * 2.0)
		_camera.current = true
	elif _frame == SETTLE + 8:
		_save("wide")
		_mission.queue_free()
		_mission = null
		_camera = null


func _save(kind: String) -> void:
	var path := "%s/%s_%s.png" % [_out, _name, kind]
	get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)

extends Node
## Pictures of the Spillway's flood wave (docs/art-style.md, "Flood water"):
##   xvfb-run -a godot --rendering-driver vulkan --rendering-method mobile --path . --resolution 960x720 res://tools/render_flood.tscn -- <out dir>
## (A scene, not a -s script: the mission needs the game's autoloads.)
## Loads the mission, parks the wave on the gorge road and saves:
##   front.png   the wave coming at you, from ahead and a little to the side
##   side.png    side on, from the riverbank
##   high.png    from above and behind the wave, the flood water up the riverbed
##   caught.png  the chase camera with the car in the water

const SHOTS := ["front", "side", "high", "caught"]

var _out := ""
var _mission: Node
var _camera: Camera3D
var _frame := 0
var _shot := 0


func _process(_d: float) -> void:
	_frame += 1
	if _mission == null:
		var args := OS.get_cmdline_user_args()
		_out = args[0] if args.size() > 0 else "/tmp"
		GameState.new_game(false)
		GameState.select_map_road("spillway", TradeData.ENTRY_NODE)
		_mission = load("res://scenes/mission_spillway.tscn").instantiate()
		get_tree().root.add_child.call_deferred(_mission)
		return
	if _frame < 20:
		return
	if _camera == null:
		# Freeze the mission (the flood would move on) and hide the HUD.
		_mission.set_physics_process(false)
		_mission.set_process(false)
		for c in _mission.find_children("*", "CanvasLayer", true, false):
			(c as CanvasLayer).visible = false
		_camera = Camera3D.new()
		_camera.fov = 55.0
		_mission.add_child(_camera)
	if _frame % 12 != 0:
		return
	if _shot > 0:
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, SHOTS[_shot - 1]])
		print("saved %s/%s.png" % [_out, SHOTS[_shot - 1]])
	if _shot >= SHOTS.size():
		get_tree().quit()
		return
	_pose(SHOTS[_shot])
	_shot += 1


func _pose(shot: String) -> void:
	var track: Track = _mission.track
	var front := 70.0
	var caught := shot == "caught"
	_mission.flood_progress = 30.0 if caught else front
	_mission.in_flood = caught
	_mission._flood_wall.global_transform = _mission._flood_transform()
	_mission._wave.visible = not caught
	_mission._spray.visible = not caught
	_mission._animate_flood(0.0, 8.0)
	_mission.environment.fog_density = 0.03 if caught else _mission._base_fog_density
	_mission.environment.fog_light_color = _mission._base_fog_color.lerp(_mission.WATER, 1.0 if caught else 0.3)
	var fwd := track.forward_at(front)
	var right := track.right_at(front)
	var at := track.transform_at(front, 0.0, 0.0).origin
	_camera.current = not caught
	match shot:
		"front":
			_camera.look_at_from_position(at + fwd * 24.0 + right * 5.0 + Vector3.UP * 2.5, at + Vector3.UP * 7.0 - fwd * 10.0)
		"side":
			_camera.look_at_from_position(at + fwd * 6.0 + right * 11.0 + Vector3.UP * 3.0, at + Vector3.UP * 7.0 - fwd * 10.0 - right * 6.0)
		"high":
			_camera.look_at_from_position(at - fwd * 90.0 + right * 30.0 + Vector3.UP * 40.0, at + fwd * 20.0)

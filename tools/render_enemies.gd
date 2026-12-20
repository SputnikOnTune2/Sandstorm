extends Node3D
## Pictures of the enemy vehicles parked on sand, from the front and the back
## (docs/art-style.md, "Enemy vehicles"):
##   xvfb-run -a godot --rendering-driver vulkan --rendering-method mobile --path . --resolution 960x720 res://tools/render_enemies.tscn -- <out dir> [enemy ...]
## (A scene, not a -s script: the enemies need the game's autoloads.)
## Enemies: bike, buggy, siphon, cutter, escort, cargo, rig, tender (Hinge; tender1-3: at grudge 1-3), mother, tanker (the
## water tanker, not an enemy), ghost, wasp, sentinel (default: all).
## Writes <out dir>/<enemy>_front.png and <enemy>_back.png.

const ALL := ["bike", "buggy", "siphon", "cutter", "escort", "cargo", "rig", "tender", "mother", "tanker", "ghost", "wasp", "sentinel"]

var _out := ""
var _queue: Array[String] = []
var _scene: Node3D
var _camera: Camera3D
var _enemy: Node3D
var _name := ""
var _step := 0
var _wait := 0


func _process(_d: float) -> void:
	if _scene == null:
		var args := OS.get_cmdline_user_args()
		_out = args[0] if args.size() > 0 else "/tmp"
		for i in range(1, args.size()):
			_queue.append(args[i])
		if _queue.is_empty():
			_queue.assign(ALL)
		_scene = self
		World.add_environment(_scene)
		World.add_ground(_scene, Vector3.ZERO, 200.0)
		_camera = Camera3D.new()
		_camera.fov = 40.0
		_scene.add_child(_camera)
		_camera.current = true
		return
	if _wait > 0:
		_wait -= 1
		return
	if _enemy == null:
		if _queue.is_empty():
			get_tree().quit()
			return
		_name = _queue.pop_front()
		_enemy = _make(_name)
		_scene.add_child(_enemy)
		_step = 0
		_wait = 3
		return
	if _step == 0:
		print("%s: %d meshes" % [_name, _enemy.find_children("*", "MeshInstance3D", true, false).size()])
	var box := _bounds(_enemy)
	var size := box.size.length()
	var center := box.get_center()
	match _step:
		0:
			_camera.look_at_from_position(center + Vector3(-0.75, 0.45, -1.0).normalized() * size * 1.35, center, Vector3.UP)
			_wait = 3
		1:
			_save("front")
			_camera.look_at_from_position(center + Vector3(0.8, 0.55, 1.0).normalized() * size * 1.35, center, Vector3.UP)
			_wait = 3
		2:
			_save("back")
			_enemy.queue_free()
			_enemy = null
			_wait = 2
	_step += 1


func _make(enemy_name: String) -> Node3D:
	var e: Node3D
	var height := 0.9
	match enemy_name:
		"bike":
			e = RaiderBike.new()
		"buggy":
			e = ClanBuggy.new()
		"siphon":
			e = SiphonRaider.new()
			height = SiphonRaider.HEIGHT
		"cutter":
			e = ClanCutter.new()
			height = SiphonRaider.HEIGHT
		"escort", "cargo":
			var t := ConvoyTruck.new()
			t.kind = enemy_name
			e = t
			height = ConvoyTruck.HEIGHT
		"rig":
			e = WarRig.new()
			height = WarRig.HEIGHT
		"tender", "tender1", "tender2", "tender3":
			e = HingeRig.new()
			(e as HingeRig).grudge = int(enemy_name.trim_prefix("tender")) if enemy_name != "tender" else 0
			height = WarRig.HEIGHT
		"mother":
			e = OldMother.new()
			height = OldMother.HEIGHT
		"tanker":
			e = WaterTanker.new()
			height = WaterTanker.HEIGHT
		"ghost":
			e = GhostDrone.new()
			height = 3.0
		"sentinel":
			e = Sentinel.new()
			height = Sentinel.HEIGHT
		"wasp":
			e = SwarmDrone.new()
			(e as SwarmDrone).active = false
			height = 2.0
	if e is Enemy:
		(e as Enemy).max_health = 10.0     # No health bar in the picture.
	e.position = Vector3(0, height, 0)
	return e


func _bounds(node: Node) -> AABB:
	var box := AABB()
	var first := true
	for c in node.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if not mi.is_visible_in_tree():
			continue
		var b: AABB = mi.global_transform * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


func _save(view: String) -> void:
	var img := get_viewport().get_texture().get_image()
	var path := "%s/%s_%s.png" % [_out, _name, view]
	img.save_png(path)
	print("saved ", path)

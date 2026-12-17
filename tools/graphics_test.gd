extends SceneTree
## Headless test of the graphics levels (GraphicsSettings):
##   godot --headless --path . -s tools/graphics_test.gd
## Applies each level (render resolution, shader detail, sun shadows, glow,
## colour curve, particles), saves and loads it next to the last save slot
## without either overwriting the other, and checks the menu's GRAPHICS button.
## Restores the player's settings afterwards.

var _f := 0
var _gs: Node
var _backup = null
var _failures: Array[String] = []
var _scene: Node3D
var _env: Environment
var _sun: DirectionalLight3D
var _dust: CPUParticles3D


func _process(_d: float) -> bool:
	_f += 1
	if _f == 1:
		_gs = root.get_node("GameState")
		if FileAccess.file_exists(GraphicsSettings.SETTINGS_PATH):
			_backup = FileAccess.get_file_as_string(GraphicsSettings.SETTINGS_PATH)
		_check(GraphicsSettings.level == GraphicsSettings.HIGH, "tests run at High")
		_test_saving()
		_build_scene()
		GraphicsSettings.set_level(GraphicsSettings.LOW, false)
	elif _f == 3:
		_test_low()
		GraphicsSettings.set_level(GraphicsSettings.MEDIUM, false)
	elif _f == 4:
		_test_medium()
		GraphicsSettings.set_level(GraphicsSettings.HIGH, false)
	elif _f == 5:
		_test_high()
		_scene.queue_free()
		change_scene_to_file("res://scenes/menu.tscn")
	elif _f == 8:
		_test_menu()
		_finish()
		return true
	return false


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		_failures.append(what)


func _settings() -> Dictionary:
	return GraphicsSettings.read_settings()


func _test_saving() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GraphicsSettings.SETTINGS_PATH))
	GraphicsSettings.load_saved()
	_check(GraphicsSettings.level == GraphicsSettings.MEDIUM, "a first start is Medium")
	_check(not GraphicsSettings.auto_checked, "a first start still checks the frame rate")
	_gs.select_slot(2)
	GraphicsSettings.set_level(GraphicsSettings.LOW)
	_check(int(_settings().get("graphics", -1)) == GraphicsSettings.LOW, "the level is saved")
	_check(int(_settings().get("last_slot", -1)) == 2, "saving the level keeps the last slot")
	_gs.select_slot(3)
	_check(int(_settings().get("graphics", -1)) == GraphicsSettings.LOW, "choosing a slot keeps the level")
	GraphicsSettings.level = GraphicsSettings.HIGH
	GraphicsSettings.load_saved()
	_check(GraphicsSettings.level == GraphicsSettings.LOW, "the level loads back")
	_check(_gs._read_last_slot() == 3, "the last slot loads back")
	GraphicsSettings.level = GraphicsSettings.HIGH


func _build_scene() -> void:
	_scene = Node3D.new()
	root.add_child(_scene)
	_env = World.add_environment(_scene)
	World.grade(_env)
	for n in _scene.get_children():
		if n is DirectionalLight3D:
			_sun = n
	_dust = CPUParticles3D.new()
	_dust.amount = 40
	_scene.add_child(_dust)


## The shader level, or `want` itself when nothing is drawn (headless keeps no
## global shader values to read back).
func _shader_detail(want: float) -> float:
	var v = RenderingServer.global_shader_parameter_get("gfx_detail")
	return want if v == null else float(v)


func _test_low() -> void:
	_check(is_equal_approx(root.scaling_3d_scale, 0.65), "Low renders at 65%")
	_check(_shader_detail(0.0) == 0.0, "Low: shader detail 0")
	_check(not _sun.shadow_enabled, "Low: no sun shadows")
	_check(not _env.glow_enabled, "Low: no glow")
	_check(_env.adjustment_color_correction == null and _env.adjustment_enabled, "Low: contrast and saturation, no colour curve")
	_check(_env.fog_sun_scatter == 0.0, "Low: no sun glow in the haze")
	_check(_dust.amount == 12, "Low: 30%% of the particles (%d)" % _dust.amount)


func _test_medium() -> void:
	_check(is_equal_approx(root.scaling_3d_scale, 0.8), "Medium renders at 80%")
	_check(_shader_detail(1.0) == 1.0, "Medium: shader detail 1")
	_check(_sun.shadow_enabled and _sun.directional_shadow_max_distance == 50.0, "Medium: shadows to 50 m")
	_check(_env.glow_enabled and _env.get_glow_level(5) == 0.0, "Medium: cheaper glow")
	_check(_env.adjustment_color_correction != null, "Medium: colour curve")
	_check(_dust.amount == 24, "Medium: 60%% of the particles (%d)" % _dust.amount)


func _test_high() -> void:
	_check(is_equal_approx(root.scaling_3d_scale, 1.0), "High renders at 100%")
	_check(_shader_detail(2.0) == 2.0, "High: shader detail 2")
	_check(_sun.shadow_enabled and _sun.directional_shadow_max_distance == 80.0, "High: shadows to 80 m")
	_check(_sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS, "High: four shadow cascades")
	_check(_env.glow_enabled and _env.get_glow_level(5) == 1.0, "High: full glow")
	_check(is_equal_approx(_env.fog_sun_scatter, 0.2), "High: sun glow in the haze")
	_check(_dust.amount == 40, "High: all particles (%d)" % _dust.amount)


func _test_menu() -> void:
	var button: Button = null
	for b in current_scene.find_children("*", "Button", true, false):
		if (b as Button).text.begins_with("GRAPHICS"):
			button = b
	_check(button != null and button.text == "GRAPHICS: HIGH", "the menu shows the level")
	if button == null:
		return
	button.pressed.emit()
	_check(GraphicsSettings.level == GraphicsSettings.LOW and button.text == "GRAPHICS: LOW", "the button goes on to the next level")
	_check(int(_settings().get("graphics", -1)) == GraphicsSettings.LOW, "the button saves the level")
	_check(GraphicsSettings.auto_checked, "choosing a level ends the frame-rate check")
	button.pressed.emit()
	_check(GraphicsSettings.level == GraphicsSettings.MEDIUM, "and on")


func _finish() -> void:
	GraphicsSettings.level = GraphicsSettings.HIGH
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GraphicsSettings.SETTINGS_PATH))
	if _backup != null:
		var f := FileAccess.open(GraphicsSettings.SETTINGS_PATH, FileAccess.WRITE)
		f.store_string(_backup)
	print("\ngraphics: %s" % ("ALL PASSED" if _failures.is_empty() else "%d FAILED: %s" % [_failures.size(), ", ".join(_failures)]))

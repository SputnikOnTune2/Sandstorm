class_name PauseMenu
extends Control
## The pause menu of a mission road (the II button in the HUD, Esc, or the
## phone's back button; also when the app goes to the background):
## RESUME, RESTART ROAD, BACK TO <town> and the graphics level.
## The game stands still behind it (SceneTree.paused). Restart and back ask
## for a second press, like deleting a save. Both are like losing the road:
## the scrap collected is kept, cargo and armour are as you set off.

const TOWN_SCENE := "res://scenes/town.tscn"
const CONFIRM_TIME := 3.0
const WIDTH := 460.0

var mission: Mission

var _restart: Button
var _back: Button
var _gfx: Button
var _armed := ""   # "restart" / "back": waiting for the second press


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.55)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = MissionHud.PANEL
	box.border_color = Art.BRASS
	box.set_border_width_all(3)
	box.set_corner_radius_all(6)
	box.set_content_margin_all(28)
	panel.add_theme_stylebox_override("panel", box)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)

	var title := _label("PAUSED", 44, Art.BRASS)
	column.add_child(title)
	column.add_child(_label("%s  →  %s" % [mission.from_town, mission.to_town], 18, MissionHud.TEXT))

	var resume := _button("RESUME", 30, Art.NEON_CYAN)
	resume.pressed.connect(close)
	column.add_child(resume)
	_restart = _button("RESTART ROAD", 26, Art.BRASS)
	_restart.pressed.connect(func() -> void: _confirm("restart"))
	column.add_child(_restart)
	_back = _button("BACK TO " + mission.from_town.to_upper(), 26, Art.BRASS)
	_back.pressed.connect(func() -> void: _confirm("back"))
	column.add_child(_back)
	_gfx = _button("", 20, Art.SKY)
	_gfx.custom_minimum_size.y = 56
	_gfx.pressed.connect(_next_graphics)
	column.add_child(_gfx)
	var note := _label("Restart or turning back keeps your scrap;\ncargo and armour are as you set off.", 15, MissionHud.TEXT.darkened(0.2))
	column.add_child(note)


func _label(text: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l


func _button(text: String, font_size: int, ring: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(WIDTH, 72)   # far above the 48 px touch minimum
	b.add_theme_font_size_override("font_size", font_size)
	for state in ["normal", "hover", "pressed", "focus"]:
		var s := StyleBoxFlat.new()
		s.bg_color = Art.OIL if state != "pressed" else Art.COPPER.darkened(0.3)
		s.border_color = ring
		s.set_border_width_all(3 if state != "focus" else 0)
		s.set_corner_radius_all(4)
		if state == "focus":
			s.draw_center = false
		b.add_theme_stylebox_override(state, s)
	return b


## Opens the menu (nothing happens once the road is over).
func open() -> void:
	if visible or not mission.can_pause():
		return
	_disarm()
	_gfx.text = "GRAPHICS: %s" % GraphicsSettings.level_name()
	visible = true
	get_tree().paused = true
	Sfx.play("ui_click")


func close() -> void:
	if not visible:
		return
	visible = false
	get_tree().paused = false
	Sfx.play("ui_click")


func toggle() -> void:
	if visible:
		close()
	else:
		open()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo and (key.physical_keycode == KEY_ESCAPE or key.physical_keycode == KEY_P):
			close()
			get_viewport().set_input_as_handled()


## Restart and back need a second press within CONFIRM_TIME.
func _confirm(what: String) -> void:
	if _armed != what:
		_disarm()
		_armed = what
		var b := _restart if what == "restart" else _back
		b.text = "SURE? TAP AGAIN"
		b.add_theme_color_override("font_color", Art.RUSTBORN_RED.lightened(0.35))
		Sfx.play("ui_tick")
		get_tree().create_timer(CONFIRM_TIME).timeout.connect(func() -> void:
			if is_instance_valid(self) and _armed == what:
				_disarm())
		return
	Sfx.play("ui_click")
	get_tree().paused = false
	mission.give_up()
	if what == "restart":
		get_tree().reload_current_scene()
	else:
		get_tree().change_scene_to_file(TOWN_SCENE)


func _disarm() -> void:
	_armed = ""
	_restart.text = "RESTART ROAD"
	_back.text = "BACK TO " + mission.from_town.to_upper()
	_restart.remove_theme_color_override("font_color")
	_back.remove_theme_color_override("font_color")


func _next_graphics() -> void:
	GraphicsSettings.auto_checked = true
	GraphicsSettings.set_level((GraphicsSettings.level + 1) % GraphicsSettings.NAMES.size())
	_gfx.text = "GRAPHICS: %s" % GraphicsSettings.level_name()
	Sfx.play("ui_click")

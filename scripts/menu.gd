extends Control
## Start menu: continue the last journey, pick one of the save slots (play,
## start a new game in an empty slot, delete), or the driving test arena.

const TOWN := "res://scenes/town.tscn"
const TEST_ARENA := "res://scenes/test_arena.tscn"
const TITLE_ART := "res://art/menu/title.jpg"
## Seconds a DELETE button waits for its second, confirming press.
const CONFIRM_TIME := 3.0

const ROW_HEIGHT := 80.0
const INFO_WIDTH := 640.0
const BUTTON_WIDTH := 170.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Sfx.play_music("menu")
	var bg := ColorRect.new()
	bg.color = Art.OIL
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_add_backdrop()

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	center.add_child(column)

	var title := Label.new()
	title.text = "SANDSTORM"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 60)
	title.add_theme_color_override("font_color", Art.BRASS)
	title.add_theme_constant_override("outline_size", 12)
	title.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.04, 0.9))
	column.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "Prototype"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 20)
	subtitle.add_theme_color_override("font_color", Art.SKY)
	subtitle.add_theme_constant_override("outline_size", 6)
	subtitle.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.04, 0.9))
	column.add_child(subtitle)

	if GameState.has_save():
		var where := "CONTINUE  ·  SLOT %d  ·  %s  ·  %d XMR" % [GameState.slot, TradeData.town_name(GameState.town).to_upper(), GameState.xmr]
		var cont := _button(where, Vector2(0, 88), 28)
		cont.pressed.connect(func() -> void: get_tree().change_scene_to_file(TOWN))
		column.add_child(cont)

	for n in range(1, GameState.SLOTS + 1):
		column.add_child(_slot_row(n))

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 12)
	column.add_child(bottom)
	var arena := _button("TEST ARENA", Vector2(0, 64), 24)
	arena.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	arena.pressed.connect(func() -> void: get_tree().change_scene_to_file(TEST_ARENA))
	bottom.add_child(arena)
	# Graphics level (GraphicsSettings): each press goes one level on, applied
	# and saved at once. Choosing one also ends the first mission's automatic check.
	var gfx := _button(_graphics_text(), Vector2(BUTTON_WIDTH * 2 + 12, 64), 22)
	gfx.pressed.connect(func() -> void:
		GraphicsSettings.auto_checked = true
		GraphicsSettings.set_level((GraphicsSettings.level + 1) % GraphicsSettings.NAMES.size())
		gfx.text = _graphics_text()
		Sfx.play("ui_click"))
	bottom.add_child(gfx)


func _graphics_text() -> String:
	return "GRAPHICS: %s" % GraphicsSettings.level_name()


## The title picture (tools/render_menu.gd), darkened down the middle so the
## buttons read, and a little at the top and bottom.
func _add_backdrop() -> void:
	if not ResourceLoader.exists(TITLE_ART):
		return
	var pic := TextureRect.new()
	pic.texture = load(TITLE_ART)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pic)
	for across: bool in [true, false]:
		var gradient := Gradient.new()
		if across:   # dark in the middle column, clear at the sides
			gradient.offsets = PackedFloat32Array([0.0, 0.22, 0.5, 0.78, 1.0])
			gradient.colors = PackedColorArray([Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.25), Color(0, 0, 0, 0.35), Color(0, 0, 0, 0.25), Color(0, 0, 0, 0.0)])
		else:
			gradient.offsets = PackedFloat32Array([0.0, 0.15, 0.85, 1.0])
			gradient.colors = PackedColorArray([Color(0, 0, 0, 0.35), Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.4)])
		var tex := GradientTexture2D.new()
		tex.gradient = gradient
		tex.fill_from = Vector2.ZERO
		tex.fill_to = Vector2(1, 0) if across else Vector2(0, 1)
		var shade := TextureRect.new()
		shade.texture = tex
		shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		shade.stretch_mode = TextureRect.STRETCH_SCALE
		shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(shade)


func _slot_row(n: int) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var info := GameState.slot_info(n)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(INFO_WIDTH, ROW_HEIGHT)
	var box := StyleBoxFlat.new()
	box.bg_color = Art.OIL.lightened(0.08)
	box.set_corner_radius_all(6)
	box.content_margin_left = 18
	box.content_margin_right = 18
	if n == GameState.slot and not info.is_empty():
		box.border_color = Art.BRASS
		box.set_border_width_all(2)
	panel.add_theme_stylebox_override("panel", box)
	row.add_child(panel)
	var lines := VBoxContainer.new()
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(lines)
	var head := Label.new()
	head.add_theme_font_size_override("font_size", 24)
	head.add_theme_color_override("font_color", Art.SAND)
	lines.add_child(head)
	var detail := Label.new()
	detail.add_theme_font_size_override("font_size", 17)
	detail.add_theme_color_override("font_color", Art.SKY)
	lines.add_child(detail)

	if info.is_empty():
		head.text = "SLOT %d" % n
		detail.text = "Empty"
		var start := _button("NEW GAME", Vector2(BUTTON_WIDTH * 2 + 12, ROW_HEIGHT), 24)
		start.pressed.connect(func() -> void:
			GameState.select_slot(n)
			GameState.new_game()
			get_tree().change_scene_to_file(TOWN))
		row.add_child(start)
		return row

	if info.get("damaged", false):
		head.text = "SLOT %d  ·  DAMAGED" % n
		detail.text = "The save can't be read"
	else:
		head.text = "SLOT %d  ·  %s  ·  %d XMR" % [n, TradeData.town_name(info["town"]).to_upper(), info["xmr"]]
		var parts: Array[String] = ["Heat %d" % info["heat"], "★ %d" % info["stars"]]
		if info["trophies"] > 0:
			parts.append("%d trophies" % info["trophies"] if info["trophies"] != 1 else "1 trophy")
		if info["saved_at"] > 0:
			parts.append(_when(info["saved_at"]))
		detail.text = "  ·  ".join(parts)

	var play := _button("PLAY", Vector2(BUTTON_WIDTH, ROW_HEIGHT), 26)
	play.disabled = info.get("damaged", false)
	play.pressed.connect(func() -> void:
		GameState.play_slot(n)
		get_tree().change_scene_to_file(TOWN))
	row.add_child(play)

	var delete := _button("DELETE", Vector2(BUTTON_WIDTH, ROW_HEIGHT), 22)
	var armed := [false]
	delete.pressed.connect(func() -> void:
		if armed[0]:
			GameState.delete_slot(n)
			get_tree().reload_current_scene()
			return
		armed[0] = true
		delete.text = "SURE?"
		delete.add_theme_color_override("font_color", Art.RUSTBORN_RED.lightened(0.35))
		get_tree().create_timer(CONFIRM_TIME).timeout.connect(func() -> void:
			if is_instance_valid(delete):
				armed[0] = false
				delete.text = "DELETE"
				delete.remove_theme_color_override("font_color")))
	row.add_child(delete)
	return row


## "6 Dec 14:30" in local time.
func _when(unix: int) -> String:
	var bias: int = Time.get_time_zone_from_system().get("bias", 0)
	var d := Time.get_datetime_dict_from_unix_time(unix + bias * 60)
	const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
	return "%d %s %02d:%02d" % [d["day"], MONTHS[d["month"] - 1], d["hour"], d["minute"]]


func _button(label: String, size: Vector2, font_size: int) -> Button:
	var button := Button.new()
	button.text = label
	button.custom_minimum_size = size   # Rows are 80 px: far above the 48 px touch minimum.
	button.add_theme_font_size_override("font_size", font_size)
	return button

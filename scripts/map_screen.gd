extends Control
## Zone 2 map (docs/zone2.md): pins for the towns, lines for the roads. Tap a road
## that starts where you are, read what it tests, and drive it. Roads that aren't
## built yet are dashed. Built in code; touch targets are at least 64 px.

const TOWN_SCENE := "res://scenes/town.tscn"
const TEXT := Color(1.0, 0.96, 0.88)
const PANEL := Color(0.12, 0.10, 0.09, 0.9)
const LAND := Color("8a6a45")
const BUTTON_H := 64

var _here: String
var _selected: String = ""
var _map: MapView
var _road_buttons: Dictionary = {}   # road id -> Button
var _title: Label
var _route: Label
var _tests: Label
var _desc: Label
var _stars: Label
var _warn: Label
var _job: Label
var _drive: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_here = GameState.map_start()
	Sfx.play_music("town")
	_build()
	var roads := TradeData.map_roads_from(_here)
	for id in roads:
		if GameState.map_road_open(id, _here):
			_select(id)
			break
	if _selected == "" and not roads.is_empty():
		_select(roads[0])


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = LAND.darkened(0.55)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 14)
	margin.add_child(root)

	var header := HBoxContainer.new()
	root.add_child(header)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(titles)
	titles.add_child(_label("PAST THE SUNRISE GATE", 40, Art.BRASS.lightened(0.2)))
	titles.add_child(_label("You are at %s. Every road out here is hard." % TradeData.town_name(_here), 18, TEXT.darkened(0.15)))
	var xmr := _label("%d XMR" % GameState.xmr, 32, Art.BRASS.lightened(0.2))
	xmr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(xmr)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(24, 0)
	header.add_child(gap)
	var back := _button("BACK", func() -> void: get_tree().change_scene_to_file(TOWN_SCENE))
	back.custom_minimum_size = Vector2(120, BUTTON_H)
	header.add_child(back)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	root.add_child(body)

	_map = MapView.new()
	_map.here = _here
	_map.custom_minimum_size = Vector2(520, 0)
	_map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map.clip_contents = true
	body.add_child(_map)
	# A button on every road that starts here (the lines themselves are too thin for thumbs).
	for id in TradeData.map_roads_from(_here):
		var b := _button(String(TradeData.map_road_info(id, _here)["name"]).to_upper(), _select.bind(id))
		b.toggle_mode = true
		b.add_theme_font_size_override("font_size", 17)
		_style_road_button(b)
		_map.add_child(b)
		_road_buttons[id] = b
	_map.resized.connect(_place_road_buttons)

	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL
	style.border_color = Art.BRASS.darkened(0.3)
	style.set_border_width_all(2)
	style.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", style)
	panel.custom_minimum_size = Vector2(360, 0)
	body.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	_title = _label("", 28, Art.BRASS.lightened(0.25))
	box.add_child(_title)
	_route = _label("", 18, TEXT)
	box.add_child(_route)
	_tests = _label("", 18, Art.NEON_CYAN.lightened(0.3))
	box.add_child(_tests)
	_desc = _label("", 16, TEXT.darkened(0.1))
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_desc)
	_stars = _label("", 16, Art.BRASS.lightened(0.2))
	box.add_child(_stars)
	_warn = _label("", 15, Art.NEON_MAGENTA.lightened(0.3))
	_warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_warn)
	_job = _label("", 16, Art.NEON_CYAN.lightened(0.3))
	_job.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_job)
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(fill)
	# The new car, until it is bought: what Gristle's deal still needs.
	if not GameState.is_boilerback():
		var status := MapScreenText.boilerback_status()
		var deal := _label("THE BOILERBACK", 18, (Art.NEON_MAGENTA if status["ready"] else Art.BRASS).lightened(0.2))
		box.add_child(deal)
		var deal_text := _label(String(status["long"]), 14, TEXT.darkened(0.1))
		deal_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(deal_text)
	_drive = _button("DRIVE", _drive_selected)
	_drive.custom_minimum_size = Vector2(0, 84)
	_drive.add_theme_font_size_override("font_size", 30)
	box.add_child(_drive)
	# Prototype: zone 2 is unfinished, so don't leave a player stuck in a town with no built road.
	if TradeData.TOWNS.has(_here) and not _any_built_road():
		var proto := _button("BACK TO CINDER CROSS\n(prototype)", func() -> void:
			GameState.prototype_back_to_zone1()
			get_tree().change_scene_to_file(TOWN_SCENE))
		proto.add_theme_font_size_override("font_size", 16)
		proto.custom_minimum_size = Vector2(0, 72)
		box.add_child(proto)


func _any_built_road() -> bool:
	for id in TradeData.map_roads_from(_here):
		if TradeData.map_road_built(id, _here):
			return true
	return false


func _place_road_buttons() -> void:
	for id in _road_buttons:
		var mid := _map.road_label(id)
		var b: Button = _road_buttons[id]
		b.size = Vector2(maxf(b.get_minimum_size().x, 150.0), BUTTON_H)
		b.position = mid - b.size * 0.5


## Road labels on the map: dark plates with a brass edge; cyan when chosen.
func _style_road_button(b: Button) -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.13, 0.09, 0.06, 0.88)
		var chosen: bool = state == "pressed" or state == "hover_pressed"
		st.border_color = Art.NEON_CYAN if chosen else Art.BRASS.darkened(0.1)
		st.set_border_width_all(0 if state == "focus" else (3 if chosen else 2))
		st.draw_center = state != "focus"
		st.set_corner_radius_all(5)
		st.content_margin_left = 14
		st.content_margin_right = 14
		b.add_theme_stylebox_override(state, st)
	b.add_theme_color_override("font_color", TEXT)
	b.add_theme_color_override("font_pressed_color", Color("bff6ff"))
	b.add_theme_color_override("font_hover_pressed_color", Color("bff6ff"))


func _select(id: String) -> void:
	_selected = id
	_map.selected = id
	_map.queue_redraw()
	for rid in _road_buttons:
		(_road_buttons[rid] as Button).set_pressed_no_signal(rid == id)
	var r := TradeData.map_road_info(id, _here)
	var to := TradeData.map_road_end(id, _here)
	var built := TradeData.map_road_built(id, _here)
	var lock := GameState.map_road_lock(id)
	var open := built and lock == ""
	_title.text = String(r["name"]).to_upper()
	_route.text = "%s  →  %s" % [TradeData.town_name(_here), TradeData.town_name(to)]
	_tests.text = "Tests: %s" % r["tests"]
	_desc.text = r["desc"]
	var best := int(GameState.best_stars.get(TradeData.map_road_key(id, _here), 0))
	_stars.text = ("Best: " + "★".repeat(best) + "☆".repeat(3 - best)) if best > 0 else ""
	_stars.visible = best > 0
	if not built and not r.get("one_way", false) and TradeData.map_road_built(id, to):
		_warn.text = "Only built from %s so far. The way back comes later." % TradeData.town_name(to)
	elif not built:
		_warn.text = "This road isn't built yet."
	elif lock != "":
		_warn.text = lock
	elif id == "road_home" and GameState.hinge_grudge > 0:
		var g := GameState.hinge_grudge_info()
		_warn.text = "Hinge's grudge %d: %s, now with %s." % [GameState.hinge_grudge, g["name"], g["adds"]]
	elif _here == TradeData.ENTRY_NODE:
		_warn.text = "The only way back to Cinder Cross is the Road Home from Holdfast Dam, and only in a car that can outrun what waits at the gate."
	else:
		_warn.text = ""
	_warn.visible = _warn.text != ""
	_drive.disabled = not open
	_drive.text = "DRIVE" if open else ("LOCKED" if built else "NOT BUILT YET")
	# The job taken on the town's board, if it's for this road.
	_job.text = ""
	if GameState.job_on_road(TradeData.map_road_key(id, _here)):
		var j: Dictionary = TradeData.JOBS[GameState.active_job]
		_job.text = "YOUR JOB here: %s (+%d XMR)" % [j["text"], int(j["reward"])]
	_job.visible = _job.text != ""


func _drive_selected() -> void:
	if _selected == "" or not GameState.map_road_open(_selected, _here):
		return
	GameState.select_map_road(_selected, _here)
	get_tree().change_scene_to_file(String(TradeData.map_road_info(_selected, _here)["scene"]))


func _label(text: String, size_px: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", color)
	return l


func _button(text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(110, BUTTON_H)
	b.add_theme_font_size_override("font_size", 22)
	b.pressed.connect(on_press)
	return b


## The drawn map: the land (shaders/map_land.gdshader) under an ink layer with
## the roads (curved; solid if built, dashed if not, chevrons one way), the
## Sunrise Gate's wall, town badges, YOU ARE HERE, the Boilerback badge on
## Rustcradle while the new car hasn't been bought, and a compass.
class MapView extends Control:
	const LAND_SHADER := preload("res://shaders/map_land.gdshader")
	const INK := Color(0.13, 0.09, 0.06)
	const ROAD := Color("ead6a4")
	## How far each road bows out to its left, as a share of its length.
	const BEND := {"spillway": 0.0, "glass_road": -0.1, "chrome_scar": 0.08, "slag_run": 0.12}
	## Where a road's button sits along it (0..1; default the middle). The Road
	## Home's middle is the Sunrise Gate itself, so its button sits east of it.
	const LABEL_T := {"road_home": 0.27}
	## Town badges: ring colour and icon.
	const BADGES := {
		"sunrise_gate": [Color("b0603a"), "gate"],
		"holdfast_dam": [Color("c9b04a"), "gear"],
		"lumen_vault": [Color("00e5ff"), "chip"],
		"rustcradle": [Color("c8452f"), "flame"],
		"cinder_cross": [Color("d08a3a"), "cactus"],
	}

	var here := ""
	var selected := ""
	var _land: ColorRect
	var _ink: Control
	var _material: ShaderMaterial

	func _ready() -> void:
		_material = ShaderMaterial.new()
		_material.shader = LAND_SHADER
		_land = ColorRect.new()
		_land.material = _material
		_land.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_land.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(_land)
		_ink = Control.new()
		_ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ink.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_ink.draw.connect(_draw_ink)
		add_child(_ink)
		move_child(_land, 0)
		move_child(_ink, 1)

	func _process(_delta: float) -> void:
		_ink.queue_redraw()   # the pulsing rings

	func pin_pos(id: String) -> Vector2:
		var p: Vector2 = TradeData.MAP_NODES[id]["pos"]
		return Vector2(lerpf(90.0, size.x - 90.0, p.x), lerpf(70.0, size.y - 80.0, p.y))

	## The bend point of a road's curve.
	func road_ctrl(id: String) -> Vector2:
		var r: Dictionary = TradeData.MAP_ROADS[id]
		var a := pin_pos(r["from"])
		var b := pin_pos(r["to"])
		if id == "spillway":   # down the riverbed, which sags south of the straight line
			return (a + b) * 0.5 + Vector2(0, 0.12 * size.y)
		if id == "road_home":   # through the Sunrise Gate: the curve passes it halfway
			return pin_pos(TradeData.ENTRY_NODE) * 2.0 - (a + b) * 0.5
		return (a + b) * 0.5 + (b - a).orthogonal() * float(BEND.get(id, 0.0))

	func road_point(id: String, t: float) -> Vector2:
		var r: Dictionary = TradeData.MAP_ROADS[id]
		var a := pin_pos(r["from"])
		var b := pin_pos(r["to"])
		var c := road_ctrl(id)
		return a.lerp(c, t).lerp(c.lerp(b, t), t)

	func road_mid(id: String) -> Vector2:
		return road_point(id, 0.5)

	func road_label(id: String) -> Vector2:
		return road_point(id, float(LABEL_T.get(id, 0.5)))

	func _road_line(id: String) -> PackedVector2Array:
		var pts := PackedVector2Array()
		for i in 25:
			pts.append(road_point(id, i / 24.0))
		return pts

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED and _material != null:
			_material.set_shader_parameter("map_size", size)
			_material.set_shader_parameter("gate", pin_pos("sunrise_gate"))
			_material.set_shader_parameter("dam", pin_pos("holdfast_dam"))
			_material.set_shader_parameter("rust", pin_pos("rustcradle"))
			_material.set_shader_parameter("vault", pin_pos("lumen_vault"))
			_material.set_shader_parameter("river_ctrl", road_ctrl("spillway"))
			# The glass plain and the slag field lie off to the side of their roads.
			_material.set_shader_parameter("glass_at", road_mid("glass_road") + Vector2(70, -20))
			_material.set_shader_parameter("slag_at", road_mid("slag_run") + Vector2(-50, 0))

	func _draw_ink() -> void:
		var font := ThemeDB.fallback_font
		var t := Time.get_ticks_msec() * 0.001
		_draw_wall(font)
		# Roads: the selected one glows, then dark casing, then the road.
		for id in TradeData.MAP_ROADS:
			var r: Dictionary = TradeData.MAP_ROADS[id]
			var line := _road_line(id)
			var built := TradeData.map_road_built(id, r["from"]) or TradeData.map_road_built(id, r["to"])
			if id == selected:
				var pulse := 0.75 + 0.25 * sin(t * 4.0)
				_ink.draw_polyline(line, Color(0.0, 0.9, 1.0, 0.18 * pulse), 26.0, true)
				_ink.draw_polyline(line, Color(0.0, 0.9, 1.0, 0.45 * pulse), 16.0, true)
			if built:
				_ink.draw_polyline(line, Color(INK, 0.85), 11.0, true)
				_ink.draw_polyline(line, ROAD if id != selected else ROAD.lerp(Color("bff6ff"), 0.5), 6.0, true)
				for i in range(1, 24, 2):   # centre line
					_ink.draw_line(line[i], line[i + 1].lerp(line[i], 0.4), Color(INK, 0.45), 1.5, true)
			else:
				for i in range(0, 24, 2):
					_ink.draw_line(line[i], line[i + 1], Color(INK, 0.55), 6.0, true)
					_ink.draw_line(line[i], line[i + 1], Color(ROAD, 0.55), 3.0, true)
			# Chevrons while only one direction can be driven.
			if r.get("one_way", false) or (built and not TradeData.map_road_built(id, r["to"])):
				for k: float in [0.3, 0.7]:
					var p := road_point(id, k)
					var dir := (road_point(id, k + 0.02) - p).normalized()
					var side := dir.orthogonal() * 8.0
					_ink.draw_polyline(PackedVector2Array([p - dir * 6.0 + side, p + dir * 4.0, p - dir * 6.0 - side]), INK, 3.0, true)
		_draw_boilerback(font, t)
		for id in TradeData.MAP_NODES:
			_draw_pin(id, font, t)
		_draw_compass(font)

	## The wall the Sunrise Gate sits in (Cinder Cross lies west of it).
	func _draw_wall(_font: Font) -> void:
		var g := pin_pos("sunrise_gate")
		var x := g.x - 34.0
		# From the north edge to a little south of the gate, then crumbled away.
		var end_y := g.y + 120.0
		var pts := PackedVector2Array()
		for i in 15:
			var y := lerpf(18.0, end_y, i / 14.0)
			pts.append(Vector2(x + sin(i * 1.7) * 3.0, y))
		for i in 14:
			var a := 0.8 if i < 11 else 0.8 - (i - 10) * 0.18   # fading at the broken end
			if i < 11 or i % 2 == 0:
				_ink.draw_line(pts[i], pts[i + 1], Color(INK, a), 7.0, true)
			var m := pts[i].lerp(pts[i + 1], 0.5)   # crenellations on the west face
			_ink.draw_rect(Rect2(m + Vector2(-9, -3), Vector2(5, 6)), Color(INK, a))

	func _draw_pin(id: String, font: Font, t: float) -> void:
		var p := pin_pos(id)
		var badge: Array = BADGES.get(id, [TEXT, ""])
		var ring: Color = badge[0]
		if id == here:
			var k := fmod(t * 0.8, 1.0)
			_ink.draw_arc(p, 30.0 + 22.0 * k, 0.0, TAU, 48, Color(0.0, 0.9, 1.0, 0.8 * (1.0 - k)), 3.0, true)
			_ink.draw_arc(p, 31.0, 0.0, TAU, 48, Art.NEON_CYAN, 3.0, true)
		_ink.draw_circle(p + Vector2(2, 3), 25.0, Color(0, 0, 0, 0.35))   # shadow
		_ink.draw_circle(p, 25.0, INK)
		_ink.draw_arc(p, 22.0, 0.0, TAU, 40, ring, 4.0, true)
		_draw_icon(String(badge[1]), p, ring)
		var town := TradeData.TOWNS.has(id)
		var name := String(TradeData.MAP_NODES[id]["name"])
		_text(font, p + Vector2(-150, 50), name.to_upper(), 19, TEXT if town or id == TradeData.ENTRY_NODE else TEXT.darkened(0.4), HORIZONTAL_ALIGNMENT_CENTER, 300, true)
		if town:
			var faction := String(TradeData.TOWNS[id]["faction"])
			_text(font, p + Vector2(-150, 68), faction, 13, ring.lerp(TEXT, 0.45), HORIZONTAL_ALIGNMENT_CENTER, 300, true)
		if id == here:
			var tag := Rect2(p + Vector2(-62, -62), Vector2(124, 24))
			_ink.draw_rect(tag, Color(INK, 0.85))
			_ink.draw_rect(tag, Art.NEON_CYAN, false, 2.0)
			_text(font, tag.position + Vector2(0, 18), "YOU ARE HERE", 14, Art.NEON_CYAN, HORIZONTAL_ALIGNMENT_CENTER, tag.size.x, false)

	func _draw_icon(kind: String, p: Vector2, col: Color) -> void:
		match kind:
			"gear":   # Brass Covenant: a gear
				var pts := PackedVector2Array()
				for i in 32:
					var a := i * TAU / 32.0
					pts.append(p + Vector2(cos(a), sin(a)) * (11.0 if (i / 2) % 2 == 0 else 8.0))
				_ink.draw_colored_polygon(pts, col)
				_ink.draw_circle(p, 3.5, INK)
			"chip":   # Neon Remnant: a chip
				_ink.draw_rect(Rect2(p - Vector2(8, 8), Vector2(16, 16)), col, false, 2.5)
				_ink.draw_rect(Rect2(p - Vector2(3.5, 3.5), Vector2(7, 7)), Art.NEON_MAGENTA)
				for k: float in [-4.0, 0.0, 4.0]:
					_ink.draw_line(p + Vector2(k, -8), p + Vector2(k, -12), col, 2.0)
					_ink.draw_line(p + Vector2(k, 8), p + Vector2(k, 12), col, 2.0)
					_ink.draw_line(p + Vector2(-8, k), p + Vector2(-12, k), col, 2.0)
					_ink.draw_line(p + Vector2(8, k), p + Vector2(12, k), col, 2.0)
			"flame":   # Rustborn clans: the forge flame
				_ink.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -13), p + Vector2(7, -2), p + Vector2(8, 6), p + Vector2(0, 11), p + Vector2(-8, 6), p + Vector2(-7, -3), p + Vector2(-3, 1)]), col)
				_ink.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -3), p + Vector2(4, 4), p + Vector2(0, 9), p + Vector2(-4, 4)]), Color("ffb347"))
			"cactus":   # Cinder Cross: Ma Tallow's cactus
				_ink.draw_rect(Rect2(p + Vector2(-2.5, -12), Vector2(5, 23)), col)
				_ink.draw_rect(Rect2(p + Vector2(-9, -4), Vector2(4, 8)), col)
				_ink.draw_rect(Rect2(p + Vector2(-9, 2), Vector2(9, 3)), col)
				_ink.draw_rect(Rect2(p + Vector2(5, -8), Vector2(4, 8)), col)
				_ink.draw_rect(Rect2(p + Vector2(0, -2), Vector2(9, 3)), col)
			"gate":   # the Sunrise Gate: an arch
				_ink.draw_rect(Rect2(p + Vector2(-11, -6), Vector2(22, 16)), col)
				_ink.draw_rect(Rect2(p + Vector2(-5, -1), Vector2(10, 11)), INK)
				_ink.draw_circle(p + Vector2(0, -1), 5.0, INK)
				for k: float in [-11.0, -3.0, 5.0]:
					_ink.draw_rect(Rect2(p + Vector2(k, -11), Vector2(6, 5)), col)

	## Gristle's deal: a badge by Rustcradle until the Boilerback is bought.
	func _draw_boilerback(font: Font, t: float) -> void:
		if GameState.is_boilerback():
			return
		var town := String(TradeData.BOILERBACK["town"])
		var p := pin_pos(town)
		var status := MapScreenText.boilerback_status()
		var ready: bool = status["ready"]
		var glow := Art.NEON_MAGENTA if ready else Art.BRASS.lightened(0.2)
		var pulse := 0.5 + 0.5 * sin(t * 3.0)
		_ink.draw_arc(p, 36.0 + 4.0 * pulse, 0.0, TAU, 48, Color(glow, 0.35 + 0.4 * pulse), 3.0, true)
		# Up and to the left of the pin, in the open land between it and Cinder
		# Cross (the road buttons out of Rustcradle sit on its right).
		var box := Rect2(p + Vector2(-178, -108), Vector2(176, 56))
		_ink.draw_dashed_line(box.position + box.size - Vector2(30, 0), p + Vector2(-16, -20), Color(glow, 0.8), 2.0, 6.0)
		_ink.draw_rect(Rect2(box.position + Vector2(3, 4), box.size), Color(0, 0, 0, 0.35))
		_ink.draw_rect(box, Color(INK, 0.92))
		_ink.draw_rect(box, glow, false, 2.0)
		_draw_car(box.position + Vector2(28, 26), glow)
		_text(font, box.position + Vector2(54, 25), "BOILERBACK", 16, glow, HORIZONTAL_ALIGNMENT_LEFT, 120, false)
		_text(font, box.position + Vector2(54, 44), String(status["short"]), 13, TEXT, HORIZONTAL_ALIGNMENT_LEFT, 120, false)
		var tab := Rect2(box.position + Vector2(10, -18), Vector2(74, 18))
		_ink.draw_rect(tab, glow)
		_text(font, tab.position + Vector2(0, 14), "NEW CAR", 12, INK, HORIZONTAL_ALIGNMENT_CENTER, tab.size.x, false)

	## A little side-on car with a boiler.
	func _draw_car(c: Vector2, col: Color) -> void:
		_ink.draw_rect(Rect2(c + Vector2(-18, -4), Vector2(36, 10)), col)
		_ink.draw_rect(Rect2(c + Vector2(-8, -12), Vector2(14, 8)), col)
		_ink.draw_rect(Rect2(c + Vector2(9, -14), Vector2(4, 10)), col)   # stack
		_ink.draw_colored_polygon(PackedVector2Array([c + Vector2(18, -4), c + Vector2(25, 6), c + Vector2(18, 6)]), col)   # plough
		for x: float in [-11.0, 11.0]:
			_ink.draw_circle(c + Vector2(x, 7), 5.5, INK)
			_ink.draw_circle(c + Vector2(x, 7), 4.0, col.darkened(0.3))

	func _draw_compass(font: Font) -> void:
		var c := Vector2(size.x - 56.0, 60.0)
		_ink.draw_circle(c, 30.0, Color(INK, 0.25))
		_ink.draw_arc(c, 30.0, 0.0, TAU, 40, Color(INK, 0.7), 2.0, true)
		for i in 4:
			var d := Vector2.UP.rotated(i * PI / 2.0)
			var s := d.orthogonal() * 6.0
			var tip_col := Art.RUSTBORN_RED if i == 0 else Color(INK, 0.85)
			_ink.draw_colored_polygon(PackedVector2Array([c + d * 26.0, c + s, c - s]), tip_col)
		_text(font, c + Vector2(-20, -36), "N", 16, INK, HORIZONTAL_ALIGNMENT_CENTER, 40, false)

	## Text with a dark outline (so it reads on any part of the land).
	func _text(font: Font, pos: Vector2, s: String, px: int, col: Color, align: HorizontalAlignment, width: float, outline: bool) -> void:
		if outline:
			_ink.draw_string_outline(font, pos, s, align, width, px, 5, Color(INK, 0.9))
		_ink.draw_string(font, pos, s, align, width, px, col)


## Wording of the Boilerback deal for the map (badge and side panel).
class MapScreenText:
	static func boilerback_status() -> Dictionary:
		var missing := GameState.boilerback_missing()
		var towns := GameState.zone2_towns_visited()
		var all := TradeData.ZONE2_TOWNS.size()
		if missing.is_empty():
			return {"ready": true, "short": "READY TO BUY", "long": "Gristle's deal is ready: drive to Rustcradle and trade your car in."}
		if not GameState.boilerback_unlocked():
			var rest := missing.slice(1)   # [0] is the towns
			return {"ready": false, "short": "towns %d / %d" % [towns, all], "long": "Gristle in Rustcradle builds you something meaner once you've seen all three towns out here (%d / %d)." % [towns, all] + ("" if rest.is_empty() else " Also needed: %s." % ", ".join(rest))}
		return {"ready": false, "short": "deal open", "long": "Gristle's deal is open in Rustcradle. Still needed: %s." % ", ".join(missing)}

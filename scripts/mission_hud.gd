class_name MissionHud
extends Control
## Mission overlay (any Mission): distance bar with markers, timer, an
## optional extra bar (e.g. tanker health), alerts and warnings,
## banners and the result screen (stars, time, scrap, crates; ON TO <town> or RETRY / BACK TO TOWN).

const MENU_SCENE := "res://scenes/menu.tscn"
const TOWN_SCENE := "res://scenes/town.tscn"
const TEXT := Color(1.0, 0.96, 0.88)
const PANEL := Color(0.17, 0.14, 0.13, 0.85)
const RESULT_DELAY := 1.2

var mission: Mission

var _banner_text: String = ""
var _banner_color: Color = Color.WHITE
var _banner_time: float = 0.0
var _result_timer: float = 0.0
var _retry_rect := Rect2()
var _menu_rect := Rect2()
var _road_key := ""   # this road's key, for the job line (GameState.job_on_road)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	mission.banner.connect(_on_banner)
	_road_key = GameState.current_road_key()


func _on_banner(text: String, color: Color) -> void:
	_banner_text = text
	_banner_color = color
	_banner_time = 1.8 if text.length() > 2 else 0.9


func _process(delta: float) -> void:
	_banner_time -= delta
	if _finished():
		_result_timer += delta
	queue_redraw()


func _finished() -> bool:
	return mission.state == Mission.State.WON or mission.state == Mission.State.LOST


func _results_visible() -> bool:
	return _finished() and _result_timer >= RESULT_DELAY


func _input(event: InputEvent) -> void:
	if not _results_visible():
		return
	if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		var pos := (event as InputEventScreenTouch).position
		if _retry_rect.has_point(pos):
			_primary_action()
		elif _menu_rect.has_point(pos):
			get_tree().change_scene_to_file(TOWN_SCENE)   # Lost: back to the town you set off from.
	elif event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo and (key.physical_keycode == KEY_ENTER or key.physical_keycode == KEY_SPACE):
			_primary_action()


## Won: drive on to the next town. Lost: restart the whole mission.
func _primary_action() -> void:
	Sfx.play("ui_click")
	if mission.state == Mission.State.WON:
		get_tree().change_scene_to_file(TOWN_SCENE)
	else:
		get_tree().reload_current_scene()


func _draw() -> void:
	if mission == null or mission.car == null:
		return
	var font := ThemeDB.fallback_font
	_draw_edge_glow()
	_draw_hit_flash()
	_draw_distance_bar(font)
	_draw_job(font)
	_draw_warnings(font)
	if _banner_time > 0.0 and not _finished():
		var size_px := 72 if _banner_text.length() <= 2 else 40
		var y := size.y * 0.32
		draw_rect(Rect2(0, y - size_px, size.x, size_px * 1.35), Color(0, 0, 0, 0.6))
		draw_string(font, Vector2(0, y), _banner_text, HORIZONTAL_ALIGNMENT_CENTER, size.x, size_px, _banner_color)
	if _results_visible():
		_draw_results(font)


## Mission.hud_edge_glow(): a gradient up from the bottom edge (and the sides),
## throbbing a little; taller and stronger with "strength".
func _draw_edge_glow() -> void:
	var glow := mission.hud_edge_glow()
	if glow.is_empty() or _finished():
		return
	var k := clampf(float(glow.get("strength", 0.0)), 0.0, 1.0)
	if k <= 0.0:
		return
	var c: Color = glow.get("color", Color.WHITE)
	k *= 0.85 + 0.15 * sin(Time.get_ticks_msec() * 0.001 * (6.0 + 6.0 * k))
	var solid := Color(c.r, c.g, c.b, 0.65 * k)
	var clear := Color(c.r, c.g, c.b, 0.0)
	var h := size.y * (0.08 + 0.27 * k)
	draw_polygon(PackedVector2Array([Vector2(0, size.y - h), Vector2(size.x, size.y - h), Vector2(size.x, size.y), Vector2(0, size.y)]),
		PackedColorArray([clear, clear, solid, solid]))
	if glow.get("sides", false):
		var w := size.x * 0.06 * (0.5 + 0.5 * k)
		draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, size.y), Vector2(0, size.y)]),
			PackedColorArray([solid, clear, clear, solid]))
		draw_polygon(PackedVector2Array([Vector2(size.x - w, 0), Vector2(size.x, 0), Vector2(size.x, size.y), Vector2(size.x - w, size.y)]),
			PackedColorArray([clear, solid, solid, clear]))


func _draw_hit_flash() -> void:
	var t := mission.car.time_since_damage
	if t > 0.3 or mission.car.is_wrecked:
		return
	var color := Color(0.9, 0.1, 0.05, 0.45 * (1.0 - t / 0.3))
	var w := 18.0
	draw_rect(Rect2(0, 0, size.x, w), color)
	draw_rect(Rect2(0, size.y - w, size.x, w), color)
	draw_rect(Rect2(0, 0, w, size.y), color)
	draw_rect(Rect2(size.x - w, 0, w, size.y), color)


func _draw_distance_bar(font: Font) -> void:
	var track := mission.track
	var bar_w := minf(size.x - 800.0, 520.0)
	var x0 := (size.x - bar_w) * 0.5
	var y := 30.0
	draw_rect(Rect2(x0 - 10, y - 14, bar_w + 20, 74), PANEL)
	draw_rect(Rect2(x0, y, bar_w, 8), Color(0, 0, 0, 0.5))
	for section in track.sections:
		var sx := x0 + bar_w * float(section["end"]) / track.length
		draw_rect(Rect2(sx - 1, y - 4, 2, 16), Art.BRASS.darkened(0.3))
	# Fortress gate at the end.
	# Destination gate at the end.
	draw_rect(Rect2(x0 + bar_w - 4, y - 10, 10, 28), Art.RUSTBORN_RED)
	for m in mission.hud_markers():
		var mx := x0 + bar_w * clampf(float(m["t"]), 0.0, 1.0)
		_marker(mx, y + 4, float(m["r"]), m["color"])
		if m.get("ring", false):
			draw_arc(Vector2(mx, y + 4), float(m["r"]) + 1.0, 0, TAU, 16, Art.BRASS, 2.0)
	# Player.
	var px := x0 + bar_w * clampf(mission.player_progress() / track.length, 0.0, 1.0)
	draw_colored_polygon(PackedVector2Array([Vector2(px, y - 2), Vector2(px - 8, y - 14), Vector2(px + 8, y - 14)]), Art.NEON_CYAN)

	draw_string(font, Vector2(x0, y + 32), mission.hud_info(), HORIZONTAL_ALIGNMENT_CENTER, bar_w, 16, TEXT)
	draw_string(font, Vector2(x0, y + 52), mission.hud_timer_text(), HORIZONTAL_ALIGNMENT_CENTER, bar_w, 16, TEXT.darkened(0.15))

	# Optional extra bar (e.g. the tanker's health) under the panel.
	var bar := mission.hud_health_bar()
	if not bar.is_empty():
		var by := y + 70.0
		draw_rect(Rect2(x0 - 10, by - 4, bar_w + 20, 34), PANEL)
		draw_string(font, Vector2(x0, by + 20), String(bar["label"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, TEXT)
		var label_w := maxf(110.0, font.get_string_size(String(bar["label"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 12.0)
		var bx := x0 + label_w
		var bw := bar_w - label_w
		draw_rect(Rect2(bx, by + 4, bw, 18), Color(0, 0, 0, 0.5))
		draw_rect(Rect2(bx, by + 4, bw * clampf(float(bar["value"]), 0.0, 1.0), 18), bar["color"])
		draw_rect(Rect2(bx, by + 4, bw, 18), Art.BRASS, false, 2.0)


## The job taken for this road (GameState.active_job), under the armour bars.
func _draw_job(font: Font) -> void:
	if _finished() or not GameState.job_on_road(_road_key):
		return
	var j: Dictionary = TradeData.JOBS[GameState.active_job]
	var text := "JOB: %s" % j["text"]
	var progress := GameState.job_progress(mission.kills)
	if progress != "":
		text += "   " + progress
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 20.0
	draw_rect(Rect2(18, 104, w, 28), PANEL)
	draw_string(font, Vector2(28, 124), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Art.NEON_CYAN.lightened(0.3))


func _marker(x: float, y: float, r: float, color: Color) -> void:
	draw_circle(Vector2(x, y), r, color)


func _draw_warnings(font: Font) -> void:
	if mission.state != Mission.State.RUNNING:
		return
	var y := size.y * 0.5 - 60.0
	var alert := mission.hud_alert()
	if alert != "":
		var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.015)
		draw_rect(Rect2(0, y - 46, size.x, 64), Color(0, 0, 0, 0.45))
		draw_string(font, Vector2(0, y), alert, HORIZONTAL_ALIGNMENT_CENTER, size.x, 40, Art.NEON_MAGENTA * Color(1, 1, 1, pulse))
		return
	var warning := mission.hud_warning()
	if warning != "":
		var wy := 150.0 if mission.hud_health_bar().is_empty() else 190.0
		draw_string(font, Vector2(0, wy), warning, HORIZONTAL_ALIGNMENT_CENTER, size.x, 26, Color(1.0, 0.55, 0.15))


func _draw_results(font: Font) -> void:
	var won := mission.state == Mission.State.WON
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.55))
	var panel := Rect2(size.x * 0.5 - 300, size.y * 0.5 - 220, 600, 440)
	draw_rect(panel, PANEL)
	draw_rect(panel, Art.BRASS, false, 3.0)
	var cx := panel.position.x
	var w := panel.size.x
	var y := panel.position.y
	var title := "MISSION COMPLETE" if won else "MISSION FAILED"
	draw_string(font, Vector2(cx, y + 60), title, HORIZONTAL_ALIGNMENT_CENTER, w, 44, Art.BRASS if won else Art.RUSTBORN_RED.lightened(0.3))
	draw_string(font, Vector2(cx, y + 98), mission.result_reason, HORIZONTAL_ALIGNMENT_CENTER, w, 20, TEXT)

	for i in 3:
		_star(Vector2(size.x * 0.5 + (i - 1) * 80.0, y + 160), 30.0, won and i < mission.stars)
	draw_string(font, Vector2(cx, y + 215), mission.star_rules(), HORIZONTAL_ALIGNMENT_CENTER, w, 15, TEXT.darkened(0.2))
	draw_string(font, Vector2(cx, y + 252), mission.result_stats(), HORIZONTAL_ALIGNMENT_CENTER, w, 22, TEXT)
	var crates := "Crates broken: %d" % mission.crates_lost.size()
	if not won:
		crates = "Retry starts again with your cargo and armour from %s." % mission.from_town
	draw_string(font, Vector2(cx, y + 284), crates, HORIZONTAL_ALIGNMENT_CENTER, w, 17, TEXT.darkened(0.15))

	if won:
		_retry_rect = Rect2(size.x * 0.5 - 200, y + 310, 400, 80)
		_menu_rect = Rect2()
		_button(_retry_rect, "ON TO " + mission.to_town.to_upper(), Art.NEON_CYAN, font)
	else:
		_retry_rect = Rect2(size.x * 0.5 - 270, y + 310, 250, 80)
		_menu_rect = Rect2(size.x * 0.5 + 20, y + 310, 250, 80)
		_button(_retry_rect, "RETRY", Art.NEON_CYAN, font)
		_button(_menu_rect, "BACK TO TOWN", Art.BRASS, font)


func _button(rect: Rect2, label: String, ring: Color, font: Font) -> void:
	draw_rect(rect, Art.OIL)
	draw_rect(rect, ring, false, 3.0)
	draw_string(font, rect.position + Vector2(0, rect.size.y * 0.5 + 10), label, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 28, TEXT)


func _star(center: Vector2, r: float, filled: bool) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var angle := -PI / 2.0 + i * PI / 5.0
		var radius := r if i % 2 == 0 else r * 0.45
		pts.append(center + Vector2(cos(angle), sin(angle)) * radius)
	draw_colored_polygon(pts, Art.BRASS if filled else Color(0, 0, 0, 0.5))
	var outline := pts.duplicate()
	outline.append(pts[0])
	draw_polyline(outline, Art.BRASS.darkened(0.2), 2.0)


## "m:ss" for a number of seconds.
static func format_time(seconds: float) -> String:
	var s := int(seconds)
	return "%d:%02d" % [s / 60, s % 60]

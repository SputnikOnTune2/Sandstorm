class_name Hud
extends Control
## Touch controls + HUD, drawn in code. Handles multi-touch itself:
## left half of the screen = a floating joystick (left/right steers, up = gas,
## down = brake / reverse); right side = NITRO and the special-weapon button (STEAM or ROCKET).
## Mouse clicks work too (touch is emulated from the mouse).

const STICK_RANGE := 110.0      # Pixels of drag for full steering lock / full gas.
const STICK_DEADZONE := 0.15    # Small thumb wobbles do nothing.
const BOOST_RADIUS := 72.0      # Every button is far above the 48 px minimum.
const STEAM_RADIUS := 62.0
const TEXT := Color(1.0, 0.96, 0.88)
const PANEL := Color(0.17, 0.14, 0.13, 0.75)   # dark oil, semi-transparent

## Pressed the II button (or Esc) in a mission: the Mission opens its pause menu.
signal pause_pressed

const PAUSE_RADIUS := 34.0

var car: Car
var weapons: CarWeapons
var scrap: int = 0
## In a mission the mission handles wrecking and restarts (no tap-to-restart overlay).
var mission_mode: bool = false

var _steer_finger: int = -1
var _steer_origin := Vector2.ZERO
var _steer_pos := Vector2.ZERO
var _button_fingers: Dictionary = {}   # finger index -> button name


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Clear touch state left over from before a restart.
	PlayerInput.touch_steer = 0.0
	PlayerInput.touch_throttle = 0.0
	PlayerInput.touch_gas = false
	PlayerInput.touch_brake = false
	PlayerInput.touch_boost = false


func _process(_delta: float) -> void:
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo and key.physical_keycode == KEY_R:
			get_tree().reload_current_scene()
		elif key.pressed and not key.echo and key.physical_keycode == KEY_ESCAPE and mission_mode:
			pause_pressed.emit()
		elif key.pressed and not key.echo and key.physical_keycode == KEY_P and mission_mode:
			pause_pressed.emit()
		elif key.pressed and not key.echo and key.physical_keycode == KEY_ESCAPE:
			get_tree().change_scene_to_file("res://scenes/menu.tscn")


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_on_press(touch.index, touch.position)
		else:
			_on_release(touch.index)
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _steer_finger:
			_steer_pos = drag.position
			_update_steer()


func _buttons() -> Dictionary:
	var s := size
	return {
		"NITRO": {"center": Vector2(s.x - 120.0, s.y - 120.0), "radius": BOOST_RADIUS},
		"STEAM": {"center": Vector2(s.x - 290.0, s.y - 95.0), "radius": STEAM_RADIUS},
	}


func _on_press(index: int, pos: Vector2) -> void:
	if car != null and car.is_wrecked and not mission_mode:
		get_tree().reload_current_scene()
		return
	if mission_mode and pos.distance_to(_pause_center()) <= PAUSE_RADIUS * 1.3:
		pause_pressed.emit()
		return
	var buttons := _buttons()
	for key: String in buttons:
		var b: Dictionary = buttons[key]
		var center: Vector2 = b["center"]
		var radius: float = b["radius"]
		if pos.distance_to(center) <= radius * 1.2:
			_button_fingers[index] = key
			_set_button(key, true)
			return
	if pos.x < size.x * 0.5 and _steer_finger == -1:
		_steer_finger = index
		_steer_origin = pos
		_steer_pos = pos
		_update_steer()


## Pause button (missions): top right, left of the speed panel.
func _pause_center() -> Vector2:
	return Vector2(size.x - 24.0 - 190.0 - 22.0 - PAUSE_RADIUS, 14.0 + PAUSE_RADIUS)


## Lets go of everything held (the game is pausing: no stuck gas or nitro after).
func release_all() -> void:
	for index in _button_fingers.keys():
		_on_release(index)
	_on_release(_steer_finger)


func _on_release(index: int) -> void:
	if _button_fingers.has(index):
		var key: String = _button_fingers[index]
		_button_fingers.erase(index)
		_set_button(key, false)
	if index == _steer_finger:
		_steer_finger = -1
		PlayerInput.touch_steer = 0.0
		PlayerInput.touch_throttle = 0.0


func _update_steer() -> void:
	var d := (_steer_pos - _steer_origin) / STICK_RANGE
	PlayerInput.touch_steer = _deadzone(d.x)
	PlayerInput.touch_throttle = _deadzone(-d.y)   # Screen y points down: up = gas.


func _deadzone(v: float) -> float:
	v = clampf(v, -1.0, 1.0)
	if absf(v) < STICK_DEADZONE:
		return 0.0
	return signf(v) * (absf(v) - STICK_DEADZONE) / (1.0 - STICK_DEADZONE)


func _set_button(key: String, down: bool) -> void:
	match key:
		"NITRO":
			PlayerInput.touch_boost = down
		"STEAM":
			if down:
				PlayerInput.queue_special()


func _is_held(key: String) -> bool:
	return _button_fingers.values().has(key)


func _draw() -> void:
	if car == null:
		return
	var font := ThemeDB.fallback_font

	# Top-left: armour and boost bars on a riveted-panel strip.
	_bar(Vector2(24, 24), "ARMOR", car.health / car.max_health, Art.RUSTBORN_RED.lightened(0.2))
	_bar(Vector2(24, 64), "NITRO", car.boost_meter / car.boost_max, Art.NEON_CYAN)

	# Top-right: speed, scrap, FPS.
	var right_x := size.x - 24.0
	draw_rect(Rect2(right_x - 190, 14, 196, 108), PANEL)   # readable on bright ground (salt flats)
	draw_string(font, Vector2(right_x - 300, 48), "%d km/h" % int(car.get_speed() * 3.6),
		HORIZONTAL_ALIGNMENT_RIGHT, 300, 30, TEXT)
	draw_string(font, Vector2(right_x - 300, 84), "SCRAP %d" % scrap,
		HORIZONTAL_ALIGNMENT_RIGHT, 300, 24, Art.BRASS.lightened(0.3))
	draw_string(font, Vector2(right_x - 300, 112), "FPS %d" % Engine.get_frames_per_second(),
		HORIZONTAL_ALIGNMENT_RIGHT, 300, 16, TEXT)

	# Pause (missions).
	if mission_mode and not car.is_wrecked:
		var pc := _pause_center()
		draw_circle(pc, PAUSE_RADIUS, PANEL)
		draw_arc(pc, PAUSE_RADIUS, 0.0, TAU, 32, Art.BRASS, 3.0)
		for dx: float in [-8.0, 8.0]:
			draw_rect(Rect2(pc + Vector2(dx - 4.0, -13.0), Vector2(8, 26)), TEXT)

	# Joystick (left thumb): left/right steers, up = gas, down = brake / reverse.
	var rest := Vector2(160, size.y - 150)
	var base := _steer_origin if _steer_finger != -1 else rest
	draw_circle(base, 100.0, PANEL)
	draw_arc(base, 100.0, 0.0, TAU, 32, Art.BRASS, 3.0)
	draw_string(font, base + Vector2(-100, -72), "GAS", HORIZONTAL_ALIGNMENT_CENTER, 200, 16, Art.NEON_CYAN)
	draw_string(font, base + Vector2(-100, 86), "BRAKE", HORIZONTAL_ALIGNMENT_CENTER, 200, 16, TEXT.darkened(0.15))
	var offset := (_steer_pos - _steer_origin).limit_length(STICK_RANGE * 0.65) if _steer_finger != -1 else Vector2.ZERO
	draw_circle(base + offset, 40.0, Art.BRASS.lightened(0.2) if _steer_finger != -1 else Art.BRASS)

	# Buttons (right thumb).
	var buttons := _buttons()
	for key: String in buttons:
		var b: Dictionary = buttons[key]
		var center: Vector2 = b["center"]
		var radius: float = b["radius"]
		var held := _is_held(key)
		draw_circle(center, radius, Art.COPPER.darkened(0.2) if held else PANEL)
		var ring := Art.NEON_CYAN if key == "NITRO" else Art.BRASS
		draw_arc(center, radius, 0.0, TAU, 32, ring, 3.0)
		var label := key
		if key == "STEAM" and weapons != null:
			label = weapons.special_label()
		draw_string(font, center + Vector2(-radius, 7), label, HORIZONTAL_ALIGNMENT_CENTER, radius * 2.0, 20, TEXT)

	# Steam cooldown ring.
	if weapons != null and weapons.special_remaining > 0.0:
		var steam: Dictionary = buttons["STEAM"]
		var c: Vector2 = steam["center"]
		var share := weapons.special_remaining / weapons.special_cooldown
		draw_circle(c, STEAM_RADIUS, Color(0, 0, 0, 0.45))
		draw_arc(c, STEAM_RADIUS - 6.0, -PI / 2.0, -PI / 2.0 + TAU * share, 32, Art.NEON_MAGENTA, 6.0)

	# Target marker hint.
	if weapons != null and weapons.current_target != null:
		draw_string(font, Vector2(0, 125), "TARGET LOCKED", HORIZONTAL_ALIGNMENT_CENTER, size.x, 20, Art.NEON_MAGENTA)

	# Desktop hint.
	draw_string(font, Vector2(0, size.y - 16),
		"Keys: WASD/arrows drive · Shift/Space nitro · E special weapon · R restart · Esc " + ("pause" if mission_mode else "menu"),
		HORIZONTAL_ALIGNMENT_CENTER, size.x, 14, TEXT.darkened(0.2))

	if car.is_wrecked and not mission_mode:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.55))
		draw_string(font, Vector2(0, size.y * 0.5), "WRECKED", HORIZONTAL_ALIGNMENT_CENTER, size.x, 64, Art.RUSTBORN_RED.lightened(0.3))
		draw_string(font, Vector2(0, size.y * 0.5 + 50), "Tap to restart", HORIZONTAL_ALIGNMENT_CENTER, size.x, 28, TEXT)


func _bar(pos: Vector2, label: String, share: float, color: Color) -> void:
	var font := ThemeDB.fallback_font
	var bar_size := Vector2(260, 24)
	draw_rect(Rect2(pos - Vector2(6, 6), bar_size + Vector2(92, 12)), PANEL)
	draw_string(font, pos + Vector2(0, 19), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, TEXT)
	var bar_pos := pos + Vector2(80, 0)
	draw_rect(Rect2(bar_pos, bar_size), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(bar_pos, Vector2(bar_size.x * clampf(share, 0.0, 1.0), bar_size.y)), color)
	draw_rect(Rect2(bar_pos, bar_size), Art.BRASS, false, 2.0)
	for x: float in [bar_pos.x - 3.0, bar_pos.x + bar_size.x + 3.0]:   # rivets
		draw_circle(Vector2(x, bar_pos.y + bar_size.y * 0.5), 3.0, Art.BRASS)

class_name Mission
extends Node3D
## Shared mission flow for every road between towns: countdown, the player car
## with the armour and cargo it set off with, crates breaking with damage, the
## off-track safety net, finishing (arrival saved in GameState) and the HUD.
## Subclasses build the level, spawn enemies, decide when the road is won or
## lost, compute stars, and fill the HUD via the hud_* functions.

signal state_changed(state: int)
signal banner(text: String, color: Color)

enum State { COUNTDOWN, RUNNING, WON, LOST }

const PLAYER_START := 8.0
const COUNTDOWN := 3.0
const OFF_TRACK_RESET := 1.5     ## Seconds off the road before the car is put back.

var state: int = State.COUNTDOWN
var countdown: float = COUNTDOWN
var elapsed: float = 0.0
var scrap: int = 0
var stars: int = 0
var xmr_bonus: int = 0
## Trophy won on this road ("" for none; "old_mother" for Gearjaw).
var trophy: String = ""
var result_reason: String = ""
## Enemies wrecked on this road, by kind (script class name, e.g. "RaiderBike"): for jobs.
var kills: Dictionary = {}

var track: Track
var car: Car
var hud: Hud
var mission_hud: MissionHud
var environment: Environment
var pause_menu: PauseMenu

## How often the car was put back on the track (for tests and balancing).
var track_resets: int = 0
## The player's trade cargo on this road (a copy; GameState only changes on arrival).
var trade_cargo: Dictionary = {}
var crates_lost: Array[String] = []
## Town names for the result screen (the road from GameState: departure -> destination).
var from_town: String = ""
var to_town: String = ""

var _off_track_time: float = 0.0
var _start_health: float = 100.0
var _damage_steps: int = 0   # How many DAMAGE_PER_BROKEN_CRATE steps have been counted.
var _rng := RandomNumberGenerator.new()
## Heat level for this road (GameState.heat when it started) and its reward multiplier.
var heat: int = 0
var heat_reward: float = 1.0
## False for roads with a fixed difficulty (Gearjaw): Heat is ignored there. Set in _init().
var uses_heat: bool = true
## Zone 2 roads use zone 2 Heat (TradeData.ZONE2_HEAT). Set in _init().
var zone2: bool = false
## This road's row of the Heat table (health, damage, reward; zone 2 also pace).
var heat_row: Dictionary = {}
## Far silhouettes; set horizon.style in _build_level for another region.
var horizon: Horizon
## Music track (audio/music/<name>.ogg) for this road.
var music: String = "convoy"


func _ready() -> void:
	_rng.seed = 5
	if zone2:
		heat = GameState.zone2_heat if uses_heat else 0
		heat_row = TradeData.ZONE2_HEAT[heat]
	else:
		heat = GameState.heat if uses_heat else 0
		heat_row = TradeData.HEAT[heat]
	heat_reward = heat_row["reward"]
	environment = World.add_environment(self)
	horizon = World.add_horizon(self, environment)
	_build_level()
	_spawn_player()
	_spawn_enemies()
	_build_hud()
	FrameCheck.attach(self)
	_set_running(false)
	banner.emit("3", Art.BRASS)
	Sfx.play("ui_tick")
	Sfx.play_music(music)


func _physics_process(delta: float) -> void:
	match state:
		State.COUNTDOWN:
			var before := ceili(countdown)
			countdown -= delta
			if ceili(countdown) != before and countdown > 0.0:
				banner.emit(str(ceili(countdown)), Art.BRASS)
				Sfx.play("ui_tick")
			if countdown <= 0.0:
				state = State.RUNNING
				_set_running(true)
				banner.emit(_go_text(), Art.NEON_CYAN)
				Sfx.play("ui_go")
				state_changed.emit(state)
		State.RUNNING:
			elapsed += delta
			_check_off_track(delta)
			if car.is_wrecked:
				_finish(false, "Your car was wrecked.")
			else:
				_update_running(delta)


# --- For subclasses -----------------------------------------------------------

## Build the track, ground, decoration and the destination gate (set `track`).
func _build_level() -> void:
	pass


func _spawn_enemies() -> void:
	pass


## Called every physics frame while RUNNING (after the car-wrecked check):
## move the story on and call _finish() when the road is won or lost.
func _update_running(_delta: float) -> void:
	pass


## Start / stop everything at the countdown and at the end. Call super().
func _set_running(running: bool) -> void:
	car.controls_enabled = running


## Set `stars` and `xmr_bonus` for a won road.
func _compute_rewards() -> void:
	stars = 1


func _go_text() -> String:
	return "GO!"


## Hook for subclasses when an enemy is wrecked (scrap is already counted).
func _enemy_destroyed(_enemy: Enemy) -> void:
	pass


# --- HUD (overridden by subclasses) ---------------------------------------------

## Markers on the distance bar: {t: 0..1 along the track, color, r: radius, ring: bool}.
func hud_markers() -> Array[Dictionary]:
	return []


## Line of text under the distance bar.
func hud_info() -> String:
	return ""


## Timer line (e.g. with a star target).
func hud_timer_text() -> String:
	return MissionHud.format_time(elapsed) + heat_text()


## Optional extra bar on the HUD: {label: String, value: 0..1, color: Color}, or {}.
func hud_health_bar() -> Dictionary:
	return {}


## Big pulsing alert in the middle of the screen ("" for none).
func hud_alert() -> String:
	return ""


## Short warning line under the top bar ("" for none).
func hud_warning() -> String:
	return ""


## A glow rising from the bottom edge of the screen, for a threat behind you
## that the camera can't show: {"color": Color, "strength": 0..1, "sides": bool}
## ({} for none). "sides": it climbs the side edges too.
func hud_edge_glow() -> Dictionary:
	return {}


func star_rules() -> String:
	return ""


## Zone 2 Heat's pace step (0 at Heat 0 and in zone 1).
func pace() -> int:
	return int(heat_row.get("pace", 0))


## " · Heat 2" for HUD lines (empty at Heat 0).
func heat_text() -> String:
	return "" if heat <= 0 else "  ·  Heat %d" % heat


## Stats line on the result screen.
## "Scrap +12", or "Scrap +12 (kept)" on a lost road.
func scrap_text() -> String:
	return "Scrap +%d%s" % [scrap, " (kept)" if state == State.LOST and scrap > 0 else ""]


func result_stats() -> String:
	var line := "Time %s     %s" % [MissionHud.format_time(elapsed), scrap_text()]
	if state == State.WON:
		line += "     XMR +%d" % xmr_bonus
	return line


# --- Shared -------------------------------------------------------------------

func player_progress() -> float:
	return track.closest_offset(car.model.global_position)


func _finish(won: bool, reason: String) -> void:
	state = State.WON if won else State.LOST
	result_reason = reason
	_set_running(false)
	Sfx.play("ui_win" if won else "ui_lose")
	if won:
		_compute_rewards()
		xmr_bonus = int(round(xmr_bonus * heat_reward))
		GameState.complete_road({
			"scrap": scrap, "xmr_bonus": xmr_bonus, "stars": stars, "time": elapsed,
			"car_health": car.health, "cargo": trade_cargo, "crates_lost": crates_lost,
			"trophy": trophy, "kills": kills, "armour_share": car.health / car.max_health,
		})
	else:
		# Lost: the scrap you collected is kept, so you can sell it and buy the
		# upgrade you were missing instead of getting stuck (decided 2026-12-05).
		GameState.keep_scrap(scrap)
	state_changed.emit(state)


## Safety net: if the car ends up outside the walls (not in a shortcut), put it
## back on the road at the same point after a moment.
func _check_off_track(delta: float) -> void:
	var pos := car.model.global_position
	var s := track.closest_offset(pos)
	var lane := track.lane_of(pos, s)
	var half := track.width_at(s) * 0.5
	var outside := absf(lane) > half + 1.0 and not track.in_shortcut(pos)
	if outside or pos.y < -5.0:
		_off_track_time += delta
	else:
		_off_track_time = 0.0
	if _off_track_time >= OFF_TRACK_RESET and not car.is_wrecked:
		_off_track_time = 0.0
		track_resets += 1
		var safe_lane := clampf(lane, -half * 0.5, half * 0.5)
		car.reset_to(track.transform_at(s, safe_lane, 1.2), 15.0)
		banner.emit("Back on track", Art.NEON_CYAN)


## Damage breaks crates: one for every DAMAGE_PER_BROKEN_CRATE taken this road.
func _on_car_health_changed(value: float, _max_value: float) -> void:
	if state != State.RUNNING:
		return
	var steps := int((_start_health - value) / GameState.DAMAGE_PER_BROKEN_CRATE)
	var due := steps - _damage_steps
	if due <= 0:
		return
	_damage_steps = steps
	for good in GameState.break_crates(trade_cargo, due):
		crates_lost.append(good)
		car.break_crate()
		banner.emit("A crate of %s broke!" % String(TradeData.GOODS[good]["name"]).to_lower(), Art.COPPER.lightened(0.3))


func _on_enemy_destroyed(enemy: Enemy) -> void:
	var kind := String(enemy.get_script().get_global_name())
	kills[kind] = int(kills.get(kind, 0)) + 1
	scrap += int(round(enemy.scrap_value * heat_reward))
	hud.scrap = scrap
	_enemy_destroyed(enemy)


## Add an enemy to the level and count its scrap when it's wrecked.
## Heat makes enemies tougher (set before _ready, which fills up their health).
func _add_enemy(enemy: Enemy) -> void:
	enemy.max_health *= heat_row["health"]
	add_child(enemy)
	enemy.destroyed.connect(_on_enemy_destroyed)


## A Rustborn raider bike riding at `progress` / `lane` until released.
func _make_bike(progress: float, lane: float, speed: float, health: float, scrap_value: int, gun_factor: float) -> RaiderBike:
	var bike := RaiderBike.new()
	bike.track = track
	bike.car = car
	bike.progress = progress
	bike.lane = lane
	bike.convoy_speed = speed
	bike.max_health = health
	bike.scrap_value = scrap_value
	bike.gun_damage_factor = gun_factor
	_add_enemy(bike)
	return bike


func _spawn_player() -> void:
	car = Car.new()
	car.name = "PlayerCar"
	var start := track.transform_at(PLAYER_START, 0.0, 1.2)
	car.position = start.origin
	car.start_yaw = Vector3.FORWARD.signed_angle_to(track.forward_at(PLAYER_START), Vector3.UP)
	add_child(car)
	# Bring the car's armour and cargo from the town the player set off from.
	var road := GameState.current_road()
	from_town = String(road.get("from_name", TradeData.town_name(GameState.town)))
	to_town = TradeData.town_name(road["to"])
	GameState.apply_upgrades(car)
	car.enemy_damage_factor = heat_row["damage"]
	car.health = minf(GameState.car_health, car.max_health)
	_start_health = car.health
	trade_cargo = GameState.cargo.duplicate()
	car.set_crates(GameState.cargo_count())
	car.health_changed.connect(_on_car_health_changed)
	var camera := ChaseCamera.new()
	camera.car = car
	add_child(camera)
	camera.current = true
	camera.snap()


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Hud.new()
	hud.car = car
	hud.weapons = car.weapons
	hud.mission_mode = true
	layer.add_child(hud)
	mission_hud = MissionHud.new()
	mission_hud.mission = self
	layer.add_child(mission_hud)
	pause_menu = PauseMenu.new()
	pause_menu.mission = self
	layer.add_child(pause_menu)
	hud.pause_pressed.connect(pause)


# --- Pause ----------------------------------------------------------------------

## Opens the pause menu (PauseMenu) while the road is on.
func pause() -> void:
	hud.release_all()
	pause_menu.open()


func can_pause() -> bool:
	return state == State.COUNTDOWN or state == State.RUNNING


## Restart or turn back from the pause menu: like losing the road, the scrap
## collected is kept; the cargo and armour in GameState were never changed.
func give_up() -> void:
	if can_pause():
		GameState.keep_scrap(scrap)
		scrap = 0


func _enter_tree() -> void:
	# The phone's back button pauses instead of closing the game (see _notification).
	get_tree().quit_on_go_back = false


func _exit_tree() -> void:
	get_tree().quit_on_go_back = true
	get_tree().paused = false


func _notification(what: int) -> void:
	if pause_menu == null:
		return
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			if pause_menu.visible:
				pause_menu.close()
			else:
				pause()
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			if OS.has_feature("mobile"):
				pause()   # a call or the home button: don't drive on blind


## A start line across the road just ahead of the player.
func _start_line() -> void:
	var line := Art.box(self, Vector3(Track.WIDTH, 0.05, 1.0), Vector3.ZERO, Art.mat(Art.BRASS, 0.5, 0.6))
	line.global_transform = track.transform_at(PLAYER_START + 6.0, 0.0, 0.06)

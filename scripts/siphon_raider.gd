class_name SiphonRaider
extends Enemy
## Rustborn siphon buggy: catches up with the water tanker, latches onto its
## side and drains it through a hose. A hard hit (a ram or the steam blast)
## knocks it off; it falls back and tries again until it's wrecked.

signal latched
signal knocked_off

enum State { APPROACH, LATCHED, KNOCKED }

const HEIGHT := 1.0
const MAX_SPEED := 34.0
const SIDE_GAP := 3.6           ## Lane distance from the tanker's centre when latched.
const DRAIN_PER_SEC := 7.0      ## Tanker health per second while latched.
const KNOCK_DAMAGE := 8.0       ## A single hit this strong knocks it off.
const KNOCKED_TIME := 2.5

var track: Track
## What it latches onto: the WaterTanker, or Chrome Scar's Strongbox on the
## way back (anything with progress, lane, speed, is_alive(), take_damage()
## and side_point()).
var tanker
## Hull health per second while latched (the mission can change it).
var drain_per_sec: float = DRAIN_PER_SEC
var progress: float = 0.0
var lane: float = 0.0
var side: float = 1.0
var active: bool = false
var state: int = State.APPROACH

var _speed: float = 30.0
var _state_time: float = 0.0
var _hose: MeshInstance3D
var _siphon_sound: AudioStreamPlayer3D


func _build() -> void:
	ram_threshold = 3.0
	ram_damage_factor = 2.0
	var red := kit_mat("paint", Art.RUSTBORN_RED, 0.75, 0.25)
	build_chassis(red)
	var rust := kit_mat("rust", Art.RUST, 0.95)
	var brass := kit_mat("brass", Art.BRASS, 0.35, 0.85)
	var copper := kit_mat("copper", Art.COPPER, 0.45, 0.7)
	var hose := kit_mat("hose", Color("1e1a18"), 0.6)
	# The siphon drum across the back, strapped down, the hose coiled on it.
	var drum := Art.cylinder(self, 0.55, 1.5, Vector3(0, 0.55, 1.0), rust, 10)
	drum.rotation.z = PI / 2.0
	for x: float in [-0.6, 0.6]:
		EnemyKit.ring(self, Vector3(x, 0.55, 1.0), 0.56, 0.08, Vector3.RIGHT, brass)
	for x: float in [-0.3, -0.15, 0.0, 0.15, 0.3]:
		EnemyKit.ring(self, Vector3(x, 0.55, 1.0), 0.6, 0.12, Vector3.RIGHT, hose)
	# Pump on top: copper body, brass gauge, a pipe to the hose.
	Art.box(self, Vector3(0.4, 0.35, 0.4), Vector3(0.45, 1.2, 1.0), copper)
	var gauge := Art.cylinder(self, 0.14, 0.05, Vector3(0.45, 1.25, 0.78), brass, 10)
	gauge.rotation.x = PI / 2.0
	Art.box(self, Vector3(0.02, 0.12, 0.02), Vector3(0.47, 1.27, 0.75), kit_mat("needle", Art.RUSTBORN_RED, 0.5))
	Art.cylinder(self, 0.1, 0.9, Vector3(0.75, 1.0, 1.0), copper, 6)
	var nozzle := Art.cylinder(self, 0.18, 0.25, Vector3(-0.85, 0.55, 1.0), brass, 8)    # hose nozzle
	nozzle.rotation.z = PI / 2.0
	EnemyKit.banner(self, self, Vector3(-0.6, 0.35, 1.6), 1.2)
	# A big ram spike and a skull up front.
	EnemyKit.spike(self, self, Vector3(0, -0.15, -1.85), Vector3(0, 0.05, -1), 0.9, 0.2)
	EnemyKit.skull(self, self, Vector3(0, 0.25, -1.62), 0.3)
	_add_box_collision(Vector3(2.0, 1.4, 3.6), Vector3(0, 0.1, 0))
	_hose = MeshInstance3D.new()
	var hose_mesh := BoxMesh.new()
	hose_mesh.size = Vector3.ONE
	hose_mesh.material = Art.mat(Art.OIL, 0.6)
	_hose.mesh = hose_mesh
	_hose.top_level = true
	_hose.visible = false
	add_child(_hose)
	merge_look()
	if track != null:
		global_transform = track.transform_at(progress, lane, HEIGHT)


## The buggy shared with ClanCutter: chassis, cab tub, bonnet, push bar,
## lamps, driver, exhaust, wheels (body paint is `paint`).
func build_chassis(paint: Material) -> void:
	var rust := kit_mat("rust", Art.RUST, 0.95)
	var dark := kit_mat("oil", Art.OIL, 0.8, 0.3)
	Art.box(self, Vector3(1.7, 0.3, 3.4), Vector3(0, -0.35, 0), dark)                      # chassis
	Art.box(self, Vector3(1.8, 0.55, 1.6), Vector3(0, -0.05, -0.55), paint)                # cab tub
	var bonnet := Art.box(self, Vector3(1.5, 0.3, 0.8), Vector3(0, 0.0, -1.4), paint)
	bonnet.rotation.x = 0.12
	Art.box(self, Vector3(1.82, 0.1, 0.4), Vector3(0, 0.2, -0.3), rust)                     # rust band
	Art.box(self, Vector3(1.6, 0.35, 1.3), Vector3(0, -0.1, 1.0), rust)                     # bed
	for x: float in [-1.0, 1.0]:
		Art.box(self, Vector3(0.5, 0.06, 0.95), Vector3(x, 0.08, -1.1), rust)                # fenders
		Art.box(self, Vector3(0.5, 0.06, 0.95), Vector3(x, 0.08, 1.1), paint)
	Art.box(self, Vector3(1.9, 0.3, 0.2), Vector3(0, -0.25, -1.82), rust)                   # push bar
	for x: float in [-0.5, 0.5]:
		EnemyKit.headlight(self, self, Vector3(x, 0.1, -1.78), 0.11)
	EnemyKit.rider(self, self, Vector3(0, -0.05, -0.45), 0.15, true, 0.45)
	var cage := kit_mat("cage", Color("3a3330"), 0.6, 0.5)
	for x: float in [-0.75, 0.75]:
		EnemyKit.bar(self, Vector3(x, 0.2, -0.05), Vector3(x * 0.85, 1.25, -0.2), 0.08, cage)
	EnemyKit.bar(self, Vector3(-0.65, 1.25, -0.2), Vector3(0.65, 1.25, -0.2), 0.08, cage)
	EnemyKit.exhaust(self, self, Vector3(0.85, 0.0, 0.2), 1.0, 0.08, 0.2)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.1, 1.1]:
			EnemyKit.wheel(self, self, Vector3(x, -0.5, z), 0.5, 0.4, x)
		EnemyKit.dust(self, self, Vector3(x, -0.95, 1.5))
	add_damage_smoke(Vector3(0, 0.3, -1.3))


func take_hit(amount: float, at: Vector3) -> void:
	super(amount, at)
	if _alive and state == State.LATCHED and amount >= KNOCK_DAMAGE:
		_set_state(State.KNOCKED)
		knocked_off.emit()


func _on_destroyed() -> void:
	_hose.visible = false
	super()


func _physics_process(delta: float) -> void:
	super(delta)
	if track == null or tanker == null or not _alive:
		velocity = Vector3.ZERO
		return
	var old := global_position
	_state_time += delta
	var tanker_lane: float = tanker.lane
	match state:
		State.APPROACH:
			if active:
				var target_s: float = tanker.progress + 1.0
				_drive_to(target_s, tanker.speed, delta)
				var want_lane := tanker_lane + side * SIDE_GAP
				# Stay wide until close, so it doesn't drive through the tanker.
				if absf(progress - target_s) > 8.0:
					want_lane = tanker_lane + side * (SIDE_GAP + 3.0)
				lane = move_toward(lane, want_lane, 5.0 * delta)
				if absf(progress - target_s) < 1.5 and absf(lane - (tanker_lane + side * SIDE_GAP)) < 0.6 and tanker.is_alive():
					_set_state(State.LATCHED)
					latched.emit()
		State.LATCHED:
			_speed = tanker.speed
			progress = tanker.progress + 1.0
			lane = tanker_lane + side * SIDE_GAP
			if active and tanker.is_alive():
				tanker.take_damage(drain_per_sec * delta)
			else:
				_set_state(State.KNOCKED)
		State.KNOCKED:
			_speed = move_toward(_speed, maxf(tanker.speed - 12.0, 0.0), 20.0 * delta)
			progress += _speed * delta
			lane = move_toward(lane, tanker_lane + side * (SIDE_GAP + 4.0), 4.0 * delta)
			if _state_time > KNOCKED_TIME:
				_set_state(State.APPROACH)
	var edge := Track.WIDTH * 0.5 - 1.5
	lane = clampf(lane, -edge, edge)
	global_transform = track.transform_at(progress, lane, HEIGHT)
	velocity = (global_position - old) / delta if delta > 0.0 else Vector3.ZERO
	_update_hose()


func _set_state(new_state: int) -> void:
	state = new_state
	_state_time = 0.0
	if state == State.LATCHED:
		_siphon_sound = Sfx.loop("siphon_loop", self)
		Sfx.play("harpoon_hit", global_position, -6.0)
	elif _siphon_sound != null:
		_siphon_sound.queue_free()
		_siphon_sound = null


func _drive_to(target_s: float, base_speed: float, delta: float) -> void:
	var want := clampf(base_speed + (target_s - progress) * 1.2, 0.0, MAX_SPEED)
	_speed = move_toward(_speed, want, 25.0 * delta)
	progress += _speed * delta


func _update_hose() -> void:
	if state != State.LATCHED:
		_hose.visible = false
		return
	var from := global_transform * Vector3(0, 0.6, 1.0)
	var to: Vector3 = tanker.side_point(side)
	var d := to - from
	if d.length() < 0.1:
		_hose.visible = false
		return
	_hose.visible = true
	_hose.global_transform = Transform3D(Basis.looking_at(d.normalized()) * Basis.from_scale(Vector3(0.18, 0.18, d.length())), (from + to) * 0.5)

class_name GhostDrone
extends Enemy
## Ghost Drone: an autonomous pre-Collapse machine (sun-yellowed white plastic,
## one red eye) still "protecting company property". It flies out of the
## storm, overtakes the player and drops charges where the car is heading:
## a red ring marks the spot, then it goes off. The auto-gun can shoot it down.

const HEIGHT := 7.0
const MAX_SPEED := 45.0

var track: Track
var car: Car
var progress: float = 0.0
var lane: float = 0.0
var active: bool = false

var _speed: float = 30.0
var _ahead: float = 30.0
var _lane_target: float = 0.0
var _retarget: float = 0.0
var _drop_timer: float = 2.5
var _time: float = 0.0
var _rotors: Array[Node3D] = []
var _beacon: StandardMaterial3D


func _build() -> void:
	ram_threshold = 3.0   # If you manage to bump one (it flies low over ramps), it counts.
	var shell := kit_mat("shell", Color("e8dfc4"), 0.55)          # sun-yellowed white plastic
	var dirty := kit_mat("shell_dirty", Color("c9b98f"), 0.8)     # sand-stained underside
	var dark := kit_mat("dark", Color("4a4a4a"), 0.6, 0.3)
	var seam := kit_mat("seam", Color("2e2c2a"), 0.7)
	# Hull: a smooth shell over a stained belly, panel seams, the company's
	# faded livery (whose company, nobody knows).
	EnemyKit.ball(self, 1.15, 1.1, Vector3(0, 0.08, 0), shell, 14)
	EnemyKit.ball(self, 1.05, 0.8, Vector3(0, -0.22, 0), dirty, 14)
	EnemyKit.ring(self, Vector3(0, -0.05, 0), 1.12, 0.06, Vector3.UP, seam)
	EnemyKit.ring(self, Vector3(0, 0.3, 0), 1.03, 0.1, Vector3.UP, kit_mat("livery", Color("c98a52"), 0.7))
	EnemyKit.ring(self, Vector3(0, 0.42, 0), 0.94, 0.05, Vector3.UP, kit_mat("livery2", Color("5f8a86"), 0.7))
	EnemyKit.ring(self, Vector3(0, 0.6, 0), 0.5, 0.05, Vector3.UP, seam)                 # top hatch
	for side: float in [-1.0, 1.0]:
		var stencil := Label3D.new()
		stencil.text = "PROPERTY\n%02d" % (randi() % 90 + 10)
		stencil.font_size = 40
		stencil.pixel_size = 0.008
		stencil.outline_size = 0
		stencil.modulate = Color(0.25, 0.23, 0.21, 0.75)
		stencil.position = Vector3(side * 1.06, 0.02, 0.15)
		stencil.rotation.y = side * PI / 2.0
		stencil.double_sided = false
		add_child(stencil)
	# Sensor dome and an antenna with a blinking beacon.
	EnemyKit.ball(self, 0.32, 0.32, Vector3(0, 0.62, 0.15), kit_mat("glass", Color("1c2226"), 0.15, 0.3), 10)
	EnemyKit.bar(self, Vector3(0.3, 0.55, 0.45), Vector3(0.38, 1.35, 0.55), 0.04, dark)
	_beacon = Art.neon(Color(1.0, 0.15, 0.1), 3.0)
	EnemyKit.ball(self, 0.07, 0.07, Vector3(0.38, 1.38, 0.55), _beacon, 6)
	# The one red eye.
	EnemyKit.eye(self, self, Vector3(0, -0.02, -1.02), 0.3, Art.neon(Color(1.0, 0.1, 0.05), 4.0))
	# Four booms out to ducted rotors (on the diagonals, clear of the eye).
	for d: Vector3 in [Vector3(1, 0, 1), Vector3(-1, 0, 1), Vector3(1, 0, -1), Vector3(-1, 0, -1)]:
		var tip := d.normalized() * 1.7 + Vector3(0, 0.12, 0)
		EnemyKit.bar(self, d.normalized() * 0.8, tip, 0.18, dark)
		EnemyKit.bar(self, d.normalized() * 0.75 + Vector3(0, 0.1, 0), d.normalized() * 1.25 + Vector3(0, 0.15, 0), 0.14, shell)
		_rotors.append(EnemyKit.rotor(self, self, tip + Vector3(0, 0.05, 0), 0.62, shell, dark))
	# The charge bay underneath, a charge hanging in it (hazard bands).
	Art.box(self, Vector3(0.8, 0.2, 0.8), Vector3(0, -0.62, 0.1), dark)
	Art.cylinder(self, 0.24, 0.5, Vector3(0, -0.85, 0.1), kit_mat("charge", Color("2a2826"), 0.6, 0.3), 10)
	for y: float in [-0.75, -0.95]:
		EnemyKit.ring(self, Vector3(0, y, 0.1), 0.25, 0.06, Vector3.UP, kit_mat("hazard", Color("e0b030"), 0.6))
	# Skids.
	for x: float in [-0.55, 0.55]:
		EnemyKit.bar(self, Vector3(x, -0.4, -0.3), Vector3(x * 1.2, -0.95, -0.4), 0.06, dark)
		EnemyKit.bar(self, Vector3(x, -0.4, 0.5), Vector3(x * 1.2, -0.95, 0.6), 0.06, dark)
		EnemyKit.bar(self, Vector3(x * 1.2, -0.95, -0.7), Vector3(x * 1.2, -0.95, 0.9), 0.07, dark)
	add_damage_smoke(Vector3(0, 0.3, 0.3), 1.2)
	_add_box_collision(Vector3(2.4, 1.4, 2.4), Vector3.ZERO)
	var keep: Array[Node] = []
	keep.assign(_rotors)
	merge_look(keep)
	Sfx.loop("drone_hum", self)
	_lane_target = lane
	if track != null:
		global_transform = track.transform_at(progress, lane, HEIGHT)


func _physics_process(delta: float) -> void:
	super(delta)
	if track == null or not _alive:
		velocity = Vector3.ZERO
		return
	_time += delta
	for r in _rotors:
		r.rotation.y += 30.0 * delta
	_beacon.emission_energy_multiplier = 6.0 if fmod(_time, 1.2) < 0.12 else 0.3
	var old := global_position
	if active and car != null:
		var player_s := track.closest_offset(car.model.global_position)
		_retarget -= delta
		if _retarget <= 0.0:
			_retarget = randf_range(1.5, 3.0)
			_ahead = randf_range(18.0, 38.0)
			_lane_target = randf_range(-Track.WIDTH * 0.35, Track.WIDTH * 0.35)
		var want := clampf(car.get_speed() + (player_s + _ahead - progress) * 1.2, 0.0, MAX_SPEED)
		_speed = move_toward(_speed, want, 30.0 * delta)
		progress += _speed * delta
		lane = move_toward(lane, _lane_target, 5.0 * delta)
		# Drop a charge when ahead of the car.
		_drop_timer -= delta
		if _drop_timer <= 0.0 and progress - player_s > 8.0 and progress - player_s < 45.0 and not car.is_wrecked:
			_drop_timer = randf_range(1.8, 3.0)
			_drop_charge()
	var xf := track.transform_at(progress, lane, HEIGHT + sin(_time * 2.0) * 0.4)
	xf.basis = xf.basis * Basis(Vector3.RIGHT, -0.15)   # nose down a little
	global_transform = xf
	velocity = (global_position - old) / delta if delta > 0.0 else Vector3.ZERO


func _drop_charge() -> void:
	Sfx.play("charge_drop", global_position)
	var charge := DroneCharge.new()
	charge.car = car
	get_tree().current_scene.add_child(charge)
	# Aim where the car will be when the fuse runs out.
	var predicted := car.model.global_position + car.ball.linear_velocity * charge.fuse
	charge.arm(predicted, global_position)


func _on_destroyed() -> void:
	spawn_debris(5, 0.8)
	visible = false
	collision_layer = 0

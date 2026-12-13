class_name SwarmDrone
extends Enemy
## A "wasp": a small Ghost Drone that relay pylons launch in swarms on the Glass
## Road (zone 2). The swarm circles the car low and close, beside and behind
## it, where the forward auto-gun can't reach; now and then one flashes its eye
## (DIVE_WARN s) and dives into the car for a zap. One steam blast clears a
## swarm; rockets hit it with their splash. Moves freely in the world, not on
## the track.

## Each wasp keeps its own distance in this range, so the swarm is spread out.
const ORBIT_MIN := 9.0
const ORBIT_MAX := 20.0
const ORBIT_HEIGHT := 3.5
const MAX_SPEED := 62.0
const ACCEL := 120.0
const DIVE_WARN := 0.45
const DIVE_TIME := 0.8
const ZAP_DAMAGE := 6.0
const ZAP_RANGE := 2.6

enum Mode { FLY_IN, ORBIT, WARN, DIVE, BACK }

var car: Car
var active: bool = true
var mode: int = Mode.FLY_IN

var _angle: float = 0.0
var _spin: float = 1.6            # radians per second round the car
var _radius: float = 10.0
var _dive_timer: float = 3.0
var _mode_time: float = 0.0
var _vel: Vector3 = Vector3.ZERO
var _pos: Vector3                 # own copy: an AnimatableBody's position reads back stale mid-frame
var _placed: bool = false
var _eye: StandardMaterial3D
var _rotors: Array[Node3D] = []
var _prong_glow: StandardMaterial3D
var _zapped: bool = false


func _build() -> void:
	# A wasp: the Ghost Drones' yellowed plastic, but a thorax and a striped
	# abdomen, four little ducted rotors, the red eye, and zap prongs under
	# the nose that crackle while it dives.
	var shell := kit_mat("shell", Color("e8dfc4"), 0.55)
	var dark := kit_mat("dark", Color("3a3a3a"), 0.6, 0.3)
	var band := kit_mat("band", Color("c98a52"), 0.7)
	EnemyKit.ball(self, 0.42, 0.5, Vector3(0, 0.02, -0.1), shell, 10)                  # thorax
	var abdomen := EnemyKit.ball(self, 0.24, 0.48, Vector3(0, 0.08, 0.52), shell, 10)
	abdomen.scale = Vector3(1, 1, 2.0)
	for i in 3:
		var z := 0.36 + i * 0.2
		var t := (z - 0.52) / 0.48
		var r := 0.24 * sqrt(1.0 - t * t) + 0.01
		EnemyKit.ring(self, Vector3(0, 0.08, z), r, 0.09, Vector3.BACK, band if i == 1 else dark)
	EnemyKit.cone_to(self, Vector3(0, 0.08, 0.98), Vector3(0, 0.0, 1.3), 0.06, dark)   # tail sting
	_eye = Art.neon(Color(1.0, 0.1, 0.05), 2.0)
	EnemyKit.eye(self, self, Vector3(0, 0.02, -0.5), 0.14, _eye)
	for d: Vector3 in [Vector3(1, 0, 0.6), Vector3(-1, 0, 0.6), Vector3(1, 0, -0.9), Vector3(-1, 0, -0.9)]:
		var tip := Vector3(d.x * 0.78, 0.16, d.z * 0.5)
		EnemyKit.bar(self, Vector3(d.x * 0.25, 0.08, d.z * 0.2), tip, 0.08, dark)
		_rotors.append(EnemyKit.rotor(self, self, tip, 0.3, shell, dark))
	# Zap prongs: two little forks under the nose, the tips glowing.
	_prong_glow = Art.neon(Color(0.55, 0.85, 1.0), 1.0)
	for x: float in [-0.1, 0.1]:
		EnemyKit.bar(self, Vector3(x, -0.15, -0.3), Vector3(x * 1.4, -0.35, -0.6), 0.04, dark)
		EnemyKit.ball(self, 0.045, 0.045, Vector3(x * 1.4, -0.36, -0.62), _prong_glow, 6)
	var keep: Array[Node] = []
	keep.assign(_rotors)
	merge_look(keep)
	# No collision shape: a wasp zaps you on its dive, it doesn't crash into the car.
	Sfx.loop("drone_hum", self, -8.0, 1.6)
	_angle = randf() * TAU
	_radius = randf_range(ORBIT_MIN, ORBIT_MAX)
	_spin = randf_range(1.2, 2.0) * (1.0 if randf() < 0.5 else -1.0)
	_dive_timer = randf_range(0.8, 2.0)   # the first dive comes soon after it arrives


func is_diving() -> bool:
	return mode == Mode.DIVE or mode == Mode.WARN


func _physics_process(delta: float) -> void:
	super(delta)
	if not _alive:
		velocity = Vector3.ZERO
		return
	for r in _rotors:
		r.rotation.y += 40.0 * delta
	if not active or car == null:
		return
	if not _placed:
		_placed = true
		_pos = global_position
	_mode_time += delta
	_angle += _spin * delta
	var car_pos := car.model.global_position
	var fwd := car.get_forward()
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.1 else Vector3.FORWARD
	# Orbit centre a little behind the car: the swarm hangs beside and behind it.
	var centre := car_pos - fwd * 3.0 + car.ball.linear_velocity * 0.15
	var orbit := centre + Vector3(cos(_angle), 0.0, sin(_angle)) * _radius + Vector3.UP * ORBIT_HEIGHT
	var target := orbit
	var max_speed := MAX_SPEED
	match mode:
		Mode.FLY_IN:
			if _pos.distance_to(orbit) < 6.0:
				_set_mode(Mode.ORBIT)
		Mode.ORBIT:
			_eye.emission_energy_multiplier = 2.0
			_dive_timer -= delta
			if _dive_timer <= 0.0 and not car.is_wrecked:
				_set_mode(Mode.WARN)
				Sfx.play("charge_beep", global_position, -4.0, 1.6)
		Mode.WARN:
			_eye.emission_energy_multiplier = 8.0 if fmod(_mode_time, 0.15) > 0.07 else 1.0
			if _mode_time >= DIVE_WARN:
				_set_mode(Mode.DIVE)
				_zapped = false
		Mode.DIVE:
			target = car_pos + Vector3.UP * 0.8 + car.ball.linear_velocity * 0.1
			max_speed = MAX_SPEED + 15.0
			if not _zapped and _pos.distance_to(car_pos + Vector3.UP * 0.6) < ZAP_RANGE:
				_zapped = true
				car.take_damage(ZAP_DAMAGE, "drone")
				Sfx.play("enemy_hit", global_position, 0.0, 1.5)
				_set_mode(Mode.BACK)
			elif _mode_time >= DIVE_TIME:
				_set_mode(Mode.BACK)
		Mode.BACK:
			_eye.emission_energy_multiplier = 2.0
			if _mode_time > 0.8:
				_dive_timer = randf_range(1.8, 3.2)
				_set_mode(Mode.ORBIT)
	# The prongs crackle while it warns and dives.
	var hot := mode == Mode.WARN or mode == Mode.DIVE
	_prong_glow.emission_energy_multiplier = (4.0 + 4.0 * randf()) if hot else 1.0
	# Steer: match the car's own velocity plus a pull towards the target.
	var want := car.ball.linear_velocity + (target - _pos) * (7.0 if mode == Mode.DIVE else 4.0)
	want = want.limit_length(max_speed)
	_vel = _vel.move_toward(want, ACCEL * delta)
	var old := _pos
	_pos += _vel * delta
	_pos.y = maxf(_pos.y, 0.8)
	var flat := Vector3(_vel.x, 0.0, _vel.z)
	var basis := global_basis
	if flat.length() > 1.0:
		basis = Basis.looking_at(flat, Vector3.UP)
	global_transform = Transform3D(basis, _pos)
	velocity = (_pos - old) / delta if delta > 0.0 else Vector3.ZERO


func _set_mode(m: int) -> void:
	mode = m
	_mode_time = 0.0


func _on_destroyed() -> void:
	spawn_debris(3, 0.5)
	visible = false
	collision_layer = 0

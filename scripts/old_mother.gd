class_name OldMother
extends Enemy
## Old Mother: Warlord Hinge's land-train locomotive (Mission 4, docs/gearjaw.md).
## It pulls two cars (a flak car and a hook car, both ConvoyTrucks) along the
## Iron Mile towards the Sunrise Gate. While the cars are still coupled it is
## shielded (hits only spark). Alone, it fights with:
## - Brake check: red brake lights for BRAKE_WARN s, then it slams the brakes.
##   If you're right behind it then, you crash into it (BRAKE_DAMAGE).
## - Steam vent: the vents glow for VENT_WARN s, then rings on both sides go off.
##   After a vent the boiler glows for WEAK_TIME s: every hit does double damage.

const HEIGHT := 1.9
const BRAKE_WARN := 1.0
const BRAKE_TIME := 1.6
const BRAKE_SPEED := 8.0
const BRAKE_DAMAGE := 25.0
const VENT_WARN := 1.2
const VENT_INTERVAL := 12.0
const WEAK_TIME := 3.0
const VENT_RADIUS := 5.0
const VENT_DAMAGE := 14.0

enum Attack { IDLE, BRAKE_WARN, BRAKING, VENT_WARN }

signal weak_spot_opened
signal shield_hit

var track: Track
var car: Car
var progress: float = 0.0
var speed: float = 28.0        ## Cruising speed (set by the mission).
var active: bool = false
var shielded: bool = true
var attack: int = Attack.IDLE
var weak_time: float = 0.0

var _current_speed: float = 0.0
var _lane: float = 0.0          # 0 on the line; the wreck rolls to the roadside
var _attack_timer: float = 0.0
var _brake_timer: float = 6.0
var _vent_timer: float = 4.0
var _crashed_this_brake: bool = false
var _brake_mat: StandardMaterial3D
var _vent_mat: StandardMaterial3D
var _boiler_mat: StandardMaterial3D
var _shield_mat: StandardMaterial3D
var _smoke: CPUParticles3D


func _build() -> void:
	ram_threshold = 6.0
	var red := kit_mat("paint", Art.RUSTBORN_RED, 0.8, 0.2)
	var rust := kit_mat("rust", Art.RUST, 0.95)
	var dark := kit_mat("oil", Art.OIL, 0.8, 0.3)
	var brass := kit_mat("brass", Art.BRASS, 0.35, 0.85)
	var iron := kit_mat("iron", Color("3a2f2a"), 0.7, 0.5)
	var rivet := kit_mat("rivet", Art.BRASS.darkened(0.3), 0.5, 0.7)
	# Chassis with running boards and rails along both sides.
	Art.box(self, Vector3(4.0, 0.8, 13.0), Vector3(0, -0.6, 0), dark)
	for x: float in [-1.0, 1.0]:
		Art.box(self, Vector3(0.6, 0.1, 9.0), Vector3(x * 2.0, 0.0, -2.4), iron)           # running board
		for z: float in [-6.4, -4.0, -1.6, 0.8, 1.9]:
			EnemyKit.bar(self, Vector3(x * 2.25, 0.0, z), Vector3(x * 2.25, 1.0, z), 0.07, brass)
		EnemyKit.bar(self, Vector3(x * 2.25, 1.0, -6.4), Vector3(x * 2.25, 1.0, 1.9), 0.07, brass)
	# Cab at the back (like an old steam engine): lit windows, roof, ladder.
	Art.box(self, Vector3(4.0, 3.4, 3.6), Vector3(0, 1.3, 4.2), red)
	Art.box(self, Vector3(4.3, 0.4, 4.0), Vector3(0, 3.2, 4.2), rust)                     # cab roof
	var window := kit_mat_glow("window", Color(1.0, 0.65, 0.3), 1.2)
	for x: float in [-1.0, 1.0]:
		Art.box(self, Vector3(0.06, 0.8, 1.2), Vector3(x * 2.01, 2.0, 3.8), window)
		Art.box(self, Vector3(0.08, 0.12, 1.4), Vector3(x * 2.03, 2.45, 3.8), dark)
		Art.box(self, Vector3(0.08, 0.12, 1.4), Vector3(x * 2.03, 1.55, 3.8), dark)
	for x: float in [-0.9, 0.9]:
		Art.box(self, Vector3(1.0, 0.7, 0.06), Vector3(x, 2.1, 2.38), window)              # front windows
	for y: float in [0.0, 0.5, 1.0, 1.5, 2.0, 2.5]:
		Art.box(self, Vector3(0.9, 0.06, 0.06), Vector3(0, y, 6.1), iron)                    # ladder rungs
	for x: float in [-0.45, 0.45]:
		EnemyKit.bar(self, Vector3(x, -0.2, 6.1), Vector3(x, 2.9, 6.1), 0.08, iron)
	EnemyKit.banner(self, self, Vector3(1.6, 3.4, 5.6), 2.4)
	EnemyKit.banner(self, self, Vector3(-1.6, 3.4, 5.6), 2.4)
	# The boiler: copper, brass bands, rivet rows, a steam dome and a whistle.
	_boiler_mat = _material(Art.COPPER.darkened(0.1), 0.45, 0.7)
	_boiler_mat.emission_enabled = true   # glows while the boiler is weak
	_boiler_mat.emission = Color.BLACK
	var boiler := Art.cylinder(self, 1.7, 8.0, Vector3(0, 1.2, -2.2), _boiler_mat, 14)
	boiler.rotation.x = PI / 2.0
	for z: float in [-5.6, -4.0, -2.2, -0.4, 1.2]:
		EnemyKit.ring(self, Vector3(0, 1.2, z), 1.72, 0.22, Vector3.BACK, brass)
	for i in 12:
		var a := -PI * 0.5 + PI * float(i) / 11.0
		for z: float in [-4.8, -3.1, -1.3, 0.4]:
			Art.box(self, Vector3(0.07, 0.07, 0.07), Vector3(sin(a) * 1.72, 1.2 + cos(a) * 1.72, z), rivet)
	Art.cylinder(self, 0.7, 0.8, Vector3(0, 3.1, -1.2), brass, 12)                         # steam dome
	Art.lumpy_sphere(self, 0.7, 0.7, Vector3(0, 3.5, -1.2), brass)
	Art.cylinder(self, 0.12, 0.6, Vector3(0.5, 3.1, 0.6), brass, 6)                        # whistle
	Art.cylinder(self, 0.4, 0.4, Vector3(0, 3.0, 0.8), iron, 8)                            # sand box
	# Smokebox at the front: a dark disc with the great skull on it.
	var smokebox := Art.cylinder(self, 1.75, 1.2, Vector3(0, 1.2, -6.3), iron, 14)
	smokebox.rotation.x = PI / 2.0
	EnemyKit.ring(self, Vector3(0, 1.2, -6.9), 1.6, 0.18, Vector3.BACK, brass)
	Art.cylinder(self, 0.7, 3.2, Vector3(0, 4.0, -4.6), dark, 10)                          # smokestack
	var flare := Art.cylinder(self, 1.1, 0.9, Vector3(0, 5.8, -4.6), rust, 10)
	(flare.mesh as CylinderMesh).bottom_radius = 0.7
	EnemyKit.ring(self, Vector3(0, 4.3, -4.6), 0.72, 0.12, Vector3.UP, brass)
	var skull := EnemyKit.skull(self, self, Vector3(0, 1.2, -7.2), 1.7)
	var eye := Art.neon(Art.NEON_MAGENTA, 3.0)
	for x: float in [-0.34, 0.34]:
		Art.box(skull, Vector3(0.3, 0.26, 0.06), Vector3(x, 0.26, -0.82), eye)
	for x: float in [-1.0, 1.0]:
		var horn := EnemyKit.spike(self, skull, Vector3(x * 0.75, 0.75, 0.0), Vector3(x, 0.8, -0.2), 1.1, 0.2)
		horn.material_override = kit_mat("bone", EnemyKit.BONE, 0.7)
	EnemyKit.headlight(self, self, Vector3(0, 3.0, -6.4), 0.35)
	# Cowcatcher: a brass wedge of bars, spikes on its edge.
	for i in 7:
		var x := (float(i) / 6.0 - 0.5) * 3.6
		EnemyKit.bar(self, Vector3(x, 0.0, -6.8), Vector3(x * 0.6, -0.9, -7.9), 0.14, brass)
	EnemyKit.bar(self, Vector3(-1.1, -0.9, -7.9), Vector3(1.1, -0.9, -7.9), 0.16, brass)
	for x: float in [-1.6, -0.8, 0.0, 0.8, 1.6]:
		EnemyKit.spike(self, self, Vector3(x * 0.7, -0.6, -7.9), Vector3(0, 0.05, -1), 1.4, 0.24)
	# Steam vents along both sides (glow before they blow).
	_vent_mat = Art.neon(Color(0.9, 0.95, 1.0), 0.0)
	for x: float in [-1.9, 1.9]:
		for z: float in [-4.0, -1.5, 1.0]:
			Art.box(self, Vector3(0.3, 0.5, 0.8), Vector3(x, 1.2, z), _vent_mat)
			Art.box(self, Vector3(0.34, 0.08, 0.9), Vector3(x * 1.02, 1.5, z), brass)
	# Brake lights on the back of the cab.
	_brake_mat = Art.neon(Color(1.0, 0.05, 0.05), 0.4)
	for x: float in [-1.4, 1.4]:
		Art.box(self, Vector3(0.7, 0.5, 0.15), Vector3(x, 0.6, 6.05), _brake_mat)
	# Drive wheels with coupling rods.
	for z: float in [-5.0, -2.0, 1.0, 4.5]:
		for x: float in [-2.0, 2.0]:
			EnemyKit.wheel(self, self, Vector3(x, -1.0, z), 1.0, 0.6, signf(x), Art.RUSTBORN_RED.darkened(0.2))
	for x: float in [-1.0, 1.0]:
		EnemyKit.bar(self, Vector3(x * 2.4, -1.0, -5.0), Vector3(x * 2.4, -1.0, 1.0), 0.16, brass)
		EnemyKit.dust(self, self, Vector3(x * 2.0, -1.9, 5.5), 2.0)
	add_damage_smoke(Vector3(0, 3.0, -2.0), 2.0)
	# Shield shimmer while the cars are still coupled.
	_shield_mat = StandardMaterial3D.new()
	_shield_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shield_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shield_mat.albedo_color = Color(1.0, 0.75, 0.3, 0.0)
	var shield := Art.box(self, Vector3(4.8, 4.8, 16.4), Vector3(0, 1.2, -0.9), _shield_mat)
	shield.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_box_collision(Vector3(4.2, 4.2, 13.4), Vector3(0, 1.0, -0.3))
	# Smoke from the stack.
	_smoke = CPUParticles3D.new()
	_smoke.amount = 30
	_smoke.lifetime = 2.5
	_smoke.direction = Vector3(0, 1, 0.4)
	_smoke.spread = 15.0
	_smoke.initial_velocity_min = 4.0
	_smoke.initial_velocity_max = 7.0
	_smoke.gravity = Vector3(0, 1.0, 0)
	_smoke.scale_amount_min = 1.2
	_smoke.scale_amount_max = 3.0
	var puff := SphereMesh.new()
	puff.radius = 0.6
	puff.height = 1.2
	puff.radial_segments = 6
	puff.rings = 3
	puff.material = Art.mat(Color(0.18, 0.16, 0.15))
	_smoke.mesh = puff
	_smoke.position = Vector3(0, 6.2, -4.6)
	add_child(_smoke)
	merge_look([shield])
	Sfx.loop("engine_low", self, 0.0, 0.55)
	_current_speed = speed
	if track != null:
		global_transform = track.transform_at(progress, 0.0, HEIGHT)


## Shielded: hits only spark. In the weak-spot window: double damage.
func take_hit(amount: float, at: Vector3) -> void:
	if not _alive:
		return
	if shielded:
		_shield_mat.albedo_color.a = 0.45
		shield_hit.emit()
		if _spark_cooldown <= 0.0:
			_spark_cooldown = SPARK_GAP
			Fx.sparks(_fx_parent(), at, 0.7)
		return
	super(amount * (2.0 if weak_time > 0.0 else 1.0), at)


func is_braking() -> bool:
	return attack == Attack.BRAKING


func brake_warning() -> bool:
	return attack == Attack.BRAKE_WARN


func vent_warning() -> bool:
	return attack == Attack.VENT_WARN


func _physics_process(delta: float) -> void:
	super(delta)
	if track == null:
		return
	_shield_mat.albedo_color.a = move_toward(_shield_mat.albedo_color.a, 0.0, delta * 1.5)
	var old := global_position
	if not _alive:
		_current_speed = move_toward(_current_speed, 0.0, 6.0 * delta)
		_lane = move_toward(_lane, track.width_at(progress) * 0.5 - 2.5, 3.0 * delta)
	elif active:
		var target_speed := BRAKE_SPEED if attack == Attack.BRAKING else speed
		var rate := 30.0 if attack == Attack.BRAKING else 6.0
		_current_speed = move_toward(_current_speed, target_speed, rate * delta)
	else:
		_current_speed = 0.0 if not active else _current_speed
	progress += _current_speed * delta
	global_transform = track.transform_at(progress, _lane, HEIGHT)
	velocity = (global_position - old) / delta if delta > 0.0 else Vector3.ZERO

	weak_time = maxf(weak_time - delta, 0.0)
	_boiler_mat.emission = Color(1.0, 0.45, 0.1) * (0.8 + 0.4 * sin(Time.get_ticks_msec() * 0.02)) if weak_time > 0.0 else Color.BLACK
	if not _alive or not active or shielded or car == null or car.is_wrecked:
		_brake_mat.emission_energy_multiplier = 0.4
		_vent_mat.emission_energy_multiplier = 0.0
		if attack != Attack.IDLE:
			attack = Attack.IDLE
		return
	_attacks(delta)


func _attacks(delta: float) -> void:
	var car_s := track.closest_offset(car.model.global_position)
	var gap := progress - car_s          # > 0: the car is behind the locomotive's centre
	match attack:
		Attack.IDLE:
			_brake_mat.emission_energy_multiplier = 0.4
			_vent_mat.emission_energy_multiplier = 0.0
			_brake_timer -= delta
			_vent_timer -= delta
			if _vent_timer <= 0.0:
				attack = Attack.VENT_WARN
				_attack_timer = VENT_WARN
				Sfx.play("charge_beep", global_position, 0.0, 0.6)
			elif _brake_timer <= 0.0 and gap > 0.0 and gap < 40.0:
				attack = Attack.BRAKE_WARN
				_attack_timer = BRAKE_WARN
		Attack.BRAKE_WARN:
			_brake_mat.emission_energy_multiplier = 6.0 if fmod(_attack_timer, 0.25) > 0.12 else 2.0
			_attack_timer -= delta
			if _attack_timer <= 0.0:
				attack = Attack.BRAKING
				_attack_timer = BRAKE_TIME
				_crashed_this_brake = false
				Sfx.play("ram", global_position, 0.0, 0.6)
		Attack.BRAKING:
			_brake_mat.emission_energy_multiplier = 8.0
			_attack_timer -= delta
			# Right behind it and faster than it: you crash into the back.
			var lane := absf(track.lane_of(car.model.global_position, car_s))
			if not _crashed_this_brake and gap > 0.0 and gap < 10.5 and lane < 3.2 and car.get_speed() > _current_speed + 4.0:
				_crashed_this_brake = true
				car.take_damage(BRAKE_DAMAGE, "brake_check")
				car.shove(global_basis.z * 8.0 + Vector3.UP * 3.0)
			if _attack_timer <= 0.0:
				attack = Attack.IDLE
				_brake_timer = randf_range(7.0, 10.0)
		Attack.VENT_WARN:
			_vent_mat.emission_energy_multiplier = 2.0 + 6.0 * (1.0 - _attack_timer / VENT_WARN)
			_attack_timer -= delta
			if _attack_timer <= 0.0:
				_vent()
				attack = Attack.IDLE
				_vent_timer = VENT_INTERVAL
				_brake_timer = maxf(_brake_timer, 3.5)


## Steam rings on both sides, where the locomotive will be when they go off.
func _vent() -> void:
	Sfx.play("steam_blast", global_position)
	var fuse := 0.6
	for side: float in [-1.0, 1.0]:
		for dz: float in [-6.0, 2.0, 10.0]:
			var s := progress + _current_speed * fuse - dz
			var ring := DroneCharge.new()
			ring.car = car
			ring.fuse = fuse
			ring.radius = VENT_RADIUS
			ring.damage = VENT_DAMAGE
			ring.source = "steam_vent"
			ring.ring_color = Color(0.9, 0.95, 1.0)
			get_tree().current_scene.add_child(ring)
			ring.arm(track.point_at(s) + track.right_at(s) * side * 6.5, global_position + Vector3.UP * 2.0)
	weak_time = WEAK_TIME
	weak_spot_opened.emit()


func _on_destroyed() -> void:
	spawn_debris(16, 2.0)
	for m in _materials:
		m.albedo_color = m.albedo_color.darkened(0.6)
	_brake_mat.emission_energy_multiplier = 0.0
	_vent_mat.emission_energy_multiplier = 0.0
	_smoke.amount = 60
	Sfx.play("explosion_big", global_position)

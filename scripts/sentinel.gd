class_name Sentinel
extends Enemy
## Neon Remnant escort car (docs/zone2.md, Chrome Scar): a low chrome wedge
## that holds station ahead of you, off to one side (`slot_ahead`, `slot_lane`),
## right where the auto-gun points, and shoots back: its rear emitter glows for
## WINDUP, then fires a burst of BURST bolts at where you are (steer to dodge).
## Comes up from behind at CATCH_UP_SPEED. Origin HEIGHT above the road.

const HEIGHT := 0.9
const WINDUP := 0.9
const BURST := 3
const BURST_GAP := 0.14
const BOLT_SPEED := 48.0
const MAX_SPEED := 58.0
const LANE_SPEED := 5.0
const FIRE_RANGE := 55.0
## Seconds between bursts.
const REST_MIN := 3.5
const REST_MAX := 5.0

var track: Track
var car: Car
var progress: float = 0.0
var lane: float = 0.0
var slot_ahead: float = 18.0
var slot_lane: float = 6.0
var bolt_damage: float = 4.0
var active: bool = false

var _time: float = 0.0
var _phase: float = 0.0
var _attack_timer: float = 2.0
var _windup: float = 0.0
var _burst_left: int = 0
var _burst_timer: float = 0.0
var _speed: float = 0.0
var _emitter: StandardMaterial3D
var _muzzle: Node3D


func is_winding_up() -> bool:
	return _windup > 0.0


func _build() -> void:
	Sfx.loop("engine_low", self, -6.0, 1.3)
	_phase = randf() * TAU
	_attack_timer = randf_range(1.5, 3.0)
	# Neon Remnant: a low wedge of polished chrome over a dark chassis, smoked
	# glass, magenta sill neon and a cyan light bar, slick wheels with glowing
	# hubs, a rear wing, and the arc emitter in a finned dish at the back.
	var chrome := kit_mat("chrome", Color("8f9aa8"), 0.18, 0.85)
	var dark := kit_mat("dark", Color("23262b"), 0.45, 0.6)
	var glass := kit_mat("glass", Color("161a24"), 0.08, 0.3)
	var magenta := kit_mat_glow("magenta", Art.NEON_MAGENTA, 2.5)
	var cyan := kit_mat_glow("cyan", Strongbox.ARC_COLOR, 2.5)
	_emitter = Art.neon(Strongbox.ARC_COLOR, 0.5)
	# Chassis and hull.
	Art.box(self, Vector3(2.2, 0.3, 4.8), Vector3(0, -0.2, -0.1), dark)
	Art.box(self, Vector3(2.4, 0.45, 3.4), Vector3(0, 0.15, 0.4), chrome)
	var nose := Art.box(self, Vector3(2.3, 0.4, 1.9), Vector3(0, 0.02, -2.0), chrome)
	nose.rotation.x = 0.22
	var splitter := Art.box(self, Vector3(2.4, 0.06, 0.35), Vector3(0, -0.28, -2.8), dark)
	splitter.rotation.x = 0.1
	Art.box(self, Vector3(2.0, 0.05, 0.08), Vector3(0, -0.12, -2.9), cyan)              # light bar
	# Hood: a gunmetal vent panel with louvres and a cyan Remnant chevron.
	var hood := Art.box(self, Vector3(1.1, 0.05, 1.1), Vector3(0, 0.27, -1.95), dark)
	hood.rotation.x = 0.22
	for i in 3:
		var louvre := Art.box(self, Vector3(0.9, 0.04, 0.06), Vector3(0, 0.31 - i * 0.07, -1.7 - i * 0.28), chrome)
		louvre.rotation.x = 0.22
	for side: float in [-1.0, 1.0]:
		var chev := Art.box(self, Vector3(0.35, 0.03, 0.05), Vector3(side * 0.14, 0.07, -2.58), cyan)
		chev.rotation = Vector3(0.22, side * 0.5, 0)
	for x: float in [-0.75, 0.75]:
		var lamp := Art.box(self, Vector3(0.5, 0.06, 0.14), Vector3(x, 0.18, -2.62), cyan)
		lamp.rotation.x = 0.22
	# Fenders over the wheels and a sill with magenta neon on each side.
	for side: float in [-1.0, 1.0]:
		for z: float in [-1.45, 1.5]:
			var fender := Art.box(self, Vector3(0.35, 0.3, 1.35), Vector3(side * 1.18, 0.22, z), chrome)
			fender.rotation.z = side * -0.25
		Art.box(self, Vector3(0.12, 0.2, 1.6), Vector3(side * 1.15, -0.12, 0.05), dark)
		Art.box(self, Vector3(0.04, 0.05, 1.5), Vector3(side * 1.22, -0.2, 0.05), magenta)
		Art.box(self, Vector3(0.05, 0.04, 2.6), Vector3(side * 1.21, 0.4, 0.2), magenta)   # shoulder line
	# Cockpit: a smoked canopy with a chrome frame and a magenta visor strip.
	var canopy := Art.box(self, Vector3(1.5, 0.45, 1.9), Vector3(0, 0.55, 0.0), glass)
	canopy.rotation.x = -0.06
	var screen := Art.box(self, Vector3(1.45, 0.06, 0.9), Vector3(0, 0.55, -1.2), glass)
	screen.rotation.x = 0.5
	Art.box(self, Vector3(1.55, 0.06, 1.0), Vector3(0, 0.79, 0.25), chrome)               # roof
	Art.box(self, Vector3(1.3, 0.04, 0.06), Vector3(0, 0.66, -1.0), magenta)
	EnemyKit.ball(self, 0.16, 0.14, Vector3(0, 0.86, 0.3), dark, 8)                      # sensor dome
	Art.box(self, Vector3(0.2, 0.03, 0.05), Vector3(0, 0.88, 0.15), cyan)
	# Rear deck, wing and the emitter dish.
	var deck := Art.box(self, Vector3(2.2, 0.25, 1.0), Vector3(0, 0.38, 1.75), chrome)
	deck.rotation.x = -0.12
	for x: float in [-0.75, 0.75]:
		EnemyKit.bar(self, Vector3(x, 0.45, 1.9), Vector3(x, 0.85, 2.1), 0.07, dark)
	Art.box(self, Vector3(2.5, 0.06, 0.55), Vector3(0, 0.88, 2.15), dark)                # wing
	for x: float in [-1.25, 1.25]:
		Art.box(self, Vector3(0.05, 0.28, 0.6), Vector3(x, 0.82, 2.15), chrome)            # end plates
	Art.box(self, Vector3(2.3, 0.04, 0.05), Vector3(0, 0.92, 2.43), magenta)
	Art.box(self, Vector3(1.6, 0.6, 0.35), Vector3(0, 0.15, 2.3), dark)                  # emitter housing
	EnemyKit.ring(self, Vector3(0, 0.18, 2.5), 0.34, 0.08, Vector3.BACK, chrome)
	var dish := Art.cylinder(self, 0.3, 0.06, Vector3(0, 0.18, 2.48), _emitter, 12)     # the rear emitter
	dish.rotation.x = PI / 2.0
	for i in 4:
		var ang := TAU * float(i) / 4.0 + PI / 4.0
		var fin := Art.box(self, Vector3(0.05, 0.22, 0.3), Vector3(cos(ang) * 0.48, 0.18 + sin(ang) * 0.48, 2.45), chrome)
		fin.rotation.z = ang + PI / 2.0
	for x: float in [-0.95, 0.95]:
		Art.box(self, Vector3(0.4, 0.08, 0.05), Vector3(x, 0.3, 2.42), kit_mat_glow("tail", Color(1.0, 0.1, 0.25), 3.0))
	# Slick wheels: chrome rims, a cyan hub ring, two spokes so the spin shows.
	for side: float in [-1.0, 1.0]:
		for z: float in [-1.45, 1.5]:
			_wheel(Vector3(side * 1.2, -0.35, z), side, chrome, dark, cyan)
	add_damage_smoke(Vector3(0, 0.4, 1.2), 0.9)
	_muzzle = Node3D.new()
	_muzzle.position = Vector3(0, 0.3, 2.6)
	add_child(_muzzle)
	_add_box_collision(Vector3(2.6, 1.4, 5.6), Vector3(0, 0.2, -0.3))
	merge_look([_muzzle])
	if track != null:
		global_transform = track.transform_at(progress, lane, HEIGHT)


func _wheel(pos: Vector3, side: float, chrome: Material, dark: Material, glow: Material) -> void:
	var spin := Node3D.new()
	spin.position = pos
	add_child(spin)
	var tyre := Art.cylinder(spin, 0.45, 0.42, Vector3.ZERO, kit_mat("tyre", Color("17181b"), 0.7), 12)
	tyre.rotation.z = PI / 2.0
	var rim := Art.cylinder(spin, 0.3, 0.46, Vector3.ZERO, chrome, 10)
	rim.rotation.z = PI / 2.0
	EnemyKit.ring(spin, Vector3(side * 0.24, 0, 0), 0.17, 0.04, Vector3.RIGHT, glow)
	for a: float in [0.0, PI / 2.0]:
		var spoke := Art.box(spin, Vector3(0.04, 0.5, 0.07), Vector3(side * 0.24, 0, 0), dark)
		spoke.rotation.x = a
	look.add_wheel(spin, 0.45)


func _physics_process(delta: float) -> void:
	super(delta)
	if track == null:
		return
	_time += delta
	var old := global_position
	if _alive and active and car != null:
		var cs := track.closest_offset(car.model.global_position)
		var want := cs + slot_ahead + sin(_time * 0.5 + _phase) * 4.0
		var target_speed := car.get_speed() + clampf((want - progress) * 1.2, -15.0, 30.0)
		_speed = move_toward(_speed, clampf(target_speed, 0.0, MAX_SPEED), 30.0 * delta)
		var half := track.width_at(progress) * 0.5 - 2.0
		var want_lane := clampf(slot_lane + sin(_time * 0.8 + _phase) * 2.0, -half, half)
		lane = move_toward(lane, want_lane, LANE_SPEED * delta)
		_attack(delta)
	elif not _alive:
		_speed = move_toward(_speed, 0.0, 14.0 * delta)
	progress += _speed * delta
	global_transform = track.transform_at(progress, lane, HEIGHT)
	velocity = (global_position - old) / delta if delta > 0.0 else Vector3.ZERO


func _attack(delta: float) -> void:
	if car.is_wrecked or not car.controls_enabled:
		_windup = 0.0
		_burst_left = 0
		return
	if _burst_left > 0:
		_burst_timer -= delta
		if _burst_timer <= 0.0:
			_burst_timer = BURST_GAP
			_burst_left -= 1
			_fire()
		return
	if _windup > 0.0:
		_windup -= delta
		_emitter.emission_energy_multiplier = (1.0 - _windup / WINDUP) * 8.0
		if _windup <= 0.0:
			_burst_left = BURST
			_burst_timer = 0.0
			_emitter.emission_energy_multiplier = 0.5
		return
	_attack_timer -= delta
	if _attack_timer <= 0.0 and global_position.distance_to(car.model.global_position) < FIRE_RANGE:
		_windup = WINDUP
		_attack_timer = randf_range(REST_MIN, REST_MAX)


func _fire() -> void:
	Sfx.play("bolt_fire", _muzzle.global_position)
	var bolt := Bolt.new()
	bolt.car = car
	bolt.damage = bolt_damage
	get_tree().current_scene.add_child(bolt)
	bolt.launch(_muzzle.global_position, car.model.global_position, BOLT_SPEED)


func _on_destroyed() -> void:
	spawn_debris(7, 1.1)
	for m in _materials:
		m.albedo_color = m.albedo_color.darkened(0.6)
	_emitter.emission_energy_multiplier = 0.0
	collision_layer = 0
	get_tree().create_timer(2.0).timeout.connect(func() -> void: visible = false)

class_name HingeRig
extends WarRig
## The Tender: Warlord Hinge's new rig, the road home's boss (docs/zone2.md,
## "The Road Home"). All that was left of Old Mother after Gearjaw was her coal
## tender; Hinge put it on truck wheels, bolted a cowcatcher to the front and a
## harpoon cannon over the cab. He wants her boiler back (it's in your Boilerback).
## It hunts and swings like the Smelter (WarRig), drops no slag, and adds:
## - Harpoon: with you HARPOON_MIN..HARPOON_MAX m ahead of it, the cannon aims
##   at you for HARPOON_WINDUP s (red line), then fires. A hit hooks the car and
##   reels it back towards the rig (HARPOON_PULL), hurting a little, until you
##   burn BOOST_TO_BREAK s of nitro (you break free) or HARPOON_HOLD s pass.
##   The hook flies straight at where you'll be: change lanes while it flies
##   (or just before) and it misses.
## Hinge's grudge (`grudge`, set by the mission from GameState.hinge_grudge)
## adds parts: 1 a coal mortar on the bunker (the mission lobs the coal, from
## mortar_mouth()), 2 armour plates and a quicker harpoon (the mission adds the
## health), 3 war banners on the cab (his outriders are bikes, sent by the mission).

signal harpoon_hit
signal harpoon_released(broke_free: bool)

const HARPOON_MIN := 12.0
const HARPOON_MAX := 65.0
const HARPOON_WINDUP := 1.2
const HARPOON_COOLDOWN := 6.0
## From grudge 2: the quicker harpoon.
const QUICK_WINDUP := 1.0
const QUICK_COOLDOWN := 4.5
const HARPOON_FIRST := 3.0        ## The first shot comes this long after it starts hunting.
const HOOK_SPEED := 80.0
const HARPOON_PULL := 26.0
const HARPOON_DAMAGE_PER_SEC := 4.0
const BOOST_TO_BREAK := 0.5
const HARPOON_HOLD := 5.0

enum Hook { IDLE, AIMING, FLYING, HOOKED }

var grudge: int = 0
var hook_state: int = Hook.IDLE
var harpoons_fired: int = 0

var _hook_timer: float = HARPOON_FIRST
var _hook_dir: Vector3
var _hook_travel: float = 0.0
var _break_progress: float = 0.0
var _hooked_time: float = 0.0
var _muzzle: Node3D
var _cannon: Node3D
var _cannon_glow: StandardMaterial3D
var _aim_line: MeshInstance3D
var _cable: MeshInstance3D
var _hook: MeshInstance3D
var _eye_mat: StandardMaterial3D
var _mortar_mouth: Node3D


func _init() -> void:
	drops_slag = false


func _build() -> void:
	ram_threshold = 10.0
	ram_damage_factor = 0.5
	var iron := kit_mat("iron", Color("2e2724"), 0.7, 0.5)
	var red := kit_mat("paint", Art.RUSTBORN_RED, 0.8, 0.2)
	var rust := kit_mat("rust", Art.RUST, 0.95)
	var dark := kit_mat("oil", Art.OIL, 0.8, 0.3)
	var brass := kit_mat("brass", Art.BRASS, 0.35, 0.85)
	var copper := kit_mat("copper", Art.COPPER, 0.45, 0.7)
	var coal := kit_mat("coal", Color("161210"), 1.0)
	# Chassis and a low armoured cab up front.
	Art.box(self, Vector3(3.6, 0.8, 10.0), Vector3(0, -0.4, 0), dark)
	Art.box(self, Vector3(3.5, 2.2, 2.6), Vector3(0, 0.8, -3.6), red)                     # cab
	Art.box(self, Vector3(3.7, 0.3, 2.8), Vector3(0, 2.0, -3.6), rust)                    # cab roof
	Art.box(self, Vector3(3.3, 0.7, 0.2), Vector3(0, 1.4, -4.95), iron)                   # visor plate
	Art.box(self, Vector3(2.8, 0.22, 0.15), Vector3(0, 1.3, -5.02), Art.neon(Color(1.0, 0.25, 0.2), 1.6))   # the slit
	for x: float in [-1.4, 1.4]:
		EnemyKit.headlight(self, self, Vector3(x, 0.75, -4.95), 0.2)
	# The tender: Old Mother's coal bunker, riveted red iron, coal heaped on top,
	# her firebox door glowing at the back.
	Art.box(self, Vector3(3.6, 2.6, 6.0), Vector3(0, 1.1, 1.6), red)
	Art.box(self, Vector3(3.64, 0.3, 6.04), Vector3(0, 0.1, 1.6), iron)                   # base band
	Art.box(self, Vector3(3.64, 0.3, 6.04), Vector3(0, 2.3, 1.6), iron)                   # top band
	for z: float in [-0.9, 0.7, 2.3, 3.9]:
		for x: float in [-1.0, 1.0]:
			Art.box(self, Vector3(0.06, 2.2, 0.12), Vector3(x * 1.83, 1.2, z), kit_mat("rivet", Art.BRASS.darkened(0.3), 0.5, 0.7))
	for i in 5:
		var lump := Art.lumpy_sphere(self, 0.9, 0.6, Vector3((float(i % 3) - 1.0) * 1.0, 2.55, 0.2 + i * 0.7), coal)
		lump.rotation.y = i * 1.3
	_crucible_mat = Art.neon(Color(1.0, 0.45, 0.12), 2.5)
	_crucible_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	Art.box(self, Vector3(1.4, 1.0, 0.1), Vector3(0, 1.0, 4.65), _crucible_mat)          # firebox door
	Art.box(self, Vector3(1.7, 1.3, 0.12), Vector3(0, 1.0, 4.62), iron)
	# Cowcatcher: Old Mother's spiked plough, and her skull with the magenta eyes.
	for i in 5:
		var bar := Art.box(self, Vector3(0.25, 1.2, 1.4), Vector3((float(i) / 4.0 - 0.5) * 3.2, -0.1, -5.5), iron)
		bar.rotation = Vector3(-0.6, (float(i) / 4.0 - 0.5) * -0.6, 0)
	for i in 6:
		EnemyKit.spike(self, self, Vector3((float(i) / 5.0 - 0.5) * 3.6, -0.3, -6.0), Vector3(0, 0.05, -1), 1.0, 0.18)
	EnemyKit.skull(self, self, Vector3(0, 0.3, -5.4), 0.7)
	_eye_mat = Art.neon(Art.NEON_MAGENTA, 3.0)
	for x: float in [-0.2, 0.2]:
		Art.box(self, Vector3(0.14, 0.12, 0.05), Vector3(x, 0.4, -5.75), _eye_mat)
	# Side blades (it swings into you, like the Smelter).
	for side: float in [-1.0, 1.0]:
		var blade := Art.box(self, Vector3(0.3, 1.1, 6.0), Vector3(side * 2.05, 0.1, -0.4), iron)
		blade.rotation.z = side * 0.15
		Art.box(self, Vector3(0.32, 0.18, 6.0), Vector3(side * 2.1, 0.58, -0.4), brass)
		for z: float in [-2.8, -1.4, 0.0, 1.4]:
			EnemyKit.spike(self, self, Vector3(side * 2.2, 0.15, z), Vector3(side, 0.1, 0), 0.8, 0.16)
	# The harpoon cannon on the cab roof: a brass barrel on a turntable.
	_cannon = Node3D.new()
	_cannon.position = Vector3(0, 2.5, -3.4)
	add_child(_cannon)
	Art.cylinder(_cannon, 0.9, 0.35, Vector3.ZERO, iron, 12)
	var barrel := Art.cylinder(_cannon, 0.3, 3.2, Vector3(0, 0.5, -1.2), brass, 10)
	barrel.rotation.x = PI / 2.0
	Art.box(_cannon, Vector3(0.9, 0.7, 1.2), Vector3(0, 0.5, 0.2), red)
	_cannon_glow = Art.neon(Color(1.0, 0.2, 0.15), 0.0)
	var mouth := Art.cylinder(_cannon, 0.34, 0.2, Vector3(0, 0.5, -2.8), _cannon_glow, 10)
	mouth.rotation.x = PI / 2.0
	_muzzle = Node3D.new()
	_muzzle.position = Vector3(0, 0.5, -3.0)
	_cannon.add_child(_muzzle)
	if grudge >= 1:
		_build_mortar(iron, brass)
	if grudge >= 2:
		_build_armour(rust, iron)
	if grudge >= 3:   # the outriders' war banners on the cab
		for x: float in [-1.4, 1.4]:
			EnemyKit.banner(self, self, Vector3(x, 2.2, -4.4), 3.6, Art.RUSTBORN_RED.lightened(0.1))
	# Stacks behind the cab, and Hinge's banners.
	for x: float in [-1.3, 1.3]:
		Art.cylinder(self, 0.25, 2.2, Vector3(x, 2.6, -2.0), dark, 8)
		EnemyKit.ring(self, Vector3(x, 3.0, -2.0), 0.27, 0.06, Vector3.UP, copper)
	EnemyKit.banner(self, self, Vector3(1.5, 2.6, 4.2), 3.2, Art.RUSTBORN_RED.darkened(0.1))
	EnemyKit.banner(self, self, Vector3(-1.5, 2.6, 4.2), 2.2, Color("2a2220"))
	# Side lamps: flash before it swings.
	_lamp_mat = Art.neon(Color(1.0, 0.6, 0.1), 0.3)
	for side: float in [-1.0, 1.0]:
		for z: float in [-3.6, 0.2, 3.2]:
			Art.box(self, Vector3(0.12, 0.35, 0.5), Vector3(side * 1.95, 1.0, z), _lamp_mat)
	for z: float in [-3.6, -0.5, 2.0, 4.0]:
		for x: float in [-1.8, 1.8]:
			EnemyKit.wheel(self, self, Vector3(x, -0.7, z), 0.85, 0.7, signf(x))
	for x: float in [-1.8, 1.8]:
		EnemyKit.dust(self, self, Vector3(x, -1.5, 4.8), 1.8)
	add_damage_smoke(Vector3(0, 2.6, 1.0), 1.8)
	_add_box_collision(Vector3(HALF_WIDTH * 2.0 + 0.4, 3.4, HALF_LENGTH * 2.0), Vector3(0, 0.6, 0))
	_smoke = CPUParticles3D.new()
	_smoke.amount = 16
	_smoke.lifetime = 1.8
	_smoke.direction = Vector3(0, 1, 0.5)
	_smoke.spread = 15.0
	_smoke.initial_velocity_min = 3.0
	_smoke.initial_velocity_max = 6.0
	_smoke.gravity = Vector3(0, 1.0, 0)
	_smoke.scale_amount_min = 0.5
	_smoke.scale_amount_max = 1.2
	var puff := SphereMesh.new()
	puff.radius = 0.5
	puff.height = 1.0
	puff.radial_segments = 6
	puff.rings = 3
	puff.material = Art.mat(Color(0.15, 0.13, 0.12))
	_smoke.mesh = puff
	_smoke.position = Vector3(0, 3.8, -2.0)
	add_child(_smoke)
	# The harpoon's moving parts (top level, so the merge leaves them alone).
	_aim_line = _line_mesh(Art.neon(Color(1.0, 0.15, 0.1), 3.0))
	_cable = _line_mesh(Art.mat(Art.OIL, 0.6, 0.6))
	_hook = MeshInstance3D.new()
	var hook_mesh := CylinderMesh.new()
	hook_mesh.top_radius = 0.0
	hook_mesh.bottom_radius = 0.4
	hook_mesh.height = 1.0
	hook_mesh.radial_segments = 4
	hook_mesh.material = Art.mat(Art.BRASS, 0.4, 0.8)
	_hook.mesh = hook_mesh
	_hook.top_level = true
	_hook.visible = false
	add_child(_hook)
	merge_look([_cannon])
	Sfx.loop("engine_low", self, 0.0, 0.6)
	if track != null:
		global_transform = track.transform_at(progress, lane, HEIGHT)


func harpoon_windup() -> float:
	return QUICK_WINDUP if grudge >= 2 else HARPOON_WINDUP


## Where the coal mortar's shells leave (grudge 1+).
func mortar_mouth() -> Vector3:
	return _mortar_mouth.global_position if _mortar_mouth != null else global_position + Vector3.UP * 4.0


## Grudge 1: a squat mortar sunk into the coal, tilted forward over the cab.
func _build_mortar(iron: Material, brass: Material) -> void:
	var mortar := Node3D.new()
	mortar.position = Vector3(0, 2.6, 2.6)
	mortar.rotation.x = -0.5
	add_child(mortar)
	Art.cylinder(mortar, 0.75, 0.5, Vector3.ZERO, iron, 10)
	Art.cylinder(mortar, 0.5, 1.8, Vector3(0, 0.9, 0), iron, 10)
	EnemyKit.ring(mortar, Vector3(0, 1.75, 0), 0.53, 0.1, Vector3.UP, brass)
	EnemyKit.ring(mortar, Vector3(0, 0.6, 0), 0.53, 0.1, Vector3.UP, brass)
	var glow := Art.neon(Color(1.0, 0.4, 0.1), 2.0)
	Art.cylinder(mortar, 0.42, 0.05, Vector3(0, 1.8, 0), glow, 10)
	# The mouth as a direct child of the rig, so merging the look leaves it be.
	_mortar_mouth = Node3D.new()
	_mortar_mouth.position = mortar.position + mortar.basis * Vector3(0, 2.0, 0)
	add_child(_mortar_mouth)


## Grudge 2: plates off Gearjaw's gate bolted over the bunker and the cab.
func _build_armour(rust: Material, iron: Material) -> void:
	var gate_red := kit_mat("gate_iron", Color("6a625a"), 0.75, 0.45)
	for side: float in [-1.0, 1.0]:
		for z: float in [0.0, 2.6]:
			var plate := Art.box(self, Vector3(0.18, 1.8, 2.4), Vector3(side * 1.92, 1.1, z), gate_red)
			plate.rotation.z = side * 0.06
			for y: float in [0.4, 1.8]:
				Art.box(self, Vector3(0.08, 0.12, 2.2), Vector3(side * 2.02, y, z), iron)
			EnemyKit.spike(self, self, Vector3(side * 2.05, 1.6, z), Vector3(side, 0.2, 0), 0.6, 0.14)
		Art.box(self, Vector3(0.18, 1.2, 2.2), Vector3(side * 1.86, 0.9, -3.6), rust)
	Art.box(self, Vector3(3.2, 0.5, 0.2), Vector3(0, 1.85, -5.05), gate_red)   # over the visor


func is_hooked() -> bool:
	return hook_state == Hook.HOOKED


func is_aiming() -> bool:
	return hook_state == Hook.AIMING


func _physics_process(delta: float) -> void:
	super(delta)
	if track == null:
		return
	_eye_mat.emission_energy_multiplier = 3.0 + 1.5 * sin(Time.get_ticks_msec() * 0.008) if _alive else 0.0
	if not _alive or car == null or car.is_wrecked or not active:
		if hook_state != Hook.IDLE:
			_release(false)
		return
	_update_harpoon(delta)


func _update_harpoon(delta: float) -> void:
	var target := car.model.global_position + Vector3.UP * 0.8
	var ahead := _car_progress() - progress    # > 0: the car is ahead of the rig
	match hook_state:
		Hook.IDLE:
			_aim_cannon(global_position - global_basis.z * 10.0, delta)
			_hook_timer -= delta
			if _hook_timer <= 0.0 and ahead > HARPOON_MIN and ahead < HARPOON_MAX and attack == Attack.CRUISE:
				hook_state = Hook.AIMING
				_hook_timer = harpoon_windup()
				Sfx.play("charge_beep", global_position, 0.0, 0.7)
		Hook.AIMING:
			_aim_cannon(target, delta)
			_place_line(_aim_line, _muzzle.global_position, target, 0.12)
			_hook_timer -= delta
			_cannon_glow.emission_energy_multiplier = (1.0 - _hook_timer / harpoon_windup()) * 8.0
			if ahead < 0.0 or ahead > HARPOON_MAX * 1.3:
				_release(false)   # it lost its aim
			elif _hook_timer <= 0.0:
				_aim_line.visible = false
				hook_state = Hook.FLYING
				_hook_travel = 0.0
				# Aimed where you'll be when it arrives: a lane change in time dodges it.
				var lead := car.ball.linear_velocity * (_muzzle.global_position.distance_to(target) / HOOK_SPEED)
				lead.y = 0.0
				_hook_dir = (target + lead - _muzzle.global_position).normalized()
				_hook.global_position = _muzzle.global_position
				_hook.visible = true
				harpoons_fired += 1
				Sfx.play("harpoon_fire", _muzzle.global_position)
		Hook.FLYING:
			var from := _hook.global_position
			var to := from + _hook_dir * HOOK_SPEED * delta
			_hook_travel += from.distance_to(to)
			_hook.global_transform = Transform3D(Basis.looking_at(_hook_dir) * Basis(Vector3.RIGHT, -PI / 2.0), to)
			_place_line(_cable, _muzzle.global_position, to, 0.08)
			if Geometry3D.get_closest_point_to_segment(target, from, to).distance_to(target) < 2.4:
				hook_state = Hook.HOOKED
				_break_progress = 0.0
				_hooked_time = 0.0
				Sfx.play("harpoon_hit", target)
				harpoon_hit.emit()
			elif _hook_travel > HARPOON_MAX * 1.4:
				_release(false)
		Hook.HOOKED:
			_aim_cannon(target, delta)
			_hooked_time += delta
			_hook.global_position = target
			_place_line(_cable, _muzzle.global_position, target, 0.08)
			var pull := global_position - car.model.global_position
			pull.y = 0.0
			car.external_accel += pull.normalized() * HARPOON_PULL
			car.take_damage(HARPOON_DAMAGE_PER_SEC * delta, "harpoon")
			if car.is_boosting:
				_break_progress += delta
			if _break_progress >= BOOST_TO_BREAK:
				_release(true)
			elif _hooked_time > HARPOON_HOLD or ahead < -HALF_LENGTH:
				_release(false)


func _release(broke_free: bool) -> void:
	var was_hooked := hook_state == Hook.HOOKED
	hook_state = Hook.IDLE
	_hook_timer = QUICK_COOLDOWN if grudge >= 2 else HARPOON_COOLDOWN
	_hook.visible = false
	_cable.visible = false
	_aim_line.visible = false
	_cannon_glow.emission_energy_multiplier = 0.0
	if was_hooked:
		if broke_free:
			Sfx.play("harpoon_break", car.model.global_position)
		harpoon_released.emit(broke_free)


func _aim_cannon(at: Vector3, delta: float) -> void:
	var local := global_basis.inverse() * (at - _cannon.global_position)
	var desired := atan2(-local.x, -local.z)
	_cannon.rotation.y = rotate_toward(_cannon.rotation.y, desired, 4.0 * delta)


func _on_destroyed() -> void:
	_release(false)
	super()


func _line_mesh(material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE
	mesh.material = material
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.top_level = true
	mi.visible = false
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _place_line(mi: MeshInstance3D, from: Vector3, to: Vector3, thickness: float) -> void:
	var d := to - from
	var l := d.length()
	if l < 0.05:
		mi.visible = false
		return
	mi.visible = true
	mi.global_transform = Transform3D(Basis.looking_at(d / l) * Basis.from_scale(Vector3(thickness, thickness, l)), (from + to) * 0.5)

class_name WaterTanker
extends AnimatableBody3D
## The Brass Covenant water tanker you escort to Static Mile. Drives the road
## on its own at a steady speed and waits for the player: if you fall far
## behind or race far ahead, it slows down (and is exposed to the raiders).
## Not an enemy: the auto-gun ignores it and rams don't hurt it.

signal destroyed

const HEIGHT := 1.7
const BASE_SPEED := 19.0
const WAIT_GAP := 45.0        ## Metres between tanker and player before it starts slowing.
const SLOW_SPEED_BEHIND := 7.0
const SLOW_SPEED_AHEAD := 9.0

@export var max_health: float = 300.0

var track: Track
var car: Car
var progress: float = 0.0
var lane: float = 0.0
var active: bool = false
var health: float
var speed: float = BASE_SPEED
var velocity: Vector3 = Vector3.ZERO
## "" while driving normally, "behind" if waiting for a player who fell back,
## "ahead" if the player raced off.
var waiting_for: String = ""

var _alive: bool = true
var _flash: float = 0.0
var _materials: Array[StandardMaterial3D] = []
## Built with EnemyKit: brass-rimmed wheels that spin, dust, steam.
var look := VehicleLook.new(self, _material)


func _ready() -> void:
	health = max_health
	_build()
	Sfx.loop("engine_low", self, -2.0, 0.6)
	if track != null:
		global_transform = track.transform_at(progress, lane, HEIGHT)


func is_alive() -> bool:
	return _alive


func health_fraction() -> float:
	return health / max_health


## World positions where siphon raiders latch on (left / right side).
func side_point(side: float) -> Vector3:
	return global_transform * Vector3(side * 1.9, 0.4, 1.0)


func take_damage(amount: float) -> void:
	if not _alive:
		return
	health = maxf(health - amount, 0.0)
	if amount >= 1.0:
		_flash = 0.06
		Sfx.play("enemy_hit", global_position, 4.0, 0.7)
	if health <= 0.0:
		_alive = false
		_wreck()
		destroyed.emit()


func _physics_process(delta: float) -> void:
	_flash -= delta
	for m in _materials:
		m.emission = Color(0.5, 0.25, 0.1) if _flash > 0.0 else Color.BLACK
	if track == null:
		return
	var old := global_position
	if _alive and active and car != null:
		var gap := progress - track.closest_offset(car.model.global_position)   # > 0: tanker ahead
		var target := BASE_SPEED
		waiting_for = ""
		if gap > WAIT_GAP:
			target = lerpf(BASE_SPEED, SLOW_SPEED_BEHIND, clampf((gap - WAIT_GAP) / 60.0, 0.0, 1.0))
			waiting_for = "behind"
		elif gap < -WAIT_GAP:
			target = lerpf(BASE_SPEED, SLOW_SPEED_AHEAD, clampf((-gap - WAIT_GAP) / 60.0, 0.0, 1.0))
			waiting_for = "ahead"
		speed = move_toward(speed, target, 6.0 * delta)
		progress += speed * delta
	elif not _alive:
		speed = move_toward(speed, 0.0, 8.0 * delta)
		progress += speed * delta
	global_transform = track.transform_at(progress, lane, HEIGHT)
	velocity = (global_position - old) / delta if delta > 0.0 else Vector3.ZERO
	look.animate(delta, velocity, _alive, health_fraction())


func _wreck() -> void:
	Sfx.play("explosion_big", global_position)
	Sfx.stop_loops(self)
	for m in _materials:
		m.albedo_color = m.albedo_color.darkened(0.6)
	var smoke := CPUParticles3D.new()
	smoke.amount = 24
	smoke.lifetime = 2.5
	smoke.direction = Vector3.UP
	smoke.spread = 20.0
	smoke.initial_velocity_min = 2.0
	smoke.initial_velocity_max = 4.0
	smoke.gravity = Vector3(0, 1.0, 0)
	smoke.scale_amount_min = 1.0
	smoke.scale_amount_max = 2.5
	var puff := SphereMesh.new()
	puff.radius = 0.6
	puff.height = 1.2
	puff.radial_segments = 6
	puff.rings = 3
	puff.material = Art.mat(Color(0.15, 0.13, 0.12))
	smoke.mesh = puff
	smoke.position = Vector3(0, 2.0, 0)
	add_child(smoke)


func _material(color: Color, roughness: float = 0.8, metallic: float = 0.0) -> StandardMaterial3D:
	var m := Art.mat(color, roughness, metallic)
	m.emission_enabled = true
	m.emission = Color.BLACK
	_materials.append(m)
	return m


## Brass Covenant tanker: a riveted copper cab with portholes and the guild's
## gauge badge, a big brass water tank with copper rings, a hatch, a catwalk
## and valves, the glass sight-gauge showing the water (the only cool colour
## on it). Clean engineering: no spikes, steam instead of soot.
func _build() -> void:
	var copper := look.mat("copper", Art.COPPER, 0.45, 0.7)
	var brass := look.mat("brass", Art.BRASS, 0.35, 0.85)
	var dark := look.mat("oil", Art.OIL, 0.8, 0.3)
	var iron := look.mat("iron", Color("3d3833"), 0.6, 0.5)
	var green := look.mat("guild", Color("2f5a4a"), 0.7, 0.2)
	var rivet := look.mat("rivet", Art.BRASS.darkened(0.3), 0.5, 0.7)
	var glass := look.glow("window", Color(1.0, 0.8, 0.5), 0.8)
	var water := Art.neon(Color("4fa3c7"), 1.5)
	# Chassis, running boards.
	Art.box(self, Vector3(3.2, 0.5, 8.6), Vector3(0, -0.6, 0.8), dark)
	for x: float in [-1.0, 1.0]:
		Art.box(self, Vector3(0.5, 0.08, 7.4), Vector3(x * 1.65, -0.3, 0.6), iron)
	# Cab: copper with a guild-green band, round portholes, riveted seams.
	Art.box(self, Vector3(3.0, 2.4, 2.6), Vector3(0, 0.5, -4.2), copper)
	Art.box(self, Vector3(3.04, 0.3, 2.64), Vector3(0, -0.4, -4.2), green)
	Art.box(self, Vector3(3.2, 0.25, 2.9), Vector3(0, 1.8, -4.2), brass)                 # roof rim
	Art.box(self, Vector3(2.6, 0.6, 0.12), Vector3(0, 1.0, -5.5), dark)                  # windscreen frame
	for x: float in [-0.65, 0.65]:
		Art.box(self, Vector3(1.0, 0.45, 0.06), Vector3(x, 1.0, -5.57), glass)
	for x: float in [-1.0, 1.0]:
		for z: float in [-4.7, -3.7]:
			var port := Art.cylinder(self, 0.26, 0.08, Vector3(x * 1.51, 1.0, z), glass, 10)
			port.rotation.z = PI / 2.0
			EnemyKit.ring(self, Vector3(x * 1.53, 1.0, z), 0.28, 0.07, Vector3.RIGHT, brass)
		for z: float in [-5.3, -4.6, -3.9, -3.1]:
			Art.box(self, Vector3(0.05, 0.06, 0.06), Vector3(x * 1.52, 0.2, z), rivet)
			Art.box(self, Vector3(0.05, 0.06, 0.06), Vector3(x * 1.52, 1.6, z), rivet)
	# Front: brass grille, round lamps, the guild's gauge badge, a clean bumper.
	Art.box(self, Vector3(2.0, 0.8, 0.1), Vector3(0, -0.05, -5.52), dark)
	for i in 8:
		Art.box(self, Vector3(0.06, 0.75, 0.08), Vector3((float(i) / 7.0 - 0.5) * 1.8, -0.05, -5.58), brass)
	for x: float in [-1.15, 1.15]:
		EnemyKit.headlight(self, self, Vector3(x, 0.2, -5.6), 0.22)
	var badge := Art.cylinder(self, 0.36, 0.08, Vector3(0, 0.6, -5.6), look.mat("badge", Color("e8dcb8"), 0.5), 12)
	badge.rotation.x = PI / 2.0
	EnemyKit.ring(self, Vector3(0, 0.6, -5.64), 0.38, 0.08, Vector3.BACK, brass)
	var needle := Art.box(self, Vector3(0.04, 0.28, 0.02), Vector3(0.05, 0.66, -5.66), look.mat("needle", Art.RUSTBORN_RED, 0.5))
	needle.rotation.z = -0.6
	Art.box(self, Vector3(3.2, 0.35, 0.3), Vector3(0, -0.6, -5.6), brass)
	# Steam stack on the cab, with a brass whistle; a guild pennant.
	Art.cylinder(self, 0.18, 1.2, Vector3(0.7, 2.4, -3.4), copper, 8)
	EnemyKit.ring(self, Vector3(0.7, 3.0, -3.4), 0.2, 0.06, Vector3.UP, brass)
	look.add_exhaust(Vector3(0.7, 3.05, -3.4), Color(0.92, 0.9, 0.86))
	Art.cylinder(self, 0.07, 0.4, Vector3(-0.6, 2.1, -3.6), brass, 6)
	EnemyKit.banner(self, self, Vector3(-1.2, 1.9, -3.2), 1.6, Color("2f5a4a"))
	# The tank: brass, copper rings, rivet rows, domed ends.
	var tank := Art.cylinder(self, 1.6, 7.6, Vector3(0, 1.0, 1.0), brass, 14)
	tank.rotation.x = PI / 2.0
	for z: float in [-1.8, 1.0, 3.8]:
		EnemyKit.ring(self, Vector3(0, 1.0, z), 1.64, 0.25, Vector3.BACK, copper)
	for z: float in [-2.8, 4.8]:
		var dome := Art.lumpy_sphere(self, 1.55, 1.2, Vector3(0, 1.0, z), brass)
		dome.scale = Vector3(1.0, 1.0, 0.5)
	for i in 9:
		var a := -PI * 0.45 + PI * 0.9 * float(i) / 8.0
		for z: float in [-0.4, 2.4]:
			Art.box(self, Vector3(0.07, 0.07, 0.07), Vector3(sin(a) * 1.62, 1.0 + cos(a) * 1.62, z), rivet)
	# Hatch with a valve wheel, a catwalk with rails, a ladder at the back.
	Art.cylinder(self, 0.5, 0.3, Vector3(0, 2.7, 1.0), copper, 12)
	EnemyKit.ring(self, Vector3(0, 2.95, 1.0), 0.3, 0.06, Vector3.UP, brass)
	Art.box(self, Vector3(0.8, 0.08, 6.4), Vector3(0, 2.62, 1.0), iron)
	for x: float in [-0.4, 0.4]:
		EnemyKit.bar(self, Vector3(x, 3.2, -2.0), Vector3(x, 3.2, 4.0), 0.05, brass)
		for z: float in [-2.0, 1.0, 4.0]:
			EnemyKit.bar(self, Vector3(x, 2.62, z), Vector3(x, 3.2, z), 0.05, brass)
	for y: float in [-0.2, 0.3, 0.8, 1.3, 1.8, 2.3]:
		Art.box(self, Vector3(0.7, 0.05, 0.05), Vector3(0.9, y, 5.15), iron)
	for x: float in [0.55, 1.25]:
		EnemyKit.bar(self, Vector3(x, -0.4, 5.15), Vector3(x, 2.6, 5.15), 0.06, iron)
	# Outlet valves at the back, a pressure gauge.
	for x: float in [-0.9, -0.3]:
		var pipe := Art.cylinder(self, 0.14, 0.6, Vector3(x, -0.1, 5.3), copper, 8)
		pipe.rotation.x = PI / 2.0
		EnemyKit.ring(self, Vector3(x, -0.1, 5.62), 0.2, 0.05, Vector3.BACK, look.mat("valve", Art.RUSTBORN_RED.darkened(0.1), 0.6))
	var gauge_dial := Art.cylinder(self, 0.2, 0.06, Vector3(-0.6, 0.6, 5.15), look.mat("badge", Color("e8dcb8"), 0.5), 10)
	gauge_dial.rotation.x = PI / 2.0
	# The sight gauge: water showing through glass in a brass frame.
	var gauge := Art.box(self, Vector3(0.25, 1.6, 0.25), Vector3(1.62, 1.0, 1.0), water)
	gauge.name = "SightGauge"
	for y: float in [0.15, 1.85]:
		Art.box(self, Vector3(0.35, 0.1, 0.35), Vector3(1.62, y, 1.0), brass)
	# Fenders and wheels (brass rims).
	for x: float in [-1.55, 1.55]:
		for z: float in [-4.2, -0.8, 2.0, 4.2]:
			Art.box(self, Vector3(0.7, 0.07, 1.9), Vector3(x, 0.15, z), copper)
			EnemyKit.wheel(self, self, Vector3(x, -0.85, z), 0.85, 0.6, signf(x), Art.BRASS.darkened(0.25))
		EnemyKit.dust(self, self, Vector3(x, -1.6, 5.0), 1.6)
	look.add_damage_smoke(Vector3(0, 1.8, -4.2), 1.6)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.4, 3.6, 11.6)
	shape.shape = box
	shape.position = Vector3(0, 0.6, 0)
	add_child(shape)
	look.merge([gauge])

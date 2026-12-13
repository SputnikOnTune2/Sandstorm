class_name Enemy
extends AnimatableBody3D
## Base for everything the player can shoot or ram: health, hit flash,
## destruction, scrap value. Subclasses build their look in _build() and
## move themselves; they set `velocity` so ramming can use relative speed.

signal destroyed(enemy: Enemy)

@export var max_health: float = 30.0
@export var scrap_value: int = 5
## Multiplier for auto-gun damage (armoured trucks take less, so ramming matters).
@export var gun_damage_factor: float = 1.0
## Relative speed (m/s) a ram needs to count; <= 0 uses the car's default.
@export var ram_threshold: float = -1.0
## Multiplier for ram damage (light bikes take more).
@export var ram_damage_factor: float = 1.0
## Multiplier for special-weapon damage (steam blast, rockets): chrome locks shrug them off.
@export var special_damage_factor: float = 1.0
## Rockets lock onto this before the gun's target (structures such as relay pylons).
@export var rocket_priority: bool = false
## Size of the wreck fireball (1 = bike or buggy); <= 0 picks one from max_health.
@export var explosion_size: float = -1.0
## Enemies with at least this much health get a health bar over them (bikes don't).
const HEALTH_BAR_MIN_HEALTH := 60.0

var health: float
## World-space velocity this frame (m/s), set by subclasses that move.
var velocity: Vector3 = Vector3.ZERO

var _alive: bool = true
var _flash: float = 0.0
var _flashing: bool = false
var _materials: Array[StandardMaterial3D] = []
var _health_bar: HealthBar
## Gun hits land many times a second: sparks at most this often per enemy.
const SPARK_GAP := 0.12
var _spark_cooldown: float = 0.0
## Look (EnemyKit): shared materials by name, spinning wheels, dust, exhaust smoke.
var _kit_mats: Dictionary = {}
var _spin_wheels: Array[Node3D] = []
var _spin_radii: Array[float] = []
var _dust: Array[CPUParticles3D] = []
var _exhausts: Array[CPUParticles3D] = []
var _damage_smoke: CPUParticles3D
## Below this share of health, bigger enemies trail dark smoke.
const SMOKE_BELOW := 0.4


func _ready() -> void:
	add_to_group("enemies")
	health = max_health
	_build()
	if max_health >= HEALTH_BAR_MIN_HEALTH:
		_add_health_bar()


func is_alive() -> bool:
	return _alive


func take_hit(amount: float, _at: Vector3) -> void:
	if not _alive:
		return
	health -= amount
	_flash = 0.05
	if _health_bar:
		_health_bar.set_fill(health / max_health)
	if health <= 0.0:
		health = 0.0
		_alive = false
		if _health_bar:
			_health_bar.gone = true
		Sfx.play("explosion", global_position)
		Sfx.stop_loops(self)
		Fx.explosion(_fx_parent(), global_position, wreck_size())
		destroyed.emit(self)
		_on_destroyed()
	else:
		Sfx.play("enemy_hit", global_position)
		if _spark_cooldown <= 0.0:
			_spark_cooldown = SPARK_GAP
			Fx.sparks(_fx_parent(), _at, clampf(amount / 12.0, 0.5, 1.6))


## How big this one goes up: bikes ~0.7, buggies 1, big trucks and rigs up to 2.6.
func wreck_size() -> float:
	if explosion_size > 0.0:
		return explosion_size
	return clampf(sqrt(max_health / 40.0), 0.6, 2.6)


func _fx_parent() -> Node:
	var scene := get_tree().current_scene
	return scene if scene != null else get_parent()


func _physics_process(delta: float) -> void:
	if _spark_cooldown > 0.0:
		_spark_cooldown -= delta
	if _flash > 0.0:
		_flash -= delta
	_set_flash(_flash > 0.0)
	_animate_look(delta)


## Wheels spin with the speed along the body; dust kicks up when moving.
func _animate_look(delta: float) -> void:
	if _spin_wheels.is_empty() and _dust.is_empty() and _exhausts.is_empty():
		return
	var forward := velocity.dot(-global_transform.basis.z)
	for i in _spin_wheels.size():
		_spin_wheels[i].rotation.x = wrapf(_spin_wheels[i].rotation.x - forward / _spin_radii[i] * delta, -PI, PI)
	var moving := _alive and absf(forward) > 6.0 and visible
	for d in _dust:
		d.emitting = moving
	for x in _exhausts:
		x.emitting = _alive and visible
	if _damage_smoke != null:
		_damage_smoke.emitting = _alive and visible and health < max_health * SMOKE_BELOW


## Fewer draw calls: merge the static parts (meshes directly on the enemy or in
## plain Node3D groups such as a rider or a skull) into one mesh per material,
## and each wheel's parts into one mesh per material on its spinning node.
## Nodes in `keep` (and top-level nodes) stay as they are, e.g. a turret pivot.
## Call at the end of _build.
func merge_look(keep: Array[Node] = []) -> void:
	for w in _spin_wheels:
		_merge_into(w, w.get_children(), [])
	_merge_into(self, get_children(), keep)


func _merge_into(target: Node3D, nodes: Array, keep: Array[Node]) -> void:
	var tools := {}
	var used: Array[Node] = []
	var inv := Transform3D.IDENTITY
	for n in nodes:
		_collect(n, inv, tools, used, keep)
	for mat in tools:
		var st: SurfaceTool = tools[mat]
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.mesh.surface_set_material(0, mat)
		target.add_child(mi)
	for n in used:
		if n.get_parent() != null:
			n.get_parent().remove_child(n)
		n.queue_free()


## Adds `n` (and the meshes in it, if it's a plain group) to `tools`; returns
## true when all of it was taken (so the caller may drop the group).
func _collect(n: Node, parent_xf: Transform3D, tools: Dictionary, used: Array[Node], keep: Array[Node]) -> bool:
	if n in keep or n in _spin_wheels or not (n is Node3D) or (n as Node3D).top_level or not (n as Node3D).visible:
		return false
	var xf := parent_xf * (n as Node3D).transform
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		if mi.mesh == null or mi.get_child_count() > 0:
			return false
		var mat: Material = mi.material_override if mi.material_override != null else mi.mesh.surface_get_material(0)
		if mat == null and mi.mesh is PrimitiveMesh:
			mat = (mi.mesh as PrimitiveMesh).material
		if mat == null or mi.mesh.get_surface_count() != 1:
			return false
		if not tools.has(mat):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			tools[mat] = st
		(tools[mat] as SurfaceTool).append_from(mi.mesh, 0, xf)
		used.append(n)
		return true
	if n.get_class() != "Node3D" or n.get_script() != null:
		return false
	var all := true
	for c in n.get_children():
		if not _collect(c, xf, tools, used, keep):
			all = false
	if all:
		used.append(n)
	return all


## A flashing material shared by every part of this enemy with the same `key`.
func kit_mat(key: String, color: Color, roughness: float = 0.9, metallic: float = 0.0) -> StandardMaterial3D:
	if not _kit_mats.has(key):
		_kit_mats[key] = _material(color, roughness, metallic)
	return _kit_mats[key]


## A glowing material (lamps); it doesn't flash.
func kit_mat_glow(key: String, color: Color, energy: float) -> StandardMaterial3D:
	if not _kit_mats.has(key):
		_kit_mats[key] = Art.neon(color, energy)
	return _kit_mats[key]


func add_wheel(spin: Node3D, radius: float) -> void:
	_spin_wheels.append(spin)
	_spin_radii.append(maxf(radius, 0.05))


func add_dust(d: CPUParticles3D) -> void:
	_dust.append(d)


## Thin grey puffs from an exhaust's mouth (local position).
func add_exhaust(at: Vector3) -> void:
	var p := EnemyKit.particles(Color(0.32, 0.3, 0.29), 0.06, 6, 0.7)
	p.position = at
	p.direction = Vector3(0, 1, 0.5)
	p.spread = 15.0
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 1.6
	p.gravity = Vector3(0, 0.6, 0)
	p.scale_amount_max = 1.8
	add_child(p)
	_exhausts.append(p)


## Dark smoke from `at` once health drops below SMOKE_BELOW.
func add_damage_smoke(at: Vector3, size: float = 1.0) -> void:
	_damage_smoke = EnemyKit.particles(Color(0.14, 0.12, 0.11), 0.2 * size, 14, 1.3)
	_damage_smoke.position = at
	_damage_smoke.direction = Vector3(0, 1, 0.4)
	_damage_smoke.initial_velocity_min = 1.0
	_damage_smoke.initial_velocity_max = 2.5
	_damage_smoke.gravity = Vector3(0, 1.0, 0)
	_damage_smoke.scale_amount_max = 2.4
	add_child(_damage_smoke)


## A health bar just above the enemy's model, as wide as the model (within limits).
func _add_health_bar() -> void:
	var box := AABB()
	var first := true
	for c in get_children():
		if c is MeshInstance3D:
			var b: AABB = (c as MeshInstance3D).transform * (c as MeshInstance3D).get_aabb()
			box = b if first else box.merge(b)
			first = false
	if first:
		box = AABB(Vector3(-1, -1, -1), Vector3(2, 2, 2))
	_health_bar = HealthBar.new()
	add_child(_health_bar)
	_health_bar.setup(clampf(maxf(box.size.x, box.size.z * 0.4), 1.2, 2.6))
	_health_bar.position = Vector3(0, box.end.y + 0.7, box.get_center().z)


## Override: build meshes and collision shapes.
func _build() -> void:
	pass


## Override for custom behaviour. Default: burst into debris and vanish.
func _on_destroyed() -> void:
	spawn_debris(6, 1.0)
	visible = false
	collision_layer = 0


func spawn_debris(count: int, size_scale: float) -> void:
	var scene := get_tree().current_scene
	for i in count:
		var piece := RigidBody3D.new()
		piece.collision_layer = 2   # Debris never blocks the car or the gun.
		piece.collision_mask = 1
		var shape := CollisionShape3D.new()
		var box_shape := BoxShape3D.new()
		box_shape.size = Vector3(0.4, 0.3, 0.5) * size_scale
		shape.shape = box_shape
		piece.add_child(shape)
		var color := Art.RUST if i % 2 == 0 else Art.RUSTBORN_RED
		Art.box(piece, box_shape.size, Vector3.ZERO, Art.mat(color))
		scene.add_child(piece)
		piece.global_position = global_position + Vector3(randf_range(-0.5, 0.5), 0.5 + randf(), randf_range(-0.5, 0.5))
		piece.linear_velocity = velocity * 0.6
		piece.apply_central_impulse(Vector3(randf_range(-4, 4), randf_range(5, 9), randf_range(-4, 4)) * size_scale)
		piece.apply_torque_impulse(Vector3(randf(), randf(), randf()) * 2.0)
		get_tree().create_timer(3.0).timeout.connect(piece.queue_free)


func _set_flash(on: bool) -> void:
	if on == _flashing:
		return
	_flashing = on
	for m in _materials:
		m.emission = Color(0.45, 0.3, 0.15) if on else Color.BLACK


## A material that flashes when this enemy is hit.
func _material(color: Color, roughness: float = 0.9, metallic: float = 0.0) -> StandardMaterial3D:
	var m := Art.mat(color, roughness, metallic)
	m.emission_enabled = true
	m.emission = Color.BLACK
	_materials.append(m)
	return m


func _add_box_collision(size: Vector3, offset: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	shape.shape = box_shape
	shape.position = offset
	add_child(shape)


## Rustborn raider bike: red tank, rust, spikes, a skull on the fork, a rag
## banner on the back. Origin 0.9 m above ground; faces -Z.
func _build_bike_visual() -> void:
	var red := kit_mat("paint", Art.RUSTBORN_RED, 0.75, 0.25)
	var rust := kit_mat("rust", Art.RUST, 0.95)
	var dark := kit_mat("oil", Art.OIL, 0.8, 0.3)
	var copper := kit_mat("copper", Art.COPPER, 0.45, 0.7)
	# Frame and engine.
	var spine := Art.box(self, Vector3(0.14, 0.14, 1.5), Vector3(0, -0.05, 0.05), dark)
	spine.rotation.x = -0.12
	Art.box(self, Vector3(0.42, 0.42, 0.55), Vector3(0, -0.32, 0.05), dark)                      # engine block
	for z: float in [-0.08, 0.18]:
		var cyl := Art.cylinder(self, 0.11, 0.5, Vector3(0, -0.05, z), copper, 6)                  # cylinders
		cyl.rotation.z = PI / 2.0
	Art.box(self, Vector3(0.44, 0.3, 0.62), Vector3(0, 0.12, -0.3), red)                          # tank
	Art.box(self, Vector3(0.3, 0.06, 0.4), Vector3(0, 0.28, -0.28), rust)                          # rust patch
	Art.box(self, Vector3(0.36, 0.12, 0.6), Vector3(0, 0.02, 0.35), kit_mat("leather", Color("3a2a22"), 0.85))  # seat
	# Front fork, bars, lamp, skull.
	for x: float in [-0.13, 0.13]:
		var fork := Art.box(self, Vector3(0.06, 0.95, 0.06), Vector3(x, -0.2, -0.62), copper)
		fork.rotation.x = -0.35
	var bars := Art.box(self, Vector3(0.95, 0.06, 0.06), Vector3(0, 0.3, -0.48), dark)
	bars.rotation.x = 0.2
	for x: float in [-1.0, 1.0]:
		EnemyKit.spike(self, self, Vector3(x * 0.47, 0.3, -0.48), Vector3(x, 0.1, -0.2), 0.22, 0.04)
	EnemyKit.headlight(self, self, Vector3(0, 0.12, -0.78), 0.11)
	EnemyKit.skull(self, self, Vector3(0, -0.12, -0.86), 0.22)
	Art.box(self, Vector3(0.3, 0.06, 0.5), Vector3(0, -0.06, -0.85), red)                          # front fender
	for x: float in [-0.2, 0.2]:
		EnemyKit.spike(self, self, Vector3(x, -0.08, -1.05), Vector3(0, 0.05, -1), 0.55, 0.07)
	# Rear: fender, exhausts, banner.
	Art.box(self, Vector3(0.34, 0.06, 0.6), Vector3(0, 0.0, 0.85), rust)
	for x: float in [-0.24, 0.24]:
		var pipe := Art.cylinder(self, 0.06, 1.0, Vector3(x, -0.32, 0.55), copper, 6)
		pipe.rotation.x = PI / 2.0 - 0.15
		add_exhaust(Vector3(x, -0.25, 1.05))
	EnemyKit.banner(self, self, Vector3(0, 0.02, 1.05), 1.3)
	# Wheels and rider.
	for z: float in [-0.78, 0.78]:
		EnemyKit.wheel(self, self, Vector3(0, -0.5, z), 0.4, 0.24, 1.0)
	EnemyKit.rider(self, self, Vector3(0, 0.1, 0.32), 0.45, true, 0.6)
	EnemyKit.dust(self, self, Vector3(0, -0.85, 0.9), 0.8)
	_add_box_collision(Vector3(1.0, 1.6, 2.0), Vector3(0, 0.2, 0))
	merge_look()

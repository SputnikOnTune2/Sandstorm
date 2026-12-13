class_name VehicleLook
extends RefCounted
## The moving parts of a vehicle's look (built with EnemyKit), for any vehicle
## node: materials shared by name (made by the owner's own factory, so they
## flash with it), wheels that spin with its speed, dust behind the wheels,
## exhaust puffs, smoke when badly damaged, and merge() to cut draw calls.
## Enemy owns one; so does the WaterTanker.

## Below this share of health, the damage smoke starts.
const SMOKE_BELOW := 0.4

var owner: Node3D
var _make_mat: Callable
var _mats: Dictionary = {}
var _wheels: Array[Node3D] = []
var _radii: Array[float] = []
var _dust: Array[CPUParticles3D] = []
var _exhausts: Array[CPUParticles3D] = []
var _damage_smoke: CPUParticles3D


## make_mat(color, roughness, metallic) -> StandardMaterial3D
func _init(vehicle: Node3D, make_mat: Callable) -> void:
	owner = vehicle
	_make_mat = make_mat


## A material shared by every part with the same `key`.
func mat(key: String, color: Color, roughness: float = 0.9, metallic: float = 0.0) -> StandardMaterial3D:
	if not _mats.has(key):
		_mats[key] = _make_mat.call(color, roughness, metallic)
	return _mats[key]


## A glowing material (lamps); it doesn't flash.
func glow(key: String, color: Color, energy: float) -> StandardMaterial3D:
	if not _mats.has(key):
		_mats[key] = Art.neon(color, energy)
	return _mats[key]


func add_wheel(spin: Node3D, radius: float) -> void:
	_wheels.append(spin)
	_radii.append(maxf(radius, 0.05))


func add_dust(d: CPUParticles3D) -> void:
	_dust.append(d)


## Thin puffs from an exhaust's mouth (local position): grey smoke, or white
## steam for the Brass Covenant's boilers.
func add_exhaust(at: Vector3, color: Color = Color(0.32, 0.3, 0.29)) -> void:
	var p := EnemyKit.particles(color, 0.06, 6, 0.7)
	p.position = at
	p.direction = Vector3(0, 1, 0.5)
	p.spread = 15.0
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 1.6
	p.gravity = Vector3(0, 0.6, 0)
	p.scale_amount_max = 1.8
	owner.add_child(p)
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
	owner.add_child(_damage_smoke)


## Every physics frame: wheels spin with the speed along the body, dust when
## moving, exhaust while running, damage smoke below SMOKE_BELOW.
func animate(delta: float, velocity: Vector3, running: bool, health_fraction: float) -> void:
	if _wheels.is_empty() and _dust.is_empty() and _exhausts.is_empty() and _damage_smoke == null:
		return
	var forward := velocity.dot(-owner.global_transform.basis.z)
	for i in _wheels.size():
		_wheels[i].rotation.x = wrapf(_wheels[i].rotation.x - forward / _radii[i] * delta, -PI, PI)
	var moving := running and absf(forward) > 6.0
	for d in _dust:
		d.emitting = moving
	for x in _exhausts:
		x.emitting = running
	if _damage_smoke != null:
		_damage_smoke.emitting = running and health_fraction < SMOKE_BELOW


## Fewer draw calls: merge the static parts (meshes directly on the vehicle or
## in plain Node3D groups such as a rider or a skull) into one mesh per
## material, and each wheel's parts into one mesh per material on its spinning
## node. Nodes in `keep` (and top-level nodes) stay as they are, e.g. a turret
## pivot. Call once the vehicle is built.
func merge(keep: Array[Node] = []) -> void:
	for w in _wheels:
		_merge_into(w, w.get_children(), [])
	_merge_into(owner, owner.get_children(), keep)


func _merge_into(target: Node3D, nodes: Array, keep: Array[Node]) -> void:
	var tools := {}
	var used: Array[Node] = []
	for n in nodes:
		_collect(n, Transform3D.IDENTITY, tools, used, keep)
	for m in tools:
		var st: SurfaceTool = tools[m]
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.mesh.surface_set_material(0, m)
		target.add_child(mi)
	for n in used:
		if n.get_parent() != null:
			n.get_parent().remove_child(n)
		n.queue_free()


## Adds `n` (and the meshes in it, if it's a plain group) to `tools`; returns
## true when all of it was taken (so the caller may drop the group).
func _collect(n: Node, parent_xf: Transform3D, tools: Dictionary, used: Array[Node], keep: Array[Node]) -> bool:
	if not (n is Node3D) or n in keep or n in _wheels or (n as Node3D).top_level or not (n as Node3D).visible:
		return false
	var xf := parent_xf * (n as Node3D).transform
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		if mi.mesh == null or mi.get_child_count() > 0:
			return false
		var m: Material = mi.material_override if mi.material_override != null else mi.mesh.surface_get_material(0)
		if m == null and mi.mesh is PrimitiveMesh:
			m = (mi.mesh as PrimitiveMesh).material
		if m == null or mi.mesh.get_surface_count() != 1:
			return false
		if not tools.has(m):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			tools[m] = st
		(tools[m] as SurfaceTool).append_from(mi.mesh, 0, xf)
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

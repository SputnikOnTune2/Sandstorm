class_name EnemyKit
extends RefCounted
## Parts for the enemy vehicles (docs/art-style.md, "Enemy vehicles"): wheels
## that spin, riders, spikes, skulls, exhausts that smoke, riveted plates and
## rag banners. Everything is a low-poly primitive in the palette. `e` is any
## vehicle with a `look` (VehicleLook): its materials come from the vehicle's
## own factory, so every part darkens with it when it's wrecked.
## Collision shapes stay with each enemy (the look never changes gameplay).

const BONE := Color("d9cfb4")
const RAG := Color("6e1f1a")
const HEADLIGHT := Color(1.0, 0.78, 0.42)


## The vehicle's look (Enemy, WaterTanker: anything with `look`).
static func _l(e) -> VehicleLook:
	return e.look


## A wheel at `pos` (local to `e`), axle along X: tyre, rim, hub and two
## spokes on the outside so the spin shows. `outside` = -1 left, 1 right.
## Enemy spins it from its speed.
static func wheel(e, parent: Node3D, pos: Vector3, radius: float, width: float, outside: float,
		rim_color: Color = Art.RUST) -> Node3D:
	var spin := Node3D.new()
	spin.position = pos
	parent.add_child(spin)
	var tyre := Art.cylinder(spin, radius, width, Vector3.ZERO, _l(e).mat("tyre", Color("231d1a"), 1.0), 10)
	tyre.rotation.z = PI / 2.0
	var rim := Art.cylinder(spin, radius * 0.55, width + 0.04, Vector3.ZERO, _l(e).mat("rim", rim_color, 0.6, 0.5), 8)
	rim.rotation.z = PI / 2.0
	var hub := Art.cylinder(spin, radius * 0.18, width + 0.12, Vector3.ZERO, _l(e).mat("hub", Art.BRASS, 0.4, 0.8), 6)
	hub.rotation.z = PI / 2.0
	for a: float in [0.0, PI / 2.0]:
		var spoke := Art.box(spin, Vector3(0.05, radius * 1.05, radius * 0.16),
			Vector3(outside * (width * 0.5 + 0.03), 0, 0), _l(e).mat("rim_dark", rim_color.darkened(0.35), 0.8))
		spoke.rotation.x = a
	# Knobbly tread: a few lugs round the tyre.
	for i in 6:
		var lug := Art.box(spin, Vector3(width * 1.02, radius * 0.22, radius * 0.18), Vector3.ZERO, _l(e).mat("tyre", Color("231d1a"), 1.0))
		var ang := TAU * float(i) / 6.0
		lug.position = Vector3(0, cos(ang), sin(ang)) * radius * 0.96
		lug.rotation.x = -ang
	_l(e).add_wheel(spin, radius)
	return spin


## A rider or driver from the hips up: leather torso, spiked shoulder pads,
## arms forward to the bars, a helmet with brass goggles and a red mohawk.
## `lean` tips the torso forward (radians). Returns the rider's root.
static func rider(e, parent: Node3D, pos: Vector3, lean: float = 0.3, mohawk: bool = true,
		reach: float = 0.55) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation.x = -lean
	parent.add_child(root)
	var leather := _l(e).mat("leather", Color("3a2a22"), 0.85)
	var skin := _l(e).mat("skin", Color("8a5a3c"), 0.9)
	var metal := _l(e).mat("helmet", Color("4a4440"), 0.5, 0.6)
	Art.box(root, Vector3(0.5, 0.6, 0.32), Vector3(0, 0.3, 0), leather)                 # torso
	Art.box(root, Vector3(0.52, 0.1, 0.34), Vector3(0, 0.05, 0), _l(e).mat("belt", Art.RUST, 0.8))
	for x: float in [-1.0, 1.0]:
		Art.box(root, Vector3(0.22, 0.14, 0.36), Vector3(x * 0.3, 0.6, 0), metal)          # shoulder pad
		var sp := Art.cone(root, 0.05, 0.22, Vector3(x * 0.36, 0.73, 0), _l(e).mat("spike", Color("b8ab95"), 0.4, 0.7))
		sp.rotation.z = -x * 0.4
		var arm := Art.box(root, Vector3(0.13, 0.13, reach), Vector3(x * 0.3, 0.42, -reach * 0.5), leather)
		arm.rotation.x = 0.5
		Art.box(root, Vector3(0.14, 0.12, 0.14), Vector3(x * 0.3, 0.2, -reach * 0.95), skin)  # glove-less hand
	Art.box(root, Vector3(0.24, 0.12, 0.22), Vector3(0, 0.66, 0), skin)                    # neck
	Art.box(root, Vector3(0.36, 0.36, 0.38), Vector3(0, 0.88, -0.02), metal)               # helmet
	Art.box(root, Vector3(0.34, 0.1, 0.06), Vector3(0, 0.88, -0.22), _l(e).mat("goggle", Art.BRASS, 0.35, 0.85))
	for x: float in [-0.08, 0.08]:
		Art.box(root, Vector3(0.1, 0.07, 0.03), Vector3(x, 0.88, -0.26), _l(e).mat("lens", Color(0.95, 0.55, 0.2), 0.2))
	Art.box(root, Vector3(0.3, 0.14, 0.06), Vector3(0, 0.72, -0.2), _l(e).mat("scarf", RAG, 0.95))  # dust scarf
	if mohawk:
		for i in 4:
			var fin := Art.box(root, Vector3(0.05, 0.16 - i * 0.015, 0.1), Vector3(0, 1.12 - i * 0.02, -0.12 + i * 0.1),
				_l(e).mat("mohawk", Art.RUSTBORN_RED.lightened(0.15), 0.8))
			fin.rotation.x = 0.25
	return root


## A spike pointing along `dir` (local), base at `pos`.
static func spike(e, parent: Node3D, pos: Vector3, dir: Vector3, length: float, radius: float) -> MeshInstance3D:
	var s := Art.cone(parent, radius, length, Vector3.ZERO, _l(e).mat("spike", Color("b8ab95"), 0.4, 0.7))
	var d := dir.normalized()
	# Cones point up (+Y): turn +Y onto d.
	var axis := Vector3.UP.cross(d)
	var basis := Basis() if axis.length() < 0.001 else Basis(axis.normalized(), Vector3.UP.angle_to(d))
	if axis.length() < 0.001 and d.y < 0.0:
		basis = Basis(Vector3.RIGHT, PI)
	s.transform = Transform3D(basis, pos + d * length * 0.5)
	return s


## A Rustborn skull trophy facing -Z (forward), `size` ~ its width.
static func skull(e, parent: Node3D, pos: Vector3, size: float = 0.35) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)
	var bone := _l(e).mat("bone", BONE, 0.7)
	var dark := _l(e).mat("socket", Color("120d0b"), 1.0)
	Art.box(root, Vector3(size, size * 0.85, size * 0.9), Vector3(0, size * 0.1, 0), bone)
	Art.box(root, Vector3(size * 0.7, size * 0.3, size * 0.7), Vector3(0, -size * 0.38, -size * 0.08), bone)  # jaw
	for x: float in [-1.0, 1.0]:
		Art.box(root, Vector3(size * 0.26, size * 0.24, 0.04), Vector3(x * size * 0.2, size * 0.15, -size * 0.46), dark)
	Art.box(root, Vector3(size * 0.12, size * 0.14, 0.04), Vector3(0, -size * 0.06, -size * 0.46), dark)
	for x: float in [-1.5, -0.5, 0.5, 1.5]:
		Art.box(root, Vector3(size * 0.08, size * 0.1, 0.04), Vector3(x * size * 0.12, -size * 0.32, -size * 0.44), dark)
	return root


## An exhaust pipe rising from `pos`, `height` tall, with a smoke trail.
static func exhaust(e, parent: Node3D, pos: Vector3, height: float, radius: float = 0.08, tilt: float = 0.25) -> void:
	var pipe := Art.cylinder(parent, radius, height, pos + Vector3(0, height * 0.5, 0), _l(e).mat("pipe", Art.COPPER.darkened(0.25), 0.5, 0.7), 6)
	pipe.rotation.x = tilt
	var top := pos + Vector3(0, height * cos(tilt), height * sin(tilt))
	Art.cylinder(parent, radius * 1.35, 0.1, top, _l(e).mat("soot", Color("1a1513"), 1.0), 6)
	_l(e).add_exhaust(top + Vector3(0, 0.05, 0))


## A headlamp facing forward (-Z): brass shell, warm glowing glass.
static func headlight(e, parent: Node3D, pos: Vector3, radius: float = 0.14) -> void:
	var shell := Art.cylinder(parent, radius * 1.2, 0.16, pos, _l(e).mat("lamp_shell", Art.BRASS.darkened(0.2), 0.4, 0.8), 8)
	shell.rotation.x = PI / 2.0
	var glass := Art.cylinder(parent, radius, 0.04, pos + Vector3(0, 0, -0.08), _l(e).glow("lamp", HEADLIGHT, 2.2), 8)
	glass.rotation.x = PI / 2.0


## A riveted patch plate on a surface; `size` is the plate, rivets go along its long edges.
static func plate(e, parent: Node3D, pos: Vector3, size: Vector3, color: Color = Art.RUST.darkened(0.15)) -> void:
	Art.box(parent, size, pos, _l(e).mat("plate_%s" % color.to_html(false), color, 0.85, 0.2))
	var rivet := _l(e).mat("rivet", Art.BRASS.darkened(0.3), 0.5, 0.7)
	var long_x := size.x >= size.z
	var span := size.x if long_x else size.z
	var count := clampi(int(span / 0.3), 2, 8)
	for i in count:
		var t := (float(i) + 0.5) / float(count) - 0.5
		for side: float in [-1.0, 1.0]:
			var off := Vector3(t * size.x * 0.9, size.y * 0.5, side * size.z * 0.38) if long_x \
				else Vector3(side * size.x * 0.38, size.y * 0.5, t * size.z * 0.9)
			Art.box(parent, Vector3(0.05, 0.03, 0.05), pos + off, rivet)


## A rag banner on a pole, rising from `pos`; the rag hangs off the back.
static func banner(e, parent: Node3D, pos: Vector3, height: float, color: Color = RAG) -> void:
	Art.cylinder(parent, 0.03, height, pos + Vector3(0, height * 0.5, 0), _l(e).mat("pole", Color("2b2420"), 0.8), 5)
	var flag := clampf(height * 0.45, 0.6, 1.4)
	var rag := Art.box(parent, Vector3(0.03, height * 0.32, flag), pos + Vector3(0, height * 0.8, flag * 0.53), _l(e).mat("rag_%s" % color.to_html(false), color, 0.95))
	rag.rotation.x = 0.12
	# A torn tail.
	Art.box(parent, Vector3(0.03, height * 0.12, flag * 0.5), pos + Vector3(0, height * 0.62, flag * 0.83), _l(e).mat("rag_%s" % color.to_html(false), color, 0.95))
	Art.cone(parent, 0.05, 0.18, pos + Vector3(0, height + 0.09, 0), _l(e).mat("spike", Color("b8ab95"), 0.4, 0.7))


## A dust trail behind a wheel (world space); Enemy turns it on at speed.
static func dust(e, parent: Node3D, pos: Vector3, scale: float = 1.0) -> void:
	var d := particles(Art.SAND.lightened(0.1), 0.16 * scale, 14, 0.6)
	d.position = pos
	d.direction = Vector3(0, 0.6, 1)
	d.spread = 30.0
	d.initial_velocity_min = 1.0
	d.initial_velocity_max = 3.0
	d.gravity = Vector3(0, 0.6, 0)
	d.scale_amount_max = 1.6
	parent.add_child(d)
	_l(e).add_dust(d)


static func particles(color: Color, size: float, amount: int, lifetime: float, material: Material = null) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = lifetime
	p.local_coords = false
	p.emitting = false
	var mesh := SphereMesh.new()
	mesh.radius = size
	mesh.height = size * 2.0
	mesh.radial_segments = 6
	mesh.rings = 3
	mesh.material = material if material != null else Art.mat(color, 1.0)
	p.mesh = mesh
	p.scale_amount_min = 1.0
	var fade := Curve.new()
	fade.add_point(Vector2(0, 0.6))
	fade.add_point(Vector2(0.3, 1.0))
	fade.add_point(Vector2(1, 0.0))
	p.scale_amount_curve = fade
	return p


## A square bar from `a` to `b` (roll cages, braces, rails).
static func bar(parent: Node3D, a: Vector3, b: Vector3, thickness: float, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	var d := b - a
	mesh.size = Vector3(thickness, thickness, d.length())
	mesh.material = material
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var up := Vector3.UP if absf(d.normalized().dot(Vector3.UP)) < 0.95 else Vector3.FORWARD
	mi.transform = Transform3D(Basis.looking_at(d.normalized(), up), (a + b) * 0.5)
	parent.add_child(mi)
	return mi


## A ring (strap, hose coil, flange) around `axis` at `pos`.
static func ring(parent: Node3D, pos: Vector3, radius: float, thickness: float, axis: Vector3, material: Material) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - thickness * 0.5
	mesh.outer_radius = radius + thickness * 0.5
	mesh.rings = 12
	mesh.ring_segments = 4
	mesh.material = material
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	var n := axis.normalized()
	var ax := Vector3.UP.cross(n)
	if ax.length() > 0.001:
		mi.basis = Basis(ax.normalized(), Vector3.UP.angle_to(n))
	parent.add_child(mi)
	return mi


## A smooth ellipsoid (drone hulls): `radius` across, `height` tall.
static func ball(parent: Node3D, radius: float, height: float, pos: Vector3, material: Material, segments: int = 12) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = maxi(segments / 2, 4)
	mesh.material = material
	return Art._add(parent, mesh, pos)


## A ducted rotor for the Ghost Drones: a ring duct on struts round a motor
## hub, and a two-blade prop. Returns the prop's node (spin it about Y; keep
## it out of VehicleLook.merge).
static func rotor(e, parent: Node3D, pos: Vector3, radius: float, shell: Material, dark: Material) -> Node3D:
	EnemyKit.ring(parent, pos, radius, radius * 0.16, Vector3.UP, shell)
	EnemyKit.ring(parent, pos + Vector3(0, radius * 0.06, 0), radius * 0.93, radius * 0.06, Vector3.UP, dark)
	Art.cylinder(parent, radius * 0.16, radius * 0.3, pos, dark, 8)                          # motor
	for a: float in [0.0, PI * 0.5]:
		var strut := Art.box(parent, Vector3(radius * 2.0, radius * 0.05, radius * 0.07), pos + Vector3(0, -radius * 0.06, 0), dark)
		strut.rotation.y = a + PI * 0.25
	var prop := Node3D.new()
	prop.position = pos + Vector3(0, radius * 0.12, 0)
	parent.add_child(prop)
	Art.box(prop, Vector3(radius * 1.75, radius * 0.03, radius * 0.16), Vector3.ZERO, _l(e).mat("prop", Color("2a2826"), 0.6))
	return prop


## The one glowing eye in a dark housing, facing -Z: bezel, lens, pupil.
static func eye(e, parent: Node3D, pos: Vector3, size: float, glow: Material) -> void:
	var housing := Art.cylinder(parent, size * 1.25, size * 0.7, pos, _l(e).mat("eye_housing", Color("1e1d1c"), 0.4, 0.5), 12)
	housing.rotation.x = PI / 2.0
	EnemyKit.ring(parent, pos + Vector3(0, 0, -size * 0.36), size * 1.2, size * 0.16, Vector3.BACK, _l(e).mat("bezel", Color("6a6560"), 0.4, 0.7))
	var lens := EnemyKit.ball(parent, size, size * 0.9, pos + Vector3(0, 0, -size * 0.3), glow, 10)
	lens.scale = Vector3(1, 1, 0.6)
	EnemyKit.ball(parent, size * 0.4, size * 0.4, pos + Vector3(0, 0, -size * 0.75), _l(e).glow("pupil", Color(1.0, 0.85, 0.7), 6.0), 8)


## A cone from `base` to `point` (stings, horns).
static func cone_to(parent: Node3D, base: Vector3, point: Vector3, radius: float, material: Material) -> MeshInstance3D:
	var d := point - base
	var c := Art.cone(parent, radius, d.length(), Vector3.ZERO, material)
	var n := d.normalized()
	var axis := Vector3.UP.cross(n)
	var basis := Basis() if axis.length() < 0.001 else Basis(axis.normalized(), Vector3.UP.angle_to(n))
	c.transform = Transform3D(basis, (base + point) * 0.5)
	return c

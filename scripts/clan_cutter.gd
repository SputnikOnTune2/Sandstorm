class_name ClanCutter
extends SiphonRaider
## A Rustcradle clan cutter on Chrome Scar's way back (docs/zone2.md): drives
## like a siphon raider, but instead of a hose it clamps a cutting torch to the
## Remnant hauler's hull and burns through it. Orange clan paint, a gas bottle
## and a torch arm. A hard hit (a ram or the steam blast) knocks it off.


func _build() -> void:
	ram_threshold = 3.0
	ram_damage_factor = 2.0
	var paint := kit_mat("paint", Color("c9782a"), 0.75, 0.25)
	build_chassis(paint)
	var rust := kit_mat("rust", Art.RUST, 0.95)
	var brass := kit_mat("brass", Art.BRASS, 0.35, 0.85)
	var bottle := kit_mat("bottle", Color("5a6a5a"), 0.6, 0.3)
	# Gas bottles in the bed, strapped, with brass valves.
	for x: float in [-0.4, 0.0, 0.4]:
		Art.cylinder(self, 0.2, 1.1, Vector3(x, 0.6, 1.05), bottle, 8)
		Art.cylinder(self, 0.06, 0.15, Vector3(x, 1.22, 1.05), brass, 6)
		Art.box(self, Vector3(0.18, 0.04, 0.04), Vector3(x, 1.3, 1.05), brass)
	EnemyKit.ring(self, Vector3(0, 0.6, 1.05), 0.68, 0.05, Vector3.UP, rust)
	# The torch arm over the cab, nozzle glowing.
	var arm := kit_mat("arm", Color("3a3330"), 0.6, 0.5)
	EnemyKit.bar(self, Vector3(0.0, 1.25, 0.6), Vector3(0.0, 1.45, -0.2), 0.12, arm)
	EnemyKit.bar(self, Vector3(0.0, 1.45, -0.2), Vector3(0.9, 1.05, -0.4), 0.1, arm)
	var nozzle := Art.cone(self, 0.09, 0.35, Vector3(1.05, 0.98, -0.42), brass)
	nozzle.rotation.z = -PI / 2.0
	Art.box(self, Vector3(0.18, 0.18, 0.18), Vector3(1.25, 0.98, -0.42), kit_mat_glow("torch", Color(1.0, 0.55, 0.15), 3.0))
	var sparks := EnemyKit.particles(Color(1.0, 0.6, 0.2), 0.03, 10, 0.35, Art.neon(Color(1.0, 0.6, 0.2), 4.0))
	sparks.position = Vector3(1.25, 0.98, -0.42)
	sparks.direction = Vector3(1, 0.2, 0)
	sparks.spread = 50.0
	sparks.initial_velocity_min = 2.0
	sparks.initial_velocity_max = 4.0
	sparks.gravity = Vector3(0, -9.0, 0)
	sparks.emitting = true
	add_child(sparks)
	# A welding mask over the driver's helmet, a clan banner.
	Art.box(self, Vector3(0.4, 0.3, 0.06), Vector3(0, 1.05, -0.72), kit_mat("mask", Color("2e3a30"), 0.6, 0.4))
	EnemyKit.banner(self, self, Vector3(-0.65, 0.3, 1.65), 1.2, Color("c9782a").darkened(0.45))
	_add_box_collision(Vector3(2.0, 1.4, 3.6), Vector3(0, 0.1, 0))
	# The torch cable (SiphonRaider draws it while latched), glowing hot.
	_hose = MeshInstance3D.new()
	var hose_mesh := BoxMesh.new()
	hose_mesh.size = Vector3.ONE
	hose_mesh.material = Art.neon(Color(1.0, 0.55, 0.15), 3.0)
	_hose.mesh = hose_mesh
	_hose.top_level = true
	_hose.visible = false
	add_child(_hose)
	merge_look()
	if track != null:
		global_transform = track.transform_at(progress, lane, HEIGHT)

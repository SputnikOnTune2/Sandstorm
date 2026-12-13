class_name ClanBuggy
extends RaiderBike
## A Rustcradle clan buggy on the Slag Run (zone 2): rides like a raider bike
## (flanks you and swipes), but it's a heavier open buggy with a roll cage, and
## its swipe is meant to shove you into the slag. Orange clan paint, not Hinge's red.


func _build() -> void:
	var paint := kit_mat("paint", Color("c9782a"), 0.75, 0.25)
	var rust := kit_mat("rust", Art.RUST, 0.95)
	var dark := kit_mat("oil", Art.OIL, 0.8, 0.3)
	var copper := kit_mat("copper", Art.COPPER, 0.45, 0.7)
	# Tub, sloped bonnet, grille.
	Art.box(self, Vector3(1.7, 0.2, 3.0), Vector3(0, -0.42, 0.05), dark)                   # floor pan
	Art.box(self, Vector3(1.6, 0.5, 1.9), Vector3(0, -0.1, 0.35), paint)                    # tub
	Art.box(self, Vector3(1.62, 0.08, 0.5), Vector3(0, 0.19, 0.9), rust)                    # rust streak
	var bonnet := Art.box(self, Vector3(1.4, 0.35, 1.05), Vector3(0, -0.02, -1.05), paint)
	bonnet.rotation.x = 0.14
	Art.box(self, Vector3(0.9, 0.08, 0.6), Vector3(0, 0.2, -1.0), rust)                      # bonnet patch
	Art.box(self, Vector3(1.1, 0.34, 0.08), Vector3(0, -0.12, -1.58), dark)                  # grille
	for x: float in [-0.4, -0.2, 0.0, 0.2, 0.4]:
		Art.box(self, Vector3(0.05, 0.3, 0.06), Vector3(x, -0.12, -1.63), copper)
	for x: float in [-0.55, 0.55]:
		EnemyKit.headlight(self, self, Vector3(x, 0.12, -1.55), 0.12)
	# Spiked push bar with a skull.
	Art.box(self, Vector3(1.95, 0.3, 0.22), Vector3(0, -0.28, -1.78), rust)
	for x: float in [-0.85, -0.3, 0.3, 0.85]:
		EnemyKit.spike(self, self, Vector3(x, -0.28, -1.88), Vector3(0, 0.1, -1), 0.5, 0.09)
	EnemyKit.skull(self, self, Vector3(0, 0.0, -1.85), 0.3)
	# Fenders.
	for x: float in [-1.0, 1.0]:
		Art.box(self, Vector3(0.45, 0.06, 0.95), Vector3(x, 0.05, -1.0), rust)
		Art.box(self, Vector3(0.55, 0.06, 1.1), Vector3(x, 0.15, 1.0), paint)
		Art.box(self, Vector3(0.05, 0.36, 1.3), Vector3(x * 0.82, -0.1, 0.2), kit_mat("plate", Art.RUST.darkened(0.15), 0.85, 0.2))
	# Driver, wheel and roll cage.
	EnemyKit.rider(self, self, Vector3(0, -0.15, 0.25), 0.12, true, 0.45)
	var wheel_rim := Art.cylinder(self, 0.18, 0.04, Vector3(0, 0.3, -0.25), dark, 8)
	wheel_rim.rotation.x = 1.1
	var cage := kit_mat("cage", Color("3a3330"), 0.6, 0.5)
	var corners := [Vector3(-0.75, 0.15, -0.35), Vector3(0.75, 0.15, -0.35), Vector3(-0.75, 0.15, 0.85), Vector3(0.75, 0.15, 0.85)]
	var tops := [Vector3(-0.65, 1.25, -0.15), Vector3(0.65, 1.25, -0.15), Vector3(-0.65, 1.25, 0.75), Vector3(0.65, 1.25, 0.75)]
	for i in 4:
		EnemyKit.bar(self, corners[i], tops[i], 0.08, cage)
	EnemyKit.bar(self, tops[0], tops[1], 0.08, cage)
	EnemyKit.bar(self, tops[2], tops[3], 0.08, cage)
	EnemyKit.bar(self, tops[0], tops[2], 0.08, cage)
	EnemyKit.bar(self, tops[1], tops[3], 0.08, cage)
	EnemyKit.bar(self, corners[2], tops[3], 0.07, cage)                                    # rear brace
	# Engine out the back, stacks, spare tyre, clan banner.
	Art.box(self, Vector3(1.0, 0.55, 0.6), Vector3(0, 0.1, 1.35), dark)
	for x: float in [-0.25, 0.25]:
		var c := Art.cylinder(self, 0.13, 0.3, Vector3(x, 0.45, 1.35), copper, 6)
		c.rotation.x = 0.3
	for x: float in [-0.45, 0.45]:
		EnemyKit.exhaust(self, self, Vector3(x, 0.2, 1.6), 0.95, 0.08, 0.3)
	var spare := Art.cylinder(self, 0.38, 0.22, Vector3(0, 0.0, 1.78), kit_mat("tyre", Color("231d1a"), 1.0), 10)
	spare.rotation.x = PI / 2.0
	EnemyKit.banner(self, self, Vector3(0.65, 1.25, 0.75), 1.1, Color("c9782a").darkened(0.45))
	# Wheels: fat at the back.
	for x: float in [-1.0, 1.0]:
		EnemyKit.wheel(self, self, Vector3(x, -0.45, -1.0), 0.45, 0.34, x)
		EnemyKit.wheel(self, self, Vector3(x * 1.02, -0.35, 1.0), 0.55, 0.44, x)
		EnemyKit.dust(self, self, Vector3(x, -0.85, 1.4))
	add_damage_smoke(Vector3(0, 0.5, 1.3))
	_add_box_collision(Vector3(2.0, 1.4, 3.2), Vector3(0, 0.2, 0))
	merge_look()
	Sfx.loop("engine_high", self, -6.0, 1.1)
	ram_threshold = 4.0
	ram_damage_factor = 2.0
	if track != null:
		global_transform = track.transform_at(progress, lane, HEIGHT)

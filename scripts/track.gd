class_name Track
extends Node3D
## A racing track built from a list of points: a smooth curve, a road surface
## and walls on both sides. Each section (canyon, riverbed, highway…) has its
## own wall height and colours. Walls are left out inside shortcut zones.
## The walls are invisible collision boxes; what you see is WallDressing:
## buildings where the wall is tall, ruins where it is low.
## Everything that drives along the track (convoy, bikes) uses
## progress (metres along the track) + lane (metres right of the centre line).

const WIDTH := 24.0
const WALL_STEP := 12.0
const WALL_THICKNESS := 1.6
const ROAD_STEP := 4.0
## A section with its own "width" flares out to it (or narrows) over this many metres.
const WIDTH_TAPER := 50.0
## Collision walls are at least this tall, even where the visible wall is low,
## so the car can't be knocked over a barrier.
const MIN_COLLISION_HEIGHT := 8.0
const ROAD_SHADER := preload("res://shaders/road.gdshader")
## Road surfaces (shaders/road.gdshader), by index.
const SURFACES := ["asphalt", "dirt", "salt", "glass", "slag", "mud"]

var curve: Curve3D
var length: float = 0.0
## {name, start, end, wall_height, wall_color, road_color, stripes, width, surface, drift}
var sections: Array[Dictionary] = []
## {center: Vector3, radius: float}
var shortcut_zones: Array[Dictionary] = []

var _rng := RandomNumberGenerator.new()


## points: centre line (y = 0). section_defs: dictionaries with "name",
## "until" (index of the point where the section ends), "wall_height",
## "wall_color", "road_color" and optional "stripes", "width" (default WIDTH),
## "surface" (see SURFACES; default from surface_of) and "drift" (sand blown in, default 1).
func setup(points: PackedVector3Array, section_defs: Array[Dictionary], zones: Array[Dictionary]) -> void:
	_rng.seed = 11
	curve = Curve3D.new()
	curve.bake_interval = 2.0
	var n := points.size()
	for i in n:
		var prev := points[maxi(i - 1, 0)]
		var next := points[mini(i + 1, n - 1)]
		var handle := (next - prev) / 6.0   # Catmull-Rom style smooth corners
		curve.add_point(points[i], -handle, handle)
	length = curve.get_baked_length()

	shortcut_zones = zones
	var start := 0.0
	for def in section_defs:
		var section := def.duplicate()
		var until: int = def["until"]
		var end := length if until >= n - 1 else curve.get_closest_offset(points[until])
		section["start"] = start
		section["end"] = end
		sections.append(section)
		start = end

	_build_road()
	_build_walls()


func point_at(progress: float) -> Vector3:
	return curve.sample_baked(clampf(progress, 0.0, length))


func forward_at(progress: float) -> Vector3:
	var a := point_at(progress - 2.0)
	var b := point_at(progress + 2.0)
	var d := b - a
	d.y = 0.0
	return d.normalized() if d.length() > 0.001 else Vector3.FORWARD


func right_at(progress: float) -> Vector3:
	return forward_at(progress).cross(Vector3.UP).normalized()


## Position `lane` metres right of the centre line, `height` above the road, facing along the track.
func transform_at(progress: float, lane: float, height: float) -> Transform3D:
	var origin := point_at(progress) + right_at(progress) * lane + Vector3.UP * height
	return Transform3D(Basis.looking_at(forward_at(progress)), origin)


func closest_offset(pos: Vector3) -> float:
	return curve.get_closest_offset(Vector3(pos.x, 0.0, pos.z))


func lane_of(pos: Vector3, progress: float) -> float:
	return (pos - point_at(progress)).dot(right_at(progress))


## Road width at this point: the section's "width" (default WIDTH), blended
## from the previous section's over the first WIDTH_TAPER metres.
func width_at(progress: float) -> float:
	for i in sections.size():
		var section: Dictionary = sections[i]
		if progress < float(section["end"]) or i == sections.size() - 1:
			var w := float(section.get("width", WIDTH))
			if i == 0:
				return w
			var w0 := float(sections[i - 1].get("width", WIDTH))
			var t := clampf((progress - float(section["start"])) / WIDTH_TAPER, 0.0, 1.0)
			return lerpf(w0, w, t)
	return WIDTH


func section_at(progress: float) -> Dictionary:
	for section in sections:
		if progress < float(section["end"]):
			return section
	return sections[sections.size() - 1]


## A point beside the track, outside the walls (side: -1 left, 1 right).
func beside(progress: float, side: float, extra: float) -> Vector3:
	return point_at(progress) + right_at(progress) * side * (width_at(progress) * 0.5 + WALL_THICKNESS + extra)


func in_shortcut(pos: Vector3) -> bool:
	for zone in shortcut_zones:
		var center: Vector3 = zone["center"]
		var radius: float = zone["radius"]
		if Vector2(pos.x - center.x, pos.z - center.z).length() < radius:
			return true
	return false


## The section's surface: its "surface", else asphalt for a striped highway and packed dirt otherwise.
static func surface_of(section: Dictionary) -> String:
	if section.has("surface"):
		return section["surface"]
	return "asphalt" if section.get("stripes", false) else "dirt"


func _build_road() -> void:
	for section in sections:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_normal(Vector3.UP)
		var s: float = section["start"]
		var end: float = section["end"]
		while s < end:
			var sn := minf(s + ROAD_STEP, end)
			var h0 := width_at(s) * 0.5
			var h1 := width_at(sn) * 0.5
			var l0 := point_at(s) - right_at(s) * h0 + Vector3.UP * 0.03
			var r0 := point_at(s) + right_at(s) * h0 + Vector3.UP * 0.03
			var l1 := point_at(sn) - right_at(sn) * h1 + Vector3.UP * 0.03
			var r1 := point_at(sn) + right_at(sn) * h1 + Vector3.UP * 0.03
			# UV: metres right of the centre line, metres along. UV2.x: half width.
			var verts := [[l0, Vector2(-h0, s), h0], [r0, Vector2(h0, s), h0], [l1, Vector2(-h1, sn), h1],
				[r0, Vector2(h0, s), h0], [r1, Vector2(h1, sn), h1], [l1, Vector2(-h1, sn), h1]]
			for v in verts:
				st.set_uv(v[1])
				st.set_uv2(Vector2(v[2], 0.0))
				st.add_vertex(v[0])
			s = sn
		var material := ShaderMaterial.new()
		material.shader = ROAD_SHADER
		material.set_shader_parameter("base_color", section["road_color"])
		material.set_shader_parameter("surface", maxi(SURFACES.find(surface_of(section)), 0))
		material.set_shader_parameter("drift", float(section.get("drift", 1.0)))
		var road := MeshInstance3D.new()
		road.name = "Road_%s" % section["name"]
		road.mesh = st.commit()
		road.material_override = material
		add_child(road)
		if section.get("stripes", false):
			_build_stripes(section)


## Faded centre-line dashes (highway).
func _build_stripes(section: Dictionary) -> void:
	var transforms: Array[Transform3D] = []
	var s: float = float(section["start"]) + 5.0
	while s < float(section["end"]):
		var basis := Basis.looking_at(forward_at(s)) * Basis.from_scale(Vector3(0.35, 0.04, 4.0))
		transforms.append(Transform3D(basis, point_at(s) + Vector3.UP * 0.05))
		s += 14.0
	add_child(_multimesh(transforms, Art.mat(Color("cfc4a8"), 1.0), []))


func _build_walls() -> void:
	var body := StaticBody3D.new()
	body.name = "Walls"
	add_child(body)
	var dressing := WallDressing.new(_rng)
	for section in sections:
		var height: float = section["wall_height"]
		var color: Color = section["wall_color"]
		var s: float = section["start"]
		var end: float = section["end"]
		while s < end:
			var sn := minf(s + WALL_STEP, end)
			if sn - s > 1.0:
				for side: float in [-1.0, 1.0]:
					var a := point_at(s) + right_at(s) * side * (width_at(s) * 0.5 + WALL_THICKNESS * 0.5)
					var b := point_at(sn) + right_at(sn) * side * (width_at(sn) * 0.5 + WALL_THICKNESS * 0.5)
					var mid := (a + b) * 0.5
					if in_shortcut(mid):
						continue
					var h := height * _rng.randf_range(0.75, 1.25)
					var seg_len := a.distance_to(b) + 1.0   # overlap hides gaps on curves
					var basis := Basis.looking_at((b - a).normalized())
					var collision_h := maxf(h, MIN_COLLISION_HEIGHT)
					var shape := CollisionShape3D.new()
					var box := BoxShape3D.new()
					box.size = Vector3(WALL_THICKNESS, collision_h, seg_len)
					shape.shape = box
					shape.transform = Transform3D(basis, mid + Vector3.UP * collision_h * 0.5)
					body.add_child(shape)
					# What you see: buildings or ruins standing on the road edge.
					var edge_a := point_at(s) + right_at(s) * side * width_at(s) * 0.5
					var edge_b := point_at(sn) + right_at(sn) * side * width_at(sn) * 0.5
					var out := right_at((s + sn) * 0.5) * side
					out.y = 0.0
					dressing.add_segment(edge_a, edge_b, out.normalized(), h, color)
			s = sn
		for node in dressing.build(section["name"]):
			add_child(node)

	# Cap behind the start line.
	var first: Dictionary = sections[0]
	var cap_h: float = first["wall_height"]
	var cap_center := point_at(0.0) - forward_at(0.0) * 4.0 + Vector3.UP * cap_h * 0.5
	var cap_basis := Basis.looking_at(forward_at(0.0))
	var cap_size := Vector3(WIDTH + WALL_THICKNESS * 2.0, cap_h, WALL_THICKNESS)
	var cap_shape := CollisionShape3D.new()
	var cap_box := BoxShape3D.new()
	cap_box.size = cap_size
	cap_shape.shape = cap_box
	cap_shape.transform = Transform3D(cap_basis, cap_center)
	body.add_child(cap_shape)
	var cap_mesh := Art.box(self, cap_size, Vector3.ZERO, Art.mat(first["wall_color"], 1.0))
	cap_mesh.transform = Transform3D(cap_basis, cap_center)


func _multimesh(transforms: Array[Transform3D], material: Material, colors: Array[Color]) -> MultiMeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE
	mesh.material = material
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not colors.is_empty()
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
		if mm.use_colors:
			mm.set_instance_color(i, colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	return mmi

class_name CarWeapons
extends Node3D
## Auto-aim main gun (fires at the nearest enemy ahead, no aiming needed)
## and the one-button special weapon: a steam blast with a cooldown.

signal special_used(cooldown: float)

@export_group("Auto-gun")
@export var gun_range: float = 60.0
@export var gun_cone_deg: float = 35.0   ## Half-angle of the "ahead" cone.
@export var fire_interval: float = 0.12
@export var gun_damage: float = 3.0

@export_group("Special weapon")
## "steam" (steam blast around the car) or "rockets" (rocket launcher). One or the other.
@export_enum("steam", "rockets") var special_kind: String = "steam"
@export var special_cooldown: float = 5.0

@export_group("Steam blast")
@export var special_radius: float = 14.0
@export var special_damage: float = 35.0

@export_group("Rocket launcher")
@export var rocket_damage: float = 60.0
@export var rocket_splash_damage: float = 30.0
@export var rocket_splash_radius: float = 5.0

var car: Car
var current_target: Enemy = null
var special_remaining: float = 0.0

var _fire_timer: float = 0.0

## The beam: a hot core and a soft glow from the muzzle to what the gun is
## hitting. It stays on while the gun fires and pulses with every shot.
const BEAM_HOLD := 1.6          ## Stays up this many fire intervals after a shot.
const BEAM_COLOR := Color(1.0, 0.72, 0.4)
var _beam_core: MeshInstance3D
var _beam_glow: MeshInstance3D
var _core_mat: StandardMaterial3D
var _glow_mat: StandardMaterial3D
var _beam_time: float = 0.0     # > 0: the beam is up
var _beam_pulse: float = 0.0    # 1 at a shot, fading
var _beam_end: Vector3          # where the last shot stopped (a wall, another enemy)
var _beam_on_target: bool = false
var _beam_target: Enemy


func _ready() -> void:
	_core_mat = StandardMaterial3D.new()
	_core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_core_mat.albedo_color = Color(1.0, 0.93, 0.8)
	_glow_mat = StandardMaterial3D.new()
	_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glow_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_glow_mat.albedo_color = Color(BEAM_COLOR.r, BEAM_COLOR.g, BEAM_COLOR.b, 0.5)
	_beam_core = _beam_part(_core_mat)
	_beam_glow = _beam_part(_glow_mat)


func _beam_part(material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE
	mesh.material = material
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.top_level = true
	part.visible = false
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	return part


## The beam follows the muzzle and the target every frame (not just at shots).
func _process(delta: float) -> void:
	_beam_time -= delta
	_beam_pulse = maxf(_beam_pulse - delta * 9.0, 0.0)
	var on := _beam_time > 0.0 and car != null and not car.is_wrecked
	if on and _beam_on_target:
		on = is_instance_valid(_beam_target) and _beam_target.is_alive()
	_beam_core.visible = on
	_beam_glow.visible = on
	if not on:
		return
	var from := car.muzzle.global_position
	var to := _beam_target.global_position + Vector3.UP * 0.3 if _beam_on_target else _beam_end
	var length := from.distance_to(to)
	if length < 0.2:
		_beam_core.visible = false
		_beam_glow.visible = false
		return
	var xf := Transform3D.IDENTITY.looking_at(to - from, Vector3.UP)
	xf.origin = (from + to) * 0.5
	var core := 0.045 + 0.035 * _beam_pulse
	var glow := 0.22 + 0.16 * _beam_pulse
	_beam_core.global_transform = xf.scaled_local(Vector3(core, core, length))
	_beam_glow.global_transform = xf.scaled_local(Vector3(glow, glow, length))
	_glow_mat.albedo_color.a = 0.28 + 0.4 * _beam_pulse


func _physics_process(delta: float) -> void:
	if car == null or car.is_wrecked or not car.controls_enabled:
		current_target = null
		return
	_fire_timer -= delta
	if special_remaining > 0.0 and special_remaining - delta <= 0.0:
		Sfx.play("special_ready")
	special_remaining = maxf(special_remaining - delta, 0.0)

	current_target = _find_target()
	_aim_turret(delta)
	if current_target != null and _fire_timer <= 0.0:
		_fire_timer = fire_interval
		_fire()

	if PlayerInput.consume_special() and special_remaining <= 0.0:
		if special_kind == "rockets":
			_fire_rocket()
		else:
			_steam_blast()


## Nearest living enemy inside the cone in front of the car.
func _find_target() -> Enemy:
	var origin := car.model.global_position
	var forward := car.get_forward()
	var flat_forward := Vector3(forward.x, 0.0, forward.z).normalized()
	var cos_limit := cos(deg_to_rad(gun_cone_deg))
	var best: Enemy = null
	var best_dist := gun_range
	for node in get_tree().get_nodes_in_group("enemies"):
		var t := node as Enemy
		if t == null or not t.is_alive():
			continue
		var to_target := t.global_position - origin
		var dist := to_target.length()
		if dist > best_dist or dist < 0.5:
			continue
		var flat_dir := Vector3(to_target.x, 0.0, to_target.z).normalized()
		if flat_dir.dot(flat_forward) < cos_limit:
			continue
		if not _has_line_of_sight(t):
			continue   # e.g. behind the tanker: pick something the gun can actually hit
		best = t
		best_dist = dist
	return best


## A rocket goes for the nearest "rocket_priority" enemy ahead (within
## ROCKET_LOCK_RANGE and the gun's cone), otherwise for the gun's target.
const ROCKET_LOCK_RANGE := 90.0

func _rocket_target() -> Enemy:
	var origin := car.model.global_position
	var forward := car.get_forward()
	var flat_forward := Vector3(forward.x, 0.0, forward.z).normalized()
	var cos_limit := cos(deg_to_rad(gun_cone_deg))
	var best: Enemy = null
	var best_dist := ROCKET_LOCK_RANGE
	for node in get_tree().get_nodes_in_group("enemies"):
		var t := node as Enemy
		if t == null or not t.rocket_priority or not t.is_alive():
			continue
		var to_target := t.global_position - origin
		var dist := to_target.length()
		var flat_dir := Vector3(to_target.x, 0.0, to_target.z).normalized()
		if dist < best_dist and flat_dir.dot(flat_forward) >= cos_limit:
			best = t
			best_dist = dist
	return best if best != null else current_target


func _has_line_of_sight(target: Enemy) -> bool:
	var query := PhysicsRayQueryParameters3D.create(car.muzzle.global_position, target.global_position + Vector3.UP * 0.3)
	query.exclude = [car.ball.get_rid()]
	query.collision_mask = 1
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit["collider"] == target


func _aim_turret(delta: float) -> void:
	var desired := 0.0
	if current_target != null:
		var dir := current_target.global_position - car.turret.global_position
		var local := car.model.global_basis.inverse() * dir
		desired = atan2(-local.x, -local.z)
	car.turret.rotation.y = lerp_angle(car.turret.rotation.y, desired, clampf(15.0 * delta, 0.0, 1.0))


func _fire() -> void:
	var from := car.muzzle.global_position
	var aim := current_target.global_position + Vector3.UP * 0.3
	var query := PhysicsRayQueryParameters3D.create(from, aim)
	query.exclude = [car.ball.get_rid()]
	query.collision_mask = 1
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var end := aim
	if hit.is_empty():
		current_target.take_hit(gun_damage * current_target.gun_damage_factor, aim)
	else:
		end = hit["position"]
		var collider: Object = hit["collider"]
		if collider is Enemy:
			(collider as Enemy).take_hit(gun_damage * (collider as Enemy).gun_damage_factor, end)
	_beam_time = fire_interval * BEAM_HOLD
	_beam_pulse = 1.0
	_beam_end = end
	_beam_target = current_target
	_beam_on_target = hit.is_empty() or hit["collider"] == current_target
	Sfx.play("gun", from)


## Label for the special-weapon button.
func special_label() -> String:
	return "ROCKET" if special_kind == "rockets" else "STEAM"


## Rocket launcher: one rocket at the auto-gun's target (or straight ahead).
func _fire_rocket() -> void:
	special_remaining = special_cooldown
	special_used.emit(special_cooldown)
	var from := car.model.global_transform * Vector3(0.55, 1.25, -0.6)   # the rocket pod on the roll cage
	var dir := car.get_forward()
	var target := _rocket_target()
	if target != null:
		dir = (target.global_position + Vector3.UP * 0.5 - from).normalized()
	var rocket := Rocket.new()
	rocket.target = target
	rocket.damage = rocket_damage
	rocket.splash_damage = rocket_splash_damage
	rocket.splash_radius = rocket_splash_radius
	get_tree().current_scene.add_child(rocket)
	rocket.launch(from, dir)
	Sfx.play("rocket_launch", from)


func _steam_blast() -> void:
	special_remaining = special_cooldown
	special_used.emit(special_cooldown)
	var center := car.model.global_position
	for node in get_tree().get_nodes_in_group("enemies"):
		var t := node as Enemy
		if t != null and t.is_alive() and t.global_position.distance_to(center) <= special_radius:
			t.take_hit(special_damage * t.special_damage_factor, t.global_position)
	_spawn_blast_fx(center)
	Sfx.play("steam_blast", center)


func _spawn_blast_fx(center: Vector3) -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(1.0, 0.95, 0.85, 0.6)   # warm steam
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 12
	mesh.rings = 6
	mesh.material = material
	var fx := MeshInstance3D.new()
	fx.mesh = mesh
	fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().current_scene.add_child(fx)
	fx.global_position = center
	fx.scale = Vector3.ONE * 0.5
	var tween := fx.create_tween()
	tween.tween_property(fx, "scale", Vector3.ONE * special_radius, 0.35)
	tween.parallel().tween_property(material, "albedo_color:a", 0.0, 0.35)
	tween.tween_callback(fx.queue_free)

class_name GraphicsSettings
extends RefCounted
## Graphics quality (docs/art-style.md, "Graphics levels"): Low / Medium /
## High for slower and faster phones. Only the look changes; collision,
## damage and AI are the same at every level.
##
## High is the full look. Medium renders at a lower resolution with shorter
## shadows, cheaper glow, simpler road/ground detail and fewer particles. Low
## drops shadows, glow, the colour curve and the haze's sun glow, draws road
## and ground in flat colours with their big features, thins the particles
## out further and caps the frame rate at 30.
##
## The level is saved in GameState.SETTINGS_PATH ("graphics"); the Graphics
## autoload (scripts/graphics.gd) loads it and applies it. A first start is
## Medium; the first mission steps a level down if it runs slowly.

enum { LOW, MEDIUM, HIGH }

const NAMES := ["LOW", "MEDIUM", "HIGH"]
const SETTINGS_PATH := "user://settings.json"
const DEFAULT := MEDIUM

## Per level: render resolution, frame-rate cap, sun shadow distance (0 =
## off; High keeps each sun's own) and share of particles.
const SCALE_3D := [0.65, 0.8, 1.0]
const MAX_FPS := [30, 60, 60]
const SHADOW_DISTANCE := [0.0, 50.0, 80.0]
const PARTICLES := [0.3, 0.6, 1.0]

## The level in use. Tools and tests that never load the saved one get High.
static var level: int = HIGH
## True once the first mission has measured the frame rate (or the player
## chose a level themselves): no more automatic steps down.
static var auto_checked: bool = false


static func level_name(l: int = level) -> String:
	return NAMES[clampi(l, LOW, HIGH)]


## Sets the level, applies it to what is running and (by default) saves it.
static func set_level(l: int, save := true) -> void:
	level = clampi(l, LOW, HIGH)
	var tree := Engine.get_main_loop() as SceneTree
	if tree:
		apply(tree)
	if save:
		save_setting("graphics", level)
		save_setting("graphics_checked", auto_checked)


## Reads the saved level (DEFAULT on a first start).
static func load_saved() -> void:
	var data := read_settings()
	level = clampi(int(data.get("graphics", DEFAULT)), LOW, HIGH)
	auto_checked = bool(data.get("graphics_checked", false))


# --- Settings file (shared with GameState's last_slot) -------------------------

static func read_settings() -> Dictionary:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH))
	return data if data is Dictionary else {}


## Writes one key, keeping the others.
static func save_setting(key: String, value: Variant) -> void:
	var data := read_settings()
	data[key] = value
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))


# --- Applying -----------------------------------------------------------------

static func apply(tree: SceneTree) -> void:
	var root := tree.root
	root.scaling_3d_scale = SCALE_3D[level]
	# (Bilinear: FSR needs the Forward+ renderer. The 2D HUD stays sharp.)
	if not _fixed_fps():
		Engine.max_fps = MAX_FPS[level]
	RenderingServer.global_shader_parameter_set("gfx_detail", float(level))
	# Medium: half the project's shadow map (High keeps it).
	var full := int(ProjectSettings.get_setting_with_override("rendering/lights_and_shadows/directional_shadow/size"))
	RenderingServer.directional_shadow_atlas_set_size(full if level == HIGH else maxi(1024, int(full * 0.5)), true)
	for env in tree.get_nodes_in_group(World.ENV_GROUP):
		World.apply_quality((env as WorldEnvironment).environment)
	for sun in tree.get_nodes_in_group(World.SUN_GROUP):
		World.apply_sun_quality(sun as DirectionalLight3D)
	for p in root.find_children("*", "CPUParticles3D", true, false):
		scale_particles(p as CPUParticles3D)


## Thins a particle system out to the level's share, from its original amount.
static func scale_particles(p: CPUParticles3D) -> void:
	if not is_instance_valid(p):
		return
	if not p.has_meta("gfx_amount"):
		p.set_meta("gfx_amount", p.amount)
	var amount := maxi(1, roundi(int(p.get_meta("gfx_amount")) * PARTICLES[level]))
	if p.amount != amount:
		p.amount = amount


## Tests and render tools run with --fixed-fps; their frame rate is not ours to cap.
static func _fixed_fps() -> bool:
	return OS.get_cmdline_args().has("--fixed-fps") or OS.get_cmdline_user_args().has("--fixed-fps")

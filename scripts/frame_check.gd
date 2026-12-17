class_name FrameCheck
extends Node
## The first mission's frame-rate check (GraphicsSettings): once the road is
## running, it measures the frame rate for a while; below MIN_FPS it steps
## the graphics down a level, saves it, says so in a banner and measures
## again, until the game runs smoothly or the level is Low. Then it is done
## for good (GraphicsSettings.auto_checked). Choosing a level in the menu
## also ends it.

const MIN_FPS := 45.0
const SETTLE := 3.0     ## Seconds after GO (or a step down) before measuring: loading hitches.
const WINDOW := 8.0     ## Seconds measured.

var mission: Mission
var _wait := SETTLE
var _time := 0.0
var _frames := 0


## Adds the check to a mission, unless it is done, or nothing is drawn
## (headless tests) or the frame rate is fixed (tools).
static func attach(m: Mission) -> void:
	if GraphicsSettings.auto_checked or DisplayServer.get_name() == "headless" or GraphicsSettings._fixed_fps():
		return
	var check := FrameCheck.new()
	check.name = "FrameCheck"
	check.mission = m
	m.add_child(check)


func _process(delta: float) -> void:
	if GraphicsSettings.auto_checked:
		queue_free()
		return
	if mission.state != Mission.State.RUNNING:
		_wait = SETTLE   # countdown, or the road is over: start again next time
		_time = 0.0
		_frames = 0
		return
	delta = minf(delta, 0.25)   # a pause or a hitch counts as one slow frame, not seconds of them
	if _wait > 0.0:
		_wait -= delta
		return
	_time += delta
	_frames += 1
	if _time < WINDOW:
		return
	var fps := _frames / _time
	if fps < MIN_FPS and GraphicsSettings.level > GraphicsSettings.LOW:
		var lower := GraphicsSettings.level - 1
		GraphicsSettings.auto_checked = lower == GraphicsSettings.LOW
		GraphicsSettings.set_level(lower)
		mission.banner.emit("GRAPHICS LOWERED: %s" % GraphicsSettings.level_name(), Art.SKY)
	else:
		GraphicsSettings.auto_checked = true
		GraphicsSettings.save_setting("graphics_checked", true)
	_wait = SETTLE
	_time = 0.0
	_frames = 0

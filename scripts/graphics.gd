extends Node
## Autoload: loads the graphics level (GraphicsSettings), applies it at start,
## and thins out every particle system as it enters the tree.
##
## Tools and tests (anything started from res://tools/) run at High without
## touching the saved level; GFX=low|medium|high in the environment picks
## another level for them (e.g. to render the levels side by side).


func _ready() -> void:
	var forced := OS.get_environment("GFX").to_upper()
	if GraphicsSettings.NAMES.has(forced):
		GraphicsSettings.level = GraphicsSettings.NAMES.find(forced)
		GraphicsSettings.auto_checked = true
	elif _is_tool():
		GraphicsSettings.level = GraphicsSettings.HIGH
		GraphicsSettings.auto_checked = true
	else:
		GraphicsSettings.load_saved()
	GraphicsSettings.apply(get_tree())
	get_tree().node_added.connect(_on_node_added)


func _on_node_added(node: Node) -> void:
	if node is CPUParticles3D and GraphicsSettings.level != GraphicsSettings.HIGH:
		# Deferred: the script that made it sets the amount after add_child too.
		GraphicsSettings.scale_particles.call_deferred(node)


static func _is_tool() -> bool:
	for a in OS.get_cmdline_args():
		if a.contains("tools/"):
			return true
	return false

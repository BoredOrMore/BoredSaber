extends Node
# Headless checks that StageWarmup draws a stand-in for every shader the stages use, the hidden ones (Pulse Void's beam)
# and every stage's sky too, that none can be culled, and that its stamp holds until a shader changes.
# Run: godot --headless --path . res://tests/test_stage_warmup.tscn

var failures := 0

func check(ok: bool, what: String) -> void:
	if ok:
		print("PASS: ", what)
	else:
		failures += 1
		printerr("FAIL: ", what)

## The shaders `node` draws its mesh with.
func shaders_of(node: GeometryInstance3D) -> Array:
	return StageWarmup._look(node).filter(func(part: Variant) -> bool: return part is Shader)

func _ready() -> void:
	var driver := (load("res://game/event_driver.tscn") as PackedScene).instantiate() as EventDriver
	add_child(driver)
	await get_tree().process_frame

	var stand_ins := StageWarmup._stand_ins(driver)
	var drawn := {}
	for node in stand_ins:
		for shader: Shader in shaders_of(node):
			drawn[shader] = true
	check(drawn.has(preload("res://game/env/PulseVoidBeam.gdshader")) and not driver.pulse_void.drop_beam.visible,
			"Pulse Void's beam is drawn though it is hidden until a drop")
	var missing := EventDriver.SKY_SHADERS.values().filter(func(sky: Shader) -> bool: return not drawn.has(sky))
	for type: String in ["MeshInstance3D", "MultiMeshInstance3D"]:
		for node: GeometryInstance3D in driver.find_children("*", type, true, false):
			missing.append_array(shaders_of(node).filter(func(shader: Shader) -> bool: return not drawn.has(shader)))
	check(missing.is_empty(), "every stage's shaders and sky are drawn (%d shaders, missing %s)" % [drawn.size(), missing])
	check(stand_ins.all(func(node: GeometryInstance3D) -> bool: return node.extra_cull_margin == StageWarmup.NEVER_CULLED),
			"no stand-in can be culled")
	check(stand_ins.all(func(node: GeometryInstance3D) -> bool:
			return node is MeshInstance3D or (node as MultiMeshInstance3D).multimesh.instance_count == 1),
			"a multimesh's stand-in draws one instance")
	for node in stand_ins:
		node.free()

	check(StageWarmup._stamp() == StageWarmup._stamp() and StageWarmup._stamp().length() == 32, "the stamp stays the same")
	print("%d failure(s)" % failures)
	get_tree().quit(1 if failures > 0 else 0)

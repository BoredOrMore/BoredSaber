extends Node3D
class_name StageWarmup
## Draws every stage's meshes and skies once behind the black at launch, so the driver compiles their shaders there
## and not in a song. The Compatibility renderer compiles a shader the first time it is drawn, on the main thread, and
## keeps the result in user://shader_cache. On the Pico each took about 0.3 s, so after a build with changed shaders
## the first song in Night City stood still for 1.6 s and Pulse Void's beam stalled its first drop (headset log,
## 2026-12-24). It runs once per set of shaders (STAMP_FILE); the launches after it only compare the stamp. Not in
## mixed reality, which hides the stages: they are done at the first launch without it.

## Which shaders were drawn already (_stamp), in Constants.APPDATA_PATH.
const STAMP_FILE := "stages_ready.txt"
const SHADER_ROOT := "res://game/"
## Looks drawn in one frame: few, so the count on screen keeps moving while they compile.
const LOOKS_PER_FRAME := 4
## The farthest Godot takes.
const NEVER_CULLED := 16384.0
const TEXT := "Getting the stages ready… %d%%\nOnly after an update"
## The words ride on the eye like the black does: this far ahead, letters about 2.5 degrees high.
const TEXT_DISTANCE := 2.0
const TEXT_FONT_SIZE := 48
const TEXT_PIXEL_SIZE := 0.0018
## Draws the words after the black, which is nearer the eye at the same render priority.
const TEXT_SORTING_OFFSET := 10.0

var _label := Label3D.new()

## Rides on `camera`, so what it draws is always in view.
func _init(camera: Node3D) -> void:
	_label.position = Vector3(0.0, 0.0, -TEXT_DISTANCE)
	_label.font_size = TEXT_FONT_SIZE
	_label.pixel_size = TEXT_PIXEL_SIZE
	_label.modulate = Constants.UI_TEXT
	_label.no_depth_test = true
	_label.render_priority = Material.RENDER_PRIORITY_MAX
	_label.sorting_offset = TEXT_SORTING_OFFSET
	add_child(_label)
	camera.add_child(self)

## Whether the shaders changed since the stages were last drawn here.
static func needed() -> bool:
	return FileAccess.get_file_as_string(Constants.APPDATA_PATH + STAMP_FILE) != _stamp()

## Draws every look under `scene` once, hidden ones too (every stage is built at load; Pulse Void's beam shows only at
## a drop), telling the player how far it got, then keeps the stamp.
func run(scene: Node) -> void:
	var began := Time.get_ticks_msec()
	var stand_ins := _stand_ins(scene)
	for i in range(0, stand_ins.size(), LOOKS_PER_FRAME):
		_label.text = TEXT % (100 * i / stand_ins.size())
		await _draw_frame()
		var now := stand_ins.slice(i, i + LOOKS_PER_FRAME)
		for node in now:
			add_child(node)
		await _draw_frame()
		for node in now:
			node.queue_free()
	var file := FileAccess.open(Constants.APPDATA_PATH + STAMP_FILE, FileAccess.WRITE)
	if file:
		file.store_string(_stamp())
	else:
		push_error("Could not save %s: the stages will be drawn again at the next launch" % STAMP_FILE)
	print("STAGES ready: %d looks in %d ms" % [stand_ins.size(), Time.get_ticks_msec() - began])

## One stand-in for every look among the meshes under `scene`, and one for every stage's sky (their materials are made
## when a stage first shows).
static func _stand_ins(scene: Node) -> Array[GeometryInstance3D]:
	var out: Array[GeometryInstance3D] = []
	var seen := {}
	for type: String in ["MeshInstance3D", "MultiMeshInstance3D"]:
		for node: GeometryInstance3D in scene.find_children("*", type, true, false):
			var look := _look(node)
			if not look.is_empty() and not seen.has(look):
				seen[look] = true
				out.append(_stand_in(node))
	for shader: Shader in EventDriver.SKY_SHADERS.values():
		var sky := MeshInstance3D.new()
		sky.mesh = QuadMesh.new()
		sky.material_override = ShaderMaterial.new()
		(sky.material_override as ShaderMaterial).shader = shader
		sky.extra_cull_margin = NEVER_CULLED
		out.append(sky)
	return out

## Waits until one more frame was drawn. The headset draws nothing until its session shows the game (worn, no system
## screen in front), so it waits for that first.
func _draw_frame() -> void:
	var xr := vr.xr_interface as OpenXRInterface
	while xr and xr.is_initialized() and not xr.get_session_state() in [
			OpenXRInterface.SESSION_STATE_VISIBLE, OpenXRInterface.SESSION_STATE_FOCUSED]:
		await get_tree().process_frame
	await get_tree().process_frame

## What decides which compiled shaders a mesh needs: how it is drawn (one or many) and the shaders of each surface; []
## without a mesh or a material.
static func _look(node: GeometryInstance3D) -> Array:
	var mesh := _mesh_of(node)
	if mesh == null:
		return []
	var look := []
	for surface in mesh.get_surface_count():
		var material := _material_of(node, mesh, surface)
		if material:
			look.append((material as ShaderMaterial).shader if material is ShaderMaterial else material)
			if material.next_pass is ShaderMaterial:
				look.append((material.next_pass as ShaderMaterial).shader)
	if not look.is_empty():
		look.append(node.get_class())
	return look

## The mesh a MeshInstance3D or MultiMeshInstance3D draws, or null.
static func _mesh_of(node: GeometryInstance3D) -> Mesh:
	if node is MeshInstance3D:
		return (node as MeshInstance3D).mesh
	var multimesh := (node as MultiMeshInstance3D).multimesh
	return multimesh.mesh if multimesh else null

## The material `node` draws `surface` of `mesh` with, or null.
static func _material_of(node: GeometryInstance3D, mesh: Mesh, surface: int) -> Material:
	if node is MeshInstance3D:
		return (node as MeshInstance3D).get_active_material(surface)
	return node.material_override if node.material_override else mesh.surface_get_material(surface)

## A node drawing the mesh of `node` with its materials, never culled; one instance for a multimesh, as the game's own
## may show none yet.
static func _stand_in(node: GeometryInstance3D) -> GeometryInstance3D:
	var out: GeometryInstance3D
	if node is MeshInstance3D:
		var single := MeshInstance3D.new()
		single.mesh = _mesh_of(node)
		for surface in single.mesh.get_surface_count():
			single.set_surface_override_material(surface, (node as MeshInstance3D).get_active_material(surface))
		out = single
	else:
		var from := (node as MultiMeshInstance3D).multimesh
		var multimesh := MultiMesh.new()
		multimesh.transform_format = from.transform_format
		multimesh.use_colors = from.use_colors
		multimesh.use_custom_data = from.use_custom_data
		multimesh.mesh = from.mesh
		multimesh.instance_count = 1
		var many := MultiMeshInstance3D.new()
		many.multimesh = multimesh
		many.material_override = node.material_override
		out = many
	out.layers = node.layers
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.extra_cull_margin = NEVER_CULLED
	return out

## Fingerprint of every shader of the game, the engine and the graphics driver: a change in any compiles them again.
static func _stamp() -> String:
	var parts := PackedStringArray([Engine.get_version_info().hash, RenderingServer.get_video_adapter_api_version()])
	var folders := [SHADER_ROOT]
	while not folders.is_empty():
		var folder: String = folders.pop_back()
		for file in ResourceLoader.list_directory(folder):
			if file.ends_with("/"):
				folders.append(folder + file)
			elif file.get_extension() in ["gdshader", "gdshaderinc"]:
				parts.append(file + FileAccess.get_md5(folder + file))
	return "\n".join(parts).md5_text()

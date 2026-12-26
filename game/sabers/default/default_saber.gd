extends Node3D
class_name DefaultSaber

## How much softer the cut's sound is at the lowest quality; a perfect cut is at full volume. Untuned.
const WEAK_CUT_DB := -8.0

var is_extended := false

@onready var _anim := $AnimationPlayer as AnimationPlayer
@onready var light_mesh := $LightSaber_Mesh as MeshInstance3D
@onready var _mat := light_mesh.material_override as ShaderMaterial
@onready var tip := $tip as Marker3D
@onready var tail := $tail as SaberTail
@onready var hitsound := $hitsound as AudioStreamPlayer3D
## the particle saber's scene has none
@onready var _hilt := get_node_or_null(^"Hilt") as MeshInstance3D

## The blade's glow (SaberHalo.gdshader): drawn with the blade, so it sits on it in both eyes, while Glow is on with
## the Soft or Sharp style (Classic is Godot's glow, which already lights the blade) and not in mixed reality.
var _halo := MeshInstance3D.new()
var _halo_mat := ShaderMaterial.new()
## the ring a perfect cut adds (tools/make_hit_sounds.py), and the cut sound's own volume
var _perfect_sound := AudioStreamPlayer3D.new()
var _hit_volume := 0.0

func _ready() -> void:
	if _hilt:
		_merge_hilt()
	_halo_mat.shader = preload("res://game/sabers/default/SaberHalo.gdshader")
	_halo.mesh = QuadMesh.new()
	_halo.material_override = _halo_mat
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_halo.layers = light_mesh.layers
	# the vertex shader places it along the blade, wider than the quad's bounds
	_halo.extra_cull_margin = 2.0
	light_mesh.add_child(_halo)
	_hit_volume = hitsound.volume_db
	_perfect_sound.stream = preload("res://game/data/cut_perfect.wav")
	_perfect_sound.attenuation_model = hitsound.attenuation_model
	_perfect_sound.max_polyphony = hitsound.max_polyphony
	_perfect_sound.bus = hitsound.bus
	hitsound.add_child(_perfect_sound)
	Settings.changed.connect(func(key: StringName) -> void:
		if key in [&"glare", &"glow_quality", &"mixed_reality"]:
			_show_halo())
	_show_halo()
	quickhide()

## Turns the hilt's parts into one mesh, one draw call instead of four, each part marked in the vertex colour the way
## SaberHilt.gdshader reads it.
func _merge_hilt() -> void:
	var tool := SurfaceTool.new()
	for part: MeshInstance3D in _hilt.get_children():
		var arrays := (part.mesh as PrimitiveMesh).get_mesh_arrays()
		var colors := PackedColorArray()
		colors.resize((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
		colors.fill(Color(float(part.name == &"Grip"), float(part.name == &"Ring"), 0.0))
		arrays[Mesh.ARRAY_COLOR] = colors
		var marked := ArrayMesh.new()
		marked.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		tool.append_from(marked, 0, part.transform)
		part.queue_free()
	_hilt.mesh = tool.commit()

func _show_halo() -> void:
	_halo.visible = Settings.glare and Settings.glow_quality != "Classic" and not Settings.mixed_reality

## The halo follows the blade's length as it turns on and off.
func _process(_delta: float) -> void:
	if _halo.visible:
		_halo_mat.set_shader_parameter(&"blade_length", (light_mesh.mesh as CapsuleMesh).height)

## The blade's colour.
func get_color() -> Color:
	return _mat.get_shader_parameter(&"color")

func set_color(color: Color) -> void:
	_mat.set_shader_parameter(&"color", color)
	_halo_mat.set_shader_parameter(&"color", color)
	if _hilt:
		(_hilt.material_override as ShaderMaterial).set_shader_parameter(&"accent", color)
	tail.set_color(color)

func set_thickness(value: float) -> void:
	light_mesh.scale.x = value
	light_mesh.scale.z = value

func set_trail(enabled: bool = true) -> void:
	tail.visible = enabled

func _show() -> void:
	#if Settings.claws:
		#$Hilt_Mesh.rotation_degrees.x = 90
		#$Hilt_Mesh.position.y = .02
		#$Hilt_Mesh.position.z = -.02
		#rotation_degrees.x = -90
	#else:
		#$Hilt_Mesh.rotation_degrees.x = 0
		#$Hilt_Mesh.position.y = -.03
		#$Hilt_Mesh.position.z = 0
		#tip.rotation_degrees.x = 0
		#rotation_degrees.x = 0
	_anim.play(&"ShowShort" if Settings.claws else &"Show")
	is_extended = true
	
func _hide() -> void:
	#$Hilt_Mesh.show()
	_anim.play(&"HideShort" if Settings.claws else &"Hide")
	is_extended = false
	
func quickhide() -> void:
	#$Hilt_Mesh.show()
	_anim.play(&"QuickHide")
	is_extended = false

## A cut of quality (Cuttable.cut), time_offset seconds before its beat: flashes the trail and plays the cut's sound on
## the beat, softer the worse it was and with a ring on top when perfect. A mistake (0) makes only its own sound
## (BeepSaber_Game.play_mistake_sound).
func hit(time_offset: float, quality: float) -> void:
	if tail.visible:
		tail.flash()
	if quality <= 0.0:
		return
	var late := 0.0
	if time_offset <= 0.2 and time_offset >= -0.05:
		if time_offset > 0.0:
			await get_tree().create_timer(time_offset).timeout
		else:
			late = -time_offset
	hitsound.volume_db = _hit_volume + lerpf(WEAK_CUT_DB, 0.0, quality)
	hitsound.play(late)
	if quality >= Constants.PERFECT_CUT_QUALITY:
		_perfect_sound.play(late)

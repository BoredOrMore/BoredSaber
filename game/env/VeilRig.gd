@tool
class_name VeilRig
extends Node3D
## Veil (blockout 2026-12-27; owner: "movement and light play", no detailed structure; concept by the light-artist and
## stage-designer agents, after McCall's solid light and Svoboda's light curtain): two walls of standing threads of
## light rise out of two seams in a flat black plain, far to the left and right of the track, grow with the song, lean
## in over the run-up to a drop and fall open at it; the black aisle between them stays open to the horizon. Nothing
## is built: the plain, two seams and light. Abstract, no story. Symmetric. Standard maps only.
## Lights (each on the world's own simple elements): the curtains carry the left and right lasers' light
## (VeilThread.gdshader, their height and lean from the show), the seams and the glow beside them on the plain the floor
## lights' (VeilFloor.gdshader), the horizon's band the square bars' (VeilSky.gdshader), and the diagonal lasers' beams
## rise from the seams' near ends to meet high over the track ahead (LightRig "veil"). The waving lasers' fixtures sit
## at the seams' far ends. Sizes in metres, untuned; GPU not measured. A tool script, so it shows in the editor too.

const THREAD_SHADER := preload("res://game/env/VeilThread.gdshader")
const FLOOR_SHADER := preload("res://game/env/VeilFloor.gdshader")
## the plain's height and reach (inside the sky sphere's 950 m)
const PLAIN_Y := -6.0
const PLAIN_RADIUS := 940.0
## the seams: how far to each side of the track (owner 2026-12-27: 70 m was too far out to notice while playing)
const SEAM_X := 40.0
## the curtains: from CURTAIN_NEAR to CURTAIN_FAR along each seam (z, round the player), a thread every THREAD_STEP
const CURTAIN_NEAR := 20.0
const CURTAIN_FAR := -260.0
const THREAD_STEP := 6.0
## where the diagonal lasers stand from (z, round the player)
const BEAM_NEAR := -60.0
## where the diagonal lasers' beams meet, over the track ahead
const BEAM_MEET := Vector3(0.0, 70.0, -180.0)

## the plain's material and the curtains' (both set each frame by EventDriver._update_light_stage)
var materials: Array[ShaderMaterial] = []

func _ready() -> void:
	var floor_material := ShaderMaterial.new()
	floor_material.shader = FLOOR_SHADER
	floor_material.set_shader_parameter(&"seam_x", SEAM_X)
	var plain := MeshInstance3D.new()
	var ground := PlaneMesh.new()
	ground.size = Vector2.ONE * PLAIN_RADIUS * 2.0
	plain.mesh = ground
	plain.position = _around_player(Vector3(0.0, PLAIN_Y, 0.0))
	plain.material_override = floor_material
	plain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(plain)
	var thread_material := ShaderMaterial.new()
	thread_material.shader = THREAD_SHADER
	var curtains := MeshInstance3D.new()
	curtains.mesh = _threads()
	curtains.material_override = thread_material
	curtains.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# the threads move in the shader (height, lean): never cull the mesh by its resting bounds
	curtains.extra_cull_margin = 400.0
	add_child(curtains)
	materials = [floor_material, thread_material]

## Both curtains' threads as one mesh: per thread a quad whose vertices all sit at its foot on the seam (world space);
## UV.x across, UV.y up, COLOR.r how far along the curtain, COLOR.g the side (0 left, 1 right). The shader stands it
## up, leans it and turns it to face the eye.
func _threads() -> ArrayMesh:
	var positions := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var count := int((CURTAIN_NEAR - CURTAIN_FAR) / THREAD_STEP) + 1
	for side in 2:
		for i in count:
			var foot := _around_player(Vector3((side * 2 - 1) * SEAM_X, PLAIN_Y, CURTAIN_NEAR - i * THREAD_STEP))
			var base := positions.size()
			for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
				positions.append(foot)
				uvs.append(corner)
				colors.append(Color(float(i) / (count - 1), side, 0.0))
			indices.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

## Where the `i`-th of `count` diagonal lasers stands: at a seam's near end, the sides taking turns.
static func beam_foot(i: int, count: int) -> Vector3:
	@warning_ignore("integer_division")
	var row := i / 2
	var side := -1.0 if i % 2 == 0 else 1.0
	return _around_player(Vector3(side * SEAM_X, PLAIN_Y, BEAM_NEAR - row * THREAD_STEP * 2.0))

## The way the diagonal laser at `foot` shines: to the meeting point over the track.
static func beam_way(foot: Vector3) -> Vector3:
	return (_around_player(BEAM_MEET) - foot).normalized()

## Where the `i`-th of `count` waving lasers stands: at a seam's far end, left half on the left.
static func far_spot(i: int, count: int) -> Vector3:
	var side := -1.0 if i < count / 2.0 else 1.0
	return _around_player(Vector3(side * SEAM_X, PLAIN_Y, CURTAIN_FAR - 4.0 - (i % maxi(count / 2, 1)) * THREAD_STEP))

## A point given round the player's standing point (Constants.PLAYER_Z) in the stage's space.
static func _around_player(offset: Vector3) -> Vector3:
	return offset + Vector3(0.0, 0.0, Constants.PLAYER_Z)

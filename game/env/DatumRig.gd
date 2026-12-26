@tool
class_name DatumRig
extends Node3D
## Datum (doc/world/GAME_BIBLE.md "Datum"; owner's pick, 2026-12-26, from the visionary architect's concept): standing at
## the edge of something that goes on forever to both sides. Abstract, no story. The player stands on a small terrace
## over a flat dark plain; far ahead one black horizontal beam crosses the whole sky from left to right (after
## Superstudio's Continuous Monument), a pale slot of horizon open under it. Its two ends run off into the haze and
## never show: the box reaches BEAM_HALF_WIDTH to each side (about 60 degrees, inside the sky sphere), and the sky
## draws the same beam on past it (DatumSky.gdshader), both fading into the air with distance. Two piers hold it up,
## PIER_X to the sides. Tiny beside something massive, from open space, not inside it (owner, 2026-10-31). Nothing
## within the notes' fly-in (Cuttable.FLY_DISTANCE, 320 m) rises above y -5 ahead: the beam's front face is
## BEAM_DISTANCE out and its underside BEAM_BOTTOM up. Standard maps only (90/360 maps get Henge).
## Lights (AGENTS.md "Light", rule 5; owner's carrier rule, 2026-10-26): all built into the beam. Drawn on its front
## face in its own shader (DatumFace.gdshader; strip meshes would fight for depth this far out): seams in the square
## bars' light that draw out from the middle as the show builds, vertical seams in the left and right lasers' light,
## its top edge in the floor lights', and a field of holes that light from the middle outward on a drop. Colour is
## held back until the drop (the build-up stays near grey). The diagonal lasers shine down from slots in its underside
## in V's onto the plain, the waving lasers up from its top edge (LightRig "datum"). BLOCKOUT 2026-12-26: sizes and
## light strengths are untuned; no far blur, props or light pools on the plain yet. A tool script, so it shows in the
## editor too. Sizes in metres.

const FACE_SHADER := preload("res://game/env/DatumFace.gdshader")
const FLOOR_SHADER := preload("res://game/env/DatumFloor.gdshader")
## the beam: its front face's distance ahead of the player, its underside's and top's height, its depth, and how far it
## reaches to each side (its front corners about 920 m away, inside the sky sphere's 950 m; the sky carries it on)
const BEAM_DISTANCE := 450.0
const BEAM_BOTTOM := 90.0
const BEAM_TOP := 190.0
const BEAM_DEPTH := 150.0
const BEAM_HALF_WIDTH := 800.0
## the two piers under the beam: their middle's distance to each side and their size (across, deep), standing from the
## plain to the beam's underside, flush with its front face
const PIER_X := 400.0
const PIER_SIZE := Vector2(40.0, 60.0)
## the plain's height and how far it reaches from the player (inside the sky sphere)
const PLAIN_Y := -6.0
const PLAIN_RADIUS := 940.0
## the terrace the player stands on: from under the platform down to the plain, its size (across, along the track)
const TERRACE_TOP := -TrackDeck.DECK_DEPTH
const TERRACE_SIZE := Vector2(12.0, 12.0)
## the underside's light slots (the diagonal lasers): within SLOT_SPREAD of the middle to each side, each beam leaning
## SLOT_LEAN out to its side (alternately, in V's) and SLOT_TOWARD toward the player as it falls
const SLOT_SPREAD := 380.0
const SLOT_LEAN := 0.25
const SLOT_TOWARD := 0.1
## the waving lasers on the top edge: within TOP_SPREAD of the middle to each side
const TOP_SPREAD := 300.0

## the beam's material (light colours, build-up, colour and the drop's holes set each frame by EventDriver), the
## piers' (the same shader with its lights off) and the plain's
var face_material: ShaderMaterial
var pier_material: ShaderMaterial
var floor_material: ShaderMaterial

func _ready() -> void:
	var beam_size := Vector3(BEAM_HALF_WIDTH * 2.0, BEAM_TOP - BEAM_BOTTOM, BEAM_DEPTH)
	face_material = ShaderMaterial.new()
	face_material.shader = FACE_SHADER
	face_material.set_shader_parameter(&"size", beam_size)
	_box(beam_size, Vector3(0.0, (BEAM_TOP + BEAM_BOTTOM) * 0.5, -BEAM_DISTANCE - BEAM_DEPTH * 0.5), face_material)
	pier_material = ShaderMaterial.new()
	pier_material.shader = FACE_SHADER
	pier_material.set_shader_parameter(&"lights", 0.0)
	var pier_size := Vector3(PIER_SIZE.x, BEAM_BOTTOM - PLAIN_Y, PIER_SIZE.y)
	for side in [-1.0, 1.0]:
		_box(pier_size, Vector3(side * PIER_X, (BEAM_BOTTOM + PLAIN_Y) * 0.5, -BEAM_DISTANCE - PIER_SIZE.y * 0.5), pier_material)
	floor_material = ShaderMaterial.new()
	floor_material.shader = FLOOR_SHADER
	var plain := MeshInstance3D.new()
	var ground := PlaneMesh.new()
	ground.size = Vector2.ONE * PLAIN_RADIUS * 2.0
	plain.mesh = ground
	plain.position = _around_player(Vector3(0.0, PLAIN_Y, 0.0))
	plain.material_override = floor_material
	plain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(plain)
	_box(Vector3(TERRACE_SIZE.x, TERRACE_TOP - PLAIN_Y, TERRACE_SIZE.y), Vector3(0.0, (TERRACE_TOP + PLAIN_Y) * 0.5, 0.0),
			floor_material)

## Adds a box `size` big, its centre at `centre` round the player, drawn with `material`.
func _box(size: Vector3, centre: Vector3, material: ShaderMaterial) -> void:
	var box := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	box.mesh = mesh
	box.position = _around_player(centre)
	box.material_override = material
	box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(box)

## Where the `i`-th of `count` light slots in the beam's underside sits, spread evenly within SLOT_SPREAD of the middle
## (LightRig: the diagonal lasers' fixtures).
static func slot_spot(i: int, count: int) -> Vector3:
	var across := lerpf(-SLOT_SPREAD, SLOT_SPREAD, (i + 0.5) / count)
	return _around_player(Vector3(across, BEAM_BOTTOM - 1.0, -BEAM_DISTANCE - 2.0))

## The way the `i`-th slot's beam falls: down, leaning out to one side or the other in turn (pairs make V's) and a
## little toward the player.
static func slot_down(i: int) -> Vector3:
	return Vector3(SLOT_LEAN * (1.0 if i % 2 == 0 else -1.0), -1.0, SLOT_TOWARD).normalized()

## Where the `i`-th of `count` lights on the beam's top edge stands, spread evenly within TOP_SPREAD of the middle
## (LightRig: the waving lasers' fixtures, shining up).
static func top_spot(i: int, count: int) -> Vector3:
	var across := lerpf(-TOP_SPREAD, TOP_SPREAD, (i + 0.5) / count)
	return _around_player(Vector3(across, BEAM_TOP, -BEAM_DISTANCE - 2.0))

## A point given round the player's standing point (Constants.PLAYER_Z) in the stage's space.
static func _around_player(offset: Vector3) -> Vector3:
	return offset + Vector3(0.0, 0.0, Constants.PLAYER_Z)

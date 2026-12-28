@tool
class_name LumiaRig
extends Node3D
## Lumia (blockout 2026-12-27; owner: "movement and light play", no detailed structure; concept by the
## visual-music-artist agent, after Fischinger, Wilfred and Mizuguchi): an empty night on which the music draws itself.
## A flat black plain runs to a horizon that is one thin line of light; each layer of the song plays one form in its
## own place, low and wide for the bass, high and small for the highs (crossmodal correspondences, Spence 2011): the
## horizon line and a dawn band over it breathe with the floor lights (LumiaSky.gdshader); light glides away along
## SEAMS seams in the plain on each side with the square bars (LumiaFloor.gdshader); the waving lasers stand on the
## horizon at +-HINGE_X and swing like slow pendulums, raking light across the plain that the track's shadow cuts;
## the diagonal lasers fan up from the horizon's middle as a V (LightRig "lumia"). Nothing is built. Abstract, no
## story. Symmetric. Standard maps only. Sizes in metres, untuned; GPU not measured. A tool script.

const FLOOR_SHADER := preload("res://game/env/LumiaFloor.gdshader")
## the plain's height and reach: it ends just past the horizon fixtures, so they stand on its edge, low on the sky's
## horizon line
const PLAIN_Y := -6.0
const PLAIN_RADIUS := 440.0
## the horizon fixtures: how far ahead (z, round the player) and how far to each side the waving lasers' hinges stand,
## how far apart the fixtures of one side are, and how many times its own length each beam is drawn
const HORIZON_Z := -420.0
const HINGE_X := 160.0
const HINGE_STEP := 12.0
const SKY_LINE_STRETCH := 6.0
## the V: the diagonal lasers fan up from the horizon's middle between these angles from straight up (degrees)
const V_ANGLES := Vector2(20.0, 38.0)

## the plain's material (set each frame by EventDriver._update_light_stage)
var materials: Array[ShaderMaterial] = []

func _ready() -> void:
	var floor_material := ShaderMaterial.new()
	floor_material.shader = FLOOR_SHADER
	floor_material.set_shader_parameter(&"hinge", Vector2(HINGE_X, HORIZON_Z + Constants.PLAYER_Z))
	var plain := MeshInstance3D.new()
	var ground := PlaneMesh.new()
	ground.size = Vector2.ONE * PLAIN_RADIUS * 2.0
	plain.mesh = ground
	plain.position = Vector3(0.0, PLAIN_Y, Constants.PLAYER_Z)
	plain.material_override = floor_material
	plain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(plain)
	materials = [floor_material]

## Where the `i`-th of `count` waving lasers stands on the horizon: the left half at -HINGE_X, the right at +HINGE_X.
static func hinge_spot(i: int, count: int) -> Vector3:
	var side := -1.0 if i < count / 2.0 else 1.0
	var k := i % maxi(count / 2, 1)
	return Vector3(side * (HINGE_X + k * HINGE_STEP), PLAIN_Y, HORIZON_Z + Constants.PLAYER_Z)

## Where the diagonal lasers' V stands: the horizon's middle.
static func v_root() -> Vector3:
	return Vector3(0.0, PLAIN_Y, HORIZON_Z + Constants.PLAYER_Z)

## The way the `i`-th of `count` diagonal lasers shines: up one arm of the V or the other, in turn, fanned between
## V_ANGLES.
static func v_way(i: int, count: int) -> Vector3:
	@warning_ignore("integer_division")
	var per_side := maxi(count / 2, 1)
	@warning_ignore("integer_division")
	var share := float(i / 2) / maxi(per_side - 1, 1)
	var a := deg_to_rad(lerpf(V_ANGLES.x, V_ANGLES.y, share)) * (-1.0 if i % 2 == 0 else 1.0)
	return Vector3(sin(a), cos(a), 0.0)

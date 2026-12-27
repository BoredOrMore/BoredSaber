@tool
class_name MeridianRig
extends Node3D
## Meridian (blockout 2026-12-27; owner: "movement and light play", no detailed structure; concept by the
## visionary-architect agent): the night side of a planet while the music's light crosses it. Nothing at all is built:
## a flat black plain PLAIN_Y below the track out to the horizon, and light moving over it (MeridianFloor.gdshader):
## broad fronts that sweep from the horizon toward the player like dawn crossing a plain, the left and right lasers'
## from their own side; pulses running in along two seams at +-SEAM_AZIMUTH (the diagonal lasers'); a pool of the
## floor lights' under the platform with the track's black shadow through it, the one scale cue. The horizon is a line
## in the square bars' colour, and at the drop two meridians light from it up over the player (MeridianSky.gdshader).
## No beams: the lasers' fixtures sit under the plain, out of sight (LightRig "meridian"). Abstract, no story.
## Symmetric. Standard maps only. Sizes in metres, untuned; GPU not measured. A tool script.

const FLOOR_SHADER := preload("res://game/env/MeridianFloor.gdshader")
## the plain's depth below the track and its reach (inside the sky sphere's 950 m)
const PLAIN_Y := -12.0
const PLAIN_RADIUS := 940.0
## where the lasers' fixtures are put away, under the plain
const STOWED_Y := -40.0

## the plain's material (set each frame by EventDriver._update_light_stage)
var materials: Array[ShaderMaterial] = []

func _ready() -> void:
	var floor_material := ShaderMaterial.new()
	floor_material.shader = FLOOR_SHADER
	var plain := MeshInstance3D.new()
	var ground := PlaneMesh.new()
	ground.size = Vector2.ONE * PLAIN_RADIUS * 2.0
	plain.mesh = ground
	plain.position = Vector3(0.0, PLAIN_Y, Constants.PLAYER_Z)
	plain.material_override = floor_material
	plain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(plain)
	materials = [floor_material]

## Where the `i`-th laser fixture is put away, under the plain, out of sight.
static func stowed_spot(i: int) -> Vector3:
	return Vector3(i * 2.0, STOWED_Y, Constants.PLAYER_Z)

@tool
extends Node3D
class_name ClassicRig
## The Classic environment (doc/assets/classic_tunnel/spec.md; owner, 2026-10-27: the giant test tunnel, blockout): a
## lighting crew rehearses inside a test tunnel built for something far bigger than people, a round bore 120 m
## across (BORE_RADIUS), its ribs running on past RIB_FAR ahead; the track is the maintenance walkway along its
## bottom. The crew flies six hanging scaffolds in from the ceiling as the song builds (the old frames' build-up, far
## ones first; owner, 2026-10-27: suspended scaffolds instead of wall-to-wall trusses); on the
## drop the tunnel's own test lights run along its ribs from far to near (rib strips, EventDriver).
## The key light is an area, not lines (owner, 2026-12-23): rooms of lit fog under every other scaffold, from a row of
## crisp lamps flush under its deck, in the square bars' light, between dark scaffolds and dark walls (LightRoom.gdshader).
## Lights on things that belong there (AGENTS.md "Light", rule 5): those lamps and the rib strips, the moving heads
## standing on the decks, the waving lasers' follow spots on the wall catwalks.
## Main elements (bore, scaffolds, catwalks) symmetric; the props near the track and the scaffolds' tool boxes are not.
## Dark boxes in one MultiMesh with the scenery's shader; the rib strips in their own (ArchStrip.gdshader). A tool
## script, so the tunnel shows in the editor too (built, not saved: no owner). Sizes in metres, blockout, untuned.

const ENV_SOLID := preload("res://game/env/EnvSolidRooms.gdshader")
const ARCH_STRIP := preload("res://game/env/ArchStrip.gdshader")
const LIGHT_ROOM := preload("res://game/env/LightRoom.gdshader")
## the hanging scaffold (doc/assets/hanging_scaffold/spec.md): deck, tubes and rails; origin at the deck's top centre
const HANGING_SCAFFOLD := preload("res://game/models/hanging_scaffold.glb")
## a rib segment and a lining panel (doc/assets/tunnel_parts/spec.md), each at its box's centre and in metres, placed
## with the boxes' transforms unscaled
const TUNNEL_RIB := preload("res://game/models/tunnel_rib.glb")
const TUNNEL_LINING := preload("res://game/models/tunnel_lining.glb")
## an 8 m span of a wall catwalk (doc/assets/wall_catwalk/spec.md): origin at the deck's top centre, +x toward the wall
const WALL_CATWALK := preload("res://game/models/wall_catwalk.glb")
const CATWALK_SPAN := 8.0
## the crew's kit where it stands, uneven left and right (doc/assets/classic_props/spec.md: flight cases, a cable reel,
## a scissor lift, the ladder up to the right catwalk), one mesh at the origin; and the tool box on each scaffold
const CLASSIC_PROPS := preload("res://game/models/classic_props.glb")
const TOOL_BOX := preload("res://game/models/tool_box.glb")
## the bore: radius, its centre's height, the ribs' spacing, nearest and farthest z, boxes round each rib and the rib's
## section (across the ring, along the bore). The track runs along the circle's bottom (owner, 2026-10-27: keep the
## 59 m centre, its size). A lining closes the bore between the ribs (LINING thick, behind them), so the curve rises
## from beside the track instead of opening onto the sky; the ribs and lining under FLOOR_Y are left out and a floor
## plate there, just under the track deck, reaches the lowest lining panels.
const BORE_RADIUS := 60.0
const BORE_CENTRE_Y := 59.0
const FLOOR_Y := -0.3
const LINING := 0.3
const RIB_STEP := 25.0
const RIB_NEAR := 25.0
const RIB_FAR := -600.0
const RIB_SEGMENTS := 24
const RIB := Vector2(2.4, 3.0)
## The hanging scaffolds at the old frames' places, their decks' tops SCAFFOLD_Y up when in place: the model (across,
## depth under the deck's top, deep), a cable from each of its lugs (CABLE_X) up through the ceiling (thin but seen),
## and a tool box on each deck, not in the same place twice.
const FRAME_Z: Array[float] = [-10.0, -20.0, -30.0, -40.0, -50.0, -60.0]
const SCAFFOLD_Y := 20.0
const SCAFFOLD := Vector3(40.0, 0.19, 3.0)
const CABLE_X := 16.0
const CABLE := 0.2
## the catwalks along the walls, their wall edge against the lining: height, width, from z, to z
const CATWALK := Vector4(8.0, 3.0, -8.0, -64.0)
## the follow spots' tilt axis this far above the catwalk's deck (follow_spot.py PIVOT: on a tripod)
const FOLLOW_SPOT_PIVOT := 1.5
## the length of catwalk railing beside each that is lit in its light (LaserFixtures.set_foot): the top rail's height over the
## deck (tools/models/wall_catwalk.py RAILS), and its size, a little thicker than the rail it lies round
const LIT_RAIL_UP := 1.1
const LIT_RAIL := Vector3(0.08, 0.08, 1.2)
## the moving heads on the decks (owner, 2026-12-25: the scaffolds' lights belong on the scaffolds): how far from the track
## the pairs stand, by turns, and how far toward the player from the deck's middle, right behind the front rail: in the
## middle the deck hid them from below, and their beams started in the air above it
const HEAD_X := Vector2(6.0, 8.0)
const HEAD_FORWARD := 1.1
## the length of the deck's front toe board (hanging_scaffold.py TOE) lit in each head's light, a little thicker than the
## board: on the deck's own edge, so the light reads as standing on it from far off
const LIT_TOE := Vector3(1.2, 0.15, 0.06)
## the rib strips: a segment on each rib box in the upper part of the ring (RIB_STRIP_FROM..1-RIB_STRIP_FROM of the
## circle from the floor), this wide and thick on the rib's inner face
const RIB_STRIP_FROM := 0.15
const RIB_STRIP := Vector2(0.5, 0.4)
const STRIP_HALO := preload("res://game/env/StripHalo.gdshader")
## how far the air glows to either side of them (in segment lengths, 14 m) and how brightly. Untuned.
const RIB_HALO := Vector2(0.8, 0.6)
## the strips dim toward the lane's end, where the notes come out (ArchStrip's LANE_REST): all the way within x degrees of it,
## not at all from y on, seen from a standing eye EYE_Y up (stage review, 2026-12-24)
const RIB_DIM_DEG := Vector2(6.0, 14.0)
const EYE_Y := 1.6
## Patches on the floor (FloorPatch.gdshader; stage review, 2026-12-24: things seemed to float and the floor had no light of
## its own): the shade where something stands, (x, z, half width, half depth) of each, and a soft pool of the rooms' light
## under the feet of the ribs from POOL_Z.x to POOL_Z.y, POOL its half size, PATCH_LIFT over the floor. Untuned.
const FLOOR_PATCH := preload("res://game/env/FloorPatch.gdshader")
const SHADES: Array[Vector4] = [Vector4(-7.0, -3.5, 1.9, 1.7), Vector4(-8.0, -12.0, 1.1, 1.0), Vector4(9.0, -16.0, 1.4, 2.0)]
const POOL_Z := Vector2(-20.0, -125.0)
const POOL := Vector2(5.0, 4.0)
const PATCH_LIFT := 0.02
## the floor's plates (stage review, 2026-12-24): dark joints across it every PLATE.y metres from PLATE_Z.x to PLATE_Z.y and
## along it PLATE.x either side, SEAM_WIDTH wide; past 30 m they would only shimmer (FloorPatch.gdshader SEAM_FADE). Untuned.
const PLATE := Vector2(5.5, 6.25)
const PLATE_Z := Vector2(0.0, -37.5)
const SEAM_WIDTH := 0.12
## Building the scaffolds during a song: each scaffold is flown in on its own share of the show's build-up (EventDriver),
## the far ones first, from FIRST_FRAME_AT to LAST_FRAME_AT; when its share is reached it comes down FLY metres from
## near the ceiling over RISE_SECONDS, and stays (owner, 2026-10-27: from above, so it never crosses the player's view;
## from the floor it stood across the track at eye height). Flown out at a song's start and put back in place for the
## menus. The timing is the old frames' (right on the headset, 2026-10-24).
const FLY := 75.0
const RISE_SECONDS := 1.5
const FIRST_FRAME_AT := 0.1
const LAST_FRAME_AT := 0.8
## cables (four)
const BOXES_PER_SCAFFOLD := 4

## the light rooms: the scaffolds (FRAME_Z places) that have one, the room's size (across, along the track; its height is
## the deck's underside to the floor), and the share of the scaffold's way down after which its light comes up
const LIGHT_ROOMS: Array[int] = [1, 3, 5]
const LIGHT_ROOM_SIZE := Vector2(42.0, 9.0)
const LIGHT_ROOM_FROM := 0.8
## how far over the decks the block of lit air reaches for the tunnel's walls (EnvSolid.gdshaderinc, layer 12), so the
## scaffolds inside it stay dark
const ROOM_BLOCK_OVER := 2.0
## the grids its light is worked out on: the air's cells across and up, the pool's cells along the track
const LIGHT_ROOM_CELLS := Vector3i(28, 16, 8)
## the lamps in a row flush under its deck, riding down with it: how many, how far under its ledgers they are drawn (so
## nothing flickers), each one's size (across, along the track), the dark gap between two, and the width of the coloured
## rim round each one's core
const LAMPS := 8
const LAMPS_UNDER := 0.01
const LAMP_SIZE := Vector2(4.4, 1.7)
const LAMP_GAP := 0.4
const LAMP_RIM := 0.25
## the tunnel's metal and its share of the lights' colour, darker than the scenery's own so the rooms' light stands out
const TUNNEL_ALBEDO := Color(0.035, 0.035, 0.035)
const TUNNEL_SPILL := 0.4

var rib_strip_material: ShaderMaterial
## the air's glow round them, their material's second pass
var rib_halo_material: ShaderMaterial
## the floor patches' material, their pools in the rooms' light
var _patch_material: ShaderMaterial
var light_room_material: ShaderMaterial
var _light_rooms: MultiMesh
var _solid_material: ShaderMaterial
var _multimesh: MultiMesh
var _scaffolds: MultiMesh
var _tool_boxes: MultiMesh
var _boxes: Array[Transform3D] = []
## per scaffold (FRAME_Z order): how far up it is (0 down, 1 hoisted) and where it is heading
var _lift := PackedFloat32Array()
var _target := PackedFloat32Array()

func _ready() -> void:
	# the scaffolds move before EventDriver puts their lights on them, or at 75 m/s the lights trail a metre behind
	process_priority = -1
	var boxes: Array[Transform3D] = []
	# the scaffolds' boxes come first, BOXES_PER_SCAFFOLD each in FRAME_Z order (_process moves them)
	for i in FRAME_Z.size():
		boxes.append_array(_scaffold(i))
	assert(boxes.size() == FRAME_Z.size() * BOXES_PER_SCAFFOLD)
	boxes.append_array(_floor())
	boxes.append(_end_plug())
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = BoxMesh.new()
	multimesh.instance_count = boxes.size()
	for i in boxes.size():
		multimesh.set_instance_transform(i, boxes[i])
	_multimesh = multimesh
	_boxes = boxes
	_lift.resize(FRAME_Z.size())
	_lift.fill(1.0)
	_target = _lift.duplicate()
	var material := ShaderMaterial.new()
	material.shader = ENV_SOLID
	material.set_shader_parameter(&"albedo", TUNNEL_ALBEDO)
	material.set_shader_parameter(&"light_spill", TUNNEL_SPILL)
	var first: float = FRAME_Z[LIGHT_ROOMS[0]]
	var last: float = FRAME_Z[LIGHT_ROOMS[-1]]
	material.set_shader_parameter(&"room_block", Vector4(LIGHT_ROOM_SIZE.x * 0.5, SCAFFOLD_Y + ROOM_BLOCK_OVER,
			(first + last) * 0.5, (first - last) * 0.5))
	_solid_material = material
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	var places: Array[Transform3D] = []
	var tools: Array[Transform3D] = []
	for i in FRAME_Z.size():
		places.append(_scaffold_place(i, 0.0))
		tools.append(_tool_box_place(i, 0.0))
	_scaffolds = _add_model(HANGING_SCAFFOLD, places, material)
	_tool_boxes = _add_model(TOOL_BOX, tools, material)
	_add_model(CLASSIC_PROPS, [Transform3D.IDENTITY], material)
	_add_model(TUNNEL_RIB, _ribs(), material)
	_add_model(TUNNEL_LINING, _lining(), material)
	_add_model(WALL_CATWALK, _catwalks(), material)
	_add_rib_strips()
	_add_floor_patches()
	_add_light_rooms()

## Adds the floor's patches, one MultiMesh: custom data x how dark a shade is, y how lit a pool, z how dark a joint.
func _add_floor_patches() -> void:
	var places: Array[Transform3D] = []
	var data: Array[Color] = []
	for s in SHADES:
		places.append(Transform3D(Basis.from_scale(Vector3(s.z, 1.0, s.w)), Vector3(s.x, FLOOR_Y + PATCH_LIFT, s.y)))
		data.append(Color(1.0, 0.0, 0.0, 0.0))
	var foot := bore_half_width(FLOOR_Y)
	var z := RIB_NEAR
	while z >= POOL_Z.y:
		if z <= POOL_Z.x:
			for side: float in [-1.0, 1.0]:
				places.append(Transform3D(Basis.from_scale(Vector3(POOL.x, 1.0, POOL.y)),
					Vector3(side * (foot + POOL.x * 0.2), FLOOR_Y + PATCH_LIFT, z)))
				data.append(Color(0.0, 1.0, 0.0, 0.0))
		z -= RIB_STEP
	z = PLATE_Z.x
	while z >= PLATE_Z.y:
		for side: float in [-1.0, 1.0]:
			# a joint's width runs along its patch's z
			places.append(Transform3D(Basis.from_scale(Vector3(foot * 0.5, 1.0, SEAM_WIDTH * 0.5)),
				Vector3(side * foot * 0.5, FLOOR_Y + PATCH_LIFT * 0.5, z)))
			data.append(Color(0.0, 0.0, 1.0, 0.0))
			places.append(Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis.from_scale(Vector3(PLATE.y * 0.5, 1.0, SEAM_WIDTH * 0.5)),
				Vector3(side * PLATE.x, FLOOR_Y + PATCH_LIFT * 0.5, z - PLATE.y * 0.5)))
			data.append(Color(0.0, 0.0, 1.0, 0.0))
		z -= PLATE.y
	var patch := PlaneMesh.new()
	patch.size = Vector2(2.0, 2.0)
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = patch
	multimesh.instance_count = places.size()
	for i in places.size():
		multimesh.set_instance_transform(i, places[i])
		multimesh.set_instance_custom_data(i, data[i])
	_patch_material = ShaderMaterial.new()
	_patch_material.shader = FLOOR_PATCH
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	instance.material_override = _patch_material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)

## One MultiMesh of a model at these places, with the scenery's material.
func _add_model(model: PackedScene, places: Array[Transform3D], material: Material) -> MultiMesh:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = LaserFixtures._model_mesh(model)
	multimesh.instance_count = places.size()
	for i in places.size():
		multimesh.set_instance_transform(i, places[i])
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	return multimesh

## Hanging scaffold i's boxes (FRAME_Z order) in its place: its cables (the model and tool box are drawn apart).
static func _scaffold(i: int) -> Array[Transform3D]:
	var boxes: Array[Transform3D] = []
	var z: float = FRAME_Z[i]
	var top := SCAFFOLD_Y
	# the cables, up past the ceiling from the deck's lugs
	for cx in [-CABLE_X, CABLE_X]:
		var ceiling := BORE_CENTRE_Y + sqrt(BORE_RADIUS * BORE_RADIUS - cx * cx)
		for edge in [-0.5, 0.5]:
			var cz: float = z + edge * SCAFFOLD.z
			boxes.append(_box(Vector3(cx, (top + ceiling) * 0.5, cz), Vector3(CABLE, ceiling - top, CABLE)))
	return boxes

## Half the bore's width at a height.
static func bore_half_width(y: float) -> float:
	return sqrt(BORE_RADIUS * BORE_RADIUS - pow(BORE_CENTRE_Y - y, 2.0))

## Where a point at `angle` round a rib (0 straight down, increasing up the right wall) sits, and the rib box there.
static func _rib_box(z: float, angle: float, length: float, size: Vector2) -> Transform3D:
	var dir := Vector3(sin(angle), -cos(angle), 0.0)
	var tangent := Vector3(cos(angle), sin(angle), 0.0)
	var basis := Basis(tangent * length, -dir * size.x, Vector3(0.0, 0.0, size.y))
	return Transform3D(basis, Vector3(0.0, BORE_CENTRE_Y, z) + dir * BORE_RADIUS)

## The ribs: a ring of segments every RIB_STEP from RIB_NEAR to RIB_FAR (the model's places, unscaled).
static func _ribs() -> Array[Transform3D]:
	var boxes: Array[Transform3D] = []
	var length := TAU * BORE_RADIUS / RIB_SEGMENTS * 1.06
	var z := RIB_NEAR
	while z >= RIB_FAR:
		for i in RIB_SEGMENTS:
			if _above_floor(TAU * (i + 0.5) / RIB_SEGMENTS):
				boxes.append(_rib_box(z, TAU * (i + 0.5) / RIB_SEGMENTS, length, RIB).orthonormalized())
		z -= RIB_STEP
	return boxes

## Whether the rib box at `angle` round the ring stands above the tunnel's floor (the ones under it are left out).
static func _above_floor(angle: float) -> bool:
	return BORE_CENTRE_Y - BORE_RADIUS * cos(angle) > FLOOR_Y

## The floor plate, one slab for each bay between two ribs (cut per bay so the haze, worked out per vertex, changes
## along it), reaching the lowest lining panels.
static func _floor() -> Array[Transform3D]:
	var boxes: Array[Transform3D] = []
	var lowest := 0
	while not _above_floor(TAU * (lowest + 0.5) / RIB_SEGMENTS):
		lowest += 1
	var half := (BORE_RADIUS + RIB.x) * sin(TAU * lowest / RIB_SEGMENTS)
	var z := RIB_NEAR
	while z > RIB_FAR:
		boxes.append(_box(Vector3(0.0, FLOOR_Y - 0.5, z - RIB_STEP * 0.5), Vector3(half * 2.0, 1.0, RIB_STEP)))
		z -= RIB_STEP
	return boxes

## The bore's far end closed by a dark plug just past RIB_FAR, END_PLUG deep: open, it showed a grey disc of sky right where
## the notes come out (stage review, 2026-12-24).
const END_PLUG := 2.0

## The end plug's box (see END_PLUG).
static func _end_plug() -> Transform3D:
	var size := (BORE_RADIUS + RIB.x) * 2.0
	return _box(Vector3(0.0, BORE_CENTRE_Y, RIB_FAR - RIB.y - END_PLUG * 0.5), Vector3(size, size, END_PLUG))

## The lining panels' places (unscaled), one per segment for each bay.
static func _lining() -> Array[Transform3D]:
	var boxes: Array[Transform3D] = []
	var length := TAU * BORE_RADIUS / RIB_SEGMENTS * 1.06
	var z := RIB_NEAR
	while z > RIB_FAR:
		var mid := z - RIB_STEP * 0.5
		for i in RIB_SEGMENTS:
			var angle := TAU * (i + 0.5) / RIB_SEGMENTS
			if _above_floor(angle):
				var t := _rib_box(mid, angle, length, Vector2(LINING, RIB_STEP))
				t.origin -= t.basis.y.normalized() * (RIB.x + LINING) * 0.5
				boxes.append(t.orthonormalized())
		z -= RIB_STEP
	return boxes

## The catwalk spans' places along both walls (the left ones turned half round, their wall side out).
static func _catwalks() -> Array[Transform3D]:
	var places: Array[Transform3D] = []
	var z := CATWALK.z - CATWALK_SPAN * 0.5
	while z > CATWALK.w:
		places.append(Transform3D(Basis.IDENTITY, Vector3(catwalk_x(), CATWALK.x, z)))
		places.append(Transform3D(Basis(Vector3.UP, PI), Vector3(-catwalk_x(), CATWALK.x, z)))
		z -= CATWALK_SPAN
	return places

## How far from the track the right catwalk's middle is: its wall edge on the lining's face.
static func catwalk_x() -> float:
	return sqrt(pow(BORE_RADIUS + RIB.x * 0.5, 2.0) - pow(BORE_CENTRE_Y - CATWALK.x, 2.0)) - CATWALK.y * 0.5

## The rib strips' MultiMesh: a segment on each rib box's inner face in the upper part of the ring, custom data x its
## order far to near (0 the farthest rib), so the tunnel's test lights run from far to near as `level` rises.
func _add_rib_strips() -> void:
	var spots: Array[Transform3D] = []
	var data: Array[Color] = []
	var length := TAU * BORE_RADIUS / RIB_SEGMENTS
	var count := int((RIB_NEAR - RIB_FAR) / RIB_STEP) + 1
	var z := RIB_NEAR
	var n := 0
	while z >= RIB_FAR:
		for i in RIB_SEGMENTS:
			var angle := TAU * (i + 0.5) / RIB_SEGMENTS
			var from_floor := minf(angle, TAU - angle) / PI
			if from_floor < RIB_STRIP_FROM or not _above_floor(angle):
				continue
			var t := _rib_box(z, angle, length, Vector2(1.0, 1.0))
			var inward := t.basis.y.normalized()
			var basis := Basis(t.basis.x.normalized() * length * 0.9, inward * RIB_STRIP.y, Vector3(0.0, 0.0, RIB_STRIP.x))
			spots.append(Transform3D(basis, t.origin + inward * (RIB.x * 0.5 + RIB_STRIP.y * 0.5)))
			var from_eye := t.origin - Vector3(0.0, EYE_Y, Constants.PLAYER_Z)
			var off_lane := rad_to_deg(from_eye.angle_to(Vector3.FORWARD))
			data.append(Color(1.0 - float(n) / maxf(count - 1, 1), 0.0, 1.0 - smoothstep(RIB_DIM_DEG.x, RIB_DIM_DEG.y, off_lane), 0.0))
		z -= RIB_STEP
		n += 1
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = BoxMesh.new()
	multimesh.instance_count = spots.size()
	for i in spots.size():
		multimesh.set_instance_transform(i, spots[i])
		multimesh.set_instance_custom_data(i, data[i])
	rib_strip_material = ShaderMaterial.new()
	rib_strip_material.shader = ARCH_STRIP
	rib_halo_material = ShaderMaterial.new()
	rib_halo_material.shader = STRIP_HALO
	rib_halo_material.set_shader_parameter(&"reach", RIB_HALO.x)
	rib_halo_material.set_shader_parameter(&"glow", RIB_HALO.y)
	rib_halo_material.set_shader_parameter(&"pitch", 1.0 / 0.9)
	rib_strip_material.next_pass = rib_halo_material
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	instance.material_override = rib_strip_material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)

## The light rooms' MultiMesh: a block of lit air under each scaffold in LIGHT_ROOMS (LightRoom.gdshader).
func _add_light_rooms() -> void:
	var top := SCAFFOLD_Y - SCAFFOLD.y - LAMPS_UNDER
	var half := Vector3(LIGHT_ROOM_SIZE.x, top - FLOOR_Y, LIGHT_ROOM_SIZE.y) * 0.5
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = _light_room_mesh(half)
	multimesh.instance_count = LIGHT_ROOMS.size()
	for i in LIGHT_ROOMS.size():
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(0.0, FLOOR_Y + half.y, FRAME_Z[LIGHT_ROOMS[i]])))
		multimesh.set_instance_custom_data(i, Color(1.0, 0.0, 0.0, 0.0))
	_light_rooms = multimesh
	light_room_material = ShaderMaterial.new()
	light_room_material.shader = LIGHT_ROOM
	light_room_material.set_shader_parameter(&"half_size", half)
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	instance.material_override = light_room_material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)

## A light room's mesh, `half` its size, about its centre: the grids the shader lights, UV.x telling them apart: the
## air's near face (0), the lamps under the deck (1, UV.y 0 on a lamp's outline and 1 on its core) and the pool just over the floor (2).
static func _light_room_mesh(half: Vector3) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cells := LIGHT_ROOM_CELLS
	_add_grid(st, 0.0, Vector3(-half.x, -half.y, half.z), Vector3(half.x * 2.0, 0.0, 0.0), Vector3(0.0, half.y * 2.0, 0.0), cells.x, cells.y)
	for i in LAMPS:
		_add_lamp(st, Vector3((i - (LAMPS - 1) * 0.5) * (LAMP_SIZE.x + LAMP_GAP), half.y, 0.0))
	_add_grid(st, 2.0, Vector3(-half.x, 0.01 - half.y, -half.z), Vector3(half.x * 2.0, 0.0, 0.0), Vector3(0.0, 0.0, half.z * 2.0), cells.x, cells.z)
	st.index()
	return st.commit()

## Adds a lamp about its centre: a flat core and the rim round it.
static func _add_lamp(st: SurfaceTool, centre: Vector3) -> void:
	var outer: Array[Vector3] = []
	var inner: Array[Vector3] = []
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var out := corner * LAMP_SIZE * 0.5
		outer.append(centre + Vector3(out.x, 0.0, out.y))
		out -= corner * LAMP_RIM
		inner.append(centre + Vector3(out.x, 0.0, out.y))
	st.set_uv(Vector2(1.0, 1.0))
	for i: int in [0, 1, 2, 0, 2, 3]:
		st.add_vertex(inner[i])
	for i in 4:
		var j := (i + 1) % 4
		for v: Array in [[outer[i], 0.0], [outer[j], 0.0], [inner[j], 1.0], [outer[i], 0.0], [inner[j], 1.0], [inner[i], 1.0]]:
			st.set_uv(Vector2(1.0, v[1]))
			st.add_vertex(v[0])

## Adds a flat grid of `across` by `up` cells from a corner along two edges, its UV.x set to `layer`.
static func _add_grid(st: SurfaceTool, layer: float, corner: Vector3, edge_u: Vector3, edge_v: Vector3, across: int, up: int) -> void:
	st.set_uv(Vector2(layer, 0.0))
	for v in up:
		for u in across:
			for c: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0)]:
				st.add_vertex(corner + edge_u * (float(u + c.x) / across) + edge_v * (float(v + c.y) / up))

## Where moving head i of `count` stands: at the front of a scaffold's deck, pairs either side of the track.
static func moving_head_spot(i: int, count: int) -> Vector3:
	@warning_ignore("integer_division")
	var per_side := count / 2
	var side := -1.0 if i < per_side else 1.0
	var j := i % per_side
	var scaffold := FRAME_Z.size() - 1 - (j % (FRAME_Z.size() - 1))
	return Vector3(side * HEAD_X[j % 2], SCAFFOLD_Y + LaserFixtures.YOKE_FOOT, FRAME_Z[scaffold] + HEAD_FORWARD)

## Where the lit length of the deck's front toe board is, from the moving head behind it.
static func lit_toe_offset() -> Vector3:
	return Vector3(0.0, LIT_TOE.y * 0.5 - LaserFixtures.YOKE_FOOT, SCAFFOLD.z * 0.5 - HEAD_FORWARD)

## Where the lit railing beside follow spot i of `count` is, from the spot: on the catwalk's open side, right below the lamp
## as the player sees it.
static func lit_rail_offset(i: int, count: int) -> Vector3:
	var spot := follow_spot(i, count)
	var across := CATWALK.y * 0.5
	return Vector3(-signf(spot.x) * across, LIT_RAIL_UP - FOLLOW_SPOT_PIVOT, (Constants.PLAYER_Z - spot.z) / absf(spot.x) * across)

## Where follow spot i of `count` stands: on a wall catwalk, the first half on the left.
static func follow_spot(i: int, count: int) -> Vector3:
	@warning_ignore("integer_division")
	var per_side := count / 2
	var side := -1.0 if i < per_side else 1.0
	var j := i % per_side
	var x := side * catwalk_x()
	return Vector3(x, CATWALK.x + FOLLOW_SPOT_PIVOT, lerpf(CATWALK.z - 6.0, CATWALK.w + 10.0, float(j) / maxf(per_side - 1, 1)))

## How much of the show has been built, 0 to 1: scaffolds whose share is reached go up, the rest down.
func set_built(built: float) -> void:
	var count := FRAME_Z.size()
	for i in count:
		# FRAME_Z runs near to far; the far scaffolds go up first
		var share := lerpf(FIRST_FRAME_AT, LAST_FRAME_AT, float(count - 1 - i) / maxf(count - 1, 1))
		_target[i] = 1.0 if built >= share else 0.0

func _process(delta: float) -> void:
	for i in _lift.size():
		if _lift[i] == _target[i]:
			continue
		_lift[i] = move_toward(_lift[i], _target[i], delta / RISE_SECONDS)
		var up := FLY * (1.0 - smoothstep(0.0, 1.0, _lift[i]))
		for b in BOXES_PER_SCAFFOLD:
			var box := _boxes[i * BOXES_PER_SCAFFOLD + b]
			_multimesh.set_instance_transform(i * BOXES_PER_SCAFFOLD + b, Transform3D(box.basis, box.origin + Vector3.UP * up))
		_scaffolds.set_instance_transform(i, _scaffold_place(i, up))
		_tool_boxes.set_instance_transform(i, _tool_box_place(i, up))
		var room := LIGHT_ROOMS.find(i)
		if room >= 0:
			_light_rooms.set_instance_custom_data(room, Color(smoothstep(LIGHT_ROOM_FROM, 1.0, _lift[i]), up, 0.0, 0.0))

## Where scaffold i's tool box stands, `up` metres above its place: a different spot along the deck on each.
static func _tool_box_place(i: int, up: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(SCAFFOLD.x * (fmod(i * 0.37, 0.8) - 0.4), SCAFFOLD_Y + up, FRAME_Z[i] - SCAFFOLD.z * 0.25))

## Where scaffold model i stands, `up` metres above its place.
static func _scaffold_place(i: int, up: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(0.0, SCAFFOLD_Y + up, FRAME_Z[i]))

## How far above its place the scaffold with a head at this z is now (0 when in place or when no scaffold is there):
## EventDriver keeps its heads on it on the way, their beams off until it is in place.
func drop_at(z: float) -> float:
	for i in FRAME_Z.size():
		if absf(FRAME_Z[i] - z) < SCAFFOLD.z * 0.5:
			return FLY * (1.0 - smoothstep(0.0, 1.0, _lift[i]))
	return 0.0

## Gives the light rooms, and the tunnel round them, this light.
func set_room_light(color: Color) -> void:
	light_room_material.set_shader_parameter(&"light_color", color)
	var lit := 0.0
	for i in LIGHT_ROOMS:
		lit += smoothstep(LIGHT_ROOM_FROM, 1.0, _lift[i]) / LIGHT_ROOMS.size()
	_solid_material.set_shader_parameter(&"room_light", color * lit)
	_patch_material.set_shader_parameter(&"light_color", color * lit)

## True while every scaffold is in place.
func standing() -> bool:
	return _lift.count(1.0) == _lift.size()

## A unit box scaled to size and placed at centre.
static func _box(centre: Vector3, size: Vector3) -> Transform3D:
	return Transform3D(Basis.from_scale(size), centre)

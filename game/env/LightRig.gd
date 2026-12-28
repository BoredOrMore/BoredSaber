class_name LightRig
extends RefCounted
## Where each stage hangs the map's five light groups (EventDriver): the lasers' fixtures and the square bars placed on
## the stage's own structure, the sky's distance, the haze's key light and the beams' width per stage. Moved out of
## event_driver.gd as is; the light show itself (colours, flashes, the build-up) stays there.

var _d: EventDriver

func _init(driver: EventDriver) -> void:
	_d = driver

## Each environment hangs the same five light groups (so a map's light show still drives them) on its own rig, so
## the stages don't all look alike: Classic keeps Beat Saber's layout; Neon Grid hangs them on its arches' building site
## (NeonGridRig: floodlights at the footings, survey beacons, the crane's work lights, strips along the arches); Night City sweeps its waving lasers like searchlights from far beside the track and crosses its
## diagonal beams from rooftop height; Pulse Void stands its floodlights on the dish's feed legs and its beacons on masts
## at the rim (PulseVoid). Every beam starts at its fixture and turns around it (game/AGENTS.md). Positions in metres, untuned.
## Each side's fan: from its stage, leaning RIG_FAN_MIN_DEG..RIG_FAN_MAX_DEG away from the track (never toward the sun).
const RIG_FAN_MIN_DEG := 5.0
const RIG_FAN_MAX_DEG := 70.0

## the sky sphere drawn this many times as far in Neon Grid, behind the arches (950 m, inside the camera's 1024 m far plane)
const NEON_SKY_SCALE := 9.5
const RAIL_BASIS := Basis(Vector3(1.0, 0.0, 0.0), Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.0, 0.3))
## Night City's square bars trim the buildings' roof edges facing the track, as architectural accent light: this far
## below the roof and off the inner face
const ROOF_TRIM_DROP := 0.15
const ROOF_TRIM_OFFSET := 0.2
## Metal Factory: the energy strips' centres along each rail (each 9.6 m long with RAIL_BASIS), just above the rail's
## top so they don't flicker into it
const FACTORY_STRIP_Z: Array[float] = [-8.0, -22.0, -36.0]
const FACTORY_STRIP_LIFT := 0.01
## and their width and brightness, parts of the bars' own (EventDriver.FACTORY_STRIP_QUIET dims them further; untuned)
const FACTORY_STRIP := Vector2(0.6, 1.0)

## each laser's and the square bars' Classic transform, put back before another rig is hung
var classic_places := {}

## Night City's canyon (NightCityRig, blockout): the wall side's lights on the tower wall's face, the open side's on
## the low roofs. The diagonal lasers cross over the canyon from both; the waving lasers are searchlights on the wall's
## face at several heights and on the low roofs; the horizontal square bars alternate between trims on the low roofs'
## inner edges and billboards on the wall's face; the vertical ones are left out. Heights in metres, untuned.

const CANYON_SKY_SCALE := 9.5

const CANYON_BILLBOARD_Y := [22.0, 30.0, 46.0, 58.0]

func _hang_canyon(waving: Array[Node3D]) -> void:
	var w := NightCityRig.WALL_SIDE
	var o := -w
	var towers := NightCityRig.TOWERS
	var roofs := NightCityRig.LOW_ROOFS
	var pairs := _d.diagonal_lasers.size() >> 1
	for i in _d.diagonal_lasers.size():
		var j := i % pairs
		if i < pairs:
			# on the maintenance platforms out of the tower wall (NightCityRig.wall_diagonal_spot)
			aim(_d.diagonal_lasers[i], NightCityRig.wall_diagonal_spot(j, pairs), Vector3(o * 0.6, 1.0, -0.1))
		else:
			aim(_d.diagonal_lasers[i], roof_beam_spot(j % roofs.size()), ROOF_BEAM_LEAN)
	@warning_ignore("integer_division")
	var half := waving.size() / 2
	for i in waving.size():
		var j := i % half
		if (i < half) == (w < 0.0):
			waving[i].global_position = NightCityRig.wall_searchlight_spot(j)
		else:
			var r: Vector4 = roofs[j % roofs.size()]
			waving[i].global_position = Vector3(o * (r.x + NightCityRig.LOW_ROOF_DEPTH * 0.6), r.w + LaserFixtures.YOKE_FOOT, (r.y + r.z) * 0.5)
	var k := 0
	for bar in square_bars():
		if bar.get_parent() != _d.square_lasers_holder:
			bar.visible = false
			continue
		var j := k >> 1
		if k % 2 == 0:
			var r: Vector4 = roofs[j % roofs.size()]
			bar.global_transform = Transform3D(RAIL_BASIS, Vector3(o * (r.x - ROOF_TRIM_OFFSET), r.w - ROOF_TRIM_DROP, (r.y + r.z) * 0.5))
		else:
			var t: Vector4 = towers[j % towers.size()]
			bar.global_transform = Transform3D(RAIL_BASIS, Vector3(w * (t.x - ROOF_TRIM_OFFSET),
				CANYON_BILLBOARD_Y[j % CANYON_BILLBOARD_Y.size()], lerpf(t.y, t.z, 0.25 + 0.15 * j)))
		k += 1


## Each stage's key light for the fog's in-scattering (fog_light.gdshaderinc): the way to it from the player (x, y, z)
## and how strongly the haze brightens toward it (w). Classic: the stage ahead and above; Neon Grid: the sun on the
## horizon; Night City: the glow at the canyon's far end, a little toward the open side; Pulse Void: the tunnel's
## bright end; Metal Factory: the gear pit ahead, gently. Halved with the fog (owner, 2026-10-26). Untuned.
const FOG_KEYS := {
	"classic": Vector4(0.0, 0.3, -1.0, 0.06),
	"neon_grid": Vector4(0.0, 0.12, -1.0, 0.1),
	"night_city": Vector4(0.2, 0.1, -1.0, 0.075),
	"pulse_void": Vector4(0.0, 0.0, -1.0, 0.1),
	"metal_factory": Vector4(0.0, 0.05, -1.0, 0.04),
	# Henge: the glow low on the horizon all round, gently (HengeSky.gdshader)
	"henge": Vector4(0.0, 0.05, -1.0, 0.04),
	# Monolith: the horizon's glow behind the slab, 30 degrees left of ahead, gently (MonolithSky.gdshader)
	"monolith": Vector4(-0.5, 0.05, -0.866, 0.06),
	# Veil, Lumia, Meridian: the horizon straight ahead, gently (their skies)
	"veil": Vector4(0.0, 0.05, -1.0, 0.05),
	"lumia": Vector4(0.0, 0.05, -1.0, 0.05),
	"meridian": Vector4(0.0, 0.05, -1.0, 0.05),
}

## the light-and-motion stages (blockouts 2026-12-27): no square bars; Meridian has no beams at all
const LIGHT_STAGES := ["veil", "lumia", "meridian"]
## Lumia's beams: how thick the air they fade into is, a part of the beams' own (untuned)
const LUMIA_BEAM_FOG := 0.25

## Monolith's diagonal beams: how far they lean out from the slab's face as they rise (untuned)
const MONOLITH_LEAN := -0.08

## the stages with quieter beams: their width and brightness, parts of the beams' own (untuned)
const QUIET_BEAMS: Dictionary[String, Vector2] = {"pulse_void": Vector2(0.5, 0.55), "classic": Vector2(1.0, 0.35), "night_city": Vector2(0.7, 0.6)}
## Night City's diagonal lasers on the low roofs stand this far along their roof (0 its near end, 1 its far end), so the
## nearest one isn't a thick bar beside the player that outshines the notes (untuned)
const ROOF_BEAM_ALONG := 0.85
## the least each roof's stands to the side of the lane's end, as across over ahead (stage review, 2026-12-24: 16 degrees for
## the farthest, spread out to the nearest so they don't bunch up), and which way the beams lean: up and over the street
const ROOF_BEAM_ASIDE: Array[float] = [0.4, 0.42, 0.35, 0.287]
const ROOF_BEAM_LEAN := Vector3(0.4 * NightCityRig.WALL_SIDE, 1.0, 0.05)
## the lamp housing under each Night City beam (LaserFixtures.set_foot): its size; it stands on the roof or platform
## with the fixture's yoke in it. The roofs stand 40-200 m off, where the fixture alone is under a pixel. Untuned.
const CITY_HOUSING := Vector3(1.4, 0.5, 1.4)
## a light under this luminance counts as dark (hold_light)
const LIT_FROM := 0.02
## each beam material's own width and brightness, put back on the other stages
var _beam_rest := {}


## The waving lasers' fixtures, left side first.
func waving_lasers() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for holder: Node3D in [_d.left_waving_lasers_holder, _d.right_waving_lasers_holder]:
		for child in holder.get_children():
			if child is Node3D and not child is AnimationPlayer:
				out.append(child as Node3D)
	return out

## The square bars: the horizontal ones (children of the holder) first, then the vertical ones of each side.
func square_bars() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for node in _d.square_lasers_holder.find_children("*", "MeshInstance3D", true, false):
		out.append(node as Node3D)
	return out

## Where Night City's beam on low roof `roof` (of NightCityRig.LOW_ROOFS) stands: at the roof's edge over the street, or as
## far in as keeps its foot ROOF_BEAM_ASIDE off the lane's end, where the notes come out.
static func roof_beam_spot(roof: int) -> Vector3:
	var r := NightCityRig.LOW_ROOFS[roof]
	var z := lerpf(r.y, r.z, ROOF_BEAM_ALONG)
	return Vector3(-NightCityRig.WALL_SIDE * maxf(r.x, (Constants.PLAYER_Z - z) * ROOF_BEAM_ASIDE[roof]), r.w + LaserFixtures.YOKE_FOOT, z)

## Aims a laser fixture from a point along a direction, keeping its beam length (local z scale).
static func aim(laser: Node3D, from: Vector3, direction: Vector3) -> void:
	var length := laser.global_transform.basis.z.length()
	var aim := Basis.looking_at(direction.normalized(), Vector3.UP if absf(direction.normalized().y) < 0.99 else Vector3.FORWARD)
	laser.global_transform = Transform3D(Basis(aim.x, aim.y, aim.z * length), from)


## A light to hold on to when it goes dark: `last`, the one held so far, in the hue of `now` while that is lit, as bright as
## it has been. So a fade to black leaves the light at its brightest, not its last flicker.
static func hold_light(last: Color, now: Color) -> Color:
	var level := now.get_luminance()
	return now * maxf(last.get_luminance() / level, 1.0) if level > LIT_FROM else last

## Sets the square bars to `level` of their brightness on this stage (Metal Factory's rail strips, EventDriver).
func dim_bars(level: float) -> void:
	_d.square_lasers_material.set_shader_parameter(&"brightness", float(_beam_rest[_d.square_lasers_material][1]) * level)

## Sets the lasers' beams to `level` of their brightness on this stage (Night City before a drop, EventDriver).
func dim_beams(level: float) -> void:
	var quiet: Vector2 = QUIET_BEAMS.get(_d.environment, Vector2.ONE)
	for material: ShaderMaterial in [_d.diagonal_lasers_material, _d.left_waving_lasers_material, _d.right_waving_lasers_material]:
		material.set_shader_parameter(&"brightness", float(_beam_rest[material][1]) * quiet.y * level)

## Hangs the lights on the environment's rig (see RIG_FAN_MIN_DEG).
func apply(id: String) -> void:
	for node: Node3D in classic_places:
		if node == _d.square_lasers_holder:
			node.transform = classic_places[node]
		else:
			node.global_transform = classic_places[node]
			if node is MeshInstance3D:
				# a square bar a rig left out
				node.visible = true
	var waving := waving_lasers()
	@warning_ignore("integer_division")
	var half := waving.size() / 2
	# Metal Factory has no beams: the diagonal and waving lasers' light glows in its wall vents. The beam meshes are hidden
	# rather than their holders, which the light events show and hide.
	for laser: Node3D in _d.diagonal_lasers + waving:
		for beam in laser.get_children():
			if beam is MeshInstance3D:
				(beam as MeshInstance3D).visible = id != "metal_factory" and id != "meridian"
	# the sky sphere (100 m) would hide the canyon's far city and landmark tower (to 800 m out) and Neon Grid's arches:
	# there it is drawn CANYON_SKY_SCALE or NEON_SKY_SCALE times as far; elsewhere at its size, where it hides the beams'
	# far ends
	var sky_scale := 1.0
	if id == "night_city":
		sky_scale = CANYON_SKY_SCALE
	elif id == "neon_grid" or id == "classic" or id == "pulse_void" or id == "henge" or id == "monolith" or id in LIGHT_STAGES:
		# Classic's tunnel runs 600 m ahead (ClassicRig): the sky behind its far end
		sky_scale = NEON_SKY_SCALE
	(_d.get_node(^"Level/Sphere") as Node3D).scale = Vector3.ONE * sky_scale
	# the haze lit from the stage's key light (fog_light.gdshaderinc)
	var key: Vector4 = FOG_KEYS.get(id, Vector4(0.0, 0.0, -1.0, 0.0))
	var key_dir := Vector3(key.x, key.y, key.z).normalized()
	RenderingServer.global_shader_parameter_set(&"fog_key", Vector4(key_dir.x, key_dir.y, key_dir.z, key.w))
	# Pulse Void's beams narrower and dimmer, so the dish's lights lead and the notes stay brightest (Light rule 1; owner,
	# 2026-10-25: too bright), and Classic's and Night City's dimmer, so their lit
	# air leads (owner, 2026-12-23: areas of light, not lines);
	# the rest keep the beams' own width and brightness
	for material: ShaderMaterial in [_d.diagonal_lasers_material, _d.left_waving_lasers_material, _d.right_waving_lasers_material,
			_d.square_lasers_material]:
		if not _beam_rest.has(material):
			# a value the material doesn't set is the shader's own default
			var rest_of := func(param: StringName) -> float:
				var value: Variant = material.get_shader_parameter(param)
				if value == null:
					value = RenderingServer.shader_get_parameter_default(material.shader.get_rid(), param)
				# the dummy renderer (headless runs) knows no defaults: NeonRibbon.gdshader's, kept in step by hand
				return value if value != null else {&"width": 0.4, &"brightness": 3.5, &"fog_density": 0.005}[param]
			_beam_rest[material] = [rest_of.call(&"width"), rest_of.call(&"brightness"), rest_of.call(&"fog_density")]
		var rest: Array = _beam_rest[material]
		var quiet: Vector2 = QUIET_BEAMS.get(id, Vector2.ONE)
		if material == _d.square_lasers_material:
			quiet = FACTORY_STRIP if id == "metal_factory" else Vector2.ONE
		material.set_shader_parameter(&"width", rest[0] * quiet.x)
		material.set_shader_parameter(&"brightness", rest[1] * quiet.y)
		# Lumia's beams stand on the horizon, 400 m out: thinner air, or they fade before they show
		material.set_shader_parameter(&"fog_density", rest[2] * LUMIA_BEAM_FOG if id == "lumia" else rest[2])
	# Classic's waving lasers leave from follow spots, every other laser from a moving head (LaserFixtures)
	for i in waving.size():
		_d._fixtures.set_kind(_d.diagonal_lasers.size() + i, LaserFixtures.FOLLOW_SPOT if id == "classic" else LaserFixtures.MOVING_HEAD)
	_d._fixtures.clear_feet()
	match id:
		"classic":
			# the giant test tunnel (ClassicRig): moving heads standing on the hanging scaffolds' decks, follow spots on the wall
			# catwalks, the square bars' light in the rooms under the scaffolds' decks (LightRoom.gdshader), so the bars are
			# left out; the lasers keep their Classic aim
			for i in _d.diagonal_lasers.size():
				_d.diagonal_lasers[i].global_position = ClassicRig.moving_head_spot(i, _d.diagonal_lasers.size())
			for i in waving.size():
				waving[i].global_position = ClassicRig.follow_spot(i, waving.size())
				_d._fixtures.set_foot(_d.diagonal_lasers.size() + i, ClassicRig.lit_rail_offset(i, waving.size()), ClassicRig.LIT_RAIL)
			for bar in square_bars():
				bar.visible = false
		"neon_grid":
			# the diagonal lasers: floodlights at B's footing (left) and C's (right), fanning up and away from the sun
			var per_side := _d.diagonal_lasers.size() >> 1
			var bases := NeonGridRig.floodlight_bases()
			for i in _d.diagonal_lasers.size():
				var side := -1.0 if i < per_side else 1.0
				var a := deg_to_rad(lerpf(RIG_FAN_MIN_DEG, RIG_FAN_MAX_DEG, float(i % per_side) / maxi(per_side - 1, 1)))
				aim(_d.diagonal_lasers[i], bases[0 if side < 0.0 else 1] + Vector3(0.0, 1.0, 0.0), Vector3(side * sin(a), cos(a), -0.15))
			# the waving lasers: survey beacons on the masts (left), the crane's work lights (right)
			var crane := NeonGridRig.crane_lights(waving.size() - half)
			for i in waving.size():
				if i < half:
					var m := NeonGridRig.SURVEY_MASTS[i % NeonGridRig.SURVEY_MASTS.size()]
					waving[i].global_position = Vector3(m.x, m.z, m.y)
				else:
					waving[i].global_position = crane[i - half]
			# the square bars' light goes to the arches' strips (NeonGridRig, ArchStrip.gdshader); the bars themselves are
			# left out
			for bar in square_bars():
				bar.visible = false
		"night_city":
			_hang_canyon(waving)
			for i in _d.diagonal_lasers.size() + waving.size():
				_d._fixtures.set_foot(i, Vector3.DOWN * (LaserFixtures.YOKE_FOOT - CITY_HOUSING.y * 0.5), CITY_HOUSING)
		"pulse_void":
			# the giant receiving dish (PulseVoid): floodlights on the feed legs, beacons on the rim masts; the dish's seam rows
			# carry the square bars' light (_update_strips), so the bars are left out
			for i in _d.diagonal_lasers.size():
				_d.diagonal_lasers[i].global_position = PulseVoid.leg_floodlight(i, _d.diagonal_lasers.size())
			for i in waving.size():
				waving[i].global_position = PulseVoid.rim_beacon(i, waving.size())
			for bar in square_bars():
				bar.visible = false
		"henge":
			# the ring of monoliths (HengeRig, blockout): the diagonal lasers' beams straight up from slab tops round the
			# circle, the waving lasers' on the slabs between; the slabs' edge strips carry the left and right lasers' light
			# (EventDriver), so the square bars are left out
			var diagonal := _d.diagonal_lasers.size()
			for i in diagonal:
				var top := HengeRig.slab_top(roundi(float(i) * HengeRig.SLAB_COUNT / diagonal) % HengeRig.SLAB_COUNT)
				aim(_d.diagonal_lasers[i], top, Vector3.UP)
			for i in waving.size():
				waving[i].global_position = HengeRig.slab_top(
					roundi((i + 0.5) * HengeRig.SLAB_COUNT / waving.size()) % HengeRig.SLAB_COUNT)
			for bar in square_bars():
				bar.visible = false
		"monolith":
			# the slab (MonolithRig, blockout): the diagonal lasers' fixtures across its ledge above the clouds, beams up
			# its face leaning out a little, the waving lasers' between them; its face carries the square bars' light
			# (EventDriver), so the bars are left out
			var diagonal := _d.diagonal_lasers.size()
			for i in diagonal:
				aim(_d.diagonal_lasers[i], MonolithRig.ledge_spot((i + 0.5) / diagonal), MonolithRig.up_face(MONOLITH_LEAN))
			for i in waving.size():
				waving[i].global_position = MonolithRig.ledge_spot((i + 1.0) / (waving.size() + 1.0))
			for bar in square_bars():
				bar.visible = false
		"veil":
			# two curtains of light (VeilRig, blockout): the diagonal lasers' beams rise from the seams' near ends to meet over
			# the track ahead, the waving lasers' fixtures stand at the seams' far ends; the curtains, seams and horizon carry
			# the rest (EventDriver._update_light_stage), so the square bars are left out
			var diagonal := _d.diagonal_lasers.size()
			for i in diagonal:
				var foot := VeilRig.beam_foot(i, diagonal)
				aim(_d.diagonal_lasers[i], foot, VeilRig.beam_way(foot))
			for i in waving.size():
				waving[i].global_position = VeilRig.far_spot(i, waving.size())
			for bar in square_bars():
				bar.visible = false
		"lumia":
			# the horizon that sings (LumiaRig, blockout): the waving lasers stand on the horizon and swing as the sky lines,
			# drawn SKY_LINE_STRETCH times as long; the diagonal lasers fan up from its middle as a V; no square bars
			var diagonal := _d.diagonal_lasers.size()
			for i in diagonal:
				aim(_d.diagonal_lasers[i], LumiaRig.v_root(), LumiaRig.v_way(i, diagonal))
			for i in waving.size():
				var laser := waving[i]
				laser.global_position = LumiaRig.hinge_spot(i, waving.size())
				laser.scale.z *= LumiaRig.SKY_LINE_STRETCH
			for bar in square_bars():
				bar.visible = false
		"meridian":
			# light crossing a plain (MeridianRig, blockout): no beams (hidden above); the fixtures are put away under the
			# plain, out of sight; no square bars
			var i := 0
			for laser: Node3D in _d.diagonal_lasers + waving:
				laser.global_position = MeridianRig.stowed_spot(i)
				i += 1
			for bar in square_bars():
				bar.visible = false
		"metal_factory":
			# no lasers here: their light glows in the wall vents (MetalFactoryRig.set_vent_colors, _process; the beams are
			# hidden above, the heads in show_scenery_for_mixed_reality and set_background). The horizontal square bars become energy strips flush on the rails' tops; the vertical ones are left out
			var strip := 0
			var per_side := FACTORY_STRIP_Z.size()
			for bar in square_bars():
				if bar.get_parent() != _d.square_lasers_holder:
					bar.visible = false
					continue
				var side := -1.0 if strip < per_side else 1.0
				bar.global_transform = Transform3D(RAIL_BASIS, Vector3(side * MetalFactoryRig.RAIL_X,
						MetalFactoryRig.RAIL_TOP + FACTORY_STRIP_LIFT, FACTORY_STRIP_Z[strip % per_side]))
				strip += 1


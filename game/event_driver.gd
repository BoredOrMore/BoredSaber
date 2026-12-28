extends Node3D
class_name EventDriver

## How far a flash overshoots the base light colour. Kept low: jumps to near-white strain the eyes.
const FLASH_BOOST := 1.6
# sphere shader parameter per light type, so tween steps don't format a name every frame
const INTENSITY_PARAMS: Array[StringName] = [&"bg_0_intensity", &"bg_1_intensity", &"bg_2_intensity", &"bg_3_intensity", &"bg_4_intensity"]
## Air colour with every light off, and how much each lit group tints the haze (sky, distant scenery). Untuned.
const HAZE_BASE := Color(0.01, 0.01, 0.02)
const HAZE_LIGHT_WEIGHT := 0.08
## How far the air's colour leans to grey of the same brightness: haze reveals light, it doesn't paint the scene
## (AGENTS.md "Light", rule 6). Untuned.
const HAZE_NEUTRAL := 0.5
## the lights' colour the scenery takes on (env_light) has all of its hue from this brightness up and none at 0: a weak blue
## on the warm grey rails and blocks read as green (stage review, 2026-12-24). Untuned.
const SPILL_HUE_FROM := 0.6
## In a song the air is an area of light, coloured as Beat Saber's (owner, 2026-12-23): each stage's air with every light
## group lit (lower where it falls on a wide floor, which would outshine the stage: Neon Grid's plain, Pulse Void's dish,
## and Monolith's cloud sea, kept no brighter than the owner's pick of 2026-11-01). Untuned.
const AIR_LIGHT: Dictionary[String, float] = {
	"classic": 0.45,
	"neon_grid": 0.3,
	"night_city": 0.8,
	"pulse_void": 0.35,
	"metal_factory": 0.4,
	"henge": 0.8,
	"monolith": 0.3,
	# the light stages (Veil, Lumia, Meridian) keep the plain air they were reviewed with: their threads and lines are
	# the light, and coloured air would light the black kept behind the notes (Veil: 0.016)
	"veil": 0.0,
	"lumia": 0.0,
	"meridian": 0.0,
}
## how many lit groups fill it to about two thirds (songs light about 3 of the 5 at once, median of 211 top BeatSaver
## maps, and overshoot on flashes: the air stays level through both), and how far it leans to grey. Untuned.
const AIR_FILL := 1.5
const AIR_NEUTRAL := 0.1
## How much of the air's light is gone right where the lane runs (owner, 2026-12-23: notes must stand out, without a dark
## sheet behind them; fog_light.gdshaderinc lane_air): the air is lit from the sides. In Monolith it is the clouds' light
## that goes (owner, 2026-12-25). None in the menus and mixed reality; it comes and goes over LANE_AIR_SECONDS. Untuned.
const LANE_AIR: Dictionary[String, float] = {
	"classic": 0.9,
	"neon_grid": 0.9,
	"night_city": 0.9,
	"pulse_void": 0.9,
	"metal_factory": 0.9,
	"henge": 0.8,
	"monolith": 0.8,
}
const LANE_AIR_SECONDS := 1.0
## A combo milestone (ComboHud) brightens the air for a moment: the haze jumps by this part of itself and fades
## out over COMBO_PULSE_SECONDS. Below the map's own flashes (FLASH_BOOST), so it reads as a bonus, not an event. Untuned.
const COMBO_PULSE := 0.8
const COMBO_PULSE_SECONDS := 0.6
## The higher the combo multiplier, the brighter the air and the laser bars, up to these parts more at x8; a
## broken combo dims them again. Rises slowly, falls faster. Kept small and never flashing, for comfort. Untuned.
const COMBO_HAZE_BOOST := 0.3
const COMBO_LASER_BOOST := 0.2
const COMBO_PULSE_LASER := 0.3
const COMBO_RISE_SECONDS := 1.0
const COMBO_FALL_SECONDS := 0.3
## In the menus the stage waits like a concert before the show: dim lights in a cool house tone that slowly
## "breathe" between MENU_BREATH_LOW and MENU_BREATH_HIGH of their colour (the haze as in play: owner, 2026-10-27, the
## menus as clear as can be), and the
## waving lasers sweeping slowly through it at MENU_LASER_LEVEL from their fixtures at the sides. Slow and dim on
## purpose so the menu still holds the eye: no bright or busy motion in the periphery, and nothing oscillating
## near 0.2 Hz (Apple visionOS HIG, Spatial layout, Motion). All values untuned.
const MENU_BREATH_LOW := 0.3
const MENU_BREATH_HIGH := 0.4
const MENU_BREATH_SECONDS := 12.0
## Settings.atmosphere Eerie: the menu lights breathe lower and slower, and the air is darker, greyer and colder
## (Constants.EERIE_HAZE_TINT). Untuned.
const EERIE_BREATH_LOW := 0.2
const EERIE_BREATH_HIGH := 0.28
const EERIE_BREATH_SECONDS := 20.0
const EERIE_HAZE_DIM := 0.7
const EERIE_HAZE_NEUTRAL := 0.8
const MENU_LASER_LEVEL := 0.2
const MENU_LASER_SWEEP_SECONDS := 30.0
## The house light colour the menu lights lean toward, and how far (0 = note colours only): a near-neutral
## cool grey, like Beat Saber's menu, so the stage doesn't look tinted (saturation about 0.09). Untuned.
const HOUSE_COLOR := Color(0.62, 0.64, 0.68)
## The result moment (root AGENTS.md, Colour rules' exception; owner, 2026-10-28, after Beat Saber's red results room):
## result_mood turns the air to the result's colour, not the screen: the result_air shader global (fog_light.gdshaderinc),
## a fog of FAIL_AIR_DENSITY / CLEAR_AIR_DENSITY per metre, so the scenery goes deeper into it the farther away it is
## (the sky most) and near things keep their own colour. A fail kills the stage lights and brings the danger colour in
## at FAIL_HAZE_LEVEL (about half way at 20 m); a clear warms the air (CLEAR_WARM at CLEAR_HAZE_LEVEL) and bursts
## CLEAR_SPARKS sparks in the note colours and white over the stage, once. Fades in over RESULT_FADE_IN_SECONDS (never a
## flash, WCAG 2.3.1), holds RESULT_HOLD_SECONDS (owner: about 4 s), eases back over RESULT_FADE_OUT_SECONDS. A clear's
## air is no darker than a fail's and leans to the house light (CLEAR_HOUSE_MIX), or it read as a power cut on every stage
## (stage review, 2026-12-24); the scenery goes at most
## CLEAR_AIR_MOST of the way into it, so the stage shows; a fail's goes all the way, as the owner picked. Untuned.
const FAIL_HAZE_LEVEL := 0.35
const FAIL_AIR_DENSITY := 0.035
const CLEAR_WARM := Color(1.0, 0.78, 0.5)
const CLEAR_HOUSE_MIX := 0.4
const CLEAR_HAZE_LEVEL := 0.25
const CLEAR_AIR_DENSITY := 0.02
const CLEAR_AIR_MOST := 0.6
const RESULT_FADE_IN_SECONDS := 1.0
const RESULT_HOLD_SECONDS := 4.0
const RESULT_FADE_OUT_SECONDS := 3.0
const CLEAR_SPARKS := 70
const CLEAR_SPARK_SECONDS := 1.2
## where the two bursts go off (left and right of the score board, above it) and how fast the sparks fly
const CLEAR_SPARK_PLACES: Array[Vector3] = [Vector3(-2.5, 4.0, -6.0), Vector3(2.5, 4.3, -6.5)]
const CLEAR_SPARK_SPEED := Vector2(3.0, 6.0)
const MENU_HOUSE_MIX := 0.85
## Seconds the menu lights take to fade in before they start breathing.
const MENU_FADE_SECONDS := 1.0
## A menu is showing: pre-show lighting (see MENU_BREATH_LOW), rings still.
var menu_focus := false
var _menu_time := 0.0
## The sky draws after every other solid thing, so the GPU skips the parts of it hidden behind the floor,
## the track and the scenery instead of shading the whole sphere first (Godot draws higher priority later).
const SKY_RENDER_PRIORITY := Material.RENDER_PRIORITY_MAX
## mask textures of the skies that use them, by shader parameter
const SKY_TEXTURES := {
	"neon_grid": {
		"sharp_masks": "res://game/env/neon_grid_sky_sharp.png",
		"soft_masks": "res://game/env/neon_grid_sky_soft.png",
	},
	"night_city": {
		"sharp_masks": "res://game/env/night_city_sky_sharp.png",
		"soft_masks": "res://game/env/night_city_sky_soft.png",
	},
}
## the sky shader of each environment other than Classic, which keeps the one in the scene
const SKY_SHADERS := {
	"neon_grid": preload("res://game/env/NeonGridSky.gdshader"),
	"pulse_void": preload("res://game/env/PulseVoidSky.gdshader"),
	"night_city": preload("res://game/env/NightCitySky.gdshader"),
	"metal_factory": preload("res://game/env/MetalFactorySky.gdshader"),
	"henge": preload("res://game/env/HengeSky.gdshader"),
	"monolith": preload("res://game/env/MonolithSky.gdshader"),
	"veil": preload("res://game/env/VeilSky.gdshader"),
	"lumia": preload("res://game/env/LumiaSky.gdshader"),
	"meridian": preload("res://game/env/MeridianSky.gdshader"),
}

var ring_rot_speed := 0.0
var ring_rot_inv_dir := false
var rings_in := false

var left_color: Color
var right_color: Color

## The room each environment gives the song-end stingers (fail, clear) on the Stinger bus: properties of its
## reverb (effect 0) and delay (effect 1). Cuts, misses and menu sounds stay dry on other buses. Untuned guesses
## at the sound plan: Classic a medium tunnel (RT60 ~0.6-0.9 s), Neon Grid open and near dry with one faint far
## echo, Night City slapback off the buildings (80-200 ms), Pulse Void dark and longer (~1.2-1.5 s) but low wet.
## audiobuslayout.tres holds Classic's, the starting environment.
const STINGER_ROOMS := {
	"classic": [{&"room_size": 0.45, &"damping": 0.5, &"wet": 0.25},
			{&"tap1_active": false, &"tap2_active": false}],
	"neon_grid": [{&"room_size": 0.2, &"damping": 0.5, &"wet": 0.05},
			{&"tap1_active": true, &"tap1_delay_ms": 380.0, &"tap1_level_db": -20.0, &"tap1_pan": 0.0,
			&"tap2_active": false}],
	"night_city": [{&"room_size": 0.25, &"damping": 0.5, &"wet": 0.08},
			{&"tap1_active": true, &"tap1_delay_ms": 110.0, &"tap1_level_db": -10.0, &"tap1_pan": -0.3,
			&"tap2_active": true, &"tap2_delay_ms": 190.0, &"tap2_level_db": -16.0, &"tap2_pan": 0.3}],
	"pulse_void": [{&"room_size": 0.7, &"damping": 0.8, &"wet": 0.15},
			{&"tap1_active": false, &"tap2_active": false}],
	# Metal Factory: a big hard hall, bright and long-ish, with a slap off the side walls (18 m away, ~105 ms)
	"metal_factory": [{&"room_size": 0.6, &"damping": 0.3, &"wet": 0.2},
			{&"tap1_active": true, &"tap1_delay_ms": 105.0, &"tap1_level_db": -14.0, &"tap1_pan": 0.0,
			&"tap2_active": false}],
	# Henge: open ground ringed by stone 150 m out, near dry, one far slap off the slabs (about 0.9 s there and back)
	"henge": [{&"room_size": 0.2, &"damping": 0.6, &"wet": 0.05},
			{&"tap1_active": true, &"tap1_delay_ms": 870.0, &"tap1_level_db": -22.0, &"tap1_pan": 0.0,
			&"tap2_active": false}],
	# Monolith: an open plain, near dry, one late slap off the slab 520 m away (about 3 s there and back, faint), to its side
	"monolith": [{&"room_size": 0.15, &"damping": 0.6, &"wet": 0.04},
			{&"tap1_active": true, &"tap1_delay_ms": 3000.0, &"tap1_level_db": -26.0, &"tap1_pan": -0.5,
			&"tap2_active": false}],
	# Veil, Lumia, Meridian: an open plain with nothing to answer back, near dry
	"veil": [{&"room_size": 0.15, &"damping": 0.6, &"wet": 0.04}, {&"tap1_active": false, &"tap2_active": false}],
	"lumia": [{&"room_size": 0.15, &"damping": 0.6, &"wet": 0.04}, {&"tap1_active": false, &"tap2_active": false}],
	"meridian": [{&"room_size": 0.15, &"damping": 0.6, &"wet": 0.04}, {&"tap1_active": false, &"tap2_active": false}]
}

## The scenery around the track, one of the ids in Settings.ENVIRONMENTS other than "auto".
var environment := "classic"
## Only Classic has the tunnel rings; the others open the view.
var rings_enabled := true
var _sky_materials := {}
## 1 right after a combo milestone, falling to 0
var _combo_pulse := 0.0
var _dust := Dust.new()
## the moving heads the lasers leave from
var _fixtures := LaserFixtures.new()
## A good cut sends a ring of the saber's light out from the player along the scene's lights
## (player_light.gdshaderinc): how far each saber's ring has gone in metres, negative when there is none.
var _cut_waves := Vector2(-1.0, -1.0)
## metres per second, and how far a ring runs before it stops
const CUT_WAVE_SPEED := 30.0
const CUT_WAVE_REACH := 80.0
## a mistake dims the air by this much for a moment
var _mistake_dip := 0.0
## the result's air colour and thickness (result_air) and seconds since result_mood (-1: none)
var _result_color := Color.BLACK
var _result_density := 0.0
## how far into that air the scenery goes at most (CLEAR_AIR_MOST)
var _result_most := 1.0
var _result_time := -1.0
const MISTAKE_DIP := 0.5
const MISTAKE_DIP_SECONDS := 0.6
## 0 at x1 to 1 at x8, and where it is heading
var _combo_level := 0.0
var _combo_target := 0.0
## Settings.atmosphere Eerie, in a song: after QUIET_AFTER_SECONDS without a light event the lasers and the air sink
## by up to QUIET_DIM over QUIET_FADE_SECONDS, and the next light event brings them back over QUIET_RISE_SECONDS.
## Untuned.
const QUIET_AFTER_SECONDS := 1.5
const QUIET_FADE_SECONDS := 3.0
const QUIET_RISE_SECONDS := 0.3
const QUIET_DIM := 0.4
var _since_event := 0.0
## 0 lit to 1 fully sunk
var _quiet := 0.0
## The show's intensity, which builds the stage as the song builds (doc/world/AUDIO_VISUAL_MAPPING.md): how many
## light events the map fires in the last INTENSITY_WINDOW_SECONDS, against the song's own range (between its
## INTENSITY_LOW and INTENSITY_HIGH percentiles, so a song whose lights barely vary still builds and one with dense
## light shows doesn't saturate at once; measured on 52 maps, rates run from 1 to 165 events a second and peaks
## 1.3-7.5 times the mean). Worked out once per song as a curve sampled every INTENSITY_STEP beats, then smoothed
## while playing, rising over INTENSITY_RISE_SECONDS and falling over INTENSITY_FALL_SECONDS. A map without light
## events has no curve and stays dark and unbuilt. The player found the timing right on the headset (2026-10-24).
const INTENSITY_WINDOW_SECONDS := 4.0
const INTENSITY_STEP := 0.5
const INTENSITY_LOW := 0.2
const INTENSITY_HIGH := 0.9
const INTENSITY_RISE_SECONDS := 1.0
const INTENSITY_FALL_SECONDS := 3.0
## the song's beat now, set by the Playing state; the curve and the smoothed intensity
var show_beat := 0.0
## The song's drops, whether one is on at each step of _intensity_curve (SongDrops.find), and whether one is on now.
## A drop comes when the song's sound steps up (time_drops), not when the light events of the last seconds add up to
## it; the show then jumps to full intensity over DROP_RISE_SECONDS, while the build-up before keeps its timing. Untuned.
const DROP_RISE_SECONDS := 0.25
var _drops := PackedByteArray()
var _drop := false
## The show saves one thing for a song's second drop on (ENCORE_FROM), a different one on each stage, so a drop that comes
## back isn't the first one again (stage review, 2026-12-24; owner, 2026-12-25): Classic's and Pulse Void's beams open as a
## mirrored fan (ENCORE_FANS), light runs down Neon Grid's floor from the sun, up Night City's towers, down Metal
## Factory's windows and out over Monolith's clouds, and Henge's horizon stands high. It eases in and out over ENCORE_SECONDS; what
## runs takes a whole number of bars, at least ENCORE_PASS_SECONDS (ENCORE_GROUND_SECONDS over the ground, slow enough not to feel like moving), so
## it never pulses near 3 a second. Untuned.
const ENCORE_FROM := 2
const ENCORE_SECONDS := 1.5
const ENCORE_PASS_SECONDS := 2.0
const ENCORE_GROUND_SECONDS := 4.0
## how far the band of light goes over Monolith's clouds from the slab's foot: past the player (metres)
const ENCORE_CLOUD_REACH := 650.0
## how far up Night City's towers it goes (degrees over the horizon): what a player looking at the notes sees
const ENCORE_TOWER_TOP := 45.0
## how far ahead the light on Neon Grid's floor starts (metres)
const ENCORE_GRID_FROM := 60.0
var _encore := 0.0
var _encore_drop := false
## the song the show plays, the song decoded last with its jumps (SongDrops.jumps), and the workers still decoding
var _drops_stream: AudioStream
var _jumps_stream: AudioStream
var _song_jumps := PackedFloat32Array()
var _drop_tasks := {}
## The track turns with the notes on 90/360 maps (owner, 2026-10-29; no lane floor there now, only the HUD and the
## turn cue turn): the deck (TrackDeck.turn), the edge
## light strips with the map's left and right lights in them (TrackTurn) turn about the player's standing point to where the map's lanes point now (Map.track_rotation), easing in
## and out over TRACK_TURN_TIME (Turn). The camera and XR origin never turn. It was 0.3 s, cut short when the next turn
## came sooner and restarted from rest when one came mid-turn: the owner found the chevron's turn jerky (2026-10-29), so
## it now takes TRACK_TURN_TIME whatever comes next and a new target carries the speed it had on. Peak speed 1.5 x the
## turn / TRACK_TURN_TIME: 28 deg/s for a 15 degree turn, 84 for 45 (it was 75 and 225). UNTUNED: no official Beat
## Saber value found; needs a headset playtest on a 90 and a 360 map.
const TRACK_TURN_TIME := 0.8
## the track has turned to `angle` (track_angle); the HUD and the energy strips turn with it (BeepSaber_Game)
signal track_turned(angle: float)
## where the track points now (radians, as the lanes' rotation) and its turn; the turn cue's (TrackDeck.set_cue), which
## turns at the map's rotation events (Map.cue_rotation), so it can lead the lanes, easing the same way
var track_angle := 0.0
var _track_turn := Turn.new()
var _cue_turn := Turn.new()

## An angle easing in and out to a new target over TRACK_TURN_TIME, the short way round (a 360 map's lanes wrap at 360
## degrees): a cubic from where it is, at the speed it has, to the target at rest, so a new target mid-turn never jerks.
class Turn:
	var angle := 0.0
	## radians a second now
	var speed := 0.0
	var _from := 0.0
	var _from_speed := 0.0
	var _to := 0.0
	var _done := TRACK_TURN_TIME

	## Moves `delta` seconds on toward `target`; true when the angle changed.
	func step(target: float, delta: float) -> bool:
		if absf(angle_difference(_to, target)) > Constants.ROTATION_EPS:
			_from = angle
			_from_speed = speed
			_to = _from + angle_difference(_from, target)
			_done = 0.0
		if _done >= TRACK_TURN_TIME:
			return false
		_done = minf(_done + delta, TRACK_TURN_TIME)
		var t := TRACK_TURN_TIME
		var s := _done / t
		# Hermite: start at _from with _from_speed, end at _to at rest
		angle = (2.0 * s * s * s - 3.0 * s * s + 1.0) * _from + (s * s * s - 2.0 * s * s + s) * t * _from_speed \
				+ (3.0 * s * s - 2.0 * s * s * s) * _to
		speed = (6.0 * s * s - 6.0 * s) * _from / t + (3.0 * s * s - 4.0 * s + 1.0) * _from_speed \
				+ (6.0 * s - 6.0 * s * s) * _to / t
		return true
## the song's tempo, for the Metal Factory's pistons
var _show_bpm := 0.0
var _intensity_curve := PackedFloat32Array()
var _intensity := 0.0
## how far the moving heads have turned to the build-up sweep (0 their own aim), the sweep's phase in sweeps, and the
## heads' own transforms while they sweep
var _sweep := 0.0
var _sweep_phase := 0.0
var _sweep_rest := {}
## the highest the smoothed intensity has been this song: what the crew has built so far (it never comes down)
var _built := 0.0
## whether the moving heads were last left hidden with Classic's hoisted scaffolds
var _heads_hoisted := false

@onready var ring_holder := $Level/rings as Node3D
@onready var diagonal_lasers_holder := $Level/DiagonalLasers as Node3D
@onready var diagonal_lasers := [
	$Level/DiagonalLasers/laser1,
	$Level/DiagonalLasers/laser2,
	$Level/DiagonalLasers/laser3,
	$Level/DiagonalLasers/laser4,
	$Level/DiagonalLasers/laser5,
	$Level/DiagonalLasers/laser6,
	$Level/DiagonalLasers/laser7,
	$Level/DiagonalLasers/laser8,
	$Level/DiagonalLasers/laser9,
	$Level/DiagonalLasers/laser10
]
@onready var square_lasers_holder := $Level/SquareLasers as Node3D
@onready var left_waving_lasers_holder := $Level/LeftWavingLasers as Node3D
@onready var right_waving_lasers_holder := $Level/RightWavingLasers as Node3D
@onready var track_lights_holder := $Level/TrackTurn/TrackLights as Node3D

@onready var sphere_material := ($Level/Sphere as MeshInstance3D).material_override as ShaderMaterial
@onready var classic_sky_material := sphere_material
@onready var neon_floor_material := ($Level/NeonGrid/GridFloor as MeshInstance3D).material_override as ShaderMaterial
@onready var neon_grid := $Level/NeonGrid as Node3D
@onready var pulse_void := $Level/PulseVoid as PulseVoid
@onready var diagonal_lasers_material := ($Level/DiagonalLasers/laser1/Bar7 as MeshInstance3D).material_override as ShaderMaterial
@onready var square_lasers_material := ($Level/SquareLasers/Bar7 as MeshInstance3D).material_override as ShaderMaterial
@onready var left_waving_lasers_material := ($Level/LeftWavingLasers/laser1/Bar7 as MeshInstance3D).material_override as ShaderMaterial
@onready var right_waving_lasers_material := ($Level/RightWavingLasers/laser1/Bar7 as MeshInstance3D).material_override as ShaderMaterial
@onready var track_lights_material := ($Level/TrackTurn/TrackLights/Bar1 as MeshInstance3D).material_override as ShaderMaterial
## the floor lights' colour, which the deck and the haze take (the old see-through track that drew it is gone, Bored
## 2026-11-03; fade_light tweens it like the lights' materials)
var floor_material := StandardMaterial3D.new()
@onready var track_lights_right := $Level/TrackTurn/TrackLights/Bar1 as MeshInstance3D
@onready var track_lights_left := $Level/TrackTurn/TrackLights/Bar2 as MeshInstance3D
@onready var track_deck := $Level/TrackDeck as TrackDeck
@onready var track_turn := $Level/TrackTurn as Node3D
## the player's platform marks (burn marks, border lights, footprints), set by BeepSaber_Game; the stage capture has none
var platform: Floor
@onready var stage_smoke := $Level/StageSmoke as StageSmoke
## the player's platform border (game/floor.tscn): always lit, white-hot with the right note colour at its edges,
## whatever the map's light show does, so the player always sees where they stand
const PLATFORM_LIGHTS := preload("res://game/env/platform_lights.tres")
@onready var classic_rig := $Level/ClassicRig as ClassicRig
@onready var neon_grid_rig := $Level/NeonGridRig as NeonGridRig
@onready var night_city_rig := $Level/NightCityRig as NightCityRig
@onready var metal_factory_rig := $Level/MetalFactoryRig as MetalFactoryRig
@onready var henge_rig := $Level/HengeRig as HengeRig
@onready var monolith_rig := $Level/MonolithRig as MonolithRig
@onready var veil_rig := $Level/VeilRig as VeilRig
@onready var lumia_rig := $Level/LumiaRig as LumiaRig
@onready var meridian_rig := $Level/MeridianRig as MeridianRig

@onready var ring_anim_player := $Level/rings/AnimationPlayer as AnimationPlayer
@onready var left_laser_anim_player := $Level/LeftWavingLasers/AnimationPlayer as AnimationPlayer
@onready var right_laser_anim_player := $Level/RightWavingLasers/AnimationPlayer as AnimationPlayer

@export var disabled := false

## The stages' light rigs (LightRig.gd)
var _rig := LightRig.new(self)

func _ready() -> void:
	classic_sky_material.render_priority = SKY_RENDER_PRIORITY
	$Level.add_child(_dust)
	# each laser's own transform (its aim), put back before a rig hangs it (Classic's places it on the tunnel's hanging scaffolds
	# and catwalks, ClassicRig)
	for laser: Node3D in diagonal_lasers + _rig.waving_lasers():
		_rig.classic_places[laser] = laser.global_transform
	var fixture_lasers: Array[Node3D] = []
	var fixture_materials: Array[ShaderMaterial] = []
	for laser: Node3D in diagonal_lasers:
		fixture_lasers.append(laser)
		fixture_materials.append(diagonal_lasers_material)
	for laser in _rig.waving_lasers():
		fixture_lasers.append(laser)
		fixture_materials.append(left_waving_lasers_material if laser.get_parent() == left_waving_lasers_holder
				else right_waving_lasers_material)
	_fixtures.setup(fixture_lasers, fixture_materials)
	$Level.add_child(_fixtures)
	# each group's bars in one draw call (LaserBatch)
	for holder: Node3D in [diagonal_lasers_holder, square_lasers_holder, left_waving_lasers_holder, right_waving_lasers_holder]:
		LaserBatch.make(holder, $Level)
	_rig.classic_places[square_lasers_holder] = square_lasers_holder.transform
	for bar in _rig.square_bars():
		_rig.classic_places[bar] = bar.global_transform
	track_lights_holder.hide()
	
	set_background_texture()
	
	# get_rendering_device() returns null in opengl, meaning this block is skipped in vulkan
	
	set_background()
	
	if not RenderingServer.get_rendering_device():
		sphere_material.set_shader_parameter("contrast", 1)
		for background_side in 5:
			var shader_param := StringName("bg_%s_intensity_mult" % background_side)
			sphere_material.set_shader_parameter(
				shader_param,
				(sphere_material.get_shader_parameter(shader_param) as float) * 2.2
			)
	# Neon Grid's terrain stays flat under the arches' footings
	neon_floor_material.set_shader_parameter(&"flat_spots", NeonGridRig.ground_spots())
	# set_environment skips the current environment, and it starts as "classic": apply that one in full (its rig's
	# lights placed, the old rings left out) as the stage capture does
	var start := environment
	environment = ""
	set_environment(start)

func set_background_texture() -> void:
	if not Settings.background_texture.begins_with("res:"):
		var img := Image.new()
		if OK == img.load(Constants.APPDATA_PATH + "Backgrounds/" + Settings.background_texture):
			img.flip_x()
			classic_sky_material.set_shader_parameter("bg_base", ImageTexture.create_from_image(img))
			return
		Settings.background_texture = Settings.default_values["background_texture"]
	# a saved picture that no longer ships (the old photographs) falls back to the default sky
	if not ResourceLoader.exists(Settings.background_texture):
		Settings.background_texture = Settings.default_values["background_texture"]
	classic_sky_material.set_shader_parameter("bg_base", load(Settings.background_texture))

## The environment a map plays in: the player's pick, or with "auto" the one map_environment finds.
static func pick_environment(map: MapInfo) -> String:
	# Henge is the stage built for 90 and 360 degree maps; none of the others is ready for them yet, so those maps get
	# Henge whatever the map or the player names (owner, 2026-10-29)
	if Map.current_difficulty != null and Map.current_difficulty.characteristic in Map.TURNING_CHARACTERISTICS:
		return "henge"
	if Settings.environment != "auto":
		return Settings.environment
	return map_environment(map)

## Our environment for a map: the one matching the Beat Saber environment it names (Constants.MAP_ENVIRONMENTS),
## else the one for its genre (Constants.TAG_ENVIRONMENTS, tags from SongTags), else one of
## Constants.AUTO_ENVIRONMENTS picked by its folder name, so a song always gets the same one. Classic without a map.
static func map_environment(map: MapInfo) -> String:
	if map == null:
		return "classic"
	var named := map.environment_name.trim_suffix("Environment")
	if Constants.MAP_ENVIRONMENTS.has(named):
		return Constants.MAP_ENVIRONMENTS[named]
	for tag in SongTags.tags_of(map):
		if Constants.TAG_ENVIRONMENTS.has(tag):
			return Constants.TAG_ENVIRONMENTS[tag]
	var folder := SongTags.folder_of(map)
	return Constants.AUTO_ENVIRONMENTS[absi(folder.hash()) % Constants.AUTO_ENVIRONMENTS.size()]

## Swaps the scenery around the track; the lights carry over as they are.
func set_environment(id: String) -> void:
	if id == environment:
		return
	_encore = 0.0
	_show_encore()
	environment = id
	if SKY_SHADERS.has(id) and not _sky_materials.has(id):
		var material := ShaderMaterial.new()
		material.shader = SKY_SHADERS[id]
		material.render_priority = SKY_RENDER_PRIORITY
		for texture: String in SKY_TEXTURES.get(id, {}):
			material.set_shader_parameter(texture, load(SKY_TEXTURES[id][texture]))
		_sky_materials[id] = material
	var sky: ShaderMaterial = _sky_materials.get(id, classic_sky_material)
	for type in 5:
		for param: StringName in [StringName("bg_%d_tint" % type), INTENSITY_PARAMS[type]]:
			var value: Variant = sphere_material.get_shader_parameter(param)
			if value != null:
				sky.set_shader_parameter(param, value)
	sphere_material = sky
	($Level/Sphere as MeshInstance3D).material_override = sky
	var sun: Variant = sky.get_shader_parameter(&"bg_4_tint")
	_sun_goal = sun if sun != null else Color.BLACK
	_sun_tint = _sun_goal
	# the old Classic's rotating rings are retired (its new tunnel's ribs took their place, 2026-10-27)
	rings_enabled = false
	_apply_stinger_room(id)
	# the rig places the heads afresh: no sweep to turn back from
	_sweep = 0.0
	_sweep_rest.clear()
	_rig.apply(id)
	track_deck.set_stage(id)
	show_scenery_for_mixed_reality()
	set_background()

## Sets the Stinger bus's reverb and delay to the environment's room (STINGER_ROOMS).
func _apply_stinger_room(id: String) -> void:
	var bus := AudioServer.get_bus_index(&"Stinger")
	assert(bus >= 0, "audiobuslayout.tres has no Stinger bus")
	var room: Array = STINGER_ROOMS[id]
	for effect in room.size():
		var target := AudioServer.get_bus_effect(bus, effect)
		for property: StringName in room[effect]:
			target.set(property, room[effect][property])

## Build-up sweep (owner, 2026-10-28, after Beat Saber's beams rushing over the player before a drop, PC version
## recording): in the BUILD_UP_SECONDS before the show reaches its drop (SongDrops), the
## moving heads turn from their own aim toward a point over the player's head (SWEEPS) and pan side to side,
## a set width either way, faster as the drop nears (SWEEP_PERIOD_START to SWEEP_PERIOD_END seconds a sweep). Each
## head pans on its own phase (SWEEP_PHASE_STEP), on a sine, so it eases at both ends like a machine; the beams keep
## their colour and events (no extra flashes). The heads turn back over SWEEP_EASE_SECONDS once the drop hits or the
## build-up ends. Over the head, not into the note corridor: the heads stand 20 m up (Classic) and the beams come down
## to the target's height. Every stage with beams has its own sweep in SWEEPS (stage review, 2026-12-24): the point the
## heads turn toward, how far they pan either way, and the lowest head that sweeps. On Night City the heads on the low
## roofs stand close and their beams crossed the view thick and bright (stage_capture --build-up 0.7, 2026-10-28), so only
## the wall-platform heads high up sweep there. Metal Factory has no beams (its vents carry them). Untuned.
const SWEEPS: Dictionary[String, Dictionary] = {
	"classic": {"target": Vector3(0.0, 4.0, 1.0), "half_width": 6.0, "min_height": -INF},
	"neon_grid": {"target": Vector3(0.0, 250.0, -400.0), "half_width": 60.0, "min_height": -INF},
	"night_city": {"target": Vector3(0.0, 110.0, -60.0), "half_width": 20.0, "min_height": 15.0},
	"pulse_void": {"target": Vector3(0.0, 30.0, -20.0), "half_width": 12.0, "min_height": -INF},
	"henge": {"target": Vector3(0.0, 250.0, Constants.PLAYER_Z), "half_width": 40.0, "min_height": -INF},
	"monolith": {"target": Vector3(0.0, 250.0, -350.0), "half_width": 60.0, "min_height": -INF},
}
## Where the heads turn on a song's second drop on (_encore), the stages whose beams answer it: a mirrored fan from the
## nearest head to the farthest, degrees off straight up, away from the track on both sides.
const ENCORE_FANS: Dictionary[String, Vector2] = {
	"classic": Vector2(20.0, 65.0),
	"pulse_void": Vector2(25.0, 60.0),
}
const BUILD_UP_SECONDS := 8.0
const SWEEP_PERIOD_START := 4.0
const SWEEP_PERIOD_END := 1.5
const SWEEP_PHASE_STEP := 0.13
const SWEEP_EASE_SECONDS := 1.5
## The stage saves its light for a drop (stage review, 2026-12-24): over the run-up the wide areas (the air, the washes on
## the structure, Classic's rooms, Night City's windows) sink to HOLD_LEVEL of their light, over HOLD_SECONDS; for the last
## HUSH_SECONDS they and the stage's own strips and signs go dark, in HUSH_FALL_SECONDS; the drop brings all of it back in
## HUSH_RISE_SECONDS. One dark a drop, so it is far from a flash rate (WCAG 2.3.1). The map's own beams and the lane's edges
## stay the map's, and Neon Grid's sun never goes out. Untuned.
const HOLD_LEVEL := 0.5
const HOLD_SECONDS := 3.0
const HUSH_SECONDS := 0.4
const HUSH_FALL_SECONDS := 0.12
const HUSH_RISE_SECONDS := 0.25
var _hold := 1.0
var _hush := 1.0
## The arches' strips climb with the show (owner, 2026-10-26): a strip segment is lit once the show has built up to its
## height on the arch (as Night City's windows, _built), at least STRIP_MIN; on the drop (_drop; the intensity passing STRIP_DROP tells there is one)
## all of arch B lights; when the square bars' light is off they keep STRIP_QUIET of their last colour (dim, never
## dark). They carry the square bars' light group (NeonGridRig's strips; the bars are left out there). Untuned.
const STRIP_MIN := 0.25
const STRIP_DROP := 0.85
const STRIP_QUIET := 0.15
const MENU_STRIPS := 0.5
var _strip_last := Color.BLACK
var _halo_color := Color.BLACK
## Classic's rib strips: how far from the far end they are lit, out of the song's drops, and how fast that runs
const RIB_QUIET := 0.2
const RIB_SWEEP_SECONDS := 1.2
const RIB_FADE_SECONDS := 4.0
## Classic's light rooms fill much of the view, so their light glides to the square bars' instead of jumping: over this
## time a light blinking 3 times a second moves them by about a quarter of its swing, and the fog is dim and the
## lamps narrow, so it stays short of a flash (WCAG 2.3.1: a change of a tenth of full white or more, over a quarter of the central view).
## Halved with ROOM_SWAP_AT raised (owner, 2026-12-25): a new colour was at nine tenths only after 1.3 s, when many songs
## had already changed it again; now after 0.6 s. Untuned.
const ROOM_EASE_SECONDS := 0.3
## Faster when the map turns every light off, so the dark before a drop reads as dark. Untuned.
const ROOM_DARK_SECONDS := 0.15
## To another hue they dip at that pace to this part of the new light, take its hue there and rise: eased straight across,
## red to blue passes through purple. Hues whose directions agree by less than ROOM_SAME_HUE are another hue. Untuned.
const ROOM_SWAP_AT := 0.5
const ROOM_SAME_HUE := 0.9
## how much brighter than the menus' dim house light the rooms are there, so the tunnel shows (untuned)
const ROOM_MENU_GAIN := 2.5
var _room_color := Color.BLACK
## what the lights add to the air
var _air_color := Color.BLACK
## how much of it is gone where the lane runs now (LANE_AIR)
var _lane_air := 0.0
var _rib_sweep := 0.0

## the canyon's windows: how many the menu shows lit and how bright, and how bright they stay in a song's quiet parts
const MENU_WINDOWS := 0.35
const WINDOWS_QUIET := 0.4
## In a song the canyon's windows take the live light of a group each (left the diagonal lasers, right the right waving
## ones), eased, and keep WINDOWS_FLOOR of its last colour while it is off: on the notes' colours they hid the notes
## (stage review, 2026-12-24). Untuned.
const WINDOWS_FLOOR := 0.15
var _window_last: Array[Color] = [Color.BLACK, Color.BLACK]
var _windows: Array[Color] = [Color.BLACK, Color.BLACK]

## The light of the windows on side `side` (0 left, 1 right) now, from light group `type` (see WINDOWS_FLOOR).
func _window_light(side: int, type: int, delta: float) -> Color:
	var color := _current_color(type)
	if color.get_luminance() > 0.01:
		_window_last[side] = color
	else:
		var last := _window_last[side] if _window_last[side].get_luminance() > 0.01 else (left_color if side == 0 else right_color)
		color = last * WINDOWS_FLOOR
	_windows[side] = _glide(_windows[side], color, delta)
	return _windows[side] * (_hold * _hush)

## Night City's show (stage review, 2026-12-24). Over the run-up to a drop the far towers light floor by floor up to
## CITY_CLIMB_TOP degrees, while the signs and the beams wait at CITY_WAIT of their light; the drop brings everything at once
## (CITY_DROP_SECONDS). From the drop on the nearest roof's beam, the brightest, swings slowly outward and back
## (CITY_SWING radians, one way in CITY_SWING_SECONDS). The signs light at once, fade over CITY_SIGN_FADE_SECONDS and keep
## CITY_SIGN_REST of their last light in the quiet. Untuned.
const CITY_CLIMB_TOP := 45.0
const CITY_WAIT := 0.4
const CITY_IN_SECONDS := 1.0
const CITY_DROP_SECONDS := 0.25
const CITY_SWING := 0.6
const CITY_SWING_SECONDS := 6.0
const CITY_SIGN_FADE_SECONDS := 0.3
const CITY_SIGN_REST := 0.1
var _city_build := 0.0
var _city_swing := 0.0
var _city_swing_phase := 0.0
var _city_sign := Color.BLACK
var _city_sign_last := Color.BLACK

## Moves Night City's show on by `delta` seconds.
func _update_city(delta: float) -> void:
	var near := 0.0 if menu_focus or _drop else build_up(_drops, show_beat, _show_bpm)
	_city_build = move_toward(_city_build, 1.0 if near > 0.0 else 0.0, delta / (CITY_IN_SECONDS if near > 0.0 else CITY_DROP_SECONDS))
	if near > 0.0:
		sphere_material.set_shader_parameter(&"window_climb", Vector2(near * CITY_CLIMB_TOP, _city_build))
	elif sphere_material.get_shader_parameter(&"window_climb") != Vector2.ZERO:
		sphere_material.set_shader_parameter(&"window_climb", Vector2(CITY_CLIMB_TOP, _city_build) if _city_build > 0.0 else Vector2.ZERO)
	var level := lerpf(1.0, CITY_WAIT, _city_build)
	_rig.dim_beams(level)
	# the signs burn in the square bars' light
	var bars: Color = square_lasers_material.get_shader_parameter(&"light_color")
	_city_sign_last = LightRig.hold_light(_city_sign_last, bars)
	var goal := bars if bars.get_luminance() > _city_sign_last.get_luminance() * CITY_SIGN_REST else _city_sign_last * CITY_SIGN_REST
	_city_sign = goal if goal.get_luminance() >= _city_sign.get_luminance() else _city_sign.lerp(goal, 1.0 - exp(-delta * 3.0 / CITY_SIGN_FADE_SECONDS))
	if night_city_rig.sign_material:
		night_city_rig.sign_material.set_shader_parameter(&"light_color", _city_sign * (level * _hush))
	_city_swing = move_toward(_city_swing, 1.0 if _drop else 0.0, delta / CITY_IN_SECONDS)
	if _city_swing <= 0.0:
		_city_swing_phase = 0.0
		return
	_city_swing_phase += delta / CITY_SWING_SECONDS
	var out := (0.5 - 0.5 * cos(PI * _city_swing_phase)) * smoothstep(0.0, 1.0, _city_swing) * CITY_SWING
	LightRig.aim(diagonal_lasers[diagonal_lasers.size() >> 1], LightRig.roof_beam_spot(0),
			LightRig.ROOF_BEAM_LEAN.rotated(Vector3.BACK, out * NightCityRig.WALL_SIDE))

## The strips' show (stage review, 2026-12-24): over the run-up to a drop they climb again from the footings (in from the
## rim) to STRIP_CLIMB of the way, however far the show had lit them; the drop then runs along them in STRIP_RUN_SECONDS,
## from the far arch to the near one (in from the rim). In Neon Grid a band of full light runs the same way once a bar
## (STRIP_BAR beats) while the drop lasts. Pulse Void's keep STRIP_HIT_REST while the map has them off, as its fast hits
## are on them. Untuned.
const STRIP_CLIMB: Dictionary[String, float] = {"neon_grid": 0.7, "pulse_void": 0.3}
const STRIP_RUN_SECONDS: Dictionary[String, float] = {"neon_grid": 0.8, "pulse_void": 0.5}
const STRIP_LEVEL_SECONDS := 0.5
const STRIP_BAR := 4.0
const STRIP_HIT_REST := 0.5
var _strip_level := STRIP_MIN
var _strip_drop := 0.0

## Moves the strips' show on by `delta` seconds.
func _run_strips(delta: float) -> void:
	_strip_drop = move_toward(_strip_drop, 1.0, delta / float(STRIP_RUN_SECONDS[environment])) if _drop else 0.0
	var goal := maxf(STRIP_MIN, _built)
	var near := 0.0 if menu_focus or _drop else build_up(_drops, show_beat, _show_bpm)
	if near > 0.0:
		goal = lerpf(STRIP_MIN, STRIP_CLIMB[environment], near)
	elif _drop and _strip_drop < 1.0:
		# the run does the lighting
		goal = _strip_level
	_strip_level = move_toward(_strip_level, goal, delta / STRIP_LEVEL_SECONDS)

## Neon Grid's arch strips and Pulse Void's dish seams: how far up (in from the rim) they are lit (how far the show has
## built, all of arch B or the whole dish on the drop) and their light, never dark.
func _update_strips(material: ShaderMaterial) -> void:
	material.set_shader_parameter(&"level", MENU_STRIPS if menu_focus else _strip_level)
	material.set_shader_parameter(&"drop", _strip_drop)
	var color: Color = square_lasers_material.get_shader_parameter(&"light_color")
	if color.get_luminance() > 0.01:
		_strip_last = color
	else:
		var last := _strip_last if _strip_last.get_luminance() > 0.01 else left_color
		color = last * (STRIP_HIT_REST if environment == "pulse_void" and not menu_focus else STRIP_QUIET)
	material.set_shader_parameter(&"light_color", color * _hush)

## Classic's light rooms and rib strips, the tunnel's test lights: in the square bars' light, never dark (as Neon Grid's
## strips); a few far ribs lit through the song, and on the drop they run from far to near (RIB_SWEEP_SECONDS), back on a lull. The
## rooms go dark for the result moment, whose air has its own colour.
func _update_rib_strips(delta: float) -> void:
	var material := classic_rig.rib_strip_material
	var rest := MENU_STRIPS if menu_focus else RIB_QUIET
	_rib_sweep = move_toward(_rib_sweep, 1.0 if _drop else rest, delta / (RIB_SWEEP_SECONDS if _drop else RIB_FADE_SECONDS))
	material.set_shader_parameter(&"level", _rib_sweep)
	var color: Color = square_lasers_material.get_shader_parameter(&"light_color")
	if color.get_luminance() > 0.01:
		_strip_last = color
	else:
		var last := _strip_last if _strip_last.get_luminance() > 0.01 else left_color
		color = Color(last.r * STRIP_QUIET, last.g * STRIP_QUIET, last.b * STRIP_QUIET)
	material.set_shader_parameter(&"light_color", color * _hush)
	classic_rig.rib_halo_material.set_shader_parameter(&"level", _rib_sweep)
	_light_halo(classic_rig.rib_halo_material, material, delta)
	var gain := ROOM_MENU_GAIN if menu_focus else 1.0
	_room_color = _glide(_room_color, color * gain * (1.0 - _result_weight()), delta)
	classic_rig.set_room_light(_room_color * (_hold * _hush))

## Gives the air's glow round the strips (StripHalo.gdshader) their `strips` material's light, gliding, as it covers wide areas.
func _light_halo(halo: ShaderMaterial, strips: ShaderMaterial, delta: float) -> void:
	_halo_color = _glide(_halo_color, (strips.get_shader_parameter(&"light_color") as Color) * (1.0 - _result_weight()), delta)
	halo.set_shader_parameter(&"light_color", _halo_color)

## The light of the air or Classic's rooms a frame on from `now`, on its way to `to` without a jump or a mixed hue.
func _glide(now: Color, to: Color, delta: float) -> Color:
	var from := Vector3(now.r, now.g, now.b)
	var goal := Vector3(to.r, to.g, to.b)
	if from.length() > 0.001 and goal.length() > 0.001 and from.normalized().dot(goal.normalized()) < ROOM_SAME_HUE:
		if from.length() > goal.length() * ROOM_SWAP_AT:
			return now.lerp(Color.BLACK, 1.0 - exp(-delta / ROOM_DARK_SECONDS))
		now = to * (from.length() / goal.length())
	var dark := true
	for color in _group_lights():
		dark = dark and color.get_luminance() < 0.01
	return now.lerp(to, 1.0 - exp(-delta / (ROOM_DARK_SECONDS if dark else ROOM_EASE_SECONDS)))

## Per light group, its light as the scenery it washes shows it now (_wash).
var _washes: Array[Color] = [Color.BLACK, Color.BLACK, Color.BLACK, Color.BLACK, Color.BLACK]

## A light group's light for the wide areas it washes where its beams are too far off to be seen (Neon Grid's arches,
## Pulse Void's dish, Henge's slabs and gaps, Monolith's face): eased, as a large area must never flash, and out for the result moment.
func _wash(type: int, delta: float) -> Color:
	var color := _current_color(type) if type != EventInfo.TYPE_FLOOR_LIGHTS or _track_lit() else Color.BLACK
	_washes[type] = _glide(_washes[type], color * (1.0 - _result_weight()), delta)
	return _washes[type] * (_hold * _hush)

## The light of each of the map's groups now (black when off), the square bars' (Classic's rooms) first.
func _group_lights() -> Array[Color]:
	var lights: Array[Color] = []
	for m: ShaderMaterial in [square_lasers_material, diagonal_lasers_material, left_waving_lasers_material, right_waving_lasers_material]:
		lights.append(m.get_shader_parameter(&"light_color"))
	if track_lights_holder.visible and _track_lit():
		lights.append(floor_material.albedo_color)
	return lights

## What the lit groups add to the air in a song: their brightness together, in one hue, that of the first lit group (the
## square bars', the stage's built-in strips and lamps, before the lasers). Both note colours together, lit a quarter of the time in 211 top BeatSaver maps,
## would mix to a purple that means nothing.
func _one_hue_air(lights: Array[Color]) -> Color:
	var amount := 0.0
	var hue := Color.BLACK
	for color in lights:
		var peak := maxf(color.r, maxf(color.g, color.b))
		if peak > 0.01 and hue == Color.BLACK:
			hue = Color(color.r / peak, color.g / peak, color.b / peak)
		amount += peak
	return hue * AIR_LIGHT[environment] * (1.0 - exp(-amount / AIR_FILL))

## Shows the environment's own scenery (Neon Grid's floor, Pulse Void's rings, the smoke) except in mixed reality,
## where opaque scenery would cover the player's room: there only the track, notes and the track's light strips are drawn
## (the sky is hidden by MixedReality.gd).
func show_scenery_for_mixed_reality() -> void:
	neon_grid.visible = environment == "neon_grid" and not Settings.mixed_reality
	pulse_void.visible = environment == "pulse_void" and not Settings.mixed_reality
	classic_rig.visible = environment == "classic" and not Settings.mixed_reality
	neon_grid_rig.visible = environment == "neon_grid" and not Settings.mixed_reality
	night_city_rig.visible = environment == "night_city" and not Settings.mixed_reality
	metal_factory_rig.visible = environment == "metal_factory" and not Settings.mixed_reality
	henge_rig.visible = environment == "henge" and not Settings.mixed_reality
	monolith_rig.visible = environment == "monolith" and not Settings.mixed_reality
	veil_rig.visible = environment == "veil" and not Settings.mixed_reality
	lumia_rig.visible = environment == "lumia" and not Settings.mixed_reality
	meridian_rig.visible = environment == "meridian" and not Settings.mixed_reality
	stage_smoke.visible = Settings.smoke and not Settings.mixed_reality
	_dust.visible = not Settings.mixed_reality
	# Metal Factory has no moving heads: its lights glow in the wall vents
	_fixtures.visible = not Settings.mixed_reality and Settings.background != "simple" and environment != "metal_factory"
	# the portal mask only in mixed reality: its discard costs the GPU's early depth test on every stage
	track_deck.use_portal_mask(Settings.mixed_reality)
	Bomb.use_portal_mask(Settings.mixed_reality)
	# mixed reality is a stage of its own (Bored, 2026-11-03): no other stage's lasers or rings; they come back with the
	# next light event
	if Settings.mixed_reality:
		for holder: Node3D in [ring_holder, diagonal_lasers_holder, square_lasers_holder, left_waving_lasers_holder,
				right_waving_lasers_holder]:
			holder.hide()

func set_background() -> void:
	# laid out unturned, then turned back to where it points
	track_turn.transform = Transform3D.IDENTITY
	var track_lights_width := track_lights_right.get_aabb().size.x
	track_lights_right.global_transform.origin.x = track_lights_width / 2 + 2 * Settings.LANE_DISTANCE_X - .01
	track_lights_left.global_transform.origin.x = -track_lights_right.transform.origin.x
	# the deck with its curbs (TrackDeck), whose curbs house the edge light strips, shows in mixed reality too (Bored,
	# 2026-11-03: beyond the room's walls only through the portal, portal_mask.gdshaderinc);
	# the platform is round on 90/360 maps while a song plays, so the deck turning with the notes meets it at any angle
	var turning := Map.current_difficulty != null and Map.current_difficulty.characteristic in Map.TURNING_CHARACTERISTICS
	track_deck.layout(Settings.LANE_DISTANCE_X, turning and not menu_focus)
	if platform:
		platform.set_round(track_deck.round_radius() - TrackDeck.RIM_WIDTH if track_deck.is_round() else 0.0,
				track_lights_material)
	# the deck's strips run its whole length, out to where it fades into the haze, and fade with it
	var span := track_deck.strip_span()
	track_lights_material.set_shader_parameter(&"fade_z", track_deck.fade_z())
	track_lights_material.set_shader_parameter(&"min_pixels", TrackDeck.STRIP_MIN_PIXELS)
	track_lights_material.set_shader_parameter(&"top_white", TrackDeck.STRIP_TOP_WHITE)
	track_lights_material.set_shader_parameter(&"far_dim", TrackDeck.STRIP_FAR_DIM)
	for strip: MeshInstance3D in [track_lights_left, track_lights_right]:
		# none ahead of the round platform: its ring carries the track lights
		strip.visible = not track_deck.is_round()
		var side := signf(strip.global_position.x)
		var place := TrackDeck.strip_position(Settings.LANE_DISTANCE_X, side, strip.get_aabb().size)
		var stretch := (span.x - span.y) / strip.get_aabb().size.z
		var thin := TrackDeck.STRIP_WIDTH / strip.get_aabb().size.x
		strip.global_transform = Transform3D(Basis.from_scale(Vector3(thin, 1.0, stretch)),
			Vector3(place.x, place.y, (span.x + span.y) * 0.5))
	_apply_track_turn()
	# Metal Factory has no moving heads: its lights glow in the wall vents
	_fixtures.visible = not Settings.mixed_reality and Settings.background != "simple" and environment != "metal_factory"
	if Settings.background == "simple":
		ring_holder.hide()
		diagonal_lasers_holder.hide()
		square_lasers_holder.hide()
		left_waving_lasers_holder.hide()
		right_waving_lasers_holder.hide()
		($Level/DiagonalLasers/laser1).hide()
		($Level/DiagonalLasers/laser2).hide()
		($Level/DiagonalLasers/laser3).hide()
		($Level/DiagonalLasers/laser4).hide()
		($Level/DiagonalLasers/laser5).hide()
		($Level/DiagonalLasers/laser6).hide()
		($Level/DiagonalLasers/laser7).hide()
		($Level/DiagonalLasers/laser8).hide()
		($Level/DiagonalLasers/laser9).hide()
		($Level/DiagonalLasers/laser10).hide()
		track_lights_holder.hide()
		($Level/StageSmoke).hide()
		_dust.hide()
		set_all_off()
		turn_light_on(EventInfo.TYPE_FLOOR_LIGHTS, Color.WHITE)
		disabled = true
	else:
		ring_holder.visible = rings_enabled and not Settings.mixed_reality
		stage_smoke.visible = Settings.smoke and not Settings.mixed_reality
		_dust.visible = not Settings.mixed_reality
		diagonal_lasers_holder.visible = not Settings.mixed_reality
		square_lasers_holder.visible = not Settings.mixed_reality
		left_waving_lasers_holder.visible = not Settings.mixed_reality
		right_waving_lasers_holder.visible = not Settings.mixed_reality
		($Level/DiagonalLasers/laser1).show()
		($Level/DiagonalLasers/laser2).show()
		($Level/DiagonalLasers/laser3).show()
		($Level/DiagonalLasers/laser4).show()
		($Level/DiagonalLasers/laser5).show()
		($Level/DiagonalLasers/laser6).show()
		($Level/DiagonalLasers/laser7).show()
		($Level/DiagonalLasers/laser8).show()
		($Level/DiagonalLasers/laser9).show()
		($Level/DiagonalLasers/laser10).show()
		track_lights_holder.hide()
		if Settings.background == "dynamic":
			disabled = false
			set_all_on(Settings.color_left, Settings.color_right)
		else:
			disabled = true
			set_all_off()
			turn_light_on(EventInfo.TYPE_FLOOR_LIGHTS, Color.WHITE)

func _process(delta: float) -> void:
	_combo_pulse = maxf(_combo_pulse - delta / COMBO_PULSE_SECONDS, 0.0)
	_mistake_dip = maxf(_mistake_dip - delta / MISTAKE_DIP_SECONDS, 0.0)
	if _result_time >= 0.0:
		_result_time += delta
		if _result_time > RESULT_FADE_IN_SECONDS + RESULT_HOLD_SECONDS + RESULT_FADE_OUT_SECONDS:
			_result_time = -1.0
	for i in 2:
		if _cut_waves[i] >= 0.0:
			_cut_waves[i] += CUT_WAVE_SPEED * delta
			if _cut_waves[i] > CUT_WAVE_REACH:
				_cut_waves[i] = -1.0
	RenderingServer.global_shader_parameter_set(&"cut_waves", _cut_waves)
	_combo_level = move_toward(_combo_level, _combo_target,
			delta / (COMBO_RISE_SECONDS if _combo_target > _combo_level else COMBO_FALL_SECONDS))
	if menu_focus:
		_breathe(delta)
	left_laser_anim_player.speed_scale = move_toward(left_laser_anim_player.speed_scale, _laser_speeds[0], LASER_SPEED_EASE * delta)
	right_laser_anim_player.speed_scale = move_toward(right_laser_anim_player.speed_scale, _laser_speeds[1], LASER_SPEED_EASE * delta)
	_since_event += delta
	var quiet := not menu_focus and Settings.atmosphere == "Eerie" and _since_event > QUIET_AFTER_SECONDS
	_quiet = move_toward(_quiet, 1.0 if quiet else 0.0, delta / (QUIET_FADE_SECONDS if quiet else QUIET_RISE_SECONDS))
	_update_haze(delta)
	_update_lane_air(delta)
	_turn_track(delta)
	if track_deck.visible:
		track_deck.deck_material.set_shader_parameter(&"light_color", floor_material.albedo_color)
	if henge_rig.visible:
		_update_henge(delta)
	if monolith_rig.visible:
		_update_monolith(delta)
	for rig: Node3D in [veil_rig, lumia_rig, meridian_rig]:
		if rig.visible:
			_update_light_stage(rig.get(&"materials"), delta)
	if environment == "metal_factory":
		metal_factory_rig.set_vent_colors(_hushed(diagonal_lasers_material), _hushed(left_waving_lasers_material),
				_hushed(right_waving_lasers_material))
	_update_show(delta)
	_update_sweep(delta)
	if environment == "night_city":
		# the canyon's windows: the rooms the show has built light up (the menu shows a few), dimmer in quiet parts
		var level := MENU_WINDOWS if menu_focus else _built
		var glow := MENU_WINDOWS if menu_focus else lerpf(WINDOWS_QUIET, 1.0, _intensity)
		if menu_focus:
			night_city_rig.set_windows(left_color, right_color, level, glow)
		else:
			night_city_rig.set_windows(_window_light(0, EventInfo.TYPE_DIAGONAL_LASERS, delta),
				_window_light(1, EventInfo.TYPE_RIGHT_WAVING_LASERS, delta), level, glow)
		# the street under the clouds in the floor lights'
		night_city_rig.set_street_light(_wash(EventInfo.TYPE_FLOOR_LIGHTS, delta))
		_update_city(delta)
	if environment == "neon_grid" and neon_grid_rig.strip_material:
		_run_strips(delta)
		var run := Vector2(fposmod(show_beat / STRIP_BAR, 1.0), _strip_drop)
		for material: ShaderMaterial in [neon_grid_rig.strip_material, neon_grid_rig.flood_material, neon_grid_rig.halo_material]:
			_update_strips(material)
			material.set_shader_parameter(&"run", run)
		_light_halo(neon_grid_rig.halo_material, neon_grid_rig.strip_material, delta)
		_update_glides(delta)
		neon_grid_rig.flood_material.set_shader_parameter(&"footing_light", _wash(EventInfo.TYPE_DIAGONAL_LASERS, delta))
		neon_grid_rig.flood_material.set_shader_parameter(&"crane_light", _wash(EventInfo.TYPE_RIGHT_WAVING_LASERS, delta))
	if environment == "pulse_void" and pulse_void.seam_material:
		_run_strips(delta)
		_update_strips(pulse_void.seam_material)
		_update_strips(pulse_void.panel_material)
		_update_glides(delta)
		pulse_void.panel_material.set_shader_parameter(&"beacon_left", _wash(EventInfo.TYPE_LEFT_WAVING_LASERS, delta))
		pulse_void.panel_material.set_shader_parameter(&"beacon_right", _wash(EventInfo.TYPE_RIGHT_WAVING_LASERS, delta))
		pulse_void.drop_beam.visible = _drop
		pulse_void.beam_material.set_shader_parameter(&"light_color", pulse_void.seam_material.get_shader_parameter(&"light_color"))
		sphere_material.set_shader_parameter(&"core_light", _wash(EventInfo.TYPE_FLOOR_LIGHTS, delta))
		sphere_material.set_shader_parameter(&"halo_light", _wash(EventInfo.TYPE_DIAGONAL_LASERS, delta))
	if environment == "classic" and classic_rig.rib_strip_material:
		_update_rib_strips(delta)
	_follow_frames()
	# update the level animations
	#procces ring rotations
	if ring_rot_speed > 0:
		for ring in ring_holder.get_children():
			if ring is Node3D:
				var rot := ring_rot_speed
				if ring_rot_inv_dir: rot *= -1
				(ring as Node3D).rotate_z((rot * delta) * (float(ring.get_index()+1)/5))
		if environment == "metal_factory":
			metal_factory_rig.spin_rings(delta, -ring_rot_speed if ring_rot_inv_dir else ring_rot_speed)

## Thins the air's light out where the lane runs now, in a song.
func _update_lane_air(delta: float) -> void:
	var goal: float = 0.0 if menu_focus or Settings.mixed_reality else LANE_AIR.get(environment, 0.0)
	_lane_air = move_toward(_lane_air, goal, delta / LANE_AIR_SECONDS)
	var ahead := -TrackDeck.turned(track_angle).basis.z
	RenderingServer.global_shader_parameter_set(&"lane_air", Vector4(ahead.x, ahead.z, _lane_air, 0.0))

## Tints the shared haze with the light groups that are on, so a flash lights up the air around the track.
## In a song the air glides to its light like Classic's rooms, since it fills the view.
func _update_haze(delta: float) -> void:
	var haze := HAZE_BASE
	# the lights' own colour, which the scenery takes on (env_light, EnvSolid.gdshader)
	var light := Color.BLACK
	var lights := _group_lights()
	for color in lights:
		light += color
	var eerie := Settings.atmosphere == "Eerie"
	var coloured := not menu_focus and not eerie and not Settings.mixed_reality
	if coloured:
		_air_color = _glide(_air_color, _one_hue_air(lights), delta)
	else:
		_air_color = light * HAZE_LIGHT_WEIGHT
	haze += _air_color
	var pulse := _combo_pulse * _combo_pulse
	var level := (1.0 + COMBO_HAZE_BOOST * _combo_level + COMBO_PULSE * pulse) * (1.0 - MISTAKE_DIP * _mistake_dip) \
			* (1.0 - QUIET_DIM * _quiet) * _hold * _hush
	haze *= level
	light *= level
	if eerie:
		haze *= EERIE_HAZE_DIM
		light *= EERIE_HAZE_DIM
	var grey := haze.r * 0.299 + haze.g * 0.587 + haze.b * 0.114
	haze = haze.lerp(Color(grey, grey, grey), EERIE_HAZE_NEUTRAL if eerie else AIR_NEUTRAL if coloured else HAZE_NEUTRAL)
	if eerie:
		haze *= Constants.EERIE_HAZE_TINT
	haze.a = 1.0
	RenderingServer.global_shader_parameter_set(&"env_haze", haze)
	var air := _result_density * _result_weight()
	RenderingServer.global_shader_parameter_set(&"result_air", Vector4(_result_color.r, _result_color.g, _result_color.b, air))
	RenderingServer.global_shader_parameter_set(&"result_air_most", _result_most)
	# scaled, not cut off at 1: that turned the blue greenish and the red white at the brightest moments
	var peak := maxf(light.r, maxf(light.g, light.b))
	light *= 1.0 / maxf(peak, 1.0)
	var weak := 1.0 - smoothstep(0.0, SPILL_HUE_FROM, peak)
	var plain := light.get_luminance()
	light = light.lerp(Color(plain, plain, plain), weak)
	light.a = 1.0
	RenderingServer.global_shader_parameter_set(&"env_light", light)
	RenderingServer.global_shader_parameter_set(&"combo_glow", COMBO_LASER_BOOST * _combo_level + COMBO_PULSE_LASER * pulse
			- QUIET_DIM * _quiet)

## Sets how lit up the scene is for the combo multiplier (1, 2, 4 or 8).
## Eases the track toward where the map's lanes point at show_beat, and the turn cue toward where its rotation events
## point (both straight ahead in the menus).
func _turn_track(delta: float) -> void:
	var playing := not menu_focus and Map.current_info != null
	if _track_turn.step(Map.track_rotation(show_beat) if playing else 0.0, delta):
		track_angle = _track_turn.angle
		_apply_track_turn()
	if _cue_turn.step(Map.cue_rotation(show_beat) if playing else 0.0, delta):
		track_deck.set_cue(_cue_turn.angle)

## Turns the track's turning parts to track_angle about the player's standing point, the strips' far fade with them.
func _apply_track_turn() -> void:
	track_turn.transform = TrackDeck.turned(track_angle)
	track_deck.turn(track_angle)
	track_lights_material.set_shader_parameter(&"track_angle", track_angle)
	classic_rig.light_room_material.set_shader_parameter(&"track_angle", track_angle)
	track_turned.emit(track_angle)

func set_combo_multiplier(multiplier: int) -> void:
	_combo_target = log(maxf(multiplier, 1)) / log(8.0)

## Starts a ring of light from the player for a good cut with the saber of this type (0 left, 1 right).
func cut_wave(saber_type: int) -> void:
	_cut_waves[saber_type] = 0.0

## Starts the result moment: a fail's dark stage and red air, or a clear's warm air and spark burst (see
## FAIL_HAZE_LEVEL).
func result_mood(failed: bool) -> void:
	_result_time = 0.0
	if failed:
		_result_color = Constants.DANGER_COLOR * FAIL_HAZE_LEVEL
		_result_density = FAIL_AIR_DENSITY
		_result_most = 1.0
		set_all_off()
		return
	_result_color = CLEAR_WARM.lerp(HOUSE_COLOR, CLEAR_HOUSE_MIX) * CLEAR_HAZE_LEVEL
	_result_density = CLEAR_AIR_DENSITY
	_result_most = CLEAR_AIR_MOST
	for i in CLEAR_SPARK_PLACES.size():
		_spark_burst(CLEAR_SPARK_PLACES[i], Map.color_left if i == 0 else Map.color_right)

## How far the air has turned to the result's colour now, 0 to 1.
func _result_weight() -> float:
	if _result_time < 0.0:
		return 0.0
	var fade_out_from := RESULT_FADE_IN_SECONDS + RESULT_HOLD_SECONDS
	if _result_time < RESULT_FADE_IN_SECONDS:
		return smoothstep(0.0, RESULT_FADE_IN_SECONDS, _result_time)
	return 1.0 - smoothstep(fade_out_from, fade_out_from + RESULT_FADE_OUT_SECONDS, _result_time)

## One burst of CLEAR_SPARKS sparks at `place`, starting white and cooling to `color`, freed when done.
func _spark_burst(place: Vector3, color: Color) -> void:
	var sparks := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.06, 0.06)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	quad.material = material
	sparks.mesh = quad
	sparks.amount = CLEAR_SPARKS
	sparks.lifetime = CLEAR_SPARK_SECONDS
	sparks.one_shot = true
	sparks.explosiveness = 1.0
	sparks.direction = Vector3.UP
	sparks.spread = 180.0
	sparks.initial_velocity_min = CLEAR_SPARK_SPEED.x
	sparks.initial_velocity_max = CLEAR_SPARK_SPEED.y
	sparks.gravity = Vector3(0.0, -4.0, 0.0)
	sparks.damping_min = 2.0
	sparks.damping_max = 3.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color.WHITE)
	ramp.set_color(1, Color(color, 0.0))
	sparks.color_ramp = ramp
	sparks.position = place
	add_child(sparks)
	sparks.finished.connect(sparks.queue_free)
	sparks.emitting = true

## Dims the air for a moment, for a miss, a bad cut or a bomb.
func mistake_dip() -> void:
	_mistake_dip = 1.0

## Brightens the air for a moment, for a combo milestone.
func combo_pulse() -> void:
	_combo_pulse = 1.0

## A song starts: work out its intensity curve and take the stage down, to be built again as the song builds. Its drops
## come by the lights alone until time_drops has the song's sound.
func start_show(events: Array[EventInfo], bpm: float) -> void:
	_intensity_curve = intensity_curve(events, bpm)
	_drops_stream = null
	_drops = SongDrops.find(_intensity_curve, PackedFloat32Array(), bpm)
	_result_time = -1.0
	_show_bpm = bpm
	_intensity = 0.0
	_built = 0.0
	_drop = false
	_encore_drop = false
	_encore = 0.0
	_show_encore()
	_henge_flood = 0.0
	_monolith_slit = 0.0
	_light_drop = false
	_light_drop_ease = 0.0
	_light_chapter_beats = chapter_beats(_intensity_curve, bpm)
	_light_chapter = 0.0
	_monolith_last = [Color.BLACK, Color.BLACK]
	_city_sign_last = Color.BLACK
	show_beat = 0.0
	classic_rig.set_built(0.0)
	metal_factory_rig.forget_light()

## Moves the show's drops (start_show's) to where `stream`, the song about to play, steps up; decoded on a worker (0.5 s for a
## 3 minute song on a desktop), or at once when it is the song decoded last (a restart).
func time_drops(stream: AudioStream) -> void:
	_drops_stream = stream
	if _intensity_curve.is_empty():
		return
	if stream != _jumps_stream:
		var decoded: Array[PackedFloat32Array] = []
		var task := WorkerThreadPool.add_task(func() -> void: decoded.append(SongDrops.jumps(stream)), false, "SongDrops")
		_drop_tasks[task] = true
		while not WorkerThreadPool.is_task_completed(task):
			await get_tree().process_frame
		WorkerThreadPool.wait_for_task_completion(task)
		_drop_tasks.erase(task)
		if stream != _drops_stream:
			return
		_jumps_stream = stream
		_song_jumps = decoded[0]
	_drops = SongDrops.find(_intensity_curve, _song_jumps, _show_bpm)

## Stops the decodes still running before the game closes.
func _exit_tree() -> void:
	SongDrops.stopping = true
	for task: int in _drop_tasks:
		WorkerThreadPool.wait_for_task_completion(task)
	SongDrops.stopping = false

func _update_show(delta: float) -> void:
	var was_drop := _drop
	_drop = false
	if menu_focus or _intensity_curve.is_empty():
		_update_hold(delta)
		_update_encore(delta)
		return
	var step := clampi(int(show_beat / INTENSITY_STEP), 0, _intensity_curve.size() - 1)
	_drop = _drops[step] == 1
	_update_hold(delta)
	if _drop and not was_drop:
		_encore_drop = drop_number(_drops, step) >= ENCORE_FROM
	_update_encore(delta)
	var target := 1.0 if _drop else _intensity_curve[step]
	var seconds := DROP_RISE_SECONDS if _drop else (INTENSITY_RISE_SECONDS if target > _intensity else INTENSITY_FALL_SECONDS)
	_intensity = move_toward(_intensity, target, delta / seconds)
	if _intensity > _built:
		_built = _intensity
		classic_rig.set_built(_built)
	if environment == "metal_factory":
		metal_factory_rig.build(0.0 if _drop else build_up(_drops, show_beat, _show_bpm), delta)
		metal_factory_rig.slam(show_beat, _show_bpm, _intensity)
		_factory_strips(delta)
		metal_factory_rig.turn_gears(delta, _intensity)
		metal_factory_rig.breathe(show_beat, _show_bpm, _intensity)

## The light strips on Metal Factory's rails have three levels (stage review, 2026-12-24: always full, they were the
## brightest thing by the lane): this share of their light in a quiet part, on the way in between, all of it on a drop.
const FACTORY_STRIP_QUIET := 0.3
const FACTORY_STRIP_SHOW := 0.6
const FACTORY_STRIP_SECONDS := 0.4
var _factory_strip := FACTORY_STRIP_QUIET

## Eases the rails' strips to the level the show is at.
func _factory_strips(delta: float) -> void:
	var goal := 1.0 if _drop else lerpf(FACTORY_STRIP_QUIET, FACTORY_STRIP_SHOW, _intensity)
	_factory_strip = move_toward(_factory_strip, goal, delta / FACTORY_STRIP_SECONDS)
	_rig.dim_bars(_factory_strip * _hush)

## Which of the song's drops (SongDrops.find) the one on at `step` is, 1 for the first; 0 before any.
static func drop_number(drops: PackedByteArray, step: int) -> int:
	var number := 0
	for i in step + 1:
		if drops[i] == 1 and (i == 0 or drops[i - 1] == 0):
			number += 1
	return number

## How far the light that runs during an encore is on its way, 0 to 1: a pass takes 4 beats, doubled until it is at least
## `seconds` long.
func _encore_pass(seconds: float) -> float:
	if _show_bpm <= 0.0:
		return 0.0
	var beats := 4.0
	while beats * 60.0 / _show_bpm < seconds:
		beats *= 2.0
	return fposmod(show_beat / beats, 1.0)

## Eases what the stage saves for the second drop in and out (see ENCORE_FROM); the fans are _update_sweep's.
func _update_encore(delta: float) -> void:
	var was := _encore
	_encore = move_toward(_encore, 1.0 if _drop and _encore_drop else 0.0, delta / ENCORE_SECONDS)
	if _encore != 0.0 or was != 0.0:
		_show_encore()

## Shows what the stage saves for the second drop as far as it has eased in (_encore).
func _show_encore() -> void:
	var level := smoothstep(0.0, 1.0, _encore)
	var along := _encore_pass(ENCORE_PASS_SECONDS)
	match environment:
		"neon_grid":
			var down := _encore_pass(ENCORE_GROUND_SECONDS)
			neon_floor_material.set_shader_parameter(&"grid_run", Vector2(ENCORE_GRID_FROM * (1.0 - down), level * sin(PI * down)))
		"night_city":
			sphere_material.set_shader_parameter(&"window_run", Vector2(along * ENCORE_TOWER_TOP, level * sin(PI * along)))
		"metal_factory":
			metal_factory_rig.run_windows(along * 1.3 - 0.15, level)
		"henge":
			sphere_material.set_shader_parameter(&"rise", level)

## Henge's show (doc/world/GAME_BIBLE.md: held breath, then release), from the show's intensity (intensity_curve, the
## map's light events): the slabs' edges light one by one from straight ahead out to both sides as the show builds (HENGE_BUILT_SHARE of the
## ring by _built) and all the way round over the run-up to a drop (build_up); on the drop every gap floods
## (HengeFloor.gdshader's flood), easing in over HENGE_FLOOD_RISE_SECONDS and out over HENGE_FLOOD_FALL_SECONDS, never
## a flash. A map without light events builds nothing: Henge stays dark (the owner's rule). Untuned.
const HENGE_BUILT_SHARE := 0.5
const HENGE_FLOOD_RISE_SECONDS := 0.6
const HENGE_FLOOD_FALL_SECONDS := 2.5
var _henge_flood := 0.0

## Lights Henge's slab edges (in the left and right lasers' colours, by where the track points) and the floor ring (in
## the floor lights'), with its build-up and drop (see HENGE_BUILT_SHARE).
func _update_henge(delta: float) -> void:
	var lit := 1.0
	if not menu_focus:
		lit = 1.0 if _drop else maxf(_built * HENGE_BUILT_SHARE, build_up(_drops, show_beat, _show_bpm))
	_henge_flood = move_toward(_henge_flood, 1.0 if _drop else 0.0,
			delta / (HENGE_FLOOD_RISE_SECONDS if _drop else HENGE_FLOOD_FALL_SECONDS))
	# the strips, and the slabs and floor they light (HengeFloor.gdshader)
	for material: ShaderMaterial in [henge_rig.strip_material, henge_rig.slab_material, henge_rig.floor_material]:
		material.set_shader_parameter(&"left_color", _hushed(left_waving_lasers_material))
		material.set_shader_parameter(&"right_color", _hushed(right_waving_lasers_material))
		material.set_shader_parameter(&"track_angle", track_angle)
		material.set_shader_parameter(&"lit", lit)
	henge_rig.floor_material.set_shader_parameter(&"flood", _henge_flood)
	henge_rig.floor_material.set_shader_parameter(&"gap_light", _wash(EventInfo.TYPE_SQUARE_LASERS, delta))
	henge_rig.slab_material.set_shader_parameter(&"foot_light", _wash(EventInfo.TYPE_DIAGONAL_LASERS, delta))
	henge_rig.floor_material.set_shader_parameter(&"ring_color", _hushed(track_lights_material) * _hold)

## Monolith's show (doc/world/GAME_BIBLE.md: standing before something that was here before you), from the show's
## intensity like Henge's: the slab's seams light from its foot up as the show builds (MONOLITH_BUILT_SHARE of them by
## _built) and all the way over the run-up to a drop (build_up); a drop opens the slit up
## its face to the top, easing over MONOLITH_SLIT_RISE_SECONDS and closing to MONOLITH_SLIT_REST over
## MONOLITH_SLIT_FALL_SECONDS after. A map without light events builds nothing: the slab stays dark (the owner's rule).
## Untuned.
const MONOLITH_BUILT_SHARE := 0.5
const MONOLITH_SLIT_REST := 0.15
const MONOLITH_SLIT_RISE_SECONDS := 1.5
const MONOLITH_SLIT_FALL_SECONDS := 4.0
var _monolith_slit := 0.0
## The slab's outline is calm (stage review, 2026-12-24): it follows its lasers over MONOLITH_EDGE_SECONDS and, once lit in
## a song, never falls under MONOLITH_EDGE_REST of its last colour, so the slab stays there in the quiet; the fast hits are
## on the thin lines inside. Untuned.
const MONOLITH_EDGE_SECONDS := 0.17
const MONOLITH_EDGE_REST := 0.2
## each edge's light now and the last colour it was lit in, left then right
var _monolith_edges: Array[Color] = [Color.BLACK, Color.BLACK]
var _monolith_last: Array[Color] = [Color.BLACK, Color.BLACK]

## The light of the slab's edge `side` (0 left, 1 right) `delta` seconds on, following its lasers' `material`.
func _monolith_edge(side: int, material: ShaderMaterial, delta: float) -> Color:
	var color: Color = material.get_shader_parameter(&"light_color")
	_monolith_last[side] = LightRig.hold_light(_monolith_last[side], color)
	var rest := _monolith_last[side] * MONOLITH_EDGE_REST
	if color.get_luminance() < rest.get_luminance():
		color = rest
	_monolith_edges[side] = _monolith_edges[side].lerp(color, 1.0 - exp(-delta / MONOLITH_EDGE_SECONDS))
	return _monolith_edges[side]

## Lights the Monolith's face: its edges in the left and right lasers' colours, its seams in the square bars' with the
## build-up, its slit and foot strip in the floor lights' with the drop.
func _update_monolith(delta: float) -> void:
	var lit := 1.0
	if not menu_focus:
		lit = 1.0 if _drop else maxf(_built * MONOLITH_BUILT_SHARE, build_up(_drops, show_beat, _show_bpm))
	_monolith_slit = move_toward(_monolith_slit, 1.0 if _drop else MONOLITH_SLIT_REST,
			delta / (MONOLITH_SLIT_RISE_SECONDS if _drop else MONOLITH_SLIT_FALL_SECONDS))
	var face := monolith_rig.face_material
	# the outline steps back while the seams climb toward a drop, and comes back with it
	var outline := 1.0 if menu_focus or _drop else 1.0 - build_up(_drops, show_beat, _show_bpm)
	var left := _monolith_edge(0, left_waving_lasers_material, delta) * outline
	var right := _monolith_edge(1, right_waving_lasers_material, delta) * outline
	for material: ShaderMaterial in [face, monolith_rig.glow_material]:
		material.set_shader_parameter(&"left_color", left)
		material.set_shader_parameter(&"right_color", right)
	face.set_shader_parameter(&"bar_color", _hushed(square_lasers_material))
	face.set_shader_parameter(&"floor_color", _hushed(track_lights_material))
	var lamps := _wash(EventInfo.TYPE_DIAGONAL_LASERS, delta)
	face.set_shader_parameter(&"ledge_light", lamps)
	# the encore's band leaves the slab's foot and fades out past the player
	var along := _encore_pass(ENCORE_GROUND_SECONDS)
	monolith_rig.set_cloud_light(lamps, Vector2(along * ENCORE_CLOUD_REACH, _encore * sin(PI * along)))
	face.set_shader_parameter(&"lit", lit)
	face.set_shader_parameter(&"slit", _monolith_slit)

## The light-and-motion stages' show (Veil, Lumia, Meridian; blockouts 2026-12-27, owner: "movement and light play"),
## the same for all three, from the show's intensity like Monolith's: `level` the show built so far (LIGHT_BUILT_SHARE
## of the way by _built) or the run-up to a drop (build_up), `build` the run-up alone, `drop` a drop (the stages' shared drop, _drop,
## from the song's sound) easing in over LIGHT_DROP_RISE_SECONDS and out over LIGHT_DROP_FALL_SECONDS, `clock` a time that runs
## LIGHT_CLOCK_REST to LIGHT_CLOCK_REST + LIGHT_CLOCK_GAIN times as fast as the intensity rises (motion speeds with the
## song). Set on every one of the stage's materials and its sky (light_stage.gdshaderinc). A map without light events
## builds nothing and its colours stay black: the stage stays dark (the owner's rule). Untuned.
const LIGHT_BUILT_SHARE := 0.6
const LIGHT_DROP_RISE_SECONDS := 1.2
const LIGHT_DROP_FALL_SECONDS := 4.0
const LIGHT_CLOCK_REST := 0.5
const LIGHT_CLOCK_GAIN := 1.0
var _light_drop := false
var _light_drop_ease := 0.0
var _light_clock := 0.0
## the light stages' pieces: the angle ring spins have turned them (radians) and how far ring zooms have drawn them in
var _light_turn := 0.0
var _light_squeeze := 0.0
## the map has ring zooms: then they alone draw the light stages' pieces in; otherwise a drop's run-up does
var _light_has_zoom := false
## the light stages' line motifs: the one showing, the one before, the blend between and the bar group it belongs to
var _motif := 0
var _motif_before := 0
var _motif_mix := 1.0
var _motif_section := -1
## how many line motifs the light stages have, how many beats each lasts and how long the change takes (seconds)
const MOTIF_COUNT := 6
const MOTIF_BEATS := 16.0
const MOTIF_BLEND_SECONDS := 2.0
## The light stages' chapters (owner 2026-12-27: the stage changes shape at the song's two biggest drops and stays so):
## a chapter starts at each peak section, a run of the curve over STRIP_DROP held CHAPTER_PEAK_SECONDS, the
## CHAPTER_COUNT - 1 longest taken in song order; a song with fewer peaks changes at its steepest rise after each
## CHAPTER_FALLBACK share of the song instead. Over the CHAPTER_LEAD_SECONDS before a change the shape eases
## CHAPTER_LEAD of the way to the next (a hint in the build-up), then morphs the rest over CHAPTER_MORPH_SECONDS at the
## change (EF review 2026-12-27; untuned).
const CHAPTER_COUNT := 3
const CHAPTER_PEAK_SECONDS := 8.0
const CHAPTER_FALLBACK: Array[float] = [1.0 / 3.0, 2.0 / 3.0]
const CHAPTER_MORPH_SECONDS := 6.0
## how long the light stages' pieces take to glide in or out on a ring zoom
const LIGHT_SQUEEZE_SECONDS := 1.2
const CHAPTER_LEAD := 0.15
const CHAPTER_LEAD_SECONDS := 8.0
var _light_chapter_beats := PackedFloat32Array()
var _light_chapter := 0.0
## The left and right lasers' colours as the light stages show them: a group turning on comes up over
## LIGHT_SIDE_RISE_SECONDS and one turning off fades over LIGHT_SIDE_FALL_SECONDS, so fast left-right swaps read as a
## sweep instead of two half-lit sides (EF review 2026-12-27; untuned).
const LIGHT_SIDE_RISE_SECONDS := 0.06
const LIGHT_SIDE_FALL_SECONDS := 0.3
var _light_left := Color.BLACK
var _light_right := Color.BLACK

## Drives a light-and-motion stage's `materials` and the sky from the light groups and the show.
func _update_light_stage(materials: Array[ShaderMaterial], delta: float) -> void:
	_light_drop = not menu_focus and _drop
	var build := 0.0 if menu_focus or _drop else build_up(_drops, show_beat, _show_bpm)
	var level := 1.0 if menu_focus else maxf(_built * LIGHT_BUILT_SHARE, build)
	_light_drop_ease = move_toward(_light_drop_ease, 1.0 if _light_drop else 0.0,
			delta / (LIGHT_DROP_RISE_SECONDS if _light_drop else LIGHT_DROP_FALL_SECONDS))
	_light_clock += delta * (LIGHT_CLOCK_REST + LIGHT_CLOCK_GAIN * _intensity)
	_light_turn += delta * (-ring_rot_speed if ring_rot_inv_dir else ring_rot_speed)
	var squeeze_to := (1.0 if rings_in else 0.0) if _light_has_zoom else build
	var section := -1 if menu_focus else int(show_beat / MOTIF_BEATS)
	if section != _motif_section:
		_motif_section = section
		_motif_before = _motif
		_motif = 0 if section < 0 else (_motif + 1 + absi(hash(section)) % (MOTIF_COUNT - 1)) % MOTIF_COUNT
		_motif_mix = 0.0
	_motif_mix = move_toward(_motif_mix, 1.0, delta / MOTIF_BLEND_SECONDS)
	_light_squeeze = move_toward(_light_squeeze, 0.0 if menu_focus else squeeze_to, delta / LIGHT_SQUEEZE_SECONDS)
	var chapter := 0
	if not menu_focus:
		for beat in _light_chapter_beats:
			chapter += 1 if show_beat >= beat else 0
	_light_chapter = move_toward(_light_chapter, chapter, delta / CHAPTER_MORPH_SECONDS)
	var shown := int(_light_chapter)
	var eased := shown + smoothstep(0.0, 1.0, _light_chapter - shown)
	if not menu_focus and _show_bpm > 0.0 and shown < _light_chapter_beats.size():
		var lead_beats := CHAPTER_LEAD_SECONDS * _show_bpm / 60.0
		var lead := clampf((show_beat - _light_chapter_beats[shown] + lead_beats) / lead_beats, 0.0, 1.0)
		eased = maxf(eased, shown + CHAPTER_LEAD * smoothstep(0.0, 1.0, lead))
	_light_left = _light_side(_light_left, left_waving_lasers_material.get_shader_parameter(&"light_color"), delta)
	_light_right = _light_side(_light_right, right_waving_lasers_material.get_shader_parameter(&"light_color"), delta)
	var values := {
		&"diag_color": diagonal_lasers_material.get_shader_parameter(&"light_color"),
		&"bar_color": square_lasers_material.get_shader_parameter(&"light_color"),
		&"left_color": _light_left,
		&"right_color": _light_right,
		&"floor_color": track_lights_material.get_shader_parameter(&"light_color"),
		&"level": level,
		&"build": build,
		&"drop": smoothstep(0.0, 1.0, _light_drop_ease),
		&"clock": _light_clock,
		&"chapter": eased,
		&"beat": 0.0 if menu_focus else show_beat,
		&"turn": _light_turn,
		&"squeeze": smoothstep(0.0, 1.0, _light_squeeze),
		&"motif_from": float(_motif_before),
		&"motif_to": float(_motif),
		&"motif_mix": smoothstep(0.0, 1.0, _motif_mix),
	}
	for material: ShaderMaterial in materials + [sphere_material]:
		for key: StringName in values:
			material.set_shader_parameter(key, values[key])

## The colour a light stage shows for a side, from `shown` toward the group's `target`: up over
## LIGHT_SIDE_RISE_SECONDS when it brightens, down over LIGHT_SIDE_FALL_SECONDS when it dims.
func _light_side(shown: Color, target: Color, delta: float) -> Color:
	var brighter := target.get_luminance() > shown.get_luminance()
	var weight := clampf(delta / (LIGHT_SIDE_RISE_SECONDS if brighter else LIGHT_SIDE_FALL_SECONDS), 0.0, 1.0)
	return shown.lerp(target, weight)

## The beats where the light stages' chapters 2 and up begin in `curve` (intensity_curve at `bpm`), in song order: the
## starts of the longest peak sections, else the steepest rise in each span from one CHAPTER_FALLBACK share to the next (see CHAPTER_COUNT). Empty for a
## song without light events, which stays dark and never changes.
static func chapter_beats(curve: PackedFloat32Array, bpm: float) -> PackedFloat32Array:
	var beats := PackedFloat32Array()
	if curve.is_empty() or bpm <= 0.0:
		return beats
	var hold := roundi(CHAPTER_PEAK_SECONDS * bpm / 60.0 / INTENSITY_STEP)
	var peaks: Array[Vector2i] = []  # (start step, length in steps)
	var start := -1
	for i in curve.size() + 1:
		var high := i < curve.size() and curve[i] > STRIP_DROP
		if high and start < 0:
			start = i
		elif not high and start >= 0:
			if i - start >= hold:
				peaks.append(Vector2i(start, i - start))
			start = -1
	peaks.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y > b.y)
	peaks.resize(mini(peaks.size(), CHAPTER_COUNT - 1))
	if peaks.size() == CHAPTER_COUNT - 1:
		peaks.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x)
		for peak in peaks:
			beats.append(peak.x * INTENSITY_STEP)
		return beats
	for k in CHAPTER_FALLBACK.size():
		# each fallback looks only up to the next one's share, so two never land together
		var from := int(CHAPTER_FALLBACK[k] * (curve.size() - 1))
		var to := int(CHAPTER_FALLBACK[k + 1] * (curve.size() - 1)) if k + 1 < CHAPTER_FALLBACK.size() else curve.size()
		var best := from + 1
		for i in range(from + 1, to):
			if curve[i] - curve[i - 1] > curve[best] - curve[best - 1]:
				best = i
		beats.append(mini(best, curve.size() - 1) * INTENSITY_STEP)
	return beats

## How close the drop after `beat` in `drops` (SongDrops.find at `bpm`) is: 0 when none comes within BUILD_UP_SECONDS,
## rising to 1 as it arrives.
static func build_up(drops: PackedByteArray, beat: float, bpm: float) -> float:
	if drops.is_empty() or bpm <= 0.0:
		return 0.0
	var steps := maxi(1, roundi(BUILD_UP_SECONDS * bpm / 60.0 / INTENSITY_STEP))
	var now := int(beat / INTENSITY_STEP)
	for k in range(1, steps + 1):
		if now + k >= drops.size():
			break
		if drops[now + k] == 1:
			return 1.0 - float(k) / steps
	return 0.0

## Moves the hold before a drop on by `delta` seconds (see HOLD_LEVEL).
func _update_hold(delta: float) -> void:
	var left := INF if menu_focus or _drop else drop_in(_drops, show_beat, _show_bpm)
	_hold = move_toward(_hold, HOLD_LEVEL if left <= BUILD_UP_SECONDS else 1.0,
			delta * (1.0 - HOLD_LEVEL) / (HOLD_SECONDS if left <= BUILD_UP_SECONDS else HUSH_RISE_SECONDS))
	var dark := left <= HUSH_SECONDS
	_hush = move_toward(_hush, 0.0 if dark else 1.0, delta / (HUSH_FALL_SECONDS if dark else HUSH_RISE_SECONDS))
	sphere_material.set_shader_parameter(&"hold", _hold * _hush)

## The light a group's `material` gives the stage's own strips now: dark right before a drop (HUSH_SECONDS).
func _hushed(material: ShaderMaterial) -> Color:
	return (material.get_shader_parameter(&"light_color") as Color) * _hush

## Seconds from `beat` to the drop after it in `drops` (SongDrops.find at `bpm`), INF when none comes within
## BUILD_UP_SECONDS.
static func drop_in(drops: PackedByteArray, beat: float, bpm: float) -> float:
	var near := build_up(drops, beat, bpm)
	if near <= 0.0:
		return INF
	var steps := maxi(1, roundi(BUILD_UP_SECONDS * bpm / 60.0 / INTENSITY_STEP))
	return (roundf((1.0 - near) * steps) - fposmod(beat / INTENSITY_STEP, 1.0)) * INTENSITY_STEP * 60.0 / bpm

## Turns the moving heads toward the build-up sweep and back (see BUILD_UP_SECONDS), on the stages in SWEEPS.
func _update_sweep(delta: float) -> void:
	var sweeping := environment in SWEEPS and not menu_focus and not _drop
	var target := build_up(_drops, show_beat, _show_bpm) if sweeping else 0.0
	if environment in SWEEPS and DebugView.flags & DebugView.FORCE_SWEEP != 0:
		target = 1.0
	_sweep = move_toward(_sweep, target, delta / SWEEP_EASE_SECONDS) if environment in SWEEPS else 0.0
	var fan := smoothstep(0.0, 1.0, _encore) if environment in ENCORE_FANS else 0.0
	if _sweep == 0.0 and fan == 0.0:
		for laser: Node3D in _sweep_rest:
			laser.global_transform = _sweep_rest[laser]
		_sweep_rest.clear()
		return
	var sweep: Dictionary = SWEEPS[environment]
	if _sweep_rest.is_empty():
		for laser: Node3D in diagonal_lasers:
			if laser.global_position.y >= sweep["min_height"]:
				_sweep_rest[laser] = laser.global_transform
	_sweep_phase = fmod(_sweep_phase + delta / lerpf(SWEEP_PERIOD_START, SWEEP_PERIOD_END, _sweep), 1.0)
	var turn := smoothstep(0.0, 1.0, _sweep)
	for i in diagonal_lasers.size():
		var laser: Node3D = diagonal_lasers[i]
		if not _sweep_rest.has(laser):
			continue
		var rest: Transform3D = _sweep_rest[laser]
		var pan := sin(TAU * (_sweep_phase + i * SWEEP_PHASE_STEP)) * float(sweep["half_width"])
		var toward := (Vector3(sweep["target"]) + Vector3(pan, 0.0, 0.0) - rest.origin).normalized()
		var direction := (-rest.basis.z.normalized()).slerp(toward, turn)
		if fan > 0.0:
			direction = direction.slerp(_encore_aim(rest.origin), fan).normalized()
		LightRig.aim(laser, rest.origin, direction)

## Which way `laser`, a diagonal laser at rest at `from`, points on a song's second drop (ENCORE_FANS): by its place among
## the heads on its side, near to far, so both sides mirror each other whatever order the stage hung them in.
func _encore_aim(from: Vector3) -> Vector3:
	var place := 0
	var count := 0
	for laser: Node3D in _sweep_rest:
		var other: Vector3 = _sweep_rest[laser].origin
		if signf(other.x) == signf(from.x):
			count += 1
			if other.z > from.z + 0.01 or (absf(other.z - from.z) <= 0.01 and absf(other.x) < absf(from.x) - 0.01):
				place += 1
	var angles := ENCORE_FANS[environment]
	var angle := deg_to_rad(lerpf(angles.x, angles.y, float(place) / maxi(count - 1, 1)))
	return Vector3(signf(from.x) * sin(angle), cos(angle), 0.0)

## In Classic the moving heads stand on the hanging scaffolds: they ride up and down with theirs, their beams hidden until
## it is in place.
func _follow_frames() -> void:
	if environment != "classic" or (classic_rig.standing() and not _heads_hoisted):
		return
	for laser: Node3D in diagonal_lasers:
		var up := classic_rig.drop_at(laser.global_position.z)
		laser.visible = up == 0.0
		laser.global_position.y = ClassicRig.SCAFFOLD_Y + LaserFixtures.YOKE_FOOT + up
	_heads_hoisted = not classic_rig.standing()

## The intensity, 0 to 1, every INTENSITY_STEP beats from the song's start to its last light event (see
## INTENSITY_WINDOW_SECONDS). Empty when the map has no light events.
static func intensity_curve(events: Array[EventInfo], bpm: float) -> PackedFloat32Array:
	var last := -1.0
	for e in events:
		if e.type >= EventInfo.TYPE_DIAGONAL_LASERS and e.type <= EventInfo.TYPE_FLOOR_LIGHTS:
			last = maxf(last, e.beat)
	if last < 0.0 or bpm <= 0.0:
		return PackedFloat32Array()
	var count := int(last / INTENSITY_STEP) + 1
	var per_step := PackedFloat32Array()
	per_step.resize(count)
	for e in events:
		if e.type >= EventInfo.TYPE_DIAGONAL_LASERS and e.type <= EventInfo.TYPE_FLOOR_LIGHTS and e.beat >= 0.0:
			per_step[int(e.beat / INTENSITY_STEP)] += 1.0
	# events in the window ending at each step
	var window := maxi(1, roundi(INTENSITY_WINDOW_SECONDS * bpm / 60.0 / INTENSITY_STEP))
	var rates := PackedFloat32Array()
	rates.resize(count)
	var sum := 0.0
	for i in count:
		sum += per_step[i]
		if i >= window:
			sum -= per_step[i - window]
		rates[i] = sum
	var sorted := rates.duplicate()
	sorted.sort()
	var low := sorted[int(INTENSITY_LOW * (count - 1))]
	var high := maxf(sorted[int(INTENSITY_HIGH * (count - 1))], low + 1.0)
	var curve := PackedFloat32Array()
	curve.resize(count)
	for i in count:
		curve[i] = clampf((rates[i] - low) / (high - low), 0.0, 1.0)
	return curve

## Dims the scene for the menus, fading over a second, and fills the stage with smoke; off, it clears the smoke and
## leaves the lights to the song, which sets them next.
func set_menu_focus(on: bool) -> void:
	if on == menu_focus and on:
		_apply_menu_lights()
		return
	menu_focus = on
	RenderingServer.global_shader_parameter_set(&"vapour_on", 0.0 if on else 1.0)
	if not on:
		stage_smoke.dissipate()
		# the show starts: every light goes dark, the song turns its own lights on (BeepSaber_Game.start_map)
		if not disabled:
			for type in 5:
				turn_light_off(type)
		_laser_speeds = [1.0, 1.0]
		return
	_menu_time = 0.0
	# between songs the rig stands complete and the pistons rest raised
	classic_rig.set_built(1.0)
	metal_factory_rig.slam(0.0, 0.0, 0.0)
	stage_smoke.refill()
	_combo_target = 0.0
	ring_rot_speed = 0.0
	_light_has_zoom = false
	_light_turn = 0.0
	for side in 2:
		var player := [left_laser_anim_player, right_laser_anim_player][side] as AnimationPlayer
		_laser_speeds[side] = player.current_animation_length / MENU_LASER_SWEEP_SECONDS
		player.seek(randf_range(0.0, player.current_animation_length), true)
	_apply_menu_lights()

## A note colour pulled toward the house colour and dimmed to a part of itself, for the menus.
static func _menu_color(color: Color, level: float) -> Color:
	return color.lerp(HOUSE_COLOR, MENU_HOUSE_MIX).darkened(1.0 - level)

## Pre-show lighting faded in over MENU_FADE_SECONDS: static lights at MENU_BREATH_LOW, waving lasers at
## MENU_LASER_LEVEL.
func _apply_menu_lights() -> void:
	if disabled:
		return
	fade_light_from_current(EventInfo.TYPE_DIAGONAL_LASERS, _menu_color(left_color, MENU_BREATH_LOW))
	fade_light_from_current(EventInfo.TYPE_SQUARE_LASERS, _menu_color(right_color, MENU_BREATH_LOW))
	fade_light_from_current(EventInfo.TYPE_FLOOR_LIGHTS, _menu_color(right_color, MENU_BREATH_LOW))
	fade_light_from_current(EventInfo.TYPE_LEFT_WAVING_LASERS, _menu_color(left_color, MENU_LASER_LEVEL))
	fade_light_from_current(EventInfo.TYPE_RIGHT_WAVING_LASERS, _menu_color(right_color, MENU_LASER_LEVEL))

## Slowly brightens and dims the static lights between MENU_BREATH_LOW and MENU_BREATH_HIGH.
func _breathe(delta: float) -> void:
	_menu_time += delta
	if disabled or _menu_time < MENU_FADE_SECONDS:
		return
	var eerie := Settings.atmosphere == "Eerie"
	var level := lerpf(EERIE_BREATH_LOW if eerie else MENU_BREATH_LOW, EERIE_BREATH_HIGH if eerie else MENU_BREATH_HIGH,
		0.5 - 0.5 * cos(TAU * (_menu_time - MENU_FADE_SECONDS) / (EERIE_BREATH_SECONDS if eerie else MENU_BREATH_SECONDS)))
	turn_light_on(EventInfo.TYPE_DIAGONAL_LASERS, _menu_color(left_color, level))
	turn_light_on(EventInfo.TYPE_SQUARE_LASERS, _menu_color(right_color, level))
	turn_light_on(EventInfo.TYPE_FLOOR_LIGHTS, _menu_color(right_color, level))

func update_left_color(color: Color) -> void:
	left_color = color
	metal_factory_rig.set_spark_colors(left_color, right_color)
	if menu_focus:
		_apply_menu_lights()
		return
	turn_light_on(EventInfo.TYPE_DIAGONAL_LASERS, color)
	turn_light_on(EventInfo.TYPE_LEFT_WAVING_LASERS, color)
	turn_light_on(EventInfo.TYPE_RIGHT_WAVING_LASERS, color)

func update_right_color(color: Color) -> void:
	right_color = color
	metal_factory_rig.set_spark_colors(left_color, right_color)
	PLATFORM_LIGHTS.set_shader_parameter(&"light_color", color)
	if menu_focus:
		_apply_menu_lights()
		return
	turn_light_on(EventInfo.TYPE_SQUARE_LASERS, color)
	turn_light_on(EventInfo.TYPE_FLOOR_LIGHTS, color)

func set_all_off() -> void:
	if disabled:
		for i in range(1,4):
			turn_light_off(i)
		ring_holder.visible = false
	else:
		for i in range(5):
			turn_light_off(i)

func set_all_on(left: Color, right: Color) -> void:
	if !disabled:
		update_left_color(left)
		update_right_color(right)
		ring_holder.visible = rings_enabled and not Settings.mixed_reality

func process_event(data: EventInfo) -> void:
	if disabled: return
	if data.type in range(0,5):
		_since_event = 0.0
		match data.value:
			EventInfo.VALUE_LIGHTS_OFF:
				turn_light_off(data.type)
			EventInfo.VALUE_LIGHTS_RIGHT_ON:
				turn_light_on(data.type, right_color)
			EventInfo.VALUE_LIGHTS_RIGHT_FLASH:
				flash_light_on(data.type, right_color)
			EventInfo.VALUE_LIGHTS_RIGHT_FADE:
				flash_light_then_fade_off(data.type, right_color)
			EventInfo.VALUE_LIGHTS_FADE_TO_RIGHT:
				fade_light_from_current(data.type, right_color)
			EventInfo.VALUE_LIGHTS_LEFT_ON:
				turn_light_on(data.type, left_color)
			EventInfo.VALUE_LIGHTS_LEFT_FLASH:
				flash_light_on(data.type, left_color)
			EventInfo.VALUE_LIGHTS_LEFT_FADE:
				flash_light_then_fade_off(data.type, left_color)
			EventInfo.VALUE_LIGHTS_FADE_TO_LEFT:
				fade_light_from_current(data.type, left_color)
			EventInfo.VALUE_LIGHTS_WHITE_ON:
				turn_light_on(data.type, Color.WHITE)
			EventInfo.VALUE_LIGHTS_WHITE_FLASH:
				flash_light_on(data.type, Color.WHITE)
			EventInfo.VALUE_LIGHTS_WHITE_FADE:
				flash_light_then_fade_off(data.type, Color.WHITE)
			EventInfo.VALUE_LIGHTS_FADE_TO_WHITE:
				fade_light_from_current(data.type, Color.WHITE)
	else:
		match data.type:
			8:
				var ringtween := ring_holder.create_tween()
				if absf(ring_rot_speed) < 1.0:
					ring_rot_inv_dir = not ring_rot_inv_dir
				@warning_ignore("return_value_discarded")
				ringtween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT).tween_property(self, ^"ring_rot_speed", 0.0, 2.0).from(3.0)
				ringtween.play()
			9:
				_light_has_zoom = true
				ring_anim_player.stop(false)
				ring_anim_player.play(&"out" if rings_in else &"in")
				rings_in = not rings_in
			12:
				_set_laser_speed(0, float(data.value) * 0.125)
			13:
				_set_laser_speed(1, float(data.value) * 0.125)

## How fast the left and right waving lasers sweep (animation speed), and how much that changes a second on the way
## to a new speed: heads turn like machines (AGENTS.md "Light", rule 7). Untuned.
const LASER_SPEED_EASE := 4.0
var _laser_speeds: Array[float] = [1.0, 1.0]

## The map gives the waving lasers of `side` (0 left, 1 right) a new speed. Dark, they also start from a new place, so
## the two sides don't sweep alike; lit, they sweep on from where they are: a lit beam never jumps (owner, 2026-12-25).
func _set_laser_speed(side: int, speed: float) -> void:
	_laser_speeds[side] = speed
	if _current_color(EventInfo.TYPE_LEFT_WAVING_LASERS + side).get_luminance() > 0.01:
		return
	var player := left_laser_anim_player if side == 0 else right_laser_anim_player
	player.speed_scale = speed
	player.seek(randf_range(0.0, player.current_animation_length), true)

var prev_tweeners: Array[Tween] = [null,null,null,null,null]

func stop_prev_tween(type: int) -> void:
	if prev_tweeners[type] != null:
		prev_tweeners[type].kill()
		prev_tweeners[type] = null

func turn_light_off(type: int) -> void:
	stop_prev_tween(type)
	_on_Tween_tween_step(Color.BLACK, type)
	match type:
		EventInfo.TYPE_DIAGONAL_LASERS:
			diagonal_lasers_holder.visible = false
			diagonal_lasers_material.set_shader_parameter(&"light_color", Color.BLACK)
		EventInfo.TYPE_SQUARE_LASERS:
			square_lasers_holder.visible = false
			square_lasers_material.set_shader_parameter(&"light_color", Color.BLACK)
		EventInfo.TYPE_LEFT_WAVING_LASERS:
			left_waving_lasers_holder.visible = false
			left_waving_lasers_material.set_shader_parameter(&"light_color", Color.BLACK)
		EventInfo.TYPE_RIGHT_WAVING_LASERS:
			right_waving_lasers_holder.visible = false
			right_waving_lasers_material.set_shader_parameter(&"light_color", Color.BLACK)
		EventInfo.TYPE_FLOOR_LIGHTS:
			var rest := _track_rest(_current_color(type))
			track_lights_material.set_shader_parameter(&"light_color", rest)
			floor_material.albedo_color = rest
	
func turn_light_on(type: int, color: Color) -> void:
	_set_light_param(StringName("bg_%d_tint" % type), color)
	stop_prev_tween(type)
	_on_Tween_tween_step(color, type)
	match type:
		EventInfo.TYPE_DIAGONAL_LASERS:
			diagonal_lasers_holder.visible = not Settings.mixed_reality
			diagonal_lasers_material.set_shader_parameter(&"light_color", color)
		EventInfo.TYPE_SQUARE_LASERS:
			square_lasers_holder.visible = not Settings.mixed_reality
			square_lasers_material.set_shader_parameter(&"light_color", color)
		EventInfo.TYPE_LEFT_WAVING_LASERS:
			left_waving_lasers_holder.visible = not Settings.mixed_reality
			left_waving_lasers_material.set_shader_parameter(&"light_color", color)
		EventInfo.TYPE_RIGHT_WAVING_LASERS:
			right_waving_lasers_holder.visible = not Settings.mixed_reality
			right_waving_lasers_material.set_shader_parameter(&"light_color", color)
		EventInfo.TYPE_FLOOR_LIGHTS:
			track_lights_holder.visible = true
			track_lights_material.set_shader_parameter(&"light_color", color)
			floor_material.albedo_color = color

## At most this many flashes a second per light group (WCAG 2.3.1, three flashes, for photosensitive players);
## a map's further flashes in that second fade to their colour instead of jumping to it. Always on.
const MAX_FLASHES_PER_SECOND := 3
## When each light group's recent flashes started (msec).
var _flash_times: Array[PackedInt64Array] = [PackedInt64Array(), PackedInt64Array(), PackedInt64Array(),
		PackedInt64Array(), PackedInt64Array()]

## True (and counted) if the light group may flash now (MAX_FLASHES_PER_SECOND).
func _flash_allowed(type: int) -> bool:
	var now := Time.get_ticks_msec()
	var recent := PackedInt64Array()
	for t in _flash_times[type]:
		if now - t < 1000:
			recent.append(t)
	var allowed := recent.size() < MAX_FLASHES_PER_SECOND
	if allowed:
		recent.append(now)
	_flash_times[type] = recent
	return allowed

func flash_light_on(type: int, color: Color) -> void:
	if not _flash_allowed(type):
		fade_light_from_current(type, color)
		return
	_set_light_param(StringName("bg_%d_tint" % type), color)
	fade_light(type, color * FLASH_BOOST, color, false, Tween.TRANS_LINEAR, Tween.EASE_OUT)

func flash_light_then_fade_off(type: int, color: Color) -> void:
	_set_light_param(StringName("bg_%d_tint" % type), color)
	if not _flash_allowed(type):
		fade_light(type, _current_color(type), Color.BLACK, true, Tween.TRANS_QUAD, Tween.EASE_IN)
		return
	fade_light(type, color * FLASH_BOOST, Color.BLACK, true, Tween.TRANS_QUAD, Tween.EASE_IN)

func fade_light_from_current(type: int, to_color: Color) -> void:
	fade_light(type, _current_color(type), to_color, false, Tween.TRANS_LINEAR, Tween.EASE_IN)

## A light group's colour now.
func _current_color(type: int) -> Color:
	match type:
		EventInfo.TYPE_DIAGONAL_LASERS:
			return diagonal_lasers_material.get_shader_parameter(&"light_color")
		EventInfo.TYPE_SQUARE_LASERS:
			return square_lasers_material.get_shader_parameter(&"light_color")
		EventInfo.TYPE_LEFT_WAVING_LASERS:
			return left_waving_lasers_material.get_shader_parameter(&"light_color")
		EventInfo.TYPE_RIGHT_WAVING_LASERS:
			return right_waving_lasers_material.get_shader_parameter(&"light_color")
		_:
			return floor_material.albedo_color

## The track lights never go out (stage review, 2026-12-24): off, they keep their last colour at this
## brightness, so a blackout never takes the lane away. Untuned.
const TRACK_LIGHT_FLOOR := 0.1

## The track lights' colour when off, after `color` (see TRACK_LIGHT_FLOOR): the same however often they are turned off,
## and black if they were never lit (a map without lights stays dark).
func _track_rest(color: Color) -> Color:
	return Color.from_hsv(color.h, color.s, minf(color.v, TRACK_LIGHT_FLOOR))

## Whether the track lights are on, not just at rest (TRACK_LIGHT_FLOOR): at rest they light neither the air nor the
## scenery, so a blackout stays one.
func _track_lit() -> bool:
	return floor_material.albedo_color.v > TRACK_LIGHT_FLOOR + 0.01

func fade_light(type: int, from: Color, to: Color, turn_off_after_fade: bool, trans_type: Tween.TransitionType, ease_type: Tween.EaseType) -> void:
	stop_prev_tween(type)
	var track_off := type == EventInfo.TYPE_FLOOR_LIGHTS and turn_off_after_fade
	if track_off:
		to = _track_rest(from)
	
	var group: Node3D
	var material: Array[Material] = []
	match type:
		EventInfo.TYPE_DIAGONAL_LASERS:
			group = diagonal_lasers_holder
			material = [diagonal_lasers_material]
		EventInfo.TYPE_SQUARE_LASERS:
			group = square_lasers_holder
			material = [square_lasers_material]
		EventInfo.TYPE_LEFT_WAVING_LASERS:
			group = left_waving_lasers_holder
			material = [left_waving_lasers_material]
		EventInfo.TYPE_RIGHT_WAVING_LASERS:
			group = right_waving_lasers_holder
			material = [right_waving_lasers_material]
		EventInfo.TYPE_FLOOR_LIGHTS:
			group = track_lights_holder
			material = [track_lights_material, floor_material]
	
	# mixed reality shows no other stage's lasers (show_scenery_for_mixed_reality); its track lights stay
	group.visible = group == track_lights_holder or not Settings.mixed_reality
	
	var tween := group.create_tween()
	@warning_ignore("return_value_discarded")
	tween.set_parallel().set_trans(trans_type).set_ease(ease_type)
	for m in material:
		@warning_ignore("return_value_discarded")
		tween.tween_property(m, ^"shader_parameter/light_color" if m is ShaderMaterial else ^"albedo_color", to, 1).from(from)
	@warning_ignore("return_value_discarded")
	tween.tween_method(_on_Tween_tween_step.bind(type), from, to, 1)
	tween.play()
	prev_tweeners[type] = tween
	await tween.finished
	if turn_off_after_fade:
		group.visible = track_off
		tween.kill()
		_on_Tween_tween_step(Color.BLACK, type)

func _on_Tween_tween_step(value: Color, id: int) -> void:
	_set_light_param(INTENSITY_PARAMS[id], value.v)

## Sets one of the sky's light parameters.
func _set_light_param(param: StringName, value: Variant) -> void:
	if param == &"bg_4_tint" and environment == "neon_grid":
		# Neon Grid's sun is a large area where the notes come out: its hue glides (_update_glides), its brightness
		# keeps the events' beat
		_sun_goal = value
		return
	sphere_material.set_shader_parameter(param, value)

## Large areas whose colour came straight from the events glide to it instead (stage review, 2026-12-24: hue cuts every
## half second on wide surfaces are a comfort risk; AGENTS.md "Light", rule 7): Neon Grid's sun and Pulse Void's glass.
## Thin strips and beams still snap.
var _sun_goal := Color.BLACK
var _sun_tint := Color.BLACK
var _panel_color := Color.BLACK

## Eases the large areas' colours toward their goals (see _sun_goal).
func _update_glides(delta: float) -> void:
	if environment == "neon_grid":
		_sun_tint = _glide(_sun_tint, _sun_goal, delta)
		sphere_material.set_shader_parameter(&"bg_4_tint", _sun_tint)
	if environment == "pulse_void" and pulse_void.panel_material:
		var goal: Color = pulse_void.panel_material.get_shader_parameter(&"light_color")
		_panel_color = _glide(_panel_color, goal, delta)
		pulse_void.panel_material.set_shader_parameter(&"light_color", _panel_color)

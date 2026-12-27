extends Node3D
class_name Benchmark
## A hands-off GPU benchmark for the headset ("Measure the menu" in Settings > Advanced, or tools/bench.sh over adb,
## which drops FLAG_FILE that the song menu looks for every 2 s). It steps the game through fixed phases of
## PHASE_SECONDS, from the song menu with a synthetic pointer and keyboard to each graphics option off and on and
## then a song, printing "BENCH start <phase>" and "BENCH end <phase>" so tools/bench_report.py can match the
## headset's per-second PxrMetric timings to each phase. A label left of the menu shows the step and time left, with
## Cancel. Settings it changes are put back at the end or on cancel, and never saved. The headset has to be worn (or
## its proximity sensor covered): with the display off the runtime doesn't render the game.
## The flag file may name a mode: RESOLUTION runs only the render scale phases (tools/bench.sh --only resolution).

## The flag file in Constants.APPDATA_PATH; it is removed when a run starts.
const FLAG_FILE := "benchmark"
const PHASE_SECONDS := 20.0
## Time to let the menu settle (songs listed, covers loaded) before the first phase.
const SETTLE_SECONDS := 6.0
const SONG_SECONDS := 60.0
## The synthetic pointer: one sweep over the menu every SWEEP_SECONDS, within this part of the menu canvas
## (x, y from -0.5 to 0.5, y up).
const SWEEP_SECONDS := 3.0
const SWEEP_AREA := Rect2(-0.48, -0.45, 0.95, 0.85)
## What is typed into Search, one key every KEY_SECONDS.
const TYPED := "ayobu"
const KEY_SECONDS := 2.5
## Render scales (OpenXR render target size multiplier) the resolution phases try, each with Normal and Low graphics,
## and the song's seconds at the last scale with Low.
const RESOLUTION := "resolution"
## The flag file's mode for the anti-aliasing phases (tools/bench.sh --only msaa): MSAA off, 2x and 4x in a song
## (where glow shows) on Normal and on Low at 1x, then 4x on Low at Sharp (1.2x).
const MSAA := "msaa"
const MSAA_SONG_SECONDS := 20.0
## The flag file's mode for the glow phases (tools/bench.sh --only glowb), each in a song on Normal at 1x, with no
## glow between each pair: LowResGlow's parts at 752 px (the glow image with and without its MSAA, + the full or short
## blur chain), the full glow, the cheapest combination at 752 and 564, and the older 376 px single tap.
const GLOWB := "glowb"
## The flag file's mode for the whole look's cost (tools/bench.sh --only total): each setup in a song with the
## player's own settings switches, a no-glow phase (Normal, 4x, Atmosphere Normal, 1x) between each pair.
const TOTAL := "total"
## The flag file's mode for the refresh rate (tools/bench.sh --only hz90): the menu and a song at 72 and at 90 Hz, on
## the player's own settings, plus a song at 90 Hz on Low; 72 Hz again last, as the headset warms up through a run.
const HZ90 := "hz90"
## The flag file's mode for the stages' cost (tools/bench.sh --only fog): in a song on Night City (the canyon), all on,
## then the glow lighter (LIGHT_GLOW), then the scenery (EnvSolid: towers, roofs, deck edges) drawn one flat colour,
## then left out, then all on again; then the same on Metal Factory. Flat against all on is the scenery shader's cost,
## flat against none the area it covers. Each fog part on its own cost under half a millisecond (bench, 2026-10-25),
## so those phases are gone. Each phase sets its state every frame, as the song's start hangs the stage again.
const FOG := "fog"
const FOG_SONG_SECONDS := 20.0
## The flag file's mode for the floor reflection and the build-up sweep (tools/bench.sh --only reflection), in a
## song on Classic: all on, the reflection left out, each twice, then the sweep held on and all on again.
const REFLECTION := "reflection"
## The flag file's mode for what a cut draws (tools/bench.sh --only cuts): in a song in Night City, no cuts against
## full-swing cuts fired by the benchmark CUTS_PER_SECOND at arm's length in front of the headset, wherever it lies or
## looks (CUTS_AT), left and right in turn (nobody swings during a run): their sparks alone, the notes' halves alone, and
## both, twice each.
const CUTS := "cuts"
## The flag file's mode for switching stages (tools/bench.sh --only stages): in the song menu, every stage in turn for
## STAGE_SECONDS, twice (the first pass meets each stage for the first time since launch, the second again), each frame
## longer than HITCH_SECONDS logged as "BENCH hitch <ms> <phase> +<s into it> process <ms> render cpu <ms> gpu <ms>"
## (the scripts' time, the render thread's and the GPU's that frame, to tell a slow script from a shader built on first
## draw), and the switch's own call as "BENCH switch <ms>". Run it right after launching the game.
const STAGES := "stages"
## The flag file's mode for the stage's parts (tools/bench.sh --only parts): in a song on the player's stage, all on,
## then each of PARTS left out in turn (DebugView), all on again half way and last, PARTS_SONG_SECONDS each; a part's
## cost is the all-on phases next to it minus its own.
const PARTS_MODE := "parts"
const PARTS_SONG_SECONDS := 15.0
const PARTS := [["walls", DebugView.WALLS], ["plain_notes", DebugView.PLAIN_NOTES], ["lasers", DebugView.LASERS],
	["light_rooms", DebugView.LIGHT_ROOMS], ["rings", DebugView.RINGS], ["flat_scenery", DebugView.FLAT_SCENERY], ["sky", DebugView.SKY], ["dust", DebugView.DUST],
	["sabers", DebugView.HIDE_SABERS], ["reflection", DebugView.NO_REFLECTION], ["glow", DebugView.GLOW_OFF],
	["msaa", DebugView.MSAA_OFF]]
## The flag file's mode for mixed reality's parts (tools/bench.sh --only mr): mixed reality turned on for the whole run
## (the portal floats ahead, no room scan) and, in a song, each of MR_PARTS left out in turn (DebugView's mixed-reality
## cycle), all on first and last, PARTS_SONG_SECONDS each; mixed reality is put back at the end.
const MR_MODE := "mr"
const MR_PARTS := [["sky", DebugView.MR_NO_SKY], ["sea", DebugView.MR_NO_SEA], ["dust", DebugView.MR_NO_DUST],
	["world", DebugView.MR_NO_SKY | DebugView.MR_NO_SEA | DebugView.MR_NO_DUST], ["reflection", DebugView.NO_REFLECTION],
	["notes_plain", DebugView.PLAIN_NOTES], ["walls", DebugView.WALLS], ["sabers", DebugView.HIDE_SABERS],
	["sky_stars", DebugView.MR_SKY_NO_STARS], ["sky_meteors", DebugView.MR_SKY_NO_METEORS],
	["sky_planets", DebugView.MR_SKY_NO_PLANETS], ["sky_glow", DebugView.MR_SKY_NO_GLOW],
	["sky_baked", DebugView.MR_SKY_NO_BAKED], ["sky_live", DebugView.MR_SKY_NO_STARS | DebugView.MR_SKY_NO_METEORS
		| DebugView.MR_SKY_NO_PLANETS | DebugView.MR_SKY_NO_GLOW | DebugView.MR_SKY_NO_BAKED], ["sky_flat", DebugView.MR_SKY_FLAT]]
## True once the mr mode turned mixed reality on, so the end of the run turns it off again.
var _turned_on_mr := false
const STAGE_SECONDS := 6.0
const HITCH_SECONDS := 0.025
var _hitch_phase := ""
const CUTS_PER_SECOND := 4.0
const CUTS_SWING := Vector3(0.0, -6.0, 0.0)
## where the cuts happen from the eye (m; x to either side in turn), as a player sees them: at the hit plane they may be
## out of view of a headset lying on a table, so a run there couldn't tell their cost (2026-12-25)
const CUTS_AT := Vector3(0.3, -0.35, -0.8)
const CUTS_NOTE_HALF := 0.2
## a blade the benchmark swings side to side through the sparks while it cuts (CutFlash.test_blade), so their cost
## includes the blades' push: CUTS_BLADE_HZ sweeps a second, CUTS_BLADE_HALF either side of the middle (m)
const CUTS_BLADE_HZ := 1.0
const CUTS_BLADE_HALF := 0.8
var _sim_usec := 0
var _sim_frames := 0
var _cuts_fired := 0
const HZ_SONG_SECONDS := 20.0
const RENDER_SCALES: Array[float] = [1.0, 1.2, 1.44]
const RESOLUTION_SONG_SECONDS := 20.0
## The progress label and Cancel: left of the song menu, facing the player, at eye height.
const PANEL_POSITION := Vector3(-1.1, 1.55, 0.0)
const PANEL_YAW := deg_to_rad(50.0)
const TEXT_SIZE := 56
const TEXT_PIXEL := 0.001
## How long to wait for the player to turn to the slash note.
const FACE_TIMEOUT_SECONDS := 15.0

var game: BeepSaber_Game
## Called every frame of the running phase, with its elapsed seconds.
var _tick := Callable()
var _elapsed := 0.0
var _cancelled := false
var _saved := {}
var _foveation := -1
var _render_scale := 1.0
var _refresh_rate := 0.0
var _label := Label3D.new()
var _cancel := (preload("res://game/scripts/UIRaycast/UIRaycastButton.tscn") as PackedScene).instantiate() as UIRaycastButton
var _phase_index := 0
var _phase_count := 0
var _seconds_left := 0.0
## Set by a phase's setup to leave the phase out (its precondition didn't happen).
var _skip_phase := false

## Phases of a full run before the song (_phases(), with OpenXR's four foveation levels).
const PHASE_COUNT := 18

## How long a full run takes, in seconds.
static func total_seconds() -> float:
	return SETTLE_SECONDS + PHASE_COUNT * PHASE_SECONDS + SONG_SECONDS

## A flag file older than this was left by a tools/bench.sh run the game didn't see (closed, or in a song): ignored,
## so a run never starts by itself days later.
const FLAG_MAX_AGE_SECONDS := 120

## The mode in the flag file ("" for a full run) once if it is there and fresh (it is removed either way), null if not.
static func requested() -> Variant:
	var path := Constants.APPDATA_PATH + FLAG_FILE
	if not FileAccess.file_exists(path):
		return null
	var age := Time.get_unix_time_from_system() - FileAccess.get_modified_time(path)
	var mode := FileAccess.get_file_as_string(path).strip_edges()
	DirAccess.remove_absolute(path)
	if age > FLAG_MAX_AGE_SECONDS:
		print("BENCH ignored a flag file %d s old" % age)
		return null
	return mode

## The player's settings while a run is on (it saves some of its own on the way, as starting the song saves the
## settings): if the game closes mid-run, the next launch puts them back (restore_interrupted).
const BACKUP_FILE := "benchmark_settings.json"
const SAVED_KEYS: Array[StringName] = [&"glare", &"smoke", &"saber_tail", &"cube_cuts_falloff", &"background", &"health_mode",
		&"msaa", &"glow_quality", &"atmosphere", &"environment"]

## The fog mode's stage: Night City's canyon (environment is put back with the rest of the saved settings).
func _night_city() -> void:
	Settings.environment = "night_city"

## The glow image's height before the run, and the lighter glow's share of it.
var _glow_height := LowResGlow.height
const LIGHT_GLOW := 0.75

func _metal_factory() -> void:
	Settings.environment = "metal_factory"

## Glow, scenery and its shading on, but the one named ("" none off), on any stage.
func _stage_parts(off: String) -> void:
	var glare := off != "glow"
	if Settings.glare != glare:
		Settings.glare = glare
	# a lighter glow: its image LIGHT_GLOW of its height (fewer pixels to draw and blur, a softer glow)
	LowResGlow.height = roundi(_glow_height * LIGHT_GLOW) if off == "light_glow" else _glow_height
	var views := {"scenery": DebugView.RINGS, "shading": DebugView.FLAT_SCENERY}
	RenderingServer.global_shader_parameter_set(&"debug_view", views.get(off, 0))

## Turns mixed reality on for the mr mode's phases, once.
func _mixed_reality_on() -> void:
	if not Settings.mixed_reality:
		_turned_on_mr = true
		Settings.mixed_reality = true
		MixedReality.set_mixed_reality(true)

## Shows stage `id` in the song menu and logs the phase's long frames under `phase_name` (the stages mode).
func _show_stage(id: String, phase_name: String) -> void:
	_hitch_phase = phase_name
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	var started := Time.get_ticks_usec()
	Settings.environment = id
	print("BENCH switch %.1f" % ((Time.get_ticks_usec() - started) / 1000.0))

## Fires full-swing cuts in front of the eye (CUTS_AT) CUTS_PER_SECOND, left and right in turn, up to `t` seconds into
## the phase, with a blade swinging through them: their `sparks`, the notes' `halves`, or both.
func _fire_cuts(t: float, sparks: bool, halves: bool) -> void:
	var x := sin(TAU * CUTS_BLADE_HZ * t) * CUTS_BLADE_HALF
	var eye := get_viewport().get_camera_3d().global_transform
	game.cut_flash.test_blade = PackedVector3Array([eye * Vector3(x, CUTS_AT.y - 0.3, CUTS_AT.z + 0.2),
		eye * Vector3(x, CUTS_AT.y + 0.6, CUTS_AT.z - 0.4)])
	var due := int(t * CUTS_PER_SECOND)
	while _cuts_fired < due:
		_cuts_fired += 1
		var side := -1.0 if _cuts_fired % 2 == 0 else 1.0
		var at := eye * Vector3(side * CUTS_AT.x, CUTS_AT.y, CUTS_AT.z)
		if halves:
			var note := GlobalReferences.cube_pool.acquire() as BeepCube
			note.spawn(ColorNoteInfo.new(0.0, 0.0, 1.0, 0 if side < 0.0 else 1, 0.0, 0.0), 0.0)
			note.global_transform = Transform3D(eye.basis.scaled(note.scale), at)
			note.hide_cube()
			note._start_cut_pieces(Plane(Vector3.RIGHT, 0.0))
		if not sparks:
			continue
		# a note's box (CUTS_NOTE_HALF) cut straight down, so the sparks leave its faces
		game.cut_flash.flash(at, CUTS_SWING, Map.color_left if side < 0.0 else Map.color_right, Vector3.RIGHT,
			Transform3D(Basis(), at), AABB(-Vector3.ONE * CUTS_NOTE_HALF, Vector3.ONE * CUTS_NOTE_HALF * 2.0))

## Sets the DebugView bits the benchmark uses (the reflection and parts modes) to `bits`, leaving the rest of the flags
## alone.
func _set_debug_bits(bits: int) -> void:
	var mask := DebugView.NO_REFLECTION | DebugView.FORCE_SWEEP
	for part: Array in PARTS + MR_PARTS:
		mask |= part[1] as int
	if DebugView.flags & mask != bits:
		DebugView.flags = (DebugView.flags & ~mask) | bits

## Puts back and saves the settings of a run the game closed in the middle of; call at launch.
static func restore_interrupted() -> void:
	var path := Constants.APPDATA_PATH + BACKUP_FILE
	if not FileAccess.file_exists(path):
		return
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if saved is Dictionary:
		for key: String in saved:
			if StringName(key) in SAVED_KEYS:
				Settings.set(key, saved[key])
		Settings.save()
		print("BENCH restored settings of an interrupted run")
	DirAccess.remove_absolute(path)

## The phases in order: [name, per-frame tick, setup, seconds, plays the song], each followed by the restore.
func _phases(mode: String) -> Array:
	var openxr := XRServer.find_interface("OpenXR") as OpenXRInterface
	if mode == GLOWB:
		var G := BeepSaber_Game.Glow
		# A no-glow phase between each pair (the headset warms up through a run, so each is compared with the no-glow
		# phases next to it): [name, glow, glow image MSAA, short blur chain, glow image height, upsample]
		var tested := [
			["new_752_view_msaa", G.NEW_VIEWPORTS_ONLY, true, false, 752, "pass"],
			["new_752_view_no_msaa", G.NEW_VIEWPORTS_ONLY, false, false, 752, "pass"],
			["new_752_blur_full_chain", G.NEW_WITH_BLUR, true, false, 752, "pass"],
			["new_752_blur_short_chain", G.NEW_WITH_BLUR, true, true, 752, "pass"],
			["new_752_full", G.NEW, true, false, 752, "pass"],
			["new_752_cheapest", G.NEW, false, true, 752, "pass"],
			["new_564_cheapest", G.NEW, false, true, 564, "pass"],
			["new_376_old_single_tap", G.NEW, true, false, 376, "none"],
		]
		var glow_phases := []
		for i in tested.size():
			glow_phases.append(["glow_off_%d" % i, G.NONE, true, false, 752, "pass"])
			glow_phases.append(tested[i])
		glow_phases.append(["glow_off_%d" % tested.size(), G.NONE, true, false, 752, "pass"])
		var phases := []
		for phase: Array in glow_phases:
			phases.append([phase[0] + "_song", Callable(), _set_glow.bind(phase[1], phase[2], phase[3], phase[4], phase[5]),
					MSAA_SONG_SECONDS, true])
		return phases
	if mode == FOG:
		var phases := []
		for stage: Array in [["night_city", _night_city], ["metal_factory", _metal_factory]]:
			for off: String in ["", "light_glow", "shading", "scenery"]:
				phases.append(["%s_%s_song" % [stage[0], "all_on" if off == "" else "no_" + off],
					func(_t: float) -> void: _stage_parts(off), stage[1], FOG_SONG_SECONDS, true])
			phases.append(["%s_all_on_again_song" % stage[0], func(_t: float) -> void: _stage_parts(""), stage[1],
				FOG_SONG_SECONDS, true])
		return phases
	if mode == REFLECTION:
		var classic := func() -> void: Settings.environment = "classic"
		var phases := []
		for step: Array in [["all_on", 0], ["no_reflection", DebugView.NO_REFLECTION], ["all_on_again", 0],
				["no_reflection_again", DebugView.NO_REFLECTION], ["sweep_held", DebugView.FORCE_SWEEP], ["all_on_last", 0]]:
			var bits: int = step[1]
			phases.append(["classic_%s_song" % step[0], func(_t: float) -> void: _set_debug_bits(bits), classic,
				FOG_SONG_SECONDS, true])
		return phases
	if mode == PARTS_MODE:
		var steps := [["all_on", 0]]
		for i in PARTS.size():
			steps.append(["no_" + PARTS[i][0], PARTS[i][1]])
			if i == floori(PARTS.size() / 2.0):
				steps.append(["all_on_again", 0])
		steps.append(["all_on_last", 0])
		var phases := []
		for step: Array in steps:
			var bits: int = step[1]
			phases.append(["%s_song" % step[0], func(_t: float) -> void: _set_debug_bits(bits), Callable(),
				PARTS_SONG_SECONDS, true])
		return phases
	if mode == MR_MODE:
		var steps := [["mr_all_on", 0]]
		for part: Array in MR_PARTS:
			steps.append(["mr_no_" + part[0], part[1]])
		steps.append(["mr_all_on_last", 0])
		var phases := []
		for step: Array in steps:
			var bits: int = step[1]
			phases.append(["%s_song" % step[0], func(_t: float) -> void: _set_debug_bits(bits), _mixed_reality_on,
				PARTS_SONG_SECONDS, true])
		return phases
	if mode == STAGES:
		var phases := []
		for pass_name: String in ["first", "again"]:
			for id: String in ["classic", "neon_grid", "night_city", "pulse_void", "metal_factory"]:
				var name := "stage_%s_%s" % [id, pass_name]
				phases.append([name, Callable(), _show_stage.bind(id, name), STAGE_SECONDS, false])
		return phases
	if mode == CUTS:
		var night_city := func() -> void:
			_night_city()
			_cuts_fired = 0
		var phases := []
		for turn: String in ["", "_again"]:
			for step: Array in [["no_cuts", false, false], ["sparks", true, false], ["halves", false, true], ["cuts", true, true]]:
				var sparks: bool = step[1]
				var halves: bool = step[2]
				phases.append(["night_city_%s%s_song" % [step[0], turn],
					func(t: float) -> void: if sparks or halves: _fire_cuts(t, sparks, halves), night_city, FOG_SONG_SECONDS, true])
		return phases
	if mode == HZ90:
		var phases := []
		if openxr:
			print("BENCH refresh rates ", openxr.get_available_display_refresh_rates())
			var rate := func(hz: float, preset: String) -> void:
				openxr.display_refresh_rate = hz
				if not preset.is_empty():
					Settings.set_graphics_preset(preset)
			phases = [
				["menu_72hz", _sweep_pointer, rate.bind(72.0, "")],
				["menu_90hz", _sweep_pointer, rate.bind(90.0, "")],
				["song_72hz_song", Callable(), rate.bind(72.0, ""), HZ_SONG_SECONDS, true],
				["song_90hz_song", Callable(), rate.bind(90.0, ""), HZ_SONG_SECONDS, true],
				["song_90hz_low_song", Callable(), rate.bind(90.0, "Low"), HZ_SONG_SECONDS, true],
				["song_72hz_again_song", Callable(), rate.bind(72.0, ""), HZ_SONG_SECONDS, true],
			]
		return phases
	if mode == TOTAL:
		# [name, preset, glow on (null: the preset's), glow style, anti-aliasing, atmosphere, render scale]
		var tested := [
			["old_normal_godot_glow_aa_off", "Normal", true, "Classic", "Off", "Normal", 1.0],
			["normal_4x_soft_halo", "Normal", true, "Soft", "4x", "Normal", 1.0],
			["normal_4x_soft_halo_eerie", "Normal", true, "Soft", "4x", "Eerie", 1.0],
			["normal_4x_crisp_halo", "Normal", true, "Crisp", "4x", "Normal", 1.0],
			["normal_4x_classic", "Normal", true, "Classic", "4x", "Normal", 1.0],
			["low_preset", "Low", null, "Soft", "4x", "Normal", 1.0],
			["normal_4x_soft_halo_sharp_1.2", "Normal", true, "Soft", "4x", "Normal", 1.2],
		]
		var off := ["Normal", false, "Soft", "4x", "Normal", 1.0]
		var phases := []
		for i in tested.size():
			phases.append(["glow_off_%d_song" % i, Callable(), _set_look.bindv(off), MSAA_SONG_SECONDS, true])
			phases.append([tested[i][0] + "_song", Callable(), _set_look.bindv(tested[i].slice(1)), MSAA_SONG_SECONDS, true])
		phases.append(["glow_off_%d_song" % tested.size(), Callable(), _set_look.bindv(off), MSAA_SONG_SECONDS, true])
		return phases
	if mode == MSAA:
		var phases := []
		for preset: String in ["Normal", "Low"]:
			for level: Array in Settings.MSAA_LEVELS:
				phases.append(["msaa_%s_%s_song" % [level[0].to_lower(), preset.to_lower()], Callable(),
						_set_view.bind(preset, level[1], 1.0), MSAA_SONG_SECONDS, true])
		phases.append(["msaa_4x_low_sharp_song", Callable(), _set_view.bind("Low", Viewport.MSAA_4X, 1.2), MSAA_SONG_SECONDS, true])
		return phases
	if mode == RESOLUTION:
		var phases := []
		if openxr:
			for scale in RENDER_SCALES:
				for preset: String in ["Normal", "Low"]:
					phases.append(["scale_%.2f_%s" % [scale, preset.to_lower()], Callable(), func() -> void:
						openxr.render_target_size_multiplier = scale
						Settings.set_graphics_preset(preset)])
			var song_setup := func() -> void:
				openxr.render_target_size_multiplier = RENDER_SCALES[-1]
				Settings.set_graphics_preset("Low")
			phases.append(["scale_%.2f_low_song" % RENDER_SCALES[-1], Callable(), song_setup, RESOLUTION_SONG_SECONDS, true])
		return phases
	var phases := [
		["menu_idle", Callable(), Callable()],
		["pointer_sweep", _sweep_pointer, Callable()],
		["search_typing", _type_search, Callable()],
		["glow_off", Callable(), func() -> void: Settings.glare = false],
		["glow_on", Callable(), func() -> void: Settings.glare = true],
		["smoke_on", Callable(), func() -> void: Settings.smoke = true],
		["smoke_off", Callable(), func() -> void: Settings.smoke = false],
		["saber_trail_on", Callable(), func() -> void: Settings.saber_tail = true],
		["saber_trail_off", Callable(), func() -> void: Settings.saber_tail = false],
		["stage_light_show", Callable(), func() -> void: Settings.background = "dynamic"],
		["stage_lights_off", Callable(), func() -> void: Settings.background = "static"],
		["stage_lights_off_no_stage", Callable(), func() -> void: Settings.background = "simple"],
		["slash_note_light_on", Callable(), _face_slash_note.bind(true)],
		["slash_note_light_off", Callable(), _face_slash_note.bind(false)],
	]
	if openxr:
		for level in 4:
			phases.append(["foveation_%d" % level, Callable(), func() -> void: openxr.foveation_level = level])
	phases.append(["song", Callable(), Callable(), SONG_SECONDS, true])
	return phases

func _ready() -> void:
	_label.font_size = TEXT_SIZE
	_label.pixel_size = TEXT_PIXEL
	_label.outline_size = 12
	_label.modulate = Constants.UI_TEXT
	_label.outline_modulate = Constants.UI_PANEL
	add_child(_label)
	_cancel.text = "Cancel"
	_cancel.position = Vector3(0.0, -0.12, 0.0)
	_cancel.released.connect(func() -> void: _cancelled = true)
	add_child(_cancel)
	position = PANEL_POSITION
	rotation.y = PANEL_YAW

func _process(delta: float) -> void:
	_elapsed += delta
	if not _hitch_phase.is_empty() and delta > HITCH_SECONDS:
		var viewport := get_viewport().get_viewport_rid()
		print("BENCH hitch %.1f %s +%.2f process %.1f render cpu %.1f gpu %.1f" % [delta * 1000.0, _hitch_phase, _elapsed,
			Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
			RenderingServer.viewport_get_measured_render_time_cpu(viewport) + RenderingServer.get_frame_setup_time_cpu(),
			RenderingServer.viewport_get_measured_render_time_gpu(viewport)])
	if _tick.is_valid():
		_tick.call(_elapsed)
	if game.cut_flash.sim_usec > 0:
		_sim_usec += game.cut_flash.sim_usec
		_sim_frames += 1

## Runs every phase of the mode ("" for all) in order, then puts everything back.
func run(mode := "") -> void:
	print("BENCH begin ", mode)
	for key in SAVED_KEYS:
		_saved[key] = Settings.get(key)
	var backup := FileAccess.open(Constants.APPDATA_PATH + BACKUP_FILE, FileAccess.WRITE)
	if backup:
		backup.store_string(JSON.stringify(_saved))
		backup.close()
	var openxr := XRServer.find_interface("OpenXR") as OpenXRInterface
	if openxr:
		_foveation = openxr.foveation_level
		_render_scale = openxr.render_target_size_multiplier
		_refresh_rate = openxr.display_refresh_rate
	# a song phase plays the picked song, or the first listed
	if not game.menu.has_song_picked() and game.menu.songs_menu.item_count > 0:
		game.menu.songs_menu.select(0)
		game.menu._select_song(0, false)
	var phases := _phases(mode).filter(func(phase: Array) -> bool:
		return phase.size() < 5 or game.menu.has_song_picked())
	_phase_count = phases.size()
	_seconds_left = SETTLE_SECONDS
	for phase: Array in phases:
		_seconds_left += phase[3] if phase.size() > 3 else PHASE_SECONDS
	_show_status("Getting ready")
	await _wait(SETTLE_SECONDS)
	_seconds_left -= SETTLE_SECONDS
	for phase: Array in phases:
		if _cancelled:
			break
		_phase_index += 1
		await _phase(phase[0], phase[1], phase[2], phase[3] if phase.size() > 3 else PHASE_SECONDS, phase.size() > 4)
	_restore()
	game.glow_override = -1
	LowResGlow.set_quality(Settings.glow_quality)
	LowResGlow.upsample = "pass"
	game._apply_glow()
	game.get_viewport().msaa_3d = Settings.msaa_mode()
	if _turned_on_mr:
		Settings.mixed_reality = false
		MixedReality.set_mixed_reality(false)
	Settings.save()
	DirAccess.remove_absolute(Constants.APPDATA_PATH + BACKUP_FILE)
	# the render scale only at the end: each change makes the runtime remake its eye buffers
	if openxr:
		openxr.render_target_size_multiplier = _render_scale
		if _refresh_rate > 0.0:
			openxr.display_refresh_rate = _refresh_rate
	print("BENCH cancelled" if _cancelled else "BENCH done")
	queue_free()

## One phase: setup, then seconds with tick called every frame (and the song playing, without failing), logged at
## both ends with the eye buffer size, then everything put back.
func _phase(phase_name: String, tick: Callable, setup: Callable, seconds: float, song: bool) -> void:
	if setup.is_valid():
		await setup.call()
	if _skip_phase:
		_skip_phase = false
		print("BENCH skip ", phase_name)
		_seconds_left -= seconds
		_restore()
		return
	_show_status(phase_name)
	if song:
		Settings.health_mode = false
		game.menu.play_selected()
	# where the headset is and looks: phases compare only while it stays put
	var eye := get_viewport().get_camera_3d().global_transform
	print("BENCH start ", phase_name, " eye ", XRServer.primary_interface.get_render_target_size() if XRServer.primary_interface else Vector2.ZERO,
		" at ", eye.origin.snappedf(0.01), " looking ", (-eye.basis.z).snappedf(0.01))
	_elapsed = 0.0
	_sim_usec = 0
	_sim_frames = 0
	_tick = tick
	await _wait(seconds)
	_tick = Callable()
	if _sim_frames > 0:
		print("BENCH sparks cpu %.3f ms over %d frames" % [_sim_usec / 1000.0 / _sim_frames, _sim_frames])
	print("BENCH end ", phase_name)
	_seconds_left -= seconds
	if song:
		game._main_menu_button()
	_restore()

## Sets the graphics preset, anti-aliasing and render scale for a phase (all put back at the end of the run).
func _set_view(preset: String, msaa: Viewport.MSAA, scale: float) -> void:
	Settings.set_graphics_preset(preset)
	game.get_viewport().msaa_3d = msaa
	var openxr := XRServer.find_interface("OpenXR") as OpenXRInterface
	if openxr:
		openxr.render_target_size_multiplier = scale

## Sets the player's own look settings for a phase (glare null keeps the preset's); all put back after it, the render
## scale at the end of the run.
func _set_look(preset: String, glare: Variant, quality: String, msaa: String, atmosphere: String, scale: float) -> void:
	Settings.set_graphics_preset(preset)
	if glare != null:
		Settings.glare = glare
	Settings.glow_quality = quality
	Settings.msaa = msaa
	Settings.atmosphere = atmosphere
	var openxr := XRServer.find_interface("OpenXR") as OpenXRInterface
	if openxr:
		openxr.render_target_size_multiplier = scale

## Sets the glow (BeepSaber_Game.Glow) and LowResGlow's switches for a phase, on Normal at 1x without MSAA; all put
## back at the end of the run.
func _set_glow(glow: int, view_msaa: bool, short_chain: bool, height: int, upsample: String) -> void:
	_set_view("Normal", Viewport.MSAA_DISABLED, 1.0)
	LowResGlow.view_msaa = view_msaa
	LowResGlow.short_chain = short_chain
	LowResGlow.height = height
	LowResGlow.upsample = upsample
	game.glow_override = glow
	game._apply_glow()

## Waits, or less if cancelled.
func _wait(seconds: float) -> void:
	var waited := 0.0
	while waited < seconds and not _cancelled:
		await get_tree().process_frame
		waited += get_process_delta_time()

## "Measuring 4/19 · glow_on · 6:20 left".
func _show_status(phase_name: String) -> void:
	var left := int(_seconds_left)
	_label.text = "Measuring %d/%d · %s · %d:%02d left" % [_phase_index, _phase_count, phase_name, left / 60, left % 60]

## Puts every setting the benchmark touches back.
func _restore() -> void:
	LowResGlow.height = _glow_height
	_hitch_phase = ""
	game.cut_flash.test_blade = PackedVector3Array()
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), false)
	_set_debug_bits(0)
	for key: StringName in _saved:
		if Settings.get(key) != _saved[key]:
			Settings.set(key, _saved[key])
	var openxr := XRServer.find_interface("OpenXR") as OpenXRInterface
	if openxr and _foveation >= 0:
		openxr.foveation_level = _foveation

	game.slash_block._light.visible = game.slash_block._note_mesh.visible
	if game.highscore_keyboard.visible:
		game.highscore_keyboard._on_cancel()

## Asks the player to turn to the slash note (the view is never turned for them: that made players sick) and waits
## until it is in view, with or without its light; the phase is skipped if the note isn't up or not looked at within
## FACE_TIMEOUT_SECONDS.
func _face_slash_note(light: bool) -> void:
	var slash := game.slash_block
	if not slash._shown:
		_skip_phase = true
		return
	slash._light.visible = light
	var waited := 0.0
	while not slash._in_view and waited < FACE_TIMEOUT_SECONDS and not _cancelled:
		_label.text = "Turn %s to the note to measure it" % ("left" if Settings.left_handed else "right")
		await get_tree().process_frame
		waited += get_process_delta_time()
	_skip_phase = not slash._in_view

## Moves a pointer over the menu canvas through the same path the laser takes (its UIArea).
func _sweep_pointer(elapsed: float) -> void:
	var area := game.main_menu.get_node(^"UIArea") as UIRaycastTarget
	var t := fmod(elapsed / SWEEP_SECONDS, 1.0)
	var row := fmod(floorf(elapsed / SWEEP_SECONDS) * 0.37, 1.0)
	var local := Vector3(SWEEP_AREA.position.x + SWEEP_AREA.size.x * t, SWEEP_AREA.position.y + SWEEP_AREA.size.y * row, 0.0)
	area.ui_raycast_hit_event(area.to_global(local), false, false)

## Opens Search and types TYPED one key at a time.
func _type_search(elapsed: float) -> void:
	var keyboard := game.highscore_keyboard
	if not keyboard.visible:
		game.menu._on_Search_Button_button_up()
	var keys := mini(int(elapsed / KEY_SECONDS), TYPED.length())
	if keyboard._text_edit.text.length() < keys:
		keyboard._text_edit.insert_text_at_caret(TYPED[keyboard._text_edit.text.length()])

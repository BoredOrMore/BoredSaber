extends Node
# Headless checks for the show's intensity curve (EventDriver.intensity_curve), which builds the stage as the song builds,
# and for the track's turn on 90/360 maps (EventDriver.Turn): eased in and out, never jerking when a new turn comes;
# and for Henge's drop (EventDriver.henge_drop): held through the intensity's flicker at the threshold;
# and for the light stages' chapters (EventDriver.chapter_beats): at the two longest peaks, else a fallback.
# Run: godot --headless --path . res://tests/test_show_intensity.tscn

var failures := 0

func check(ok: bool, what: String) -> void:
	if ok:
		print("PASS: ", what)
	else:
		failures += 1
		printerr("FAIL: ", what)

## light events of type 0 every `step` beats from `from` to `to`
func lights(from: float, to: float, step: float) -> Array[EventInfo]:
	var out: Array[EventInfo] = []
	var beat := from
	while beat < to:
		out.append(EventInfo.new(beat, EventInfo.TYPE_DIAGONAL_LASERS, 1, 1.0))
		beat += step
	return out

func _ready() -> void:
	# 120 BPM: a calm part (one event a beat) for 64 beats, then a dense part (eight a beat) for 32
	var song := lights(0.0, 64.0, 1.0)
	song.append_array(lights(64.0, 96.0, 0.125))
	var curve := EventDriver.intensity_curve(song, 120.0)
	check(curve.size() > 0, "a map with light events has a curve")
	var calm := curve[int(40.0 / EventDriver.INTENSITY_STEP)]
	var dense := curve[int(94.0 / EventDriver.INTENSITY_STEP)]
	check(calm < 0.2, "the calm part is low (got %.2f)" % calm)
	check(dense > 0.9, "the dense part is high (got %.2f)" % dense)
	var in_range := true
	for v in curve:
		in_range = in_range and v >= 0.0 and v <= 1.0
	check(in_range, "every value is between 0 and 1")

	# events that are not lights (ring spins, type 8) don't count
	var rings_only: Array[EventInfo] = [EventInfo.new(4.0, 8, 0, 1.0), EventInfo.new(8.0, 8, 0, 1.0)]
	check(EventDriver.intensity_curve(rings_only, 120.0).is_empty(), "a map without light events has no curve")

	# the build-up sweep: nothing far from the drop (where the curve first passes STRIP_DROP), rising as it nears
	var drop := 0.0
	for i in curve.size():
		if curve[i] > EventDriver.STRIP_DROP:
			drop = i * EventDriver.INTENSITY_STEP
			break
	var window := EventDriver.BUILD_UP_SECONDS * 2.0
	check(EventDriver.build_up(curve, drop - window * 1.5, 120.0) == 0.0, "no build-up far from the drop")
	var nearing := EventDriver.build_up(curve, drop - window * 0.9, 120.0)
	var arriving := EventDriver.build_up(curve, drop - window * 0.1, 120.0)
	check(nearing > 0.0 and arriving > nearing, "the build-up rises toward the drop (%.2f then %.2f)" % [nearing, arriving])
	var none: Array[EventInfo] = []
	check(EventDriver.intensity_curve(none, 120.0).is_empty(), "an empty map has no curve")

	# a song whose lights never change still gives finite values in range
	var flat := EventDriver.intensity_curve(lights(0.0, 64.0, 1.0), 120.0)
	var finite := true
	for v in flat:
		finite = finite and is_finite(v) and v >= 0.0 and v <= 1.0
	check(finite, "a flat light show gives finite values in range")

	# Metal Factory's hammers (MetalFactoryRig.hammer_drop): on the anvil at the beat, raised mid-cycle, falling
	# faster near the end
	var cycle := 0.5
	check(MetalFactoryRig.hammer_drop(0.0, cycle) == 1.0, "a hammer is on the anvil on the beat")
	check(MetalFactoryRig.hammer_drop(cycle - 0.0001, cycle) > 0.99, "a hammer lands just as the next beat comes")
	var top := MetalFactoryRig.hammer_drop(cycle - MetalFactoryRig.SLAM_FALL_SECONDS, cycle)
	check(top < 0.01, "a hammer is raised before it falls (got %.2f)" % top)
	var fall := MetalFactoryRig.SLAM_FALL_SECONDS
	var early := MetalFactoryRig.hammer_drop(cycle - fall * 0.75, cycle) - MetalFactoryRig.hammer_drop(cycle - fall, cycle)
	var late := MetalFactoryRig.hammer_drop(cycle - 0.0001, cycle) -MetalFactoryRig.hammer_drop(cycle - fall * 0.25, cycle)
	check(late > early, "a hammer speeds up as it falls")
	var in_sync := true
	for lag in MetalFactoryRig.SLAM_LAG_SECONDS:
		in_sync = in_sync and lag >= 0.0 and lag <= 0.08
	check(in_sync, "every hammer lands after the beat and within 80 ms of it")
	# the walls' breath stays between 1.4 and 3 s (far from 0.2 Hz) at any tempo
	var steady := true
	for bpm in [40.0, 60.0, 90.0, 120.0, 174.0, 240.0, 400.0]:
		var seconds: float = MetalFactoryRig.breath_beats(bpm) * 60.0 / bpm
		steady = steady and seconds >= MetalFactoryRig.BREATH_SECONDS.x and seconds <= MetalFactoryRig.BREATH_SECONDS.y
	check(steady, "the walls breathe once every 1.4 to 3 s at any tempo")

	# on Auto, metal, dubstep and drum-and-bass songs (BeatSaver's tag spellings) play in the Metal Factory, which the
	# environment menu lists too
	var heavy := true
	for tag in ["metal", "dubstep", "drum-and-bass"]:
		heavy = heavy and Constants.TAG_ENVIRONMENTS.get(tag) == "metal_factory"
	check(heavy, "metal, dubstep and drum-and-bass pick the Metal Factory")
	check(Settings.ENVIRONMENTS.any(func(e: Array) -> bool: return e[0] == "metal_factory"), "the menu offers the Metal Factory")

	check_turn()
	check_henge_drop()
	check_chapters()
	print("%d failure(s)" % failures)
	get_tree().quit(1 if failures > 0 else 0)

## A 45 degree turn eases in and out over TRACK_TURN_TIME, peaking at 1.5 x its average speed; a new turn half way keeps
## the speed it had (no jump) and lands on the new target at rest; it takes the short way round.
func check_turn() -> void:
	var dt := 1.0 / 90.0
	var turn := EventDriver.Turn.new()
	var target := deg_to_rad(45.0)
	var peak := 0.0
	var steps := 0
	while turn.step(target, dt):
		peak = maxf(peak, absf(turn.speed))
		steps += 1
	check(is_equal_approx(turn.angle, target) and absf(turn.speed) < 1e-6, "a 45 degree turn ends on it, at rest")
	check(absf(steps * dt - EventDriver.TRACK_TURN_TIME) < 2.0 * dt, "it takes TRACK_TURN_TIME (%.2f s)" % (steps * dt))
	check(absf(rad_to_deg(peak) - 1.5 * 45.0 / EventDriver.TRACK_TURN_TIME) < 1.0,
		"its peak speed is 1.5 x the average (%.0f deg/s)" % rad_to_deg(peak))
	turn = EventDriver.Turn.new()
	for i in roundi(EventDriver.TRACK_TURN_TIME * 0.5 / dt):
		turn.step(target, dt)
	var before := turn.speed
	turn.step(deg_to_rad(90.0), dt)
	check(absf(turn.speed - before) < deg_to_rad(10.0), "a new turn half way keeps its speed (%.0f then %.0f deg/s)" % [
		rad_to_deg(before), rad_to_deg(turn.speed)])
	while turn.step(deg_to_rad(90.0), dt):
		pass
	check(is_equal_approx(wrapf(turn.angle, -PI, PI), deg_to_rad(90.0)), "and lands on the new target")
	turn = EventDriver.Turn.new()
	turn.step(deg_to_rad(-15.0), dt)
	turn.step(deg_to_rad(-15.0), 10.0)
	turn.step(deg_to_rad(345.0), dt)
	check(not turn.step(deg_to_rad(345.0), 10.0) or absf(angle_difference(turn.angle, deg_to_rad(-15.0))) < 1e-4,
		"345 degrees is where -15 already is: no turn the long way round")

## Henge's drop starts past STRIP_DROP, holds for HENGE_DROP_HOLD_SECONDS whatever the intensity does, then holds on
## while it stays at HENGE_DROP_RELEASE or more and ends under it; a map without light events never builds or drops.
func check_henge_drop() -> void:
	check(not EventDriver.henge_drop(false, EventDriver.STRIP_DROP, 0.0), "no drop at the threshold itself")
	check(EventDriver.henge_drop(false, EventDriver.STRIP_DROP + 0.05, 0.0), "a drop starts past STRIP_DROP")
	check(EventDriver.henge_drop(true, 0.1, EventDriver.HENGE_DROP_HOLD_SECONDS - 0.1),
		"a drop holds through a dip in its first HENGE_DROP_HOLD_SECONDS")
	check(EventDriver.henge_drop(true, EventDriver.HENGE_DROP_RELEASE + 0.05, 30.0), "and on while the intensity stays up")
	check(not EventDriver.henge_drop(true, EventDriver.HENGE_DROP_RELEASE - 0.05, EventDriver.HENGE_DROP_HOLD_SECONDS),
		"and ends once it falls under HENGE_DROP_RELEASE after the hold")
	var none: Array[EventInfo] = []
	check(EventDriver.build_up(EventDriver.intensity_curve(none, 120.0), 4.0, 120.0) == 0.0,
		"without light events nothing builds up: Henge stays dark")

## Chapters begin at the two longest peak sections in song order, a short peak doesn't count, a song without peaks falls
## back to the steepest rise in its second and last thirds, and a song without lights never changes.
func check_chapters() -> void:
	# 120 BPM, 0.5-beat steps (8 s = 32 steps): peaks of 40, 10 (too short) and 36 steps over a low curve
	var curve := PackedFloat32Array()
	curve.resize(400)
	curve.fill(0.1)
	for range_: Vector2i in [Vector2i(60, 100), Vector2i(150, 160), Vector2i(250, 286)]:
		for i in range(range_.x, range_.y):
			curve[i] = 1.0
	var beats := EventDriver.chapter_beats(curve, 120.0)
	check(beats == PackedFloat32Array([30.0, 125.0]), "chapters start at the two longest peaks (got %s)" % beats)
	var one := PackedFloat32Array()
	one.resize(300)
	one.fill(0.1)
	for i in range(200, 240):
		one[i] = 0.5
	var fallback := EventDriver.chapter_beats(one, 120.0)
	check(fallback == PackedFloat32Array([50.0, 100.0]), "no peaks: the steepest rise in each later third (got %s)" % fallback)
	check(EventDriver.chapter_beats(PackedFloat32Array(), 120.0).is_empty(), "no lights: no chapters")

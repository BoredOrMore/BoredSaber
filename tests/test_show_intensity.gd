extends Node
# Headless checks for the show's intensity curve (EventDriver.intensity_curve), which builds the stage as the song builds,
# and for the track's turn on 90/360 maps (EventDriver.Turn): eased in and out, never jerking when a new turn comes;
# for the lights that must not jump or flash (EventDriver._set_laser_speed, _glide), and for the drops (SongDrops): held
# through the intensity's flicker at the threshold, and on the song's own jump.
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

	# the drop comes where the lights get dense (beat 64), not seconds later when enough of them have been counted
	var drops := SongDrops.find(curve, PackedFloat32Array(), 120.0)
	var drop := drops.find(1) * EventDriver.INTENSITY_STEP
	check(absf(drop - 64.0) <= 1.0, "a drop comes as the lights get dense (beat %.1f)" % drop)
	# the build-up: nothing far from the drop, rising as it nears
	var window := EventDriver.BUILD_UP_SECONDS * 2.0
	check(EventDriver.build_up(drops, drop - window * 1.5, 120.0) == 0.0, "no build-up far from the drop")
	var nearing := EventDriver.build_up(drops, drop - window * 0.9, 120.0)
	var arriving := EventDriver.build_up(drops, drop - window * 0.1, 120.0)
	check(nearing > 0.0 and arriving > nearing, "the build-up rises toward the drop (%.2f then %.2f)" % [nearing, arriving])
	check(EventDriver.drop_in(drops, drop - window * 1.5, 120.0) == INF, "no drop in sight far from it")
	check(absf(EventDriver.drop_in(drops, drop - 0.7, 120.0) - 0.35) < 0.001, "the time left to the drop is exact between steps")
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
	check_drops()
	check_lights()
	check_hold()
	check_encore()
	check_chapters()
	await check_scaffold_lights()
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

## A lit beam never jumps when the map changes its speed, a dark one starts from a new place; and the air is well on its
## way to a new colour before the next beat, never passing through a mix of the two.
func check_lights() -> void:
	var driver := (load("res://game/event_driver.tscn") as PackedScene).instantiate() as EventDriver
	add_child(driver)
	driver.update_left_color(Color.RED)
	driver.update_right_color(Color.BLUE)
	var player := driver.left_laser_anim_player
	driver.turn_light_on(EventInfo.TYPE_LEFT_WAVING_LASERS, Color.RED)
	var at := player.current_animation_position
	driver.process_event(EventInfo.new(0.0, 12, 8, 1.0))
	check(player.current_animation_position == at, "a lit beam goes on from where it is at a new speed")
	driver.turn_light_off(EventInfo.TYPE_LEFT_WAVING_LASERS)
	var places := {}
	for i in 5:
		driver.process_event(EventInfo.new(0.0, 12, 8, 1.0))
		places[player.current_animation_position] = true
	check(places.size() > 1, "a dark beam starts from a new place")
	driver.turn_light_on(EventInfo.TYPE_SQUARE_LASERS, Color.BLUE)
	var dt := 1.0 / 72.0
	var light := Color.RED
	var mixed := false
	for i in roundi(0.4 / dt):
		light = driver._glide(light, Color.BLUE, dt)
		mixed = mixed or minf(light.r, light.b) > 0.01
	check(light.b > 0.6 and not mixed, "0.4 s after red the air is mostly blue (%.2f), never purple" % light.b)
	driver.free()

## Before a drop the stage saves its light (EventDriver.HOLD_LEVEL), goes dark right before it, and has it all back soon after.
func check_hold() -> void:
	var driver := (load("res://game/event_driver.tscn") as PackedScene).instantiate() as EventDriver
	add_child(driver)
	driver._drops.resize(96)
	for i in range(64, 96):
		driver._drops[i] = 1
	driver._intensity_curve.resize(96)
	driver._show_bpm = 120.0
	var dt := 1.0 / 72.0
	var at := func(beat: float) -> float:
		while driver.show_beat < beat:
			driver.show_beat += dt * 2.0
			driver._update_show(dt)
		return driver._hold * driver._hush
	check(at.call(15.0) == 1.0, "far from a drop nothing is held back")
	check(absf(at.call(30.0) - EventDriver.HOLD_LEVEL) < 0.01, "a second before the drop the wide light is held")
	check(at.call(31.9) == 0.0, "right before the drop it is dark")
	check(at.call(32.8) == 1.0, "0.4 s into the drop all of it is back")
	driver.free()

## The first drop never shows what the stage saves for the second (EventDriver.ENCORE_FROM); from the second on it eases
## in and out, and a pass of running light takes whole bars, at least as long as asked. Classic's fan mirrors.
func check_encore() -> void:
	var drops := PackedByteArray([0, 1, 1, 0, 1, 0, 1])
	check(EventDriver.drop_number(drops, 2) == 1 and EventDriver.drop_number(drops, 4) == 2 \
			and EventDriver.drop_number(drops, 6) == 3, "drops are counted by where each begins")
	var driver := (load("res://game/event_driver.tscn") as PackedScene).instantiate() as EventDriver
	add_child(driver)
	driver.set_environment("neon_grid")
	driver.set_environment("classic")
	var beats := 40.0
	driver._drops = PackedByteArray()
	driver._drops.resize(int(beats / EventDriver.INTENSITY_STEP))
	for i in driver._drops.size():
		driver._drops[i] = 1 if i in range(8, 32) or i in range(48, 72) else 0
	driver._intensity_curve.resize(driver._drops.size())
	driver._show_bpm = 120.0
	var dt := 1.0 / 72.0
	var most := {}
	while driver.show_beat < beats - 1.0:
		driver.show_beat += dt * 2.0
		driver._process(dt)
		var part := "first" if driver.show_beat < 24.0 else "second"
		most[part] = maxf(most.get(part, 0.0), driver._encore)
		if driver.show_beat < 35.0 and driver._encore == 1.0:
			var left := 0
			for laser: Node3D in driver.diagonal_lasers:
				var out := -laser.global_transform.basis.z
				check(signf(out.x) == signf(laser.global_position.x), "a fanned head points away from the track")
				left += 1 if out.x < 0.0 else 0
			check(left * 2 == driver.diagonal_lasers.size(), "the fan has as many heads on each side")
			driver.show_beat = 35.0
	check(most["first"] == 0.0, "the first drop doesn't show the second's")
	check(most["second"] == 1.0 and driver._encore == 0.0, "the second does, and it is gone after it")
	driver._show_bpm = 200.0
	driver.show_beat = 7.9
	check(driver._encore_pass(2.0) > 0.98, "at 200 BPM a pass of 2 s or more takes 8 beats")
	driver.free()

## Classic's moving heads stand on their scaffold's deck the whole way up and down, their beams off until it is in place.
func check_scaffold_lights() -> void:
	var driver := (load("res://game/event_driver.tscn") as PackedScene).instantiate() as EventDriver
	add_child(driver)
	driver.set_environment("neon_grid")
	driver.set_environment("classic")
	var rig := driver.classic_rig
	var furthest := 0.0
	var on_the_way := 0
	var lit_early := false
	for built: float in [0.0, 1.0]:
		rig.set_built(built)
		for frame in 2:
			await get_tree().process_frame
		while rig._lift != rig._target:
			await get_tree().process_frame
			for laser: Node3D in driver.diagonal_lasers:
				var deck := ClassicRig.SCAFFOLD_Y + rig.drop_at(laser.global_position.z)
				furthest = maxf(furthest, absf(laser.global_position.y - LaserFixtures.YOKE_FOOT - deck))
				if deck > ClassicRig.SCAFFOLD_Y + 0.01:
					on_the_way += 1
					lit_early = lit_early or laser.visible
	check(on_the_way > 0, "the scaffolds moved")
	check(furthest < 0.01, "the moving heads stay on their moving scaffold's deck (%.2f m off at most)" % furthest)
	check(not lit_early, "no beam leaves a scaffold on its way")
	driver.free()

## A curve (120 BPM, a step every quarter second) of `parts`, each [seconds, intensity].
func curve_of(parts: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for part: Array in parts:
		for i in int(part[0] * 4.0):
			out.append(part[1])
	return out

## A drop needs the intensity past STRIP_DROP, holds for HOLD_SECONDS whatever the intensity does, then holds on while it
## stays at RELEASE or more and ends under it; it moves onto the song's own jump when there is a clear one near; a map
## without light events never builds or drops.
func check_drops() -> void:
	var silent := PackedFloat32Array()
	var under := curve_of([[10, 0.0], [20, EventDriver.STRIP_DROP - 0.01]])
	check(not SongDrops.find(under, silent, 120.0).has(1), "no drop just under the threshold")
	var dip := SongDrops.find(curve_of([[10, 0.0], [1.5, 1.0], [30, 0.0]]), silent, 120.0)
	var start := dip.find(1)
	check(dip.slice(start, start + int(SongDrops.HOLD_SECONDS * 4.0)).count(0) == 0,
		"a drop holds through a dip in its first HOLD_SECONDS")
	check(dip[-1] == 0, "and ends once the intensity is under RELEASE after the hold")
	var up := SongDrops.find(curve_of([[10, 0.0], [5, 1.0], [20, SongDrops.RELEASE + 0.05]]), silent, 120.0)
	check(up[-1] == 1, "and stays on while the intensity stays up")

	# a song that gets loud, bass and all, at 16 s
	var song := AudioStreamWAV.new()
	song.format = AudioStreamWAV.FORMAT_16_BITS
	song.mix_rate = 11025
	var data := PackedByteArray()
	data.resize(song.mix_rate * 30 * 2)
	for i in song.mix_rate * 30:
		var t := float(i) / song.mix_rate
		data.encode_s16(i * 2, int((sin(TAU * 400.0 * t) * 0.05 + (sin(TAU * 60.0 * t) * 0.6 if t >= 16.0 else 0.0)) * 32767.0))
	song.data = data
	var jumps := SongDrops.jumps(song)
	var largest := 0
	for i in jumps.size():
		if jumps[i] > jumps[largest]:
			largest = i
	check(absf(largest * SongDrops.HOP_SECONDS - 16.0) <= 0.2 and jumps[largest] > SongDrops.CLEAR_JUMP,
		"the song's jump is found where the bass comes in (%.1f s, %.1f dB)" % [largest * SongDrops.HOP_SECONDS, jumps[largest]])
	# its lights' count passes the threshold 3 s late, or 3 s early
	for late: float in [3.0, -3.0]:
		var drops := SongDrops.find(curve_of([[16.0 + late, 0.0], [10, 1.0]]), jumps, 120.0)
		check(absf(drops.find(1) / 4.0 - 16.0) <= 0.25, "a drop whose lights count %.0f s off comes with the song (%.2f s)"
				% [late, drops.find(1) / 4.0])

	var none: Array[EventInfo] = []
	var dark := SongDrops.find(EventDriver.intensity_curve(none, 120.0), jumps, 120.0)
	check(EventDriver.build_up(dark, 4.0, 120.0) == 0.0, "without light events nothing builds up: Henge stays dark")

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

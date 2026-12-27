class_name SongDrops
## When a song's drops come: the show's intensity (EventDriver.intensity_curve) counts light events backwards, so it
## tells that a drop is here only seconds after it hit (over 76 top-rated BeatSaver maps, median 2.7 s after the bass and level
## step up). A song's own audio gives the moment: jumps() decodes it on a worker thread and find() moves each drop onto
## the largest jump near it.

## One value of jumps() covers this much of the song.
const HOP_SECONDS := 0.1
## The audio is decoded this many times faster than real time, which keeps what's under about 2.7 kHz: enough for the bass and the level.
const RATE_SCALE := 8.0
## The kick and the bass are under this (Hz).
const BASS_HZ := 130.0
## A jump compares the song's mean over this long after a moment with the same before it.
const JUMP_SECONDS := 4.0
## How far under the song's loud parts (its LOUD_SHARE percentile) the level and the bass count, in dB: a silence isn't
## a larger jump than a quiet part.
const LEVEL_FLOOR_DB := 20.0
const BASS_FLOOR_DB := 30.0
const LOUD_SHARE := 0.95
## The bass's weight in a jump, beside the whole level's 1.
const BASS_WEIGHT := 0.5
## A jump at least this large (dB, weighted) is heard as a drop; with none near, the drop goes where the lights' own
## rate rises most.
const CLEAR_JUMP := 6.0
## How long before and after the intensity's own drop to look for the jump.
const LOOK_BACK_SECONDS := 6.0
const LOOK_AHEAD_SECONDS := 4.0
## The intensity hovers at EventDriver.STRIP_DROP for a while (desktop run over 18 maps: drops of under a second, on and
## off), so a drop holds on until it falls under RELEASE and has lasted HOLD_SECONDS. Untuned.
const RELEASE := 0.6
const HOLD_SECONDS := 4.0

## Set when the game closes: a decode under way stops (one still running at exit crashes the engine, as in Loudness).
static var stopping := false

## How much louder (dB, the bass weighted in) `stream` gets at every HOP_SECONDS, empty when it can't be decoded or is
## shorter than two JUMP_SECONDS. Runs on any thread.
static func jumps(stream: AudioStream) -> PackedFloat32Array:
	var playback := stream.instantiate_playback()
	if playback == null:
		return PackedFloat32Array()
	playback.start(0.0)
	var fs := AudioServer.get_mix_rate() / RATE_SCALE
	var pass_share := 1.0 - exp(-TAU * BASS_HZ / fs)
	var low := 0.0
	var bass := 0.0
	var levels := PackedFloat32Array()
	var basses := PackedFloat32Array()
	for hop in int(stream.get_length() / HOP_SECONDS):
		var frames := playback.mix_audio(RATE_SCALE, int(fs * HOP_SECONDS))
		if frames.is_empty() or stopping:
			break
		var level_power := 0.0
		var bass_power := 0.0
		for frame in frames:
			var mono := frame.x + frame.y
			low += (mono - low) * pass_share
			bass += (low - bass) * pass_share
			level_power += mono * mono
			bass_power += bass * bass
		levels.append(10.0 * log(level_power / frames.size() + 1e-9) / log(10.0))
		basses.append(10.0 * log(bass_power / frames.size() + 1e-9) / log(10.0))
	playback.stop()
	var span := roundi(JUMP_SECONDS / HOP_SECONDS)
	var out := PackedFloat32Array()
	if levels.size() <= span * 2:
		return out
	var level_floor := _loud(levels) - LEVEL_FLOOR_DB
	var bass_floor := _loud(basses) - BASS_FLOOR_DB
	var sums := PackedFloat32Array([0.0])
	for i in levels.size():
		sums.append(sums[i] + maxf(levels[i], level_floor) - level_floor
				+ (maxf(basses[i], bass_floor) - bass_floor) * BASS_WEIGHT)
	out.resize(levels.size())
	for i in range(span, levels.size() - span):
		out[i] = (sums[i + span] - 2.0 * sums[i] + sums[i - span]) / span
	return out

static func _loud(values: PackedFloat32Array) -> float:
	var sorted := values.duplicate()
	sorted.sort()
	return sorted[int(LOUD_SHARE * (sorted.size() - 1))]

## Whether a drop is on (1) at each step of the show's intensity `curve` (EventDriver.intensity_curve at `bpm`), each
## moved to where the song steps up by `song_jumps` (jumps(); empty: by the lights alone).
static func find(curve: PackedFloat32Array, song_jumps: PackedFloat32Array, bpm: float) -> PackedByteArray:
	var drops := PackedByteArray()
	drops.resize(curve.size())
	var step_seconds := EventDriver.INTENSITY_STEP * 60.0 / bpm
	var hold := ceili(HOLD_SECONDS / step_seconds)
	# smoothed as EventDriver._update_show does while playing
	var intensity := 0.0
	var on := false
	var start := 0
	for i in curve.size():
		intensity = move_toward(intensity, curve[i], step_seconds
				/ (EventDriver.INTENSITY_RISE_SECONDS if curve[i] > intensity else EventDriver.INTENSITY_FALL_SECONDS))
		if not on and intensity > EventDriver.STRIP_DROP:
			on = true
			start = _start_near(i, curve, song_jumps, step_seconds)
			for k in range(start, i):
				drops[k] = 1
		elif on and i >= start + hold and intensity < RELEASE:
			on = false
		if on and i >= start:
			drops[i] = 1
	return drops

## The step where the drop that the intensity shows at step `at` really starts: the largest of `song_jumps` near it, or
## with no clear one the end of the lights' steepest rise in `curve`.
static func _start_near(at: int, curve: PackedFloat32Array, song_jumps: PackedFloat32Array, step_seconds: float) -> int:
	var hop := HOP_SECONDS / step_seconds
	var best := 0.0
	var start := at
	for i in range(maxi(0, floori((at * step_seconds - LOOK_BACK_SECONDS) / HOP_SECONDS)),
			mini(song_jumps.size(), ceili((at * step_seconds + LOOK_AHEAD_SECONDS) / HOP_SECONDS))):
		if song_jumps[i] > best:
			best = song_jumps[i]
			start = roundi(i * hop)
	if best >= CLEAR_JUMP:
		return clampi(start, 0, curve.size() - 1)
	var window := maxi(1, roundi(EventDriver.INTENSITY_WINDOW_SECONDS / step_seconds))
	best = 0.0
	start = at
	for i in range(maxi(1, at - window), at + 1):
		var rise := curve[mini(i + window - 1, curve.size() - 1)] - curve[i - 1]
		if rise > best:
			best = rise
			start = i
	return start

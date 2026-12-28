shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, world_vertex_coords;

// Veil's threads (VeilRig.gd) in three chapters (`chapter`, EventDriver.chapter_beats; owner 2026-12-27), each thread a
// straight segment from A to B, morphing between the chapters' shapes:
// 0 Veil: curtains standing up from their feet on the seams, as tall as the show (HEIGHT_REST to HEIGHT_FULL by `level`,
//   all the way at the drop), leaning in over a drop's run-up (`build`, LEAN_IN) and falling open at it (LEAN_OUT);
//   through the run-up they also jump BUILD_KICK taller on every beat and settle (BUILD_KICK_DECAY), more as it grows;
// 1 Loom: each thread reaches from its foot over the track to LOOM_CROSS past the middle at LOOM_Y (higher with the
//   show), every other one skewed LOOM_SKEW forward or back, so the two sides weave a canopy high over the aisle;
// 2 Rise: the threads stand straight up from their feet on the seams (anchored at the horizon, in view) while their
//   tips climb from RISE_LENGTH to RISE_LENGTH + RISE_SPAN at RISE_SPEED (m per clock second), each at its own phase
//   and lit for the first RISE_LIT of its climb (half the time, staggered); brightest at the foot, dimming toward the
//   tip and from RISE_ELEVATION_FULL degrees above the eye's horizon, wider (RISE_WIDTH), in its group's colour at full
//   strength (RISE_STRENGTH) with a beat pulse of +-RISE_BEAT.
// Before a chapter change the shape leans part of the way to the next (EventDriver.CHAPTER_LEAD). Turned to face the eye
// and never thinner than MIN_PIXELS (dimmed to keep its light). Left threads in the left lasers' colour, right in the
// right's; pulses run up the threads on `clock`; a hot spot burns at each thread's foot (HOT_LENGTH);
// they fade toward B, at the curtain's ends and with distance; rising threads keep at most NOTCH of their light
// straight ahead, where the notes come from (as VeilSky.gdshader). Added as light. BLOCKOUT, untuned; EF review changes 2026-12-27.
global uniform vec4 env_haze;
#include "res://game/env/fog_light.gdshaderinc"
#include "res://game/env/light_stage.gdshaderinc"
#include "res://game/env/player_light.gdshaderinc"

// heights (m), leans (radians, + outward), the thread's width (m), the pulses' spacing up a thread (m) and speed
// (m per clock second), the light's strength and the hot core's share
const float HEIGHT_REST = 40.0;
const float HEIGHT_FULL = 140.0;
const float LEAN_IN = -0.5;
// through a run-up: the share taller a curtain jumps on each beat at its peak, and how fast it settles
const float BUILD_KICK = 0.15;
const float BUILD_KICK_DECAY = 4.0;
const float LEAN_OUT = 0.52;
const float WIDTH = 1.0;
const float MIN_PIXELS = 1.5;
const float PULSE_SPACING = 30.0;
const float PULSE_SPEED = 20.0;
const float PULSE_SHARE = 0.5;
const float STRENGTH = 0.8;
const float CORE = 0.5;
// the grey glow a dark light group leaves its threads, as a share of the show's level: curtains and roof, and Rise
// (kept higher there until the brighter Rise is measured; EF review 2026-12-27)
const float NEUTRAL = 0.12;
const float NEUTRAL_RISE = 0.35;
// the hot spot at a thread's foot: its length (m) and how much brighter it starts
const float HOT_LENGTH = 3.0;
const float HOT_BOOST = 1.5;
// the rising threads' light kept straight ahead and the angles (degrees to the side) where it is back to full
const float NOTCH = 0.25;
const float NOTCH_INNER = 15.0;
const float NOTCH_OUTER = 25.0;

// the Loom's crossing height over the track (m) at rest and at full show, how far past the middle a thread reaches, its
// forward or back skew (m); the Rise's shortest height, how much higher its tip climbs and how fast (m)
const float LOOM_Y_REST = 55.0;
const float LOOM_Y_FULL = 80.0;
const float LOOM_CROSS = 25.0;
const float LOOM_SKEW = 18.0;
const float RISE_LENGTH = 70.0;
const float RISE_SPAN = 160.0;
const float RISE_SPEED = 6.0;
// the Rise's width (m), the share of its climb it is lit, the light left at its tip, the elevations above the
// eye's horizon (degrees) where it starts to dim and is dark, the light it keeps at a quiet show, its strength, beat
// pulse (+- share) and how fast the pulse decays through the beat
const float RISE_WIDTH = 2.0;
const float RISE_LIT = 0.5;
const float RISE_TOP = 0.4;
const float RISE_ELEVATION_FULL = 20.0;
const float RISE_ELEVATION_DARK = 35.0;
const float RISE_QUIET = 0.5;
const float RISE_STRENGTH = 1.0;
const float RISE_BEAT = 0.25;
const float RISE_BEAT_DECAY = 3.0;

// MOTION SKETCH (owner 2026-12-28: "movement, the scene shift in objects and playing with space"), untuned:
// in Veil each thread is a blade of light BLADE_WIDTH wide that turns round its own upright axis on the map's ring
// spins (`turn`), the turn running down the curtain as a wave (SPIN_WAVE radians from end to end): edge-on the curtain
// opens to the black beyond, face-on it closes into a wall; the sheet glows SHEET, its edges EDGE. The map's ring zooms
// (or a drop's run-up, `squeeze`) glide the curtains in from the seams to SEAM_IN m from the track; a drop throws them
// out to SEAM_OUT and splits them into SPLIT_PIECES pieces drifting SPLIT m apart along the track. A chapter change is
// a journey, not a morph: thread by thread, nearest first (TRAVEL_STAGGER), the old shape glides off to the horizon
// (TRAVEL_AHEAD m) and the new one arrives from TRAVEL_BEHIND m behind the player, passing them at the side.
const float SEAM_X = 40.0;
const float SEAM_IN = 16.0;
const float SEAM_OUT = 58.0;
const float BLADE_WIDTH = 5.0;
const float BLADE_REST = 0.8;
const float SPIN_WAVE = 3.0;
const float SHEET = 0.12;
const float EDGE = 0.8;
const float SPLIT_PIECES = 5.0;
const float SPLIT = 24.0;
const float TRAVEL_AHEAD = 320.0;
const float TRAVEL_BEHIND = 40.0;
const float TRAVEL_STAGGER = 0.6;
// a drop also carries the split pieces DROP_PASS m toward the player and past them; a good cut's ring of light
// (player_light.gdshaderinc), as it reaches a blade on its saber's side, kicks it CUT_TURN radians round and lights it
// CUT_FLASH brighter, so each cut sends a turning wave out down the curtain beside the player
const float DROP_PASS = 40.0;
const float CUT_TURN = 1.6;
const float CUT_FLASH = 1.5;
// the curtains' line motifs (owner 2026-12-28: more variations in how the lines move), one at a time, changed every
// few bars (EventDriver.MOTIF_BEATS): 0 louvre (the blades only turn), 1 ripple (heights rise and fall in a wave down
// the curtain, after ART+COM's Kinetic Rain), 2 sway (the tips swing along the track in a travelling wave, like wind
// through grass), 3 fan (every tip leans toward one point sweeping up and down the curtain), 4 gather (the feet slide
// along the seam into bunches that drift and spread), 5 scissor (every other thread leans the other way and the
// lattice opens and shuts). Amounts and speeds per motif below, untuned.
const float RIPPLE_DEPTH = 0.4;
const float RIPPLE_WAVES = 3.0;
const float RIPPLE_SPEED = 2.5;
const float SWAY_SHARE = 0.35;
const float SWAY_WAVES = 2.0;
const float SWAY_SPEED = 1.8;
const float FAN_SHARE = 0.5;
const float FAN_SPEED = 0.5;
const float GATHER_REACH = 10.0;
const float GATHER_BUNCHES = 4.0;
const float GATHER_SPEED = 0.8;
const float SCISSOR_SHARE = 0.35;
const float SCISSOR_SPEED = 1.2;
const float TAU_ = 6.2831853;


varying float dim;
varying float along;
varying float up;
varying float side;
varying float span;
varying float glow;
varying float rise;
varying float rise_lit;
varying float rise_top;
varying vec3 world;
varying float blade;
varying float blade_share;
varying float cut_hit;

// How far thread `a` (0-1 along its curtain) is through a chapter change whose overall progress is `c`, nearest first.
float travel_progress(float c, float a) {
	return clamp(c * (1.0 + TRAVEL_STAGGER) - a * TRAVEL_STAGGER, 0.0, 1.0);
}

// How far along the track a thread whose foot is at `z` stands off its place `m` (0-1) through its journey: gliding
// off toward the horizon over the first half, arriving from behind the player over the second.
float travel_offset(float m, float z) {
	float away = -TRAVEL_AHEAD * smoothstep(0.0, 0.5, m) * (1.0 - step(0.5, m));
	float back = (PLAYER_POSITION.z + TRAVEL_BEHIND - z) * (1.0 - smoothstep(0.5, 1.0, m)) * step(0.5, m);
	return away + back;
}

// What motif `m` does to a thread `a` along its curtain whose foot is at `z` and that stands `height` tall: x the foot's
// slide along the seam, y the share its height changes by, z the tip's lean along the track (m).
vec3 motif_move(float m, float a, float z, float height) {
	float t = clock;
	if (m < 0.5) {
		return vec3(0.0);
	} else if (m < 1.5) {
		return vec3(0.0, RIPPLE_DEPTH * sin(a * TAU_ * RIPPLE_WAVES - t * RIPPLE_SPEED), 0.0);
	} else if (m < 2.5) {
		return vec3(0.0, 0.0, height * SWAY_SHARE * sin(a * TAU_ * SWAY_WAVES - t * SWAY_SPEED));
	} else if (m < 3.5) {
		float focus = 0.5 + 0.5 * sin(t * FAN_SPEED);
		return vec3(0.0, 0.0, height * FAN_SHARE * clamp((a - focus) * 2.0, -1.0, 1.0));
	} else if (m < 4.5) {
		return vec3(GATHER_REACH * sin(a * TAU_ * GATHER_BUNCHES + t * GATHER_SPEED), 0.0, 0.0);
	}
	float alternate = step(0.5, fract(a * 23.0)) * 2.0 - 1.0;
	return vec3(0.0, 0.0, alternate * height * SCISSOR_SHARE * sin(t * SCISSOR_SPEED));
}

// A pseudo-random 0-1 per thread, from how far along the curtain it stands and its side.
float thread_hash(float a, float s) {
	return fract(sin(a * 91.7 + s * 37.3) * 43758.5);
}

void vertex() {
	side = COLOR.g;
	along = COLOR.r;
	up = UV.y;
	float sign_x = side * 2.0 - 1.0;
	float show = max(level, drop);
	vec3 foot = VERTEX;
	float hash = thread_hash(along, side);
	// the curtains glide in on a squeeze and out at a drop, split into drifting pieces (Veil only)
	float seam = mix(mix(SEAM_X, SEAM_IN, squeeze), SEAM_OUT, drop);
	float piece = floor(along * SPLIT_PIECES * 0.999) - (SPLIT_PIECES - 1.0) * 0.5;
	vec3 veil_foot = vec3(sign_x * seam, foot.y, foot.z + (piece * SPLIT + DROP_PASS) * drop);
	// chapter 0: Veil
	float kick = BUILD_KICK * build * exp(-fract(beat) * BUILD_KICK_DECAY);
	float height = mix(HEIGHT_REST, HEIGHT_FULL, show) * (1.0 + kick);
	float lean = mix(LEAN_IN * build, LEAN_OUT, drop);
	vec3 move = mix(motif_move(motif_from, along, foot.z, height), motif_move(motif_to, along, foot.z, height), motif_mix);
	veil_foot.z += move.x;
	height *= 1.0 + move.y;
	vec3 a0 = veil_foot;
	vec3 b0 = veil_foot + vec3(sign_x * sin(lean), cos(lean), 0.0) * height + vec3(0.0, 0.0, move.z);
	// chapter 1: Loom
	float skew = (step(0.5, fract(along * 17.0)) * 2.0 - 1.0) * LOOM_SKEW;
	vec3 a1 = foot;
	vec3 b1 = vec3(-sign_x * LOOM_CROSS, mix(LOOM_Y_REST, LOOM_Y_FULL, show), foot.z + skew);
	// chapter 2: Rise
	float phase = fract(clock * RISE_SPEED / RISE_SPAN + hash);
	rise_top = RISE_LENGTH + phase * RISE_SPAN;
	rise_lit = smoothstep(0.0, 0.05, phase) * (1.0 - smoothstep(RISE_LIT - 0.1, RISE_LIT, phase));
	vec3 a2 = foot;
	vec3 b2 = foot + vec3(0.0, rise_top, 0.0);
	float m1 = travel_progress(clamp(chapter, 0.0, 1.0), along);
	float m2 = travel_progress(clamp(chapter - 1.0, 0.0, 1.0), along);
	float c1 = step(0.5, m1);
	float c2 = step(0.5, m2);
	rise = c2;
	vec3 journey = vec3(0.0, 0.0, travel_offset(m1, foot.z) + travel_offset(m2, foot.z));
	vec3 a = mix(mix(a0, a1, c1), a2, c2) + journey;
	vec3 b = mix(mix(b0, b1, c1), b2, c2) + journey;
	blade = 1.0 - c1;
	// how bright each end is: Veil fades to its tip, Loom keeps some light over the aisle (Rise's in the fragment)
	glow = mix(1.0, mix(0.0, 0.5, c1), up);
	span = length(b - a);
	vec3 point = mix(a, b, up);
	vec3 to_eye = CAMERA_POSITION_WORLD - point;
	vec3 across = normalize(cross(b - a, to_eye));
	float pixel = 2.0 * length(to_eye) / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float drawn = mix(WIDTH, RISE_WIDTH, c2);
	float width = max(drawn, MIN_PIXELS * pixel);
	dim = drawn / width * ls_far_fade(point - CAMERA_POSITION_WORLD);
	// a blade turns in the world, round its upright axis
	float reach = length(foot.xz - PLAYER_POSITION.xz);
	cut_hit = cut_wave_at(reach, side < 0.5 ? cut_waves.x : cut_waves.y);
	float angle = BLADE_REST + turn - along * SPIN_WAVE + CUT_TURN * cut_hit;
	if (blade > 0.5) {
		across = vec3(cos(angle), 0.0, sin(angle));
		width = BLADE_WIDTH;
		dim = ls_far_fade(point - CAMERA_POSITION_WORLD);
	}
	blade_share = drawn / width;
	VERTEX = point + across * (UV.x - 0.5) * width;
	world = point;
}

// How bright a rising thread is `h` metres up from its foot, `to_world` from the eye: brightest at the foot, dimming
// toward its tip and high above the eye's horizon, swelling on the beat.
float rise_light(float h, vec3 to_world) {
	float stroke = mix(1.0, RISE_TOP, clamp(h / rise_top, 0.0, 1.0));
	float elevation = degrees(atan(to_world.y, length(to_world.xz)));
	float low = 1.0 - smoothstep(RISE_ELEVATION_FULL, RISE_ELEVATION_DARK, elevation);
	float beat_pulse = 1.0 - RISE_BEAT + 2.0 * RISE_BEAT * exp(-fract(beat) * RISE_BEAT_DECAY);
	return stroke * rise_lit * low * mix(RISE_QUIET, 1.0, max(level, drop)) * beat_pulse;
}

void fragment() {
	// a dark light group still leaves its threads a neutral glow at the show's level, so the shape never vanishes
	float show = max(level, drop);
	vec3 group = side < 0.5 ? left_color.rgb : right_color.rgb;
	vec3 color = group + vec3(mix(NEUTRAL, NEUTRAL_RISE, rise) * show);
	vec3 to_world = world - CAMERA_POSITION_WORLD;
	float h = up * span;
	float pulse = 1.0 - PULSE_SHARE + PULSE_SHARE * step(0.75, fract((h - clock * PULSE_SPEED) / PULSE_SPACING));
	float hot = 1.0 + HOT_BOOST * (1.0 - smoothstep(0.0, HOT_LENGTH, h));
	float shape = mix(glow, rise_light(h, to_world), rise) * pulse * hot;
	float ends = smoothstep(0.0, 0.08, along) * (1.0 - smoothstep(0.6, 1.0, along));
	float aside = degrees(atan(abs(to_world.x), -to_world.z));
	float notch = mix(1.0, mix(NOTCH, 1.0, smoothstep(NOTCH_INNER, NOTCH_OUTER, aside)), rise);
	float fade = shape * ends * dim * notch * mix(STRENGTH, RISE_STRENGTH, rise);
	float core = 1.0 - abs(UV.x * 2.0 - 1.0);
	if (blade > 0.5) {
		// a blade: a faint sheet with bright edges and the thread's line down its middle
		float u = abs(UV.x * 2.0 - 1.0);
		float pixel_u = fwidth(u) + 1e-4;
		float edge = clamp((u - (1.0 - 2.0 * pixel_u)) / pixel_u, 0.0, 1.0);
		float line = clamp((blade_share - u) / pixel_u + 0.5, 0.0, 1.0);
		fade *= (SHEET + EDGE * edge + line) * (1.0 + CUT_FLASH * cut_hit);
		core = line;
	}
	ALBEDO = fog_result(ls_hot(color * fade, CORE * core), VERTEX);
}

shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, world_vertex_coords;

// Veil's threads (VeilRig.gd) in three chapters (`chapter`, EventDriver.chapter_beats; owner 2026-12-27), each thread a
// straight segment from A to B, morphing between the chapters' shapes:
// 0 Veil: curtains standing up from their feet on the seams, as tall as the show (HEIGHT_REST to HEIGHT_FULL by `level`,
//   all the way at the drop), leaning in over a drop's run-up (`build`, LEAN_IN) and falling open at it (LEAN_OUT);
// 1 Loom: each thread reaches from its foot over the track to LOOM_CROSS past the middle at LOOM_Y (higher with the
//   show), every other one skewed LOOM_SKEW forward or back, so the two sides weave a canopy high over the aisle;
// 2 Rise: the threads leave the ground as RISE_LENGTH upright strokes over their seams, drifting up RISE_SPAN at
//   RISE_SPEED (m per clock second), each at its own phase and lit for the first RISE_LIT of its climb (half the time,
//   staggered), brightest in its lower half and below RISE_ELEVATION_FULL degrees above the eye's horizon, wider
//   (RISE_WIDTH), in its group's colour at full strength (RISE_STRENGTH) with a beat pulse of +-RISE_BEAT, leaving a
//   trail down to the seam that fades as the stroke climbs its first TRAIL_LENGTH.
// Before a chapter change the shape leans part of the way to the next (EventDriver.CHAPTER_LEAD). Turned to face the eye
// and never thinner than MIN_PIXELS (dimmed to keep its light). Left threads in the left lasers' colour, right in the
// right's; pulses run along curtains and roof on `clock`; a hot spot burns at each standing thread's foot (HOT_LENGTH);
// they fade toward B, at the curtain's ends and with distance; rising threads keep at most NOTCH of their light
// straight ahead, where the notes come from (as VeilSky.gdshader). Added as light. BLOCKOUT, untuned; EF review changes 2026-12-27.
global uniform vec4 env_haze;
#include "res://game/env/fog_light.gdshaderinc"
#include "res://game/env/light_stage.gdshaderinc"

// heights (m), leans (radians, + outward), the thread's width (m), the pulses' spacing up a thread (m) and speed
// (m per clock second), the light's strength and the hot core's share
const float HEIGHT_REST = 40.0;
const float HEIGHT_FULL = 140.0;
const float LEAN_IN = -0.26;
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
// the hot spot at a standing thread's foot: its length (m) and how much brighter it starts
const float HOT_LENGTH = 3.0;
const float HOT_BOOST = 1.5;
// the rising threads' light kept straight ahead and the angles (degrees to the side) where it is back to full
const float NOTCH = 0.25;
const float NOTCH_INNER = 15.0;
const float NOTCH_OUTER = 25.0;

// the Loom's crossing height over the track (m) at rest and at full show, how far past the middle a thread reaches, its
// forward or back skew (m); the Rise's stroke length, drift span and speed, and how far above the plain it starts (m)
const float LOOM_Y_REST = 55.0;
const float LOOM_Y_FULL = 80.0;
const float LOOM_CROSS = 25.0;
const float LOOM_SKEW = 18.0;
const float RISE_LENGTH = 70.0;
const float RISE_SPAN = 160.0;
const float RISE_SPEED = 6.0;
const float RISE_BASE = 4.0;
// the Rise's width (m), the share of its climb it is lit, the light left at its top end, the elevations above the
// eye's horizon (degrees) where it starts to dim and is dark, the light it keeps at a quiet show, its strength, beat
// pulse (+- share) and how fast the pulse decays through the beat; the trail's reach (m of climb) and strength
const float RISE_WIDTH = 2.0;
const float RISE_LIT = 0.5;
const float RISE_TOP = 0.4;
const float RISE_ELEVATION_FULL = 20.0;
const float RISE_ELEVATION_DARK = 35.0;
const float RISE_QUIET = 0.5;
const float RISE_STRENGTH = 1.0;
const float RISE_BEAT = 0.25;
const float RISE_BEAT_DECAY = 3.0;
const float TRAIL_LENGTH = 20.0;
const float TRAIL = 0.6;

varying float dim;
varying float along;
varying float up;
varying float side;
varying float span;
varying float glow;
varying float rise;
varying float rise_lit;
varying float rise_bottom;
varying vec3 world;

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
	// chapter 0: Veil
	float height = mix(HEIGHT_REST, HEIGHT_FULL, show);
	float lean = mix(LEAN_IN * build, LEAN_OUT, drop);
	vec3 a0 = foot;
	vec3 b0 = foot + vec3(sign_x * sin(lean), cos(lean), 0.0) * height;
	// chapter 1: Loom
	float skew = (step(0.5, fract(along * 17.0)) * 2.0 - 1.0) * LOOM_SKEW;
	vec3 a1 = foot;
	vec3 b1 = vec3(-sign_x * LOOM_CROSS, mix(LOOM_Y_REST, LOOM_Y_FULL, show), foot.z + skew);
	// chapter 2: Rise
	// the segment reaches from the seam (the trail) to the stroke's top; the fragment shader splits trail and stroke
	float phase = fract(clock * RISE_SPEED / RISE_SPAN + hash);
	rise_bottom = phase * RISE_SPAN;
	rise_lit = smoothstep(0.0, 0.05, phase) * (1.0 - smoothstep(RISE_LIT - 0.1, RISE_LIT, phase));
	vec3 a2 = foot + vec3(0.0, RISE_BASE, 0.0);
	vec3 b2 = a2 + vec3(0.0, rise_bottom + RISE_LENGTH, 0.0);
	float c1 = clamp(chapter, 0.0, 1.0);
	float c2 = clamp(chapter - 1.0, 0.0, 1.0);
	rise = c2;
	vec3 a = mix(mix(a0, a1, c1), a2, c2);
	vec3 b = mix(mix(b0, b1, c1), b2, c2);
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
	VERTEX = point + across * (UV.x - 0.5) * width;
	world = point;
}

// How bright a rising thread is `h` metres up its segment, `to_eye` from the eye: the stroke brightest at its foot,
// the trail below it fading as the stroke climbs, both dimming high above the eye's horizon, swelling on the beat.
float rise_light(float h, vec3 to_world) {
	float in_stroke = clamp((h - rise_bottom) / RISE_LENGTH, 0.0, 1.0);
	float stroke = step(rise_bottom, h) * mix(1.0, RISE_TOP, in_stroke);
	float trail = (1.0 - step(rise_bottom, h)) * TRAIL * h / max(rise_bottom, 1e-3)
			* (1.0 - clamp(rise_bottom / TRAIL_LENGTH, 0.0, 1.0));
	float elevation = degrees(atan(to_world.y, length(to_world.xz)));
	float low = 1.0 - smoothstep(RISE_ELEVATION_FULL, RISE_ELEVATION_DARK, elevation);
	float beat_pulse = 1.0 - RISE_BEAT + 2.0 * RISE_BEAT * exp(-fract(beat) * RISE_BEAT_DECAY);
	return (stroke + trail) * rise_lit * low * mix(RISE_QUIET, 1.0, max(level, drop)) * beat_pulse;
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
	float standing = glow * pulse * hot;
	float shape = mix(standing, rise_light(h, to_world), rise);
	float ends = smoothstep(0.0, 0.08, along) * (1.0 - smoothstep(0.6, 1.0, along));
	float aside = degrees(atan(abs(to_world.x), -to_world.z));
	float notch = mix(1.0, mix(NOTCH, 1.0, smoothstep(NOTCH_INNER, NOTCH_OUTER, aside)), rise);
	float fade = shape * ends * dim * notch * mix(STRENGTH, RISE_STRENGTH, rise);
	float core = 1.0 - abs(UV.x * 2.0 - 1.0);
	ALBEDO = fog_result(ls_hot(color * fade, CORE * core), VERTEX);
}

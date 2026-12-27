shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, world_vertex_coords;

// Veil's threads (VeilRig.gd) in three chapters (`chapter`, EventDriver.chapter_beats; owner 2026-12-27), each thread a
// straight segment from A to B, morphing between the chapters' shapes:
// 0 Veil: curtains standing up from their feet on the seams, as tall as the show (HEIGHT_REST to HEIGHT_FULL by `level`,
//   all the way at the drop), leaning in over a drop's run-up (`build`, LEAN_IN) and falling open at it (LEAN_OUT);
// 1 Loom: each thread reaches from its foot over the track to LOOM_CROSS past the middle at LOOM_Y (higher with the
//   show), every other one skewed LOOM_SKEW forward or back, so the two sides weave a canopy high over the aisle;
// 2 Rise: the threads leave the ground as RISE_LENGTH upright strokes over their seams, drifting up RISE_SPAN at
//   RISE_SPEED (m per clock second), each at its own phase, fading in and out at the span's ends.
// Turned to face the eye and never thinner than MIN_PIXELS (dimmed to keep its light). Left threads in the left lasers'
// colour, right in the right's; pulses run along them on `clock`; they fade toward B, at the curtain's ends and with
// distance. Added as light. BLOCKOUT, untuned.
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
const float NEUTRAL = 0.35;

// the Loom's crossing height over the track (m) at rest and at full show, how far past the middle a thread reaches, its
// forward or back skew (m); the Rise's stroke length, drift span and speed, and how far above the plain it starts (m)
const float LOOM_Y_REST = 55.0;
const float LOOM_Y_FULL = 80.0;
const float LOOM_CROSS = 25.0;
const float LOOM_SKEW = 18.0;
const float RISE_LENGTH = 24.0;
const float RISE_SPAN = 160.0;
const float RISE_SPEED = 6.0;
const float RISE_BASE = 4.0;

varying float dim;
varying float along;
varying float up;
varying float side;
varying float span;
varying float glow;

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
	float phase = fract(clock * RISE_SPEED / RISE_SPAN + hash);
	vec3 a2 = foot + vec3(0.0, RISE_BASE + phase * RISE_SPAN, 0.0);
	vec3 b2 = a2 + vec3(0.0, RISE_LENGTH, 0.0);
	float rise_fade = smoothstep(0.0, 0.15, phase) * (1.0 - smoothstep(0.7, 1.0, phase));
	float c1 = clamp(chapter, 0.0, 1.0);
	float c2 = clamp(chapter - 1.0, 0.0, 1.0);
	vec3 a = mix(mix(a0, a1, c1), a2, c2);
	vec3 b = mix(mix(b0, b1, c1), b2, c2);
	// how bright each end is: Veil fades to its tip, Loom keeps some light over the aisle, Rise is even
	float end_a = mix(1.0, rise_fade, c2);
	float end_b = mix(mix(0.0, 0.5, c1), rise_fade, c2);
	glow = mix(end_a, end_b, up);
	span = length(b - a);
	vec3 point = mix(a, b, up);
	vec3 to_eye = CAMERA_POSITION_WORLD - point;
	vec3 across = normalize(cross(b - a, to_eye));
	float pixel = 2.0 * length(to_eye) / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float width = max(WIDTH, MIN_PIXELS * pixel);
	dim = WIDTH / width * ls_far_fade(point - CAMERA_POSITION_WORLD);
	VERTEX = point + across * (UV.x - 0.5) * width;
}

void fragment() {
	// a dark light group still leaves its threads a neutral glow at the show's level, so the shape never vanishes
	vec3 color = (side < 0.5 ? left_color.rgb : right_color.rgb) + vec3(NEUTRAL * max(level, drop));
	float pulse = 1.0 - PULSE_SHARE + PULSE_SHARE * step(0.75, fract((up * span - clock * PULSE_SPEED) / PULSE_SPACING));
	float ends = smoothstep(0.0, 0.08, along) * (1.0 - smoothstep(0.6, 1.0, along));
	float fade = glow * ends * dim * pulse * STRENGTH;
	float core = 1.0 - abs(UV.x * 2.0 - 1.0);
	ALBEDO = fog_result(ls_hot(color * fade, CORE * core), VERTEX);
}

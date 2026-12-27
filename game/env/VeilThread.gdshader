shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, world_vertex_coords;

// Veil's curtains (VeilRig.gd): each thread stands up from its foot on a seam, as tall as the show (HEIGHT_REST to
// HEIGHT_FULL by `level`, all the way at the drop), leaning in over the run-up to a drop (`build`, LEAN_IN) and falling
// open at it (`drop`, LEAN_OUT), turned to face the eye and never thinner than MIN_PIXELS (dimmed to keep its light).
// The left curtain in the left lasers' colour, the right in the right's; pulses climb them on `clock`; they fade up,
// at both ends and with distance. Added as light. BLOCKOUT, untuned.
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

varying float dim;
varying float along;
varying float up;
varying float side;
varying float height;

void vertex() {
	side = COLOR.g;
	along = COLOR.r;
	up = UV.y;
	float sign_x = side * 2.0 - 1.0;
	height = mix(HEIGHT_REST, HEIGHT_FULL, max(level, drop));
	float lean = mix(LEAN_IN * build, LEAN_OUT, drop);
	vec3 rise = vec3(sign_x * sin(lean), cos(lean), 0.0);
	vec3 foot = VERTEX;
	vec3 to_eye = CAMERA_POSITION_WORLD - foot;
	vec3 across = normalize(cross(rise, to_eye));
	float pixel = 2.0 * length(to_eye) / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float width = max(WIDTH, MIN_PIXELS * pixel);
	dim = WIDTH / width * ls_far_fade(foot - CAMERA_POSITION_WORLD);
	VERTEX = foot + rise * up * height + across * (UV.x - 0.5) * width;
}

void fragment() {
	vec3 color = side < 0.5 ? left_color.rgb : right_color.rgb;
	float pulse = 1.0 - PULSE_SHARE + PULSE_SHARE * step(0.75, fract((up * height - clock * PULSE_SPEED) / PULSE_SPACING));
	float ends = smoothstep(0.0, 0.08, along) * (1.0 - smoothstep(0.6, 1.0, along));
	float fade = (1.0 - up) * ends * dim * pulse * STRENGTH;
	float core = 1.0 - abs(UV.x * 2.0 - 1.0);
	ALBEDO = fog_result(ls_hot(color * fade, CORE * core), VERTEX);
}

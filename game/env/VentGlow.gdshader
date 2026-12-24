shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// The air glowing round Metal Factory's lit louvers (MetalFactoryRig._add_vent_glow; owner, 2026-12-25: as in Beat Saber the
// air is bright at the lamps and dark away from them): one ribbon a wall down the hall, along the middle between the upper
// and the lower louver rows, turned to face the eye, each row's light in its own colour, out to REACH metres from it. The
// falloff is plain multiplications: it covers wide areas. Untuned.
uniform vec4 upper_light : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 left_light : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 right_light : source_color = vec4(0.0, 0.0, 0.0, 1.0);
// the windows' running light and the run-up to a drop, as WindowShaft.gdshader's
uniform vec2 run = vec2(0.0);
uniform float fill_to = 0.0;
uniform vec2 fill = vec2(0.0);
const float RUN_REST = 0.35;
const float RUN_REACH = 9.0;
const float FILL_REST = 0.15;
const float FILL_SOFT = 8.0;
// the ribbon's half width, how far each row lies over and under its middle, and how far a row's glow reaches (metres)
const float HALF_WIDTH = 8.0;
const float ROW = 1.5;
const float REACH = 6.5;
// the glow that hugs the louvers and the wide one, right at them
const float NEAR_GLOW = 0.14;
const float WIDE_GLOW = 0.34;
// the share of the way to the eye the ribbon is drawn nearer, so it doesn't cut into the wall behind it (it looks as wide)
const float PULL = 0.22;
// how much of the light is lost on the way to the eye, per metre
const float AIR_LOSS = 0.012;

varying vec3 upper;
varying vec3 lower;
varying vec2 off;

void vertex() {
	vec3 to_eye = CAMERA_POSITION_WORLD - VERTEX;
	vec3 side = normalize(cross(vec3(0.0, 0.0, 1.0), to_eye));
	side *= sign(side.y);
	float across = UV.x * HALF_WIDTH;
	off = vec2(across - ROW * side.y, across + ROW * side.y) / REACH;
	float near = (VERTEX.z - run.x) / RUN_REACH;
	float amount = mix(1.0, mix(RUN_REST, 1.0, exp(-near * near)), run.y);
	amount *= mix(1.0, mix(fill.y, FILL_REST, smoothstep(fill_to, fill_to + FILL_SOFT, VERTEX.z)), fill.x);
	// UV.y: 0 at the hall's ends, where the louvers end, to 1
	amount *= UV.y * exp(-length(to_eye) * AIR_LOSS);
	upper = upper_light.rgb * amount;
	lower = (VERTEX.x < 0.0 ? left_light.rgb : right_light.rgb) * amount;
	VERTEX += to_eye * PULL + side * across * (1.0 - PULL);
}

void fragment() {
	vec2 w = max(1.0 - abs(off), vec2(0.0));
	vec2 w2 = w * w;
	vec2 w4 = w2 * w2;
	vec2 glow = w2 * w * WIDE_GLOW + w4 * w4 * NEAR_GLOW;
	ALBEDO = upper * glow.x + lower * glow.y;
	ALPHA = 0.0;
}

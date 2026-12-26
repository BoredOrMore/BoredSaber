shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;

// The Datum beam and its piers (DatumRig.gd): black, with the beam's lights drawn on its front face here rather than as
// strip meshes (they would fight for depth 450-900 m out). On the face: SEAMS horizontal seams in the square bars'
// colour, drawn out from the middle to both sides by `lit` (EventDriver._update_datum); vertical seams every CELL_WIDTH
// in the left lasers' colour left of the middle and the right lasers' right of it; its top edge in the floor lights'
// colour; and in every cell between the seams a HOLES field of round holes, lit `holes` metres out from the middle
// (the drop's wave, in the left or right lasers' colour by side). Colour is held back by `color_share` (0 grey, 1 the
// map's colour): the build-up stays near grey until the drop. Every line keeps at least MIN_PIXELS across so it
// doesn't shimmer, dimmed to keep its light; a white-hot core (AGENTS.md "Light", rule 2). Everything fades into the
// air with distance (FADE_*), the same as the beam DatumSky.gdshader carries on past the box's ends, so the ends
// never show. `lights` 0: the piers, plain black. BLOCKOUT, untuned.
global uniform vec4 env_haze;
#include "res://game/env/fog_light.gdshaderinc"

uniform vec3 size = vec3(1600.0, 100.0, 150.0);
uniform vec4 left_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 right_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 bar_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 floor_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float lit = 1.0;
uniform float color_share = 1.0;
uniform float holes = 0.0;
uniform float lights = 1.0;
// the horizontal seams' count up the face, the vertical seams' spacing (m), the lines' widths (m), the top edge's
// width, the holes per cell (across, up) and their radius (m), how far the wave's front softens (m)
const float SEAMS = 3.0;
const float CELL_WIDTH = 30.0;
const float SEAM_WIDTH = 1.5;
const float EDGE_WIDTH = 2.0;
const vec2 HOLES = vec2(6.0, 4.0);
const float HOLE_RADIUS = 1.2;
const float WAVE_SOFT = 60.0;
const float MIN_PIXELS = 1.5;
const float CORE_WHITE = 0.5;
// the vertical seams' brightness beside the horizontal ones (they are many: kept dimmer)
const float VERTICAL_LEVEL = 0.6;
// the fade into the air: from FADE_NEAR to FADE_FAR metres from the eye, up to FADE_MAX of the haze's colour x AIR_TONE
// (DatumSky.gdshader uses the same)
const float FADE_NEAR = 450.0;
const float FADE_FAR = 1400.0;
const float FADE_MAX = 0.9;
const float AIR_TONE = 0.35;

varying vec3 local;
varying float front;
varying vec3 haze_v;
varying float fade;

void vertex() {
	local = VERTEX;
	front = step(0.5, NORMAL.z) * lights;
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	haze_v = fog_lit(env_haze.rgb, world - CAMERA_POSITION_WORLD);
	fade = smoothstep(FADE_NEAR, FADE_FAR, length(world - CAMERA_POSITION_WORLD)) * FADE_MAX;
}

// How much of a line `width` metres wide, `d` metres from its middle, covers this pixel, at least MIN_PIXELS wide.
float line(float d, float width) {
	float pixel = fwidth(d) + 1e-4;
	float drawn = max(width, MIN_PIXELS * pixel);
	return clamp((drawn * 0.5 - d) / pixel + 0.5, 0.0, 1.0) * width / drawn;
}

void fragment() {
	vec3 color = vec3(0.0);
	if (front > 0.5) {
		float x = local.x;
		float y = local.y + size.y * 0.5;
		vec3 side = x < 0.0 ? left_color.rgb : right_color.rgb;
		float step_height = size.y / (SEAMS + 1.0);
		float seam = round(y / step_height);
		float seam_on = seam >= 1.0 && seam <= SEAMS ? 1.0 - smoothstep(lit * size.x * 0.5 - 20.0, lit * size.x * 0.5, abs(x)) : 0.0;
		color += bar_color.rgb * line(abs(y - seam * step_height), SEAM_WIDTH) * seam_on;
		float cell_x = x - round(x / CELL_WIDTH) * CELL_WIDTH;
		color += side * line(abs(cell_x), SEAM_WIDTH) * VERTICAL_LEVEL;
		color += floor_color.rgb * line(abs(size.y - EDGE_WIDTH * 0.5 - y), EDGE_WIDTH);
		vec2 pitch = vec2(CELL_WIDTH, step_height) / HOLES;
		vec2 in_cell = vec2(x, y) - (floor(vec2(x, y) / pitch) + 0.5) * pitch;
		float wave = 1.0 - smoothstep(holes - WAVE_SOFT, holes, abs(x));
		color += side * line(length(in_cell), HOLE_RADIUS * 2.0) * wave * step(0.5, holes);
		float grey = dot(color, vec3(0.299, 0.587, 0.114));
		color = mix(vec3(grey), color, color_share);
		float peak = max(color.r, max(color.g, color.b));
		color = mix(color, vec3(peak), CORE_WHITE * peak);
	}
	ALBEDO = fog_dither(fog_result(mix(color, haze_v * AIR_TONE, fade), VERTEX), FRAGCOORD.xy);
}

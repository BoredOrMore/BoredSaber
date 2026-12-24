shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;

// The Monolith slab (MonolithRig.gd): black, a silhouette against the horizon's glow, with its lights drawn on its
// front face here rather than as strip meshes (they would fight for depth 500-1000 m out): its left and right vertical
// edges in the left and right lasers' colours, SEAMS horizontal seams in the square bars' colour lit from the foot up
// (lit: the share lit, EventDriver._update_monolith, each fading in over its own step), a slit up the middle in the
// floor lights' colour open from the foot to `slit` of the height (the drop opens it all the way). Every line keeps at
// least MIN_PIXELS across so it doesn't shimmer, dimmed to keep its light; a white-hot core along its middle and its
// light on the slab beside it (strip_glow.gdshaderinc). In a song mist climbs the face out of the clouds, lit by the
// lamps down there (vapour.gdshaderinc). Its foot sinks into the clouds. BLOCKOUT, untuned.
global uniform vec4 env_haze;
#include "res://game/env/fog_light.gdshaderinc"
#include "res://game/env/monolith_cloud_sea.gdshaderinc"
#include "res://game/env/strip_glow.gdshaderinc"
#include "res://game/env/vapour.gdshaderinc"

uniform vec3 size = vec3(360.0, 810.0, 90.0);
uniform vec4 left_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 right_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 bar_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 floor_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
// the lamps along its foot, in the diagonal lasers' light (eased: EventDriver._wash): a sheet of light up the face
uniform vec4 ledge_light = vec4(0.0, 0.0, 0.0, 1.0);
uniform float lit = 1.0;
uniform float slit = 0.0;
// widths in metres: the edge strips, the seams, and the slit; the seams' count up the face
const float EDGE_WIDTH = 3.0;
const float SEAM_WIDTH = 1.5;
const float SLIT_WIDTH = 2.0;
const float SEAMS = 8.0;
const float MIN_PIXELS = 1.5;
// how much of a line's width burns white, and how far its bright light carries on the slab, in metres
const float CORE = 0.45;
const float EDGE_REACH = 5.0;
const float SEAM_REACH = 3.0;
const float SLIT_REACH = 4.0;
// how red an edge is before it starts to lose its white core (0 none, 1 pure red)
const float RED_FROM = 0.4;
// the lamps' height up the face, just under the lowest cloud the player sees in front of it, so the row of glows rises out
// of the clouds instead of starting at a hard line up the slab (owner, 2026-12-25), and their count, how far up their
// light carries and how soon neighbours' light runs together, in metres, and how bright it lands
const float LAMP_HEIGHT = 78.0;
const float LAMPS = 8.0;
const float SHEET_CARRY = 90.0;
const float SHEET_MERGE = 35.0;
const float SHEET_LIGHT = 0.8;
// the mist in their light: the noise's repeats per metre across and up, two sizes (xy, zw; soft banks about 140 and 90 m
// wide), its drift per second (it climbs, about 2 m/s), how much farther up a wisp carries the light than a gap (a share
// of SHEET_CARRY), and how far up any is worked out (SHEET_CARRYs: past it there is no light left to see it by)
const vec4 MIST_SCALE = vec4(0.0024, 0.0022, 0.0038, 0.0034);
const vec4 MIST_DRIFT = vec4(0.002, -0.004, -0.003, -0.006);
// how much of it shows: with all of it the tongues read as flames
const float MIST_SHARE = 0.6;
const float MIST_CARRY = 0.6;
const float MIST_TOP = 5.0;

varying vec3 local;
varying float front;
varying vec3 world;
varying vec3 haze_v;

void vertex() {
	local = VERTEX;
	front = step(0.5, NORMAL.z);
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	haze_v = fog_lit(env_haze.rgb, world - CAMERA_POSITION_WORLD);
}

// How much of a line `width` metres wide, `d` metres from its middle, covers this pixel, at least MIN_PIXELS wide.
float line(float d, float width) {
	float pixel = fwidth(d) + 1e-4;
	float drawn = max(width, MIN_PIXELS * pixel);
	return clamp((drawn * 0.5 - d) / pixel + 0.5, 0.0, 1.0) * width / drawn;
}

// A light line's own light and what it throws on the slab beside it, `d` metres from its middle.
// `calm` (0 to 1) takes its white core away and half its light on the slab.
vec3 lit_line(vec3 color, float d, float width, float reach, float calm) {
	float peak = max(color.r, max(color.g, color.b));
	float body = line(d, width);
	return mix(color, vec3(peak), STRIP_WHITE * (1.0 - calm) * min(line(d, width * CORE) / max(body, 1e-3), 1.0)) * body
			+ strip_glow(color, d - width * 0.5, reach) * ((1.0 - body) * (1.0 - 0.5 * calm));
}

// The sheet of light the lamps in the clouds throw up the face (none on the ledge: owner, 2026-10-31), `x` metres from its
// middle, `up` metres over the lamps.
vec3 lamp_sheet(float x, float up) {
	float above = smoothstep(-fwidth(up), fwidth(up), up);
	float beside = sin(x / size.x * LAMPS * PI);
	vec2 at = vec2(x, up);
	float mist = vapour(at * MIST_SCALE.xy + TIME * MIST_DRIFT.xy, at * MIST_SCALE.zw + TIME * MIST_DRIFT.zw,
			MIST_SHARE * above * step(up, SHEET_CARRY * MIST_TOP));
	float carry = SHEET_CARRY * (1.0 + MIST_CARRY * (mist - 1.0));
	float sheet = mix(beside * beside, 0.5, 1.0 - exp(-up / SHEET_MERGE)) * exp(-up / carry);
	return ledge_light.rgb * (sheet * SHEET_LIGHT * above * mist);
}

void fragment() {
	float x = local.x;
	float y = local.y + size.y * 0.5;
	vec3 edge = x < 0.0 ? left_color.rgb : right_color.rgb;
	// a red outline would read as a wall to dodge (AGENTS.md, colour rules): how far its red stands over its other colours
	float peak = max(edge.r, max(edge.g, edge.b));
	float red = smoothstep(RED_FROM, 1.0, (edge.r - max(edge.g, edge.b)) / max(peak, 1e-3));
	vec3 color = lit_line(edge, abs(size.x * 0.5 - EDGE_WIDTH * 0.5 - abs(x)), EDGE_WIDTH, EDGE_REACH, red);
	float step_height = size.y / (SEAMS + 1.0);
	float seam = round(y / step_height);
	float seam_on = seam >= 1.0 && seam <= SEAMS ? clamp(lit * SEAMS - (seam - 1.0), 0.0, 1.0) : 0.0;
	color += lit_line(bar_color.rgb, abs(y - seam * step_height), SEAM_WIDTH, SEAM_REACH, 0.0) * seam_on;
	float slit_on = 1.0 - smoothstep(slit * size.y - 4.0, slit * size.y, y);
	color += lit_line(floor_color.rgb, abs(x), SLIT_WIDTH, SLIT_REACH, 0.0) * slit_on;
	color += lamp_sheet(x, y - LAMP_HEIGHT);
	color *= front;
	// its foot sinks into the clouds (monolith_cloud_sea.gdshaderinc)
	ALBEDO = fog_result(under_cloud(color, haze_v, world, world - CAMERA_POSITION_WORLD), VERTEX);
}

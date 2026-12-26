shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_back, shadows_disabled, fog_disabled;

// Metal Factory's window light (MetalFactoryRig._add_shafts): the light that falls in through a wall panel's upper
// louvers, an area of light instead of a line, slanting down through the hall's haze to the floor beside the track. The
// louvers stay the crisp source, the air is soft. In layers, both grids of one mesh (UV.x says which), added over what is
// behind them:
//   1. air (AIR): a block of lit haze from the louvers to the floor, wider going down. Only the faces toward the eye are
//      drawn, so a pixel is lit once per window: each vertex adds up the light along its line of sight through the block,
//      AIR_STEPS samples (as LightRoom.gdshader, after Wronski, "Volumetric fog", SIGGRAPH 2014)
//   2. pool (POOL): the light that lands on the floor
//   3. steam: the hall's steam climbs through the light in tall wisps (vapour.gdshaderinc), more of it the closer to the
//      floor it comes from; only in a song
// The light is worked out per vertex, so a pixel only adds the steam and the dither. Values untuned on the headset.
#include "res://game/env/fog_light.gdshaderinc"
#include "res://game/env/vapour.gdshaderinc"

// the louvers' light, eased (MetalFactoryRig.set_vent_colors)
uniform vec4 light_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
// the block's shape in metres, set with the mesh: how far out from the wall its middle is at the louvers and at the floor
// (xy) and its half width there (zw); its half length along the hall at the louvers and the floor (xy) and its top (z)
uniform vec4 lean = vec4(0.0, 1.0, 1.0, 1.0);
uniform vec3 size = vec3(1.0);
// light running from window to window toward the player: where it is now (world z) and how much of the light runs (0 to 1)
uniform vec2 run = vec2(0.0);
// the run-up to a drop: the windows lit from the far end up to here (world z), how much of that shows (x, 0 to 1), and
// the share of their light they reach (y)
uniform float fill_to = 0.0;
uniform vec2 fill = vec2(0.0);

// DebugView.LASERS and DebugView.LIGHT_ROOMS leave the shafts out
global uniform int debug_view;
const int HIDE_BITS = 4 | 268435456;

// UV.x: which layer a vertex belongs to
const float AIR = 0.0;
// 1. how much light a metre of air sends to the eye, how much of it is left at the floor, and the samples along the view
const float AIR_LIGHT = 0.34;
const float AIR_FLOOR = 0.4;
const int AIR_STEPS = 6;
// the two louver rows: how deep the dark between their light is at the wall, and how far down it has closed (0 to 1)
const float ROWS_GAP = 0.7;
const float ROWS_MERGE = 0.45;
// 2. how bright the pool on the floor is
const float POOL_LIGHT = 0.5;
// how much of the light is lost on the way to the eye, per metre
const float AIR_LOSS = 0.012;
// the running light: how much light the other windows keep, and how far it reaches (metres)
const float RUN_REST = 0.35;
const float RUN_REACH = 9.0;
// the run-up: how much light the windows not lit yet keep, and over how many metres one comes on
const float FILL_REST = 0.15;
const float FILL_SOFT = 8.0;

// 3. the noise's repeats per metre along the hall and up (tall wisps), where the line of sight enters the block (xy) and
// STEAM_DEPTH metres deeper (zw), its drift per second (it climbs, about 0.5 m/s near and 0.3 deep), and the share of it
// that shows at the louvers and at the floor
const vec4 STEAM_SCALE = vec4(0.055, 0.026, 0.085, 0.045);
const vec4 STEAM_DRIFT = vec4(0.004, -0.013, -0.005, -0.014);
const float STEAM_DEPTH = 2.0;
const vec2 STEAM_SHARE = vec2(0.55, 1.0);

varying vec3 light;
// where the noise is read, near (xy) and deep (zw), and how much of the steam shows
varying vec4 steam_uv;
varying float steam_share;

// How far down from the louvers (0) to the floor (1) p is.
float down_at(vec3 p) {
	return 1.0 - p.y / size.z;
}

// How far p is inside the block's four sides, in metres (negative outside); it changes evenly along a line.
vec4 inside(vec3 p) {
	float down = down_at(p);
	float off = p.x - mix(lean.x, lean.y, down);
	float half_width = mix(lean.z, lean.w, down);
	float half_length = mix(size.x, size.y, down);
	return vec4(half_width - off, half_width + off, half_length - p.z, half_length + p.z);
}

// How much lit haze is at p: full in the middle, nothing at the sides, in two rows near the louvers.
float haze_at(vec3 p) {
	float down = down_at(p);
	float across = (p.x - mix(lean.x, lean.y, down)) / mix(lean.z, lean.w, down);
	float along = p.z / mix(size.x, size.y, down);
	float side = max(1.0 - across * across, 0.0);
	float end = 1.0 - smoothstep(0.7, 1.0, abs(along));
	float rows = 1.0 - ROWS_GAP * (1.0 - smoothstep(0.0, ROWS_MERGE, down)) * (1.0 - smoothstep(0.0, 0.5, abs(across)));
	return side * side * end * rows * mix(1.0, AIR_FLOOR, down);
}

void vertex() {
	vec3 centre = MODEL_MATRIX[3].xyz;
	vec3 eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec3 ray = VERTEX - eye;
	float amount = haze_at(VERTEX) * POOL_LIGHT;
	steam_uv = vec4(0.0);
	steam_share = 0.0;
	if (UV.x == AIR) {
		// from the near face to where the line of sight leaves the block
		vec4 here = inside(VERTEX);
		vec4 loss = here - inside(VERTEX + ray);
		vec4 out_at = mix(vec4(1000.0), max(here, vec4(0.0)) / max(loss, vec4(0.0001)), step(vec4(0.0001), loss));
		float floor_at = ray.y < -0.0001 ? VERTEX.y / -ray.y : 1000.0;
		float top_at = ray.y > 0.0001 ? (size.z - VERTEX.y) / ray.y : 1000.0;
		vec3 leg = ray * (min(min(min(out_at.x, out_at.y), min(out_at.z, out_at.w)), min(floor_at, top_at)) / float(AIR_STEPS));
		amount = 0.0;
		for (int i = 0; i < AIR_STEPS; i++) {
			amount += haze_at(VERTEX + leg * (float(i) + 0.5));
		}
		amount *= length(leg) * AIR_LIGHT;
		vec3 world = VERTEX + centre;
		vec3 deep = VERTEX + ray * (STEAM_DEPTH / length(ray)) + centre;
		steam_uv = vec4(world.z, world.y, deep.z, deep.y) * STEAM_SCALE + TIME * STEAM_DRIFT;
		steam_share = mix(STEAM_SHARE.x, STEAM_SHARE.y, down_at(VERTEX));
	}
	float near = (centre.z - run.x) / RUN_REACH;
	float running = mix(1.0, mix(RUN_REST, 1.0, exp(-near * near)), run.y);
	float filled = mix(1.0, mix(fill.y, FILL_REST, smoothstep(fill_to, fill_to + FILL_SOFT, centre.z)), fill.x);
	light = light_color.rgb * (amount * running * filled * exp(-length(ray) * AIR_LOSS));
	if ((debug_view & HIDE_BITS) != 0) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	ALBEDO = max(fog_dither(light * vapour(steam_uv.xy, steam_uv.zw, steam_share), FRAGCOORD.xy), 0.0);
	ALPHA = 0.0;
}

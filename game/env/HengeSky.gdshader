shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;

// The Henge sky (HengeRig.gd): dark, with a faint neutral glow along the horizon behind the slabs, so they stand as
// black silhouettes against it (owner, 2026-10-29). It takes the haze's colour, not the lights', so the glow stays
// neutral; the bg_<type> uniforms EventDriver sets on every sky are left out on purpose. BLOCKOUT, untuned.
global uniform vec4 env_haze;
#include "res://game/env/fog_light.gdshaderinc"
// DebugView.SKY draws the sky plain black
global uniform int debug_view;

// how much of the haze's colour the dark sky takes, the glow's peak at the horizon, and how fast it falls off upward
// (per unit of the view direction's height), above and below
const float SKY_HAZE = 0.02;
const float HORIZON_GLOW = 1.5;
const float GLOW_FALLOFF = 8.0;
// how fast it falls off once the glow stands high (`rise` 1): a song's second drop on (EventDriver._encore)
const float GLOW_FALLOFF_HIGH = 3.2;
uniform float rise = 0.0;

varying vec3 haze_v;
// where it is from the lane's way (lane_air_place)
varying vec3 lane_at;
varying vec3 dir;
void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	dir = world - CAMERA_POSITION_WORLD;
	haze_v = fog_lit(env_haze.rgb, dir);
	lane_at = lane_air_place(dir);
}

void fragment() {
	float up = normalize(dir).y;
	float glow = HORIZON_GLOW * exp(-abs(up) * mix(GLOW_FALLOFF, GLOW_FALLOFF_HIGH, rise));
	ALBEDO = (debug_view & 16) != 0 ? vec3(0.0) : fog_dither(fog_result(lane_air_lit(haze_v, lane_at) * (SKY_HAZE + glow), VERTEX), FRAGCOORD.xy);
}

shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;

// The Henge sky (HengeRig.gd): dark, with a faint neutral glow along the horizon behind the slabs, so they stand as
// black silhouettes against it (owner, 2026-10-29). It takes the haze's colour, not the lights', so the glow stays
// neutral; the bg_<type> uniforms EventDriver sets on every sky are left out on purpose. In a song the glow is
// mist: low heavy banks sliding sideways behind the slabs (vapour.gdshaderinc). BLOCKOUT, untuned.
global uniform vec4 env_haze;
#include "res://game/env/fog_light.gdshaderinc"
#include "res://game/env/vapour.gdshaderinc"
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
// the banks: the noise's repeats round the horizon (-1 to 1 from left to right ahead) and up, near (xy) and deep (zw),
// their drift per second (sideways, the deep ones the other way), and how high they reach (sines of the angle: all of
// them up to x, none from y)
const vec4 BANK_SCALE = vec4(0.38, 1.3, 0.55, 1.9);
const vec4 BANK_DRIFT = vec4(0.004, 0.0, -0.0035, 0.0007);
const vec2 BANK_TOP = vec2(0.06, 0.34);
// how much of them shows: the slabs must stay clean silhouettes on a calm glow
const float BANK_SHARE = 0.7;

varying vec3 haze_v;
// where it is from the lane's way (lane_air_place)
varying vec3 lane_at;
varying vec3 dir;
// where the banks are read, near (xy) and deep (zw): per vertex, the sky's mesh is fine enough
varying vec4 bank_uv;
void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	dir = world - CAMERA_POSITION_WORLD;
	haze_v = fog_lit(env_haze.rgb, dir);
	lane_at = lane_air_place(dir);
	vec2 at = vec2(dir.x / (abs(dir.x) + abs(dir.z)), dir.y / length(dir));
	bank_uv = at.xyxy * BANK_SCALE + TIME * BANK_DRIFT;
}

void fragment() {
	float up = normalize(dir).y;
	float lane = lane_air_lit(vec3(1.0), lane_at).x;
	float glow = HORIZON_GLOW * exp(-abs(up) * mix(GLOW_FALLOFF, GLOW_FALLOFF_HIGH, rise));
	glow *= vapour(bank_uv.xy, bank_uv.zw, BANK_SHARE * (1.0 - smoothstep(BANK_TOP.x, BANK_TOP.y, abs(up))) * lane);
	ALBEDO = (debug_view & 16) != 0 ? vec3(0.0) : fog_dither(fog_result(haze_v * (lane * (SKY_HAZE + glow)), VERTEX), FRAGCOORD.xy);
}

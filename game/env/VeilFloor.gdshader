shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;

// Veil's plain (VeilRig.gd): bare dark ground (light_stage.gdshaderinc) with the two seams the curtains rise from, at
// x +-seam_x, from beside the player to the horizon, in the floor lights' colour, a glow beside them on the ground
// (GLOW_REACH wide), and under each curtain a faint pool of its own colour, growing with the show. Far light melts into
// the air. BLOCKOUT, untuned.
global uniform vec4 env_haze;
#include "res://game/env/fog_light.gdshaderinc"
#include "res://game/env/light_stage.gdshaderinc"

uniform float seam_x = 70.0;
// MOTION SKETCH: the seams glide with their curtains (VeilThread.gdshader's SEAM_IN, SEAM_OUT)
const float SEAM_IN = 16.0;
const float SEAM_OUT = 58.0;
// the seam's width, its glow's reach and strength (m, share), the curtains' pool strength and reach, and the z range the
// curtains stand over (round the player)
const float SEAM_WIDTH = 0.5;
const float GLOW_REACH = 15.0;
const float GLOW = 0.15;
const float POOL = 0.08;
const float POOL_REACH = 40.0;
const vec2 CURTAIN_Z = vec2(-260.0, -60.0);

varying vec3 world;
varying vec3 haze_v;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	haze_v = fog_lit(env_haze.rgb, world - CAMERA_POSITION_WORLD);
}

void fragment() {
	vec3 to_world = world - CAMERA_POSITION_WORLD;
	float d = abs(abs(world.x) - mix(mix(seam_x, SEAM_IN, squeeze), SEAM_OUT, drop));
	float ahead = step(world.z, 0.0);
	vec3 light = floor_color.rgb * (ls_line(d, SEAM_WIDTH) + GLOW * exp(-d / GLOW_REACH)) * ahead;
	float over = smoothstep(CURTAIN_Z.x - 40.0, CURTAIN_Z.x, world.z) * (1.0 - smoothstep(CURTAIN_Z.y, CURTAIN_Z.y + 40.0, world.z));
	vec3 curtain = world.x < 0.0 ? left_color.rgb : right_color.rgb;
	light += curtain * POOL * max(level, drop) * exp(-d / POOL_REACH) * over;
	vec3 color = ls_ground(to_world, haze_v) + ls_hot(light, 0.5) * ls_far_fade(to_world);
	ALBEDO = fog_dither(fog_result(color, VERTEX), FRAGCOORD.xy);
}

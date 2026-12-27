shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;

// Meridian's plain (MeridianRig.gd): bare dark ground (light_stage.gdshaderinc) crossed by light. Fronts: broad bands
// FRONT_DEPTH deep that sweep from FRONT_FAR toward the player at FRONT_SPEED m per `clock` second, FRONTS per side,
// the left lasers' coming in from the left at FRONT_SLANT off straight ahead and the right's mirrored, soft at the
// front and hard at the back, dim and mostly neutral with their colour at the edge; at a drop one full-width front in
// both colours sweeps from the horizon to under the player (`drop`). Seams at +-SEAM_AZIMUTH from the platform with
// PULSE metre pulses running in at PULSE_SPEED (the diagonal lasers'); a pool of the floor lights' POOL_REACH round the
// platform; the track's pure black shadow through all of it. Far light melts into the air. BLOCKOUT, untuned.
global uniform vec4 env_haze;
#include "res://game/env/fog_light.gdshaderinc"
#include "res://game/env/light_stage.gdshaderinc"

const float FRONT_FAR = -900.0;
const float FRONT_NEAR = 40.0;
const float FRONT_DEPTH = 60.0;
const float FRONT_SPEED = 40.0;
const float FRONTS = 5.0;
const float FRONT_SLANT = 0.35;
const float FRONT = 0.6;
const float FRONT_EDGE = 0.6;
const float FRONT_NEUTRAL = 0.5;
const float SEAM_AZIMUTH = 0.44;
const float SEAM_WIDTH = 0.4;
const float PULSE = 8.0;
const float PULSE_SPACING = 150.0;
const float PULSE_SPEED = 150.0;
const float SEAM_DIM = 0.1;
const float POOL_REACH = 40.0;
const float POOL = 0.08;
const float TRACK_SHADOW = 1.2;

varying vec3 world;
varying vec3 haze_v;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	haze_v = fog_lit(env_haze.rgb, world - CAMERA_POSITION_WORLD);
}

// How lit a point `along` metres down a front's path is, its front `at` metres down: rising softly over FRONT_DEPTH
// toward the player, cut hard behind.
float front_profile(float along, float at) {
	float into = at - along;
	return into < 0.0 ? 0.0 : smoothstep(FRONT_DEPTH, 0.0, into) * step(0.0, into);
}

// The fronts of one side (`side` -1 left, 1 right) at this point, coloured `color`.
vec3 fronts(float side, vec3 color) {
	vec2 way = normalize(vec2(-side * FRONT_SLANT, 1.0));
	float along = dot(world.xz, way);
	float span = FRONT_NEAR - FRONT_FAR;
	float lit = 0.0;
	for (float k = 0.0; k < FRONTS; k += 1.0) {
		float at = FRONT_FAR + mod(clock * FRONT_SPEED + k * span / FRONTS, span);
		lit += front_profile(along, at);
	}
	// a dark light group still leaves the front a neutral sweep at the show's level, so the motion never stops
	color += vec3(FRONT_NEUTRAL * max(level, drop));
	float grey = dot(color, vec3(0.333));
	return mix(vec3(grey), color, FRONT_EDGE * lit) * lit * FRONT;
}

void fragment() {
	vec3 to_world = world - CAMERA_POSITION_WORLD;
	vec3 light = fronts(-1.0, left_color.rgb) + fronts(1.0, right_color.rgb);
	float drop_at = mix(FRONT_FAR, FRONT_NEAR, drop);
	light += (left_color.rgb + right_color.rgb) * 0.5 * front_profile(world.z, drop_at) * FRONT * step(0.01, drop) * (1.0 - step(0.99, drop));
	float azimuth = atan(abs(world.x), -world.z);
	float seam = ls_line(abs(azimuth - SEAM_AZIMUTH) * length(world.xz), SEAM_WIDTH) * step(world.z, 0.0);
	float pulse = step(fract((length(world.xz) + clock * PULSE_SPEED) / PULSE_SPACING), PULSE / PULSE_SPACING);
	light += diag_color.rgb * seam * (SEAM_DIM + (1.0 - SEAM_DIM) * pulse);
	light += floor_color.rgb * POOL * exp(-length(world.xz) / POOL_REACH);
	light *= 1.0 - (1.0 - step(TRACK_SHADOW, abs(world.x))) * step(world.z, 0.0);
	vec3 color = ls_ground(to_world, haze_v) + ls_hot(light, 0.4) * ls_far_fade(to_world);
	ALBEDO = fog_dither(fog_result(color, VERTEX), FRAGCOORD.xy);
}

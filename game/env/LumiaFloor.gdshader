shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;

// Lumia's plain (LumiaRig.gd): bare dark ground (light_stage.gdshaderinc) with SEAMS.length() seams on each side,
// SEAM_START out to the horizon, along which lit segments glide away from the player in the square bars' colour (never
// toward them: nothing looms); and two raking bands of light, one from each of the horizon's swinging sky lines
// (hinged at +-hinge.x, hinge.y), in the left and right lasers' colours, swinging SWING radians on `clock` like slow
// pendulums (SWING_SECONDS a swing), faint and low in saturation, with the track's pure black shadow cut out of them.
// BLOCKOUT, untuned.
global uniform vec4 env_haze;
#include "res://game/env/fog_light.gdshaderinc"
#include "res://game/env/light_stage.gdshaderinc"

uniform vec2 hinge = vec2(160.0, -419.0);
// the seams' distances to each side, width and start; the gliding segments' length, spacing and speed (m per clock second)
const vec3 SEAMS = vec3(14.0, 22.0, 32.0);
const float SEAM_WIDTH = 0.3;
const float SEAM_START = -20.0;
const float SEGMENT = 30.0;
const float SEGMENT_SPACING = 120.0;
const float GLIDE_SPEED = 40.0;
const float SEAM_DIM = 0.15;
// the raking bands: swing (radians), seconds per swing, half width (m), strength, and the track's shadow half width
const float SWING = 0.35;
const float SWING_SECONDS = 6.0;
const float BAND_HALF = 25.0;
const float BAND = 0.06;
const float TRACK_SHADOW = 1.6;

varying vec3 world;
varying vec3 haze_v;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	haze_v = fog_lit(env_haze.rgb, world - CAMERA_POSITION_WORLD);
}

// The raking band of the sky line hinged at `at`, swung by `swing` radians off the line from its hinge to the player.
float rake(vec2 at, float swing) {
	vec2 way = normalize(vec2(0.0, 1.0) - at);
	way = vec2(way.x * cos(swing) - way.y * sin(swing), way.x * sin(swing) + way.y * cos(swing));
	vec2 p = world.xz - at;
	float off = abs(p.x * way.y - p.y * way.x);
	return exp(-off * off / (BAND_HALF * BAND_HALF)) * step(0.0, dot(p, way));
}

void fragment() {
	vec3 to_world = world - CAMERA_POSITION_WORLD;
	float x = abs(world.x);
	float seam = ls_line(abs(x - SEAMS.x), SEAM_WIDTH) + ls_line(abs(x - SEAMS.y), SEAM_WIDTH) + ls_line(abs(x - SEAMS.z), SEAM_WIDTH);
	float glide = step(fract((-world.z - clock * GLIDE_SPEED) / SEGMENT_SPACING), SEGMENT / SEGMENT_SPACING);
	seam *= step(world.z, SEAM_START) * (SEAM_DIM + (1.0 - SEAM_DIM) * glide);
	vec3 light = bar_color.rgb * seam;
	float swing = SWING * sin(clock * PI / SWING_SECONDS);
	vec3 rakes = left_color.rgb * rake(vec2(-hinge.x, hinge.y), -swing) + right_color.rgb * rake(vec2(hinge.x, hinge.y), swing);
	// the track's shadow: under the track, ahead of the platform
	rakes *= 1.0 - (1.0 - step(TRACK_SHADOW, x)) * step(world.z, 0.0);
	float grey = dot(rakes, vec3(0.333));
	light += mix(vec3(grey), rakes, 0.5) * BAND;
	vec3 color = ls_ground(to_world, haze_v) + ls_hot(light, 0.5) * ls_far_fade(to_world);
	ALBEDO = fog_dither(fog_result(color, VERTEX), FRAGCOORD.xy);
}

shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;

// The Neon Grid floor: glowing lines on a dark plain, lit by the air colour (env_haze) so they follow the
// map's lights. The grid stands still on purpose: a floor sliding past at the edge of view makes a standing
// player feel they are moving (vection), which goes with VR sickness (Keshavarz, Riecke, Hettinger & Campos
// 2015, doi:10.3389/fpsyg.2015.00472). Lines never get thinner than MIN_LINE_PIXELS and dim instead (as
// NeonRibbon.gdshader does), and the floor fades into the horizon haze far away. The lines themselves fade out
// between LINE_FADE_START and LINE_FADE_END: a repeating pattern that fills the view lets the eyes lock onto
// it at the wrong depth (Apple visionOS HIG, Eyes), so the grid stays only around the player. All values untuned.
// Terrain (owner, 2026-10-27: the ground far from the track rises and falls): flat in a valley along the track
// (VALLEY_HALF either side, so the sun ahead stays clear), rising over VALLEY_RISE to rolling hills HILL_HEIGHT tall,
// mirrored left and right, easing back to flat toward the floor's edge (EDGE_FLAT); flat again round each spot in
// flat_spots (xz, radius: the arches' footings, set by EventDriver from NeonGridRig.ground_spots). Raised per vertex
// (the plane is subdivided), and the hills darken with height (HILL_SHADE), so they read as dark shapes against the
// glowing horizon past where the floor fades into the haze. In a song that haze lies over the plain in flat, slow layers,
// as ground haze does at sunset (vapour.gdshaderinc): the hills show through its gaps.
global uniform vec4 env_haze;
#include "res://game/env/fog_light.gdshaderinc"
#include "res://game/env/vapour.gdshaderinc"
#include "res://game/env/height_fog.gdshaderinc"
#include "res://game/env/player_light.gdshaderinc"
// metres between lines
const float SPACING = 2.0;
const float LINE_WIDTH = 0.04;
const float MIN_LINE_PIXELS = 1.0;
// 2.5 lit the whole floor's lines brighter than the stage (owner, 2026-10-25: too bright)
const float LINE_GAIN = 1.2;
// how bright a cut's wave runs along the lines (player_light.gdshaderinc)
const float CUT_WAVE_GAIN = 2.0;
// the floor lines are a big area, so they stay part grey (AGENTS.md "Light", rule 3); the ground between them near black,
// so the colour lives in the lines and a hue change doesn't repaint the whole plain (stage review, 2026-12-24). Untuned.
const float LINE_DESATURATE = 0.25;
const float GROUND_SHADE = 0.12;
const float FADE_DISTANCE = 60.0;
// metres from the player where the lines start fading, and where they are gone
const float LINE_FADE_START = 8.0;
const float LINE_FADE_END = 25.0;
// a band of light coming down the still grid from the sun toward the player on a song's second drop on (EventDriver._encore):
// how many metres ahead it is and how strong (0 to 1); half its depth in metres, how much brighter its lines burn. The
// lines it lights show past LINE_FADE_END. Untuned.
uniform vec2 grid_run = vec2(0.0);
const float RUN_DEPTH = 9.0;
const float RUN_GAIN = 5.0;
// the skies' haze at the horizon (SKY_HAZE + 1 in both), so the floor meets the sky without a seam
const float HORIZON_HAZE = 1.25;
// the ground haze's layers: the noise's repeats round the horizon (-1 to 1 from left to right ahead) and up or down from
// it (the sine of the angle), near (xy) and deep (zw), and their drift per second (sideways, apart)
const vec4 LAYER_SCALE = vec4(0.5, 3.2, 0.8, 5.0);
const vec4 LAYER_DRIFT = vec4(0.004, 0.0, -0.003, 0.0012);
const float LAYER_SHARE = 0.65;
const float HILL_HEIGHT = 60.0;
const float VALLEY_HALF = 120.0;
const float VALLEY_RISE = 160.0;
const vec2 EDGE_FLAT = vec2(700.0, 900.0);
// the hills' rolls: wave numbers (per metre) across and along, and their shares of the height
const vec4 HILL_WAVES = vec4(0.011, 0.004, 0.006, 0.013);
const float HILL_SHADE = 0.7;
// how far past a flat spot's radius the ground takes to rise again (times the radius)
const float SPOT_RISE = 1.5;
uniform vec3 flat_spots[8];

varying vec3 world;
// the terrain's height here, of HILL_HEIGHT
varying float hill;
// worked out per vertex (the plane is subdivided for it), since it changes slowly across the plane
varying float fade;
// the floor sits in the densest part of the height fog
varying float ground_fog;

// The terrain's height at a point on the plain, 0..1 of HILL_HEIGHT.
float terrain(vec2 p) {
	float side = abs(p.x);
	float rise = smoothstep(VALLEY_HALF, VALLEY_HALF + VALLEY_RISE, side);
	rise *= 1.0 - smoothstep(EDGE_FLAT.x, EDGE_FLAT.y, max(side, abs(p.y)));
	for (int i = 0; i < 8; i++) {
		// unused spots have no radius
		if (flat_spots[i].z > 0.0) {
			rise *= smoothstep(flat_spots[i].z, flat_spots[i].z * (1.0 + SPOT_RISE), distance(p, flat_spots[i].xy));
		}
	}
	float rolls = 0.55 + 0.25 * sin(side * HILL_WAVES.x + p.y * HILL_WAVES.y) + 0.2 * sin(p.y * HILL_WAVES.w - side * HILL_WAVES.z);
	return rise * rolls;
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	hill = terrain(world.xz);
	VERTEX.y += hill * HILL_HEIGHT;
	world.y += hill * HILL_HEIGHT;
	fade = exp(-length(world.xz - CAMERA_POSITION_WORLD.xz) / FADE_DISTANCE);
	ground_fog = height_fog(world, CAMERA_POSITION_WORLD);
}

void fragment() {
	// the haze lit from the stage's key light, seen this way (fog_light.gdshaderinc)
	vec3 from_eye = (INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz;
	float lane = lane_air_lit(vec3(1.0), lane_air_place(from_eye)).x;
	vec3 haze = fog_lit(env_haze.rgb, from_eye) * lane;
	// metres to the nearest line along each axis
	mediump vec2 to_line = abs(fract(world.xz / SPACING + 0.5) - 0.5) * SPACING;
	vec2 px = fwidth(world.xz);
	vec2 half_width = max(vec2(LINE_WIDTH * 0.5), px * MIN_LINE_PIXELS * 0.5);
	vec2 lines = (1.0 - smoothstep(half_width - px, half_width + px, to_line)) * (LINE_WIDTH * 0.5 / half_width);
	float line = max(lines.x, lines.y);
	float away = length(world.xz - CAMERA_POSITION_WORLD.xz);
	float run = 0.0;
	// a uniform branch: free while nothing runs
	if (grid_run.y > 0.0) {
		float from_run = (away - grid_run.x) / RUN_DEPTH;
		run = grid_run.y * exp(-from_run * from_run);
	}
	line *= mix(1.0 - smoothstep(LINE_FADE_START, LINE_FADE_END, away), 1.0, run);
	vec3 line_col = mix(haze, vec3(max(env_haze.r, max(env_haze.g, env_haze.b))), LINE_DESATURATE);
	vec3 near = mix(haze * GROUND_SHADE, line_col * (LINE_GAIN * (1.0 + RUN_GAIN * run)) + cut_wave_light(world) * CUT_WAVE_GAIN, line);
	vec3 d = normalize(from_eye);
	vec2 at = vec2(d.x / (abs(d.x) + abs(d.z)), d.y);
	float layers = vapour(at * LAYER_SCALE.xy + TIME * LAYER_DRIFT.xy, at * LAYER_SCALE.zw + TIME * LAYER_DRIFT.zw,
			LAYER_SHARE * (1.0 - fade) * lane);
	ALBEDO = mix(haze * (HORIZON_HAZE * layers), near, fade) * (1.0 - HILL_SHADE * hill);
	ALBEDO = mix(ALBEDO, haze * HEIGHT_FOG_GLOW, ground_fog);
	ALBEDO = fog_dither(fog_result(ALBEDO, VERTEX), FRAGCOORD.xy);
}

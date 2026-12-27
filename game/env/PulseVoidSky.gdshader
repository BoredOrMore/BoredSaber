shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;

// The Pulse Void sky: dark empty space with a soft glow far down the track, worked out from the view direction.
// Its lights take the same uniforms as the Classic sky (bg_<type>_tint, bg_<type>_intensity), so EventDriver drives
// both alike, and with every light off only the haze is left. Light types: 0 back lasers -> a wide halo around the
// track end, 1 ring lights -> a faint band around the player, 2/3 left/right lasers -> glow on that side,
// 4 centre lights -> a low glow along the horizon either side of the track end. The two behind the notes, halo and
// core, come eased (core_light, halo_light: EventDriver), since so large a light must never flash. In a song they thin out where the lane
// runs, so notes stand out from it. In a song the glow along the horizon breaks into long thin streaks that stream out
// from the lane's end past the player, like the signal's own wind (vapour.gdshaderinc). All values untuned.
global uniform vec4 env_haze;
#include "res://game/env/fog_light.gdshaderinc"
#include "res://game/env/vapour.gdshaderinc"
// DebugView.SKY draws the sky plain black
global uniform int debug_view;
// how much of the sky's own light shows: held back and dark before a drop (EventDriver.HOLD_LEVEL)
uniform float hold = 1.0;
uniform lowp vec4 bg_1_tint;
uniform lowp vec4 bg_2_tint;
uniform lowp vec4 bg_3_tint;
uniform lowp vec4 core_light = vec4(0.0);
uniform lowp vec4 halo_light = vec4(0.0);
uniform lowp float bg_1_intensity = 0.0;
uniform lowp float bg_2_intensity = 0.0;
uniform lowp float bg_3_intensity = 0.0;

// less haze than the other skies: this one is meant to feel empty
const float SKY_HAZE = 0.03;
const vec3 TRACK_DIR = vec3(0.0, 0.0, -1.0);
const float CORE_WIDTH = 0.35;
const float CORE_STRENGTH = 0.7;
const float CORE_FLATNESS = 9.0;
const float HALO_WIDTH = 0.5;
const float HALO_STRENGTH = 0.12;
const float BAND_SHARPNESS = 8.0;
const float BAND_STRENGTH = 0.15;
const float SIDE_STRENGTH = 0.08;
// how far from the lane's end the halo and the core reach most of their light (a tangent, 27 degrees): they thin out toward it
// without an edge, never darker than the sky beside them, so it doesn't read as a dark disc (owner, 2026-12-23: no dark
// sheet behind the notes)
const float LANE_CLEAR = 0.5;

// the streaks: the noise's repeats round the horizon (from ahead, 0, to behind, 2) and up, near (xy) and deep (zw), their
// drift per second (outward), and how high they reach (sines of the angle: all of them up to x, none from y)
const vec4 STREAK_SCALE = vec4(0.7, 5.5, 1.1, 8.0);
const vec4 STREAK_DRIFT = vec4(-0.007, 0.002, -0.012, -0.003);
const vec2 STREAK_TOP = vec2(0.1, 0.4);

varying vec3 dir;

// the haze lit from the key light, per vertex: the sky and the cloud sea are fine enough meshes that it looks the same
// as per pixel, for less work (fog benchmark, 2026-10-25)
varying vec3 haze_v;
// where it is from the lane's way (lane_air_place)
varying vec3 lane_at;
// where the streaks are read, near (xy) and deep (zw)
varying vec4 streak_uv;
void vertex() {
	vec3 from_eye = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - CAMERA_POSITION_WORLD;
	haze_v = fog_lit(env_haze.rgb, from_eye);
	lane_at = lane_air_place(from_eye);
	dir = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - NODE_POSITION_WORLD;
	vec2 at = vec2(1.0 + dir.z / (abs(dir.x) + abs(dir.z)), dir.y / length(dir));
	streak_uv = at.xyxy * STREAK_SCALE + TIME * STREAK_DRIFT;
}

void fragment() {
	// the haze lit from the stage's key light, seen this way (fog_light.gdshaderinc)
	float lane = lane_air_lit(vec3(1.0), lane_at).x;
	vec3 haze = haze_v * lane;
	if ((debug_view & 16) != 0) {
		ALBEDO = vec3(0.0);
	} else {
		vec3 d = normalize(dir);
		// 0 looking straight down the track, 2 looking straight back
		float off_axis = 1.0 - dot(d, TRACK_DIR);
		float streaks = vapour(streak_uv.xy, streak_uv.zw, (1.0 - smoothstep(STREAK_TOP.x, STREAK_TOP.y, abs(d.y))) * lane);
		vec3 sky = haze * (SKY_HAZE + exp(-off_axis / HALO_WIDTH) * 0.15);
		float clear = 1.0;
		if (lane_at.z > 0.0) {
			vec2 off_lane = lane_at.xy / lane_at.z * LANE_AIR_REACH / LANE_CLEAR;
			clear -= lane_air.z * exp(-dot(off_lane, off_lane));
		}
		sky += (clear * streaks) * core_light.rgb * CORE_STRENGTH * exp(-off_axis / CORE_WIDTH - abs(d.y) * CORE_FLATNESS);
		sky += clear * halo_light.rgb * HALO_STRENGTH * exp(-off_axis / HALO_WIDTH);
		sky += bg_1_tint.rgb * bg_1_intensity * hold * BAND_STRENGTH * exp(-abs(d.y) * BAND_SHARPNESS);
		float side_fade = exp(-off_axis) * SIDE_STRENGTH * hold;
		sky += bg_2_tint.rgb * bg_2_intensity * smoothstep(0.2, 1.0, -d.x) * side_fade;
		sky += bg_3_tint.rgb * bg_3_intensity * smoothstep(0.2, 1.0, d.x) * side_fade;
		ALBEDO = sky;
		ALBEDO = fog_dither(fog_result(ALBEDO, VERTEX), FRAGCOORD.xy);
	}
}

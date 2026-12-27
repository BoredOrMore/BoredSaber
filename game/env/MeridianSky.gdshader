shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;

// Meridian's sky (MeridianRig.gd): near black with a faint grey glow up from the horizon, the horizon a thin line in
// the square bars' colour (white-hot core, its colour in a glow GLOW_HALF high), and two meridians at +-MERIDIAN_AZIMUTH
// that light from the horizon up over the player as the drop comes in (`drop`), in the diagonal lasers' colour. Its
// light colours come from EventDriver._update_light_stage, not the bg_<type> uniforms. BLOCKOUT, untuned.
global uniform vec4 env_haze;
#include "res://game/env/fog_light.gdshaderinc"
#include "res://game/env/light_stage.gdshaderinc"
// DebugView.SKY draws the sky plain black
global uniform int debug_view;

const float AIR_GLOW = 0.08;
const float AIR_FALLOFF = 3.0;
const float SKY_HAZE = 0.04;
// the horizon line's half height and its glow's (radians), strengths; the meridians' azimuth, half width (radians) and
// strength
const float LINE_HALF = 0.0025;
const float LINE = 1.0;
const float GLOW_HALF = 0.03;
const float GLOW = 0.3;
const float MERIDIAN_AZIMUTH = 0.61;
const float MERIDIAN_HALF = 0.003;
const float MERIDIAN = 0.7;

varying vec3 haze_v;
varying vec3 dir;
void vertex() {
	dir = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - CAMERA_POSITION_WORLD;
	haze_v = fog_lit(env_haze.rgb, dir);
}

void fragment() {
	vec3 d = normalize(dir);
	float elevation = asin(clamp(d.y, -1.0, 1.0));
	float ahead = clamp(-d.z * 0.5 + 0.5, 0.0, 1.0);
	vec3 light = bar_color.rgb * (ls_line(abs(elevation), LINE_HALF * 2.0) * LINE + GLOW * exp(-abs(elevation) / GLOW_HALF)) * ahead;
	// a meridian: the great circle through the zenith at that azimuth (left or right of ahead), lit up to `drop` of the way
	// from the horizon to the zenith
	float azimuth = atan(d.x, -d.z);
	float off = min(abs(azimuth - MERIDIAN_AZIMUTH), abs(azimuth + MERIDIAN_AZIMUTH)) * cos(elevation);
	float lit = elevation > 0.0 ? 1.0 - smoothstep(drop * 1.57 - 0.05, drop * 1.57, elevation) : 0.0;
	light += diag_color.rgb * MERIDIAN * ls_line(off, MERIDIAN_HALF * 2.0) * lit;
	vec3 sky = vec3(AIR_GLOW * exp(-abs(d.y) * AIR_FALLOFF)) + haze_v * SKY_HAZE + ls_hot(light, 0.6);
	ALBEDO = (debug_view & 16) != 0 ? vec3(0.0) : fog_dither(fog_result(sky, VERTEX), FRAGCOORD.xy);
}

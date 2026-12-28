shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;

// Lumia's sky (LumiaRig.gd): near black with a faint grey glow up from the horizon, the horizon itself a thin line of
// light in the floor lights' colour (white-hot core, its colour in the glow), and a dawn band over it in the same
// colour that swells from BAND_LOW to BAND_HIGH with the show (`level`, the drop all the way) and breathes slowly on
// `clock` while lit (BREATH_SECONDS a cycle, far from 0.2 Hz). Its light colours come from
// EventDriver._update_light_stage, not the bg_<type> uniforms. BLOCKOUT, untuned.
global uniform vec4 env_haze;
#include "res://game/env/fog_light.gdshaderinc"
#include "res://game/env/light_stage.gdshaderinc"
// DebugView.SKY draws the sky plain black
global uniform int debug_view;

const float AIR_GLOW = 0.08;
const float AIR_FALLOFF = 3.0;
const float SKY_HAZE = 0.04;
// the horizon line's height (radians of elevation, its half width) and strength; the band's heights (its fall-off
// height in radians at rest and full), strength, lean to straight ahead and breath
const float LINE_HALF = 0.002;
const float LINE = 1.0;
const float BAND_LOW = 0.02;
const float BAND_HIGH = 0.12;
const float BAND = 0.35;
const float BAND_AHEAD = 1.5;
const float BREATH_SECONDS = 14.0;
const float BREATH = 0.25;

varying vec3 haze_v;
varying vec3 dir;
void vertex() {
	dir = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - CAMERA_POSITION_WORLD;
	haze_v = fog_lit(env_haze.rgb, dir);
}

void fragment() {
	vec3 d = normalize(dir);
	float elevation = asin(clamp(d.y, -1.0, 1.0));
	float ahead = pow(clamp(-d.z * 0.5 + 0.5, 0.0, 1.0), BAND_AHEAD);
	float line = ls_line(abs(elevation), LINE_HALF * 2.0) * LINE;
	float height = mix(BAND_LOW, BAND_HIGH, max(level, drop)) * (1.0 + BREATH * sin(clock * TAU / BREATH_SECONDS));
	float band = elevation > 0.0 ? BAND * exp(-elevation / height) : 0.0;
	vec3 light = ls_hot(floor_color.rgb * (line + band * ahead), 0.6);
	vec3 sky = vec3(AIR_GLOW * exp(-abs(d.y) * AIR_FALLOFF)) + haze_v * SKY_HAZE + light;
	ALBEDO = (debug_view & 16) != 0 ? vec3(0.0) : fog_dither(fog_result(sky, VERTEX), FRAGCOORD.xy);
}

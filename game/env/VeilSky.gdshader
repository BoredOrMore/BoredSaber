shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;

// Veil's sky (VeilRig.gd): near black, a faint grey glow up from the horizon all round (so the plain's edge reads with
// the lights off), and a band low on the horizon ahead in the square bars' colour, holding each section's far key, dimmed
// straight ahead so the notes stand out against black. Its
// light colours come from EventDriver._update_light_stage, not the bg_<type> uniforms. BLOCKOUT, untuned.
global uniform vec4 env_haze;
#include "res://game/env/fog_light.gdshaderinc"
#include "res://game/env/light_stage.gdshaderinc"
// DebugView.SKY draws the sky plain black
global uniform int debug_view;

// the grey glow's peak and fall-off upward; the band's strength, fall-off upward and lean to straight ahead; the share
// of the band left straight ahead, where the notes come from, back to full between NOTCH_INNER and NOTCH_OUTER
// (degrees to the side; EF review 2026-12-27: the band behind the notes measured 0.30 luminance, notes need < 0.08)
const float AIR_GLOW = 0.08;
const float AIR_FALLOFF = 3.0;
const float BAND = 0.9;
const float BAND_FALLOFF = 25.0;
const float BAND_AHEAD = 2.0;
const float SKY_HAZE = 0.04;
const float NOTCH = 0.25;
const float NOTCH_INNER = 15.0;
const float NOTCH_OUTER = 25.0;

varying vec3 haze_v;
varying vec3 dir;
void vertex() {
	dir = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - CAMERA_POSITION_WORLD;
	haze_v = fog_lit(env_haze.rgb, dir);
}

void fragment() {
	vec3 d = normalize(dir);
	float ahead = pow(clamp(-d.z, 0.0, 1.0), BAND_AHEAD);
	float aside = degrees(atan(abs(d.x), -d.z));
	ahead *= mix(NOTCH, 1.0, smoothstep(NOTCH_INNER, NOTCH_OUTER, aside));
	vec3 band = ls_hot(bar_color.rgb * BAND * exp(-abs(d.y) * BAND_FALLOFF) * ahead, 0.5);
	vec3 sky = vec3(AIR_GLOW * exp(-abs(d.y) * AIR_FALLOFF)) + haze_v * SKY_HAZE + band;
	ALBEDO = (debug_view & 16) != 0 ? vec3(0.0) : fog_dither(fog_result(sky, VERTEX), FRAGCOORD.xy);
}

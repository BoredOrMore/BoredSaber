shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;

// Night City's shop and hotel signs (NightCityRig): dark boxes with lit letters, tubes and pictures on their faces. They
// carry the square bars' light group: its colour (light_color, black when off) set each frame by EventDriver. One
// MultiMesh of quads, one draw call; a face is a distance field in one small picture (tools/bake_city_signs.py), its
// place there in the instance's custom data (x, y, width, height). Layers:
//   1. panel: a dark face, so the letters read against it and the sign is a thing on the wall, not a hole
//   2. letters switched off: a little lighter than the panel, so a sign still says what it is in the dark
//   3. letters lit: a white-hot middle going to the group's colour at the edge (Light rule 2)
//   4. their light on the panel round them (strip_glow.gdshaderinc)
//   5. distance: the haze over far signs; edges as soft as a pixel, so small letters don't sparkle
// All values untuned; kept under the notes in the brightness order (Light rule 1).
uniform vec4 light_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform sampler2D faces : filter_linear, repeat_disable;
global uniform vec4 env_haze;
#include "res://game/env/strip_glow.gdshaderinc"
const vec3 PANEL = vec3(0.012, 0.012, 0.02);
const vec3 OFF = vec3(0.05);
// metres from the picture's black to a letter's edge (tools/bake_city_signs.py RANGE)
const float RANGE = 0.3;
// pixels a metre in the picture (its SCALE)
const float SCALE = 48.0;
// how far in from a letter's edge it is all white, and how far its bright light carries on the panel, in metres
const float CORE_IN = 0.07;
const float REACH = 0.07;
const float GAIN = 0.85;
// the haze over far signs, per metre
const float FOG_DENSITY = 0.002;

varying vec2 at;
varying float fog;

void vertex() {
	at = INSTANCE_CUSTOM.xy + UV * INSTANCE_CUSTOM.zw;
	float dist = length((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - CAMERA_POSITION_WORLD);
	fog = 1.0 - exp(-FOG_DENSITY * dist);
}

void fragment() {
	// metres in from the nearest letter's edge, below 0 outside
	float d = (texture(faces, at).r * 2.0 - 1.0) * RANGE;
	// metres a screen pixel covers, from the place in the picture: the distance's own change is too rough at its corners
	vec2 step_size = fwidth(at) * vec2(textureSize(faces, 0)) / SCALE;
	float px = max(max(step_size.x, step_size.y), 1e-4);
	float letter = clamp(d / px + 0.5, 0.0, 1.0);
	float core = smoothstep(0.0, max(CORE_IN, px), d);
	float peak = max(light_color.r, max(light_color.g, light_color.b));
	vec3 lit = mix(light_color.rgb, vec3(peak), STRIP_WHITE * core);
	vec3 color = mix(PANEL + strip_glow(light_color.rgb, -d, REACH) * GAIN, OFF + lit * GAIN, letter);
	ALBEDO = mix(color, env_haze.rgb, fog);
}

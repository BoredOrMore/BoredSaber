shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;

// Datum's plain and the player's terrace (DatumRig.gd): dark ground with a neutral BASE, taking more of the haze toward
// the horizon (the slot's light on the far ground, growing out to GLOW_DISTANCE), strongest straight ahead. Neutral: it
// takes the haze's colour, not the lights'. No light pools from the beams yet. BLOCKOUT, untuned.
global uniform vec4 env_haze;
#include "res://game/env/fog_light.gdshaderinc"

// a neutral grey the ground keeps, the haze's share at GLOW_DISTANCE and how much it leans to straight ahead
const float BASE = 0.03;
const float GLOW = 0.3;
const float GLOW_DISTANCE = 900.0;
const float GLOW_AHEAD = 2.0;

varying vec3 haze_v;
varying vec3 to_world;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	to_world = world - CAMERA_POSITION_WORLD;
	haze_v = fog_lit(env_haze.rgb, to_world);
}

void fragment() {
	float far = clamp(length(to_world.xz) / GLOW_DISTANCE, 0.0, 1.0);
	float ahead = pow(clamp(-normalize(to_world.xz).y * 0.5 + 0.5, 0.0, 1.0), GLOW_AHEAD);
	vec3 color = vec3(BASE) + haze_v * GLOW * far * far * ahead;
	ALBEDO = fog_dither(fog_result(color, VERTEX), FRAGCOORD.xy);
}

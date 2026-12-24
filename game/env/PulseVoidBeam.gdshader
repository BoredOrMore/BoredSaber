shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, fog_disabled;

// Pulse Void's drop beam (PulseVoid.drop_beam): light standing over the station past the lane's end, white-hot along its
// middle (strip_glow.gdshaderinc), added to the sky, so with no light it is not there instead of a dark pole. The notes come
// from right under it, so it fades in with height. Untuned.
#include "res://game/env/strip_glow.gdshaderinc"
uniform vec4 light_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
// how high over the player's eyes it starts to show and is all there (tangents of 8 and 25 degrees)
const vec2 FADE_IN = vec2(0.14, 0.47);

varying float across;
varying float rise;

void vertex() {
	vec3 n = step(0.5, abs(NORMAL));
	across = (n.x > 0.5 ? VERTEX.z : VERTEX.x) * 2.0;
	vec3 from_eye = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - CAMERA_POSITION_WORLD;
	rise = from_eye.y / length(from_eye.xz);
}

void fragment() {
	ALBEDO = strip_light(light_color.rgb, across) * smoothstep(FADE_IN.x, FADE_IN.y, rise);
}

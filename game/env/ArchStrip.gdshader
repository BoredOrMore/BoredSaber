shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;

// Neon Grid's arch strips (NeonGridRig): light strips along the arches' inner edges, in the square bars' light group.
// Each segment knows its height on its arch (INSTANCE_CUSTOM.x, 0 at the footings, 1 at the top) and its turn on the drop
// (.y, above 0 to 1; 0 never): it is lit once the show has built up to its height (level) or the drop's run has got to it
// (drop, 0 to 1). `run`: a band of full light at that turn (x), the rest dimmer, by y. Lit, it burns
// white-hot along its middle with its colour at its sides (strip_glow.gdshaderinc); unlit, it is a dark line on the arch.
// Untuned.
#include "res://game/env/strip_glow.gdshaderinc"
uniform vec4 light_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float level = 0.0;
uniform float drop = 0.0;
uniform vec2 run = vec2(0.0);
// what the strips off the band keep, and how wide it is
const float RUN_REST = 0.6;
const float RUN_WIDTH = 0.18;
const vec3 UNLIT = vec3(0.01);

// how far the strips by the lane's end are dimmed (INSTANCE_CUSTOM.z, 0 to 1): what they keep there
const float LANE_REST = 0.3;

varying float lit;
varying float across;

void vertex() {
	lit = max(step(INSTANCE_CUSTOM.x, level), step(0.001, INSTANCE_CUSTOM.y) * step(INSTANCE_CUSTOM.y, drop));
	lit *= mix(1.0, LANE_REST, INSTANCE_CUSTOM.z);
	float off_run = (INSTANCE_CUSTOM.y - run.x) / RUN_WIDTH;
	lit *= mix(1.0, mix(RUN_REST, 1.0, exp(-off_run * off_run)), run.y);
	// across the strip: of the box face's two sides, the shorter. The faces of its thickness are all colour: a white line
	// that thin broke into dots far out
	vec3 size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	float longest = max(size.x, max(size.y, size.z));
	vec3 n = step(0.5, abs(NORMAL));
	vec3 face = size + n * longest * 2.0;
	float shorter = min(face.x, min(face.y, face.z));
	float thickness = min(size.x, min(size.y, size.z));
	float strip_width = size.x + size.y + size.z - longest - thickness;
	vec3 at = VERTEX * 2.0 * step(face, vec3(shorter * 1.0001)) * (1.0 - n);
	across = shorter < strip_width * 0.75 ? 1.0 : at.x + at.y + at.z;
}

void fragment() {
	ALBEDO = mix(UNLIT, strip_light(light_color.rgb, across), lit);
}

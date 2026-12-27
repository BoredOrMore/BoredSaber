shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;

// Monolith's hills (MonolithRig._hill_ring): dark rings in a share `tone` of the haze's colour (MonolithRig.HILL_TONE,
// more for farther rings), darker toward the foot so they stand behind the clouds instead of reading as a grey sheet beside
// the red sky (stage review, 2026-12-24), sinking into the cloud sea below its surface (monolith_cloud_sea.gdshaderinc). Untuned.
global uniform vec4 env_haze;
#include "res://game/env/fog_light.gdshaderinc"
#include "res://game/env/monolith_cloud_sea.gdshaderinc"

uniform float tone = 0.004;
// a touch of grey so the rings stay apart in the dark, and the height the foot's dark ends at above the sea (metres)
const float GREY = 0.0015;
const float FOOT_TOP = 160.0;
const float FOOT_LEFT = 0.35;
varying vec3 world_position;
void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	ALBEDO = mcloud_output(under_cloud((env_haze.rgb * tone + vec3(GREY)) * mix(FOOT_LEFT, 1.0, smoothstep(0.0, FOOT_TOP, world_position.y)), env_haze.rgb, world_position, world_position - CAMERA_POSITION_WORLD));
}

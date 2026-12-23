shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;

// Monolith's cloud sea (MonolithCloudSea.gd): one continuous sheet of cloud heads round the player, lit from the
// side by a baked light (vertex colour, tools/bake_cloud_sea.py) in the air's colour, near black in its shadows, in
// soft flat tones with a light outline round each head, paler toward the haze with distance
// (monolith_cloud_sea.gdshaderinc). Untuned.
global uniform vec4 env_haze;
#include "res://game/env/monolith_cloud_sea.gdshaderinc"
#include "res://game/env/portal_mask.gdshaderinc"
// the whole body's brightness, 1 in Monolith; a stage that wants darker clouds lowers it (MonolithCloudSea.brightness)
uniform float brightness = 1.0;

varying vec3 world_position;
varying vec3 shade;
varying vec3 lit;
varying float light;
varying float facing;
void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// the tones per vertex: the sheet is fine enough, and the sea fills a third of the view
	float far = mcloud_far(world_position);
	shade = mcloud_output(mcloud_tone(env_haze.rgb, 0.0, far) * brightness);
	lit = mcloud_output(mcloud_tone(env_haze.rgb, 1.0, far) * brightness);
	light = COLOR.r;
	facing = dot(normalize(MODEL_NORMAL_MATRIX * NORMAL), normalize(CAMERA_POSITION_WORLD - world_position));
}

void fragment() {
	if (!portal_mask_through_any(CAMERA_POSITION_WORLD, world_position)) {
		discard;
	}
	ALBEDO = mix(shade, lit, mcloud_bands(light) + mcloud_rim(facing));
}

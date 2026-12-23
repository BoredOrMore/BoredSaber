shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled, depth_draw_never;

// The cloud sea below the mixed-reality world (MRSpace.gd), Monolith's sea (MonolithCloudSea.gdshader) seen only
// through the portals. It writes no depth, so it draws among the see-through things, first of them (MRSpace sets its
// render priority).
global uniform vec4 env_haze;
#include "res://game/env/monolith_cloud_sea.gdshaderinc"
#include "res://game/env/portal_mask.gdshaderinc"
// the whole body's brightness (MonolithCloudSea.brightness)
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
	// only through the holes, tested first so the room's outside costs little (a stencil cost more: MRSpaceSky.gdshader)
	if (!portal_mask_through_any(CAMERA_POSITION_WORLD, world_position)) {
		discard;
	}
	ALBEDO = mix(shade, lit, mcloud_bands(light) + mcloud_rim(facing));
}

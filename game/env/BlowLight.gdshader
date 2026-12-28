shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// The light of a hammer's blow in Metal Factory (MetalFactoryRig._add_blow_lights): a soft patch over the seam where the
// hammer meets the anvil and one on the floor round it, flat meshes whose UV runs -1 to 1 across the patch. Each instance's light is its custom
// data, set by MetalFactoryRig.slam; black draws nothing.
#include "res://game/env/fog_light.gdshaderinc"

varying vec3 light;

void vertex() {
	light = INSTANCE_CUSTOM.rgb;
	if (max(light.r, max(light.g, light.b)) <= 0.0) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	float off = min(length(UV), 1.0);
	float soft = 1.0 - off * off;
	ALBEDO = max(fog_dither(light * (soft * soft), FRAGCOORD.xy), 0.0);
	ALPHA = 0.0;
}

shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, shadows_disabled, fog_disabled;

// Classic's floor patches (ClassicRig._add_floor_patches): soft shades where things stand on the floor and soft pools of
// light at the ribs' feet, flat round patches just over it. INSTANCE_CUSTOM: x how dark a shade is, y how lit a pool.
#include "res://game/env/fog_light.gdshaderinc"
// the pools' light (the rooms', ClassicRig.set_room_light)
uniform vec4 light_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
const float SHADE = 0.75;
const float POOL_LIGHT = 0.16;

varying vec2 kind;

void vertex() {
	kind = INSTANCE_CUSTOM.xy;
}

void fragment() {
	float off = min(length(UV * 2.0 - 1.0), 1.0);
	float soft = 1.0 - off * off;
	soft *= soft;
	ALBEDO = max(fog_dither(light_color.rgb * (kind.y * soft * POOL_LIGHT), FRAGCOORD.xy), 0.0);
	ALPHA = kind.x * soft * SHADE;
}

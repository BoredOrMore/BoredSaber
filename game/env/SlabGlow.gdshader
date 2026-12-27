shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_back, shadows_disabled, fog_disabled;

// The air glowing round Monolith's lit outline (MonolithRig._add_glow; owner, 2026-12-25): a band beside each of the slab's
// upright edges, UV.x 0 at the edge to 1 at its reach, in that edge's light. Its foot stands in the clouds. Untuned.
uniform vec4 left_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 right_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
// how bright it is right at the edge
const float GLOW = 0.32;

varying vec3 light;

void vertex() {
	light = (VERTEX.x < 0.0 ? left_color.rgb : right_color.rgb) * GLOW;
}

void fragment() {
	float w = 1.0 - UV.x;
	float w2 = w * w;
	ALBEDO = light * (w2 * mix(w, w2 * w2, 0.5));
	ALPHA = 0.0;
}

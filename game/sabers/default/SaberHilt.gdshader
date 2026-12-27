shader_type spatial;
render_mode unshaded, shadows_disabled;

// The saber hilt: dark gunmetal with machined grip ridges and a bright rim where it turns away from the eye, so it
// reads as metal without scene lights; the ring at the blade's base glows in the saber colour (set_color), the
// fixture the blade's light comes out of (AGENTS.md "Light"). Unshaded and texture-free on purpose. Untuned.
// The whole hilt is one mesh (DefaultSaber._merge_hilt), its parts told apart by vertex colour: red 1 on the grip
// (darker metal, ridges every RIDGE_SPACING metres from its middle), green 1 on the glow ring (the saber colour
// instead of metal).
uniform vec4 metal : source_color = vec4(0.3, 0.31, 0.34, 1.0);
uniform vec4 grip_metal : source_color = vec4(0.16, 0.17, 0.19, 1.0);
uniform vec4 accent : source_color = vec4(1.0);
const float GRIP_MIDDLE = -0.04;
const float RIDGE_SPACING = 0.012;
const float RIM_LIGHT = 0.5;

varying float height;

void vertex() {
	height = VERTEX.y - GRIP_MIDDLE;
}

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float ridge = COLOR.r * smoothstep(0.3, 0.7, 0.5 + 0.5 * sin(height * TAU / RIDGE_SPACING));
	vec3 col = mix(metal.rgb, grip_metal.rgb, COLOR.r) * (1.0 - 0.45 * ridge) + vec3(RIM_LIGHT) * rim;
	// the glow ring burns white-hot at its face and shows the saber colour toward its edges
	vec3 hot = mix(accent.rgb, vec3(1.0), 0.5 * (1.0 - rim));
	ALBEDO = mix(col, hot, COLOR.g);
}

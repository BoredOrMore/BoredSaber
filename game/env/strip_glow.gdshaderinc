// How a light strip on a surface looks (AGENTS.md "Light", rules 2 and 5): a white-hot line along its middle with the
// colour at its sides, and the light it throws on the surface it sits on, bright beside it and gone a few metres out.
// Used by Henge, Monolith, Metal Factory's vents, Pulse Void's seams and Night City's billboards. All untuned.

// how far toward white the middle burns, and where across the strip (0 its middle, 1 its edge) white starts to go and
// is all colour
const float STRIP_WHITE = 0.95;
const float STRIP_CORE = 0.25;
const float STRIP_SIDE = 0.8;
// the light on the surface: its share right beside the strip, and a fainter share that reaches STRIP_WIDE times as far
const float STRIP_NEAR_GAIN = 0.4;
const float STRIP_WIDE_GAIN = 0.14;
const float STRIP_WIDE = 5.0;

// The strip's own light `across` it (0 its middle, 1 its edge), softened over a pixel so far strips don't sparkle.
vec3 strip_light(vec3 color, float across) {
	float soft = fwidth(across) * 0.5;
	float core = 1.0 - smoothstep(STRIP_CORE - soft, STRIP_SIDE + soft, abs(across));
	return mix(color, vec3(max(color.r, max(color.g, color.b))), STRIP_WHITE * core);
}

// The strip's light on the surface `d` from its edge; `reach` (same unit) is how far the bright part carries.
vec3 strip_glow(vec3 color, float d, float reach) {
	float near = max(d, 0.0) / reach;
	return color * (STRIP_NEAR_GAIN * exp(-near) + STRIP_WIDE_GAIN * exp(-near / STRIP_WIDE));
}

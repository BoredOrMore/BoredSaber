shader_type spatial;
// A light bar drawn as a flat ribbon that turns to face the player around its own long axis, with a soft bright core
// and halo, so it reads as a glowing neon tube without the full-screen glow pass. The mesh is a 1 x 32 PlaneMesh:
// x is across the bar (-0.5..0.5), z along it (-16..16).
// Thin far lines flicker because they cover a pixel only some of the time; the ribbon never gets thinner than
// min_pixels on screen and dims by the width it lost instead (prefiltered lines: Chan & Durand, GPU Gems 2 ch. 22;
// Persson, "Phone-wire AA", GPU Pro 5). Bars far away fade into the air like distance fog.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 light_color : source_color = vec4(1.0);
// whole ribbon width in metres, halo included (untuned)
uniform float width = 0.4;
uniform float min_pixels = 2.0;
// per metre; at 50 m about 80% of the light is left (untuned)
uniform float fog_density = 0.005;
// makes up for the full-screen glow these bars used to get (untuned)
uniform float brightness = 3.5;
// a wide faint beam around the tube that comes and goes along its length, as if it lit up drifting smoke
// (see StageSmoke.gd); two slow waves stand in for the smoke so the beam needs no texture (untuned)
const float BEAM = 0.12;
// The tube burns white-hot in the middle and shows its colour in the halo and beam around it, like a real
// light (AGENTS.md "Light", rule 2): the core leans CORE_WHITE of the way to white at the light's own
// brightness, and the coloured halo gets less gain than the core so it doesn't clip to a flat colour. Untuned.
const float CORE_WHITE = 0.7;
const float HALO_GAIN = 0.5;
const float BEAM_WAVE = 0.6;

// how much brighter the bars are for the player's combo (EventDriver.set_combo_multiplier, combo_pulse)
global uniform float combo_glow;
// DebugView.LASERS leaves the bars out (no width, so nothing is drawn)
global uniform int debug_view;

// the place across the bar and the ribbon's width there, both in metres. Kept in step to the least width on screen, a
// ribbon is wider at its far end: only these run evenly over its two triangles. Their quotient taken at the corners
// bent the light off the bar, most in the glow image, where the ribbon is widest (Night City, 2026-12-26).
varying vec2 across_width;
varying float along;
varying float fade;
varying vec3 world_pos;
// LowResGlow's camera (it sees only LowResGlow.GLOW_LAYER) draws the bar as one smooth, steady soft line at least
// GLOW_MIN_PIXELS of its small image wide (dimmed by the width it gains, like any far bar): the thin core broke into
// dashes there, and the drifting beam waves bloomed into stripes crawling along the bar.
const uint GLOW_LAYER = 1024u;
const float GLOW_MIN_PIXELS = 4.0;
varying float glow_pass;

void vertex() {
	vec3 axis = normalize((MODEL_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz);
	vec3 center = (MODEL_MATRIX * vec4(0.0, 0.0, VERTEX.z, 1.0)).xyz;
	vec3 to_cam = CAMERA_POSITION_WORLD - center;
	vec3 side = cross(axis, to_cam);
	float side_len = length(side);
	side = side_len > 1e-4 ? side / side_len : vec3(1.0, 0.0, 0.0);
	float dist = length(to_cam);
	// abs: the renderer draws every image but the headset's own upside down, where this is negative; without it far bars
	// lost their least width and broke into dots there (the glow image, desktop captures)
	float pixel = 2.0 * dist / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	glow_pass = CAMERA_VISIBLE_LAYERS == GLOW_LAYER ? 1.0 : 0.0;
	float w = (debug_view & 4) != 0 ? 0.0 : max(width, (glow_pass > 0.5 ? GLOW_MIN_PIXELS : min_pixels) * pixel * 4.0);
	vec3 world = center + side * VERTEX.x * w;
	world_pos = world;
	across_width = vec2(VERTEX.x * 2.0 * w, w);
	along = VERTEX.z / 16.0;
	// sqrt: dimming by the full lost width made far bars look fainter than the old hard lines
	fade = sqrt(width / max(w, 1e-6)) * exp(-fog_density * dist);
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(world, 1.0));
}

void fragment() {
	float d = abs(across_width.x) / max(across_width.y, 1e-6);
	float core = exp(-d * d * 18.0);
	float halo = exp(-d * d * 4.0) * 0.6;
	float tips = 1.0 - smoothstep(0.85, 1.0, abs(along));
	float smoke = 1.0 - BEAM_WAVE * (0.5 + 0.5 * sin(dot(world_pos, vec3(0.9, 1.3, 0.7)) + TIME * 0.6)
		* sin(dot(world_pos, vec3(-0.5, 0.8, 1.7)) * 0.7 - TIME * 0.4));
	float beam = exp(-d * d * 1.5) * BEAM * smoke;
	float peak = max(light_color.r, max(light_color.g, light_color.b));
	vec3 hot = mix(light_color.rgb, vec3(peak), CORE_WHITE);
	vec3 col = hot * core + light_color.rgb * (halo + beam) * HALO_GAIN;
	if (glow_pass > 0.5) {
		// its colour: the glow is the coloured falloff around the white-hot core the view draws
		col = light_color.rgb * exp(-d * d * 4.0);
	}
	ALBEDO = col * (1.0 - d) * tips * fade * brightness * (1.0 + combo_glow);
	// Added as pure light: premultiplied blend with alpha 0 adds the colour and leaves the frame's alpha alone, so in
	// mixed reality the room stays visible through it (blend_add wrote alpha 1 over the whole quad: a black box).
	ALPHA = 0.0;
}

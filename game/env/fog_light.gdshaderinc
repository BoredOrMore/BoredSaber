// Fog round 2 (doc/research/fog.md; owner, 2026-10-25), shared by the scenery, track and sky shaders:
//   in-scattering: the haze is brighter looking toward the stage's key light and a little darker looking away, as air
//   lit from one side is (Henyey-Greenstein phase, Henyey & Greenstein 1941; the direction-coloured fog of Quilez,
//   "Better fog"). fog_key: xyz the way to the key light (world, unit length), w how strong (0 off), set per stage
//   by EventDriver. The skies use the same, so the horizon meets the fog on the far scenery.
//   dither: a tiny interleaved gradient noise (Jimenez 2014) added to the colour, under a step of 8-bit colour, so
//   the dark gradients of haze and sky don't break into bands.
// Values untuned.
global uniform vec4 fog_key;
// The result moment's air (root AGENTS.md, Colour rules' exception; EventDriver.result_mood): rgb its colour, w how
// thick (per metre; 0 off). Scenery and skies go into it the farther away they are, so near things keep their colour.
global uniform vec4 result_air;
// the dither on (1) or off (0); the benchmark's fog mode turns it off to measure it (Benchmark.gd)
global uniform float fog_dither_on;
// how much the scatter leans forward (0 even, toward 1 a tight glow round the light)
const float FOG_PHASE_G = 0.55;

// The haze's colour `haze` seen along `dir` (world, from the eye; any length).
vec3 fog_lit(vec3 haze, vec3 dir) {
	// a stage without a key light skips the work (a uniform branch costs next to nothing)
	if (fog_key.w <= 0.0) {
		return haze;
	}
	float c = dot(normalize(dir), fog_key.xyz);
	float g = FOG_PHASE_G;
	float d = 1.0 + g * g - 2.0 * g * c;
	// normalised so that air lit evenly from all round would be 1
	float phase = (1.0 - g * g) / (d * sqrt(d));
	return haze * max(1.0 + fog_key.w * (phase - 1.0), 0.0);
}

// `color` seen through the result moment's air, at `view` (the fragment's view-space position, VERTEX).
vec3 fog_result(vec3 color, vec3 view) {
	// no result moment: a uniform branch, next to nothing
	if (result_air.w <= 0.0) {
		return color;
	}
	return mix(color, result_air.rgb, 1.0 - exp(-length(view) * result_air.w));
}

// `color` with a dither under one 8-bit step, by the pixel's place on screen.
vec3 fog_dither(vec3 color, vec2 frag) {
	if (fog_dither_on <= 0.0) {
		return color;
	}
	float n = fract(52.9829189 * fract(dot(frag, vec2(0.06711056, 0.00583715))));
	return color + (n - 0.5) / 255.0;
}

// Light in the air (doc plan phase 1, owner 2026-12-22: "areas of light, not lines"): the air between the eye and a
// surface glows near each of the stage's light groups, as dust and haze lit by a lamp do. Each group is one stand-in
// light at its beams' middle (EventDriver._update_air), and the light the air scatters toward the eye along the view
// ray is summed in closed form, with no steps along the ray: for a point light the integral of 1/(h^2 + s^2) along the
// ray is an arctangent (Sun, Ramamoorthi, Narasimhan & Nayar, "A Practical Analytic Single Scattering Model", 2005).
// The ray stops at the surface, so a wall nearer than the light only gets the air in front of it. Squared, so the glow
// stays in a pool round the light and the far sky stays black ("blacks stay black"); full colour near the light,
// greyer in the glow's tail (Light rules 3 and 6). Worked out per vertex by the scenery, skies and floors; values untuned.
// air_light_N: xyz the stand-in light's place (world), w how far its lit air reaches (m, the glow's core radius).
// air_color_N: rgb its colour and strength (light colour x AIR_GAIN), a 1 while it shines, 0 to skip it.
global uniform vec4 air_light_0;
global uniform vec4 air_light_1;
global uniform vec4 air_light_2;
global uniform vec4 air_light_3;
global uniform vec4 air_light_4;
global uniform vec4 air_light_5;
global uniform vec4 air_color_0;
global uniform vec4 air_color_1;
global uniform vec4 air_color_2;
global uniform vec4 air_color_3;
global uniform vec4 air_color_4;
global uniform vec4 air_color_5;
// 1 while any stand-in light shines; 0 skips all of it (no lights, mixed reality, DebugView.NO_AIR)
global uniform float air_on;
// the colour share of the glow at the light (the rest leans to grey of the same brightness: lit haze is paler than
// the lamp, Light rule 3) and in its far tail
const float AIR_CORE_COLOR = 0.8;
const float AIR_TAIL_COLOR = 0.25;
// how far a ray into the sky counts (m): past every stage's lights
const float AIR_SKY_REACH = 3000.0;

// The glow of one stand-in light `l` (colour `c`) on the ray from `o` along unit `d`, `len` long.
vec3 air_one(vec3 o, vec3 d, float len, vec4 l, vec4 c) {
	// a light that is off skips the work (a uniform branch)
	if (c.a <= 0.0) {
		return vec3(0.0);
	}
	vec3 p = l.xyz - o;
	float t0 = dot(p, d);
	// the ray's closest pass by the light, never nearer than the core radius
	float h = sqrt(max(dot(p, p) - t0 * t0, 0.0) + l.w * l.w);
	// 1 for a ray through the core's middle from far before to far past it, falling as core / pass distance
	float k = l.w * (atan((len - t0) / h) + atan(t0 / h)) / (h * PI);
	k *= k;
	float grey = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	return mix(vec3(grey), c.rgb, mix(AIR_TAIL_COLOR, AIR_CORE_COLOR, k)) * k;
}

// The lit air seen from `cam` along `ray` (any length), up to `len` metres.
vec3 air_glow(vec3 cam, vec3 ray, float len) {
	if (air_on <= 0.0) {
		return vec3(0.0);
	}
	vec3 d = normalize(ray);
	return air_one(cam, d, len, air_light_0, air_color_0) + air_one(cam, d, len, air_light_1, air_color_1)
		+ air_one(cam, d, len, air_light_2, air_color_2) + air_one(cam, d, len, air_light_3, air_color_3)
		+ air_one(cam, d, len, air_light_4, air_color_4) + air_one(cam, d, len, air_light_5, air_color_5);
}

// The lit air in front of a surface at `world`, seen from `cam`.
vec3 air_to(vec3 world, vec3 cam) {
	return air_glow(cam, world - cam, length(world - cam));
}

// The lit air seen from `cam` looking along `dir` into the sky.
vec3 air_sky(vec3 dir, vec3 cam) {
	return air_glow(cam, dir, AIR_SKY_REACH);
}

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
// thick (per metre; 0 off). Scenery and skies go into it the farther away they are, so near things keep their colour,
// and never more than RESULT_FOG_MAX of the way, so the stage's shapes still show (stage review, 2026-12-24; untuned).
global uniform vec4 result_air;
const float RESULT_FOG_MAX = 0.6;
// The air is lit from the sides in a song (owner, 2026-12-23; EventDriver.LANE_AIR): it thins out toward where the lane
// runs, where the player looks for the next notes, so no note comes out of air of its own colour. Only the haze thins:
// the sun, the lamps and the structure there keep their own light. xy: the lane's way (world x and z, unit length), z how
// much of the air's light is gone right ahead (0 off).
global uniform vec4 lane_air;
// how far to each side and up or down the air has a good third of its light missing (tangents of the angle), and the
// middle's height over eye level: the notes above the horizon need it most, the black deck is behind the lower ones
const vec2 LANE_AIR_REACH = vec2(0.45, 0.32);
const float LANE_AIR_RISE = 0.04;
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
	return mix(color, result_air.rgb, min(1.0 - exp(-length(view) * result_air.w), RESULT_FOG_MAX));
}

// Where a point is from the lane's way, from its way from the eye `dir` (world, any length): worked out per vertex and
// passed on as a varying, since it is linear in the point's place.
vec3 lane_air_place(vec3 dir) {
	float ahead = dot(dir.xz, lane_air.xy);
	float across = dot(dir.xz, vec2(-lane_air.y, lane_air.x));
	return vec3(across / LANE_AIR_REACH.x, (dir.y - ahead * LANE_AIR_RISE) / LANE_AIR_REACH.y, ahead);
}

// The haze's colour `haze` at `place` (lane_air_place), lit from the sides.
vec3 lane_air_lit(vec3 haze, vec3 place) {
	if (lane_air.z <= 0.0 || place.z <= 0.0) {
		return haze;
	}
	vec2 p = place.xy / place.z;
	return haze * (1.0 - lane_air.z * exp(-dot(p, p)));
}

// `color` with a dither under one 8-bit step, by the pixel's place on screen.
vec3 fog_dither(vec3 color, vec2 frag) {
	if (fog_dither_on <= 0.0) {
		return color;
	}
	float n = fract(52.9829189 * fract(dot(frag, vec2(0.06711056, 0.00583715))));
	return color + (n - 0.5) / 255.0;
}

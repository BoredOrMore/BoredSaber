// Monolith's cloud sea (MonolithCloudSea.gd; its swells the owner's pick, 2026-11-01, its cloud heads and light baked by
// tools/bake_cloud_sea.py after the owner found it flat, 2026-12-23): the tones of the sea's body, and `under_cloud` for
// everything that sinks into it (the slab, the valley and pillar, the hills), all looked up in the sea's baked height
// map, so nothing pokes hard through the clouds or shows beneath them. The clouds darken toward where the lane runs, so the
// notes stand out (EventDriver.LANE_AIR; `lane`, the share of their light left there). Include after the shader's `env_haze`
// and fog_light.gdshaderinc. Untuned.

// the sea's height map (MonolithCloudSea binds it): RG a 16-bit height share packed high byte first, B the share of
// the cell the sea covers, A how much light the sea gets there; and where it lies: its xz bounds in the sea's space (x,
// z, width, depth), the heights the share maps to, and world to the sea's space. A linear data texture: no source_color,
// no mipmaps.
uniform sampler2D mcloud_surface_map : filter_linear, repeat_disable;
uniform vec4 mcloud_bounds;
uniform vec2 mcloud_height_range;
uniform mat4 mcloud_world_to_local;
// the sea reaches this far from its centre (metres; the GLB's outer edge)
const float SEA_RADIUS = 980.0;
// the clouds' colour in the baked shadows and in full light: a grey (x) plus a share of the haze's colour (y), so the
// form shows as light against dark, and the light on it is the air's: hardly any grey of its own, or the sea reads grey
// whatever the lights' colour (owner, 2026-12-25; the grey was 0.035)
const vec2 SHADE_TONE = vec2(0.003, 0.03);
const vec2 LIT_TONE = vec2(0.008, 2.1);
// with distance (FAR_FROM to SEA_RADIUS metres from the centre) the tone goes FAR_SHARE of the way to the haze plus
// FAR_LIFT
const float FAR_FROM = 80.0;
const float FAR_SHARE = 0.45;
const float FAR_LIFT = 0.01;
// The brighter the air, the more of the sea's light is held back (owner, 2026-12-25: darker clouds, so the notes stand out):
// its crests stay under a note's face (about 0.045 relative luminance) at a song's brightest, and a quiet part keeps most of
// its light. The whole sea by one amount, so its form keeps its contrast. Untuned.
const float HOLD_BACK = 9.0;
// The lamps along the slab's foot hang in the clouds (MonolithFace.gdshader, LAMP_HEIGHT), so the clouds round it glow in
// their light (owner, 2026-12-25; eased: EventDriver._wash), and from a song's second drop on a soft band of it leaves the
// foot and crosses the clouds (EventDriver._encore). Where the slab stands (xz) and runs (its unit axis, zw); its light;
// and the band's distance from the foot (metres) and strength. Untuned.
uniform vec4 mcloud_slab = vec4(0.0, -520.0, 1.0, 0.0);
uniform vec4 mcloud_slab_light : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec2 mcloud_band = vec2(0.0);
const float SLAB_HALF_WIDTH = 180.0;
// how bright the foot's glow is on the clouds and how far it carries (metres); the share of it that reaches a cloud's
// shadow side; the band's brightness and half its width (metres)
const float FOOT_GLOW = 0.55;
const float FOOT_CARRY = 90.0;
const float FOOT_SHADE = 0.3;
const float BAND_GLOW = 0.3;
const float BAND_WIDTH = 70.0;
// a surface fades into the sea over this many metres either side of its surface
const float SINK_SOFT = 8.0;

// How far `world` lies from the sea's centre, 0 at FAR_FROM metres to 1 at its rim.
float mcloud_far(vec3 world) {
	return smoothstep(FAR_FROM, SEA_RADIUS, length((mcloud_world_to_local * vec4(world, 1.0)).xz));
}

// How much of the clouds' light is left along `dir` (world, from the eye).
float mcloud_lane(vec3 dir) {
	return lane_air_lit(vec3(1.0), lane_air_place(dir)).x;
}

// The slab's light on the clouds at `world`: the glow round its foot and the band leaving it.
vec3 mcloud_slab_glow(vec3 world) {
	vec2 from = world.xz - mcloud_slab.xy;
	float off = length(vec2(max(abs(dot(from, mcloud_slab.zw)) - SLAB_HALF_WIDTH, 0.0), dot(from, vec2(-mcloud_slab.w, mcloud_slab.z))));
	float glow = FOOT_GLOW * exp(-off / FOOT_CARRY);
	// a uniform branch: free while no band runs
	if (mcloud_band.y > 0.0) {
		float band = (off - mcloud_band.x) / BAND_WIDTH;
		glow += BAND_GLOW * mcloud_band.y * exp(-band * band);
	}
	return mcloud_slab_light.rgb * glow;
}

// The sea's tone where it gets `light` (0 in the baked shadows to 1), `far` off (mcloud_far), with the slab's light on it
// (`glow`, mcloud_slab_glow).
vec3 mcloud_tone(vec3 haze, float light, float far, float lane, vec3 glow) {
	haze = haze_hue(haze);
	vec3 value = mix(vec3(SHADE_TONE.x) + haze * SHADE_TONE.y, vec3(LIT_TONE.x) + haze * LIT_TONE.y, light);
	return (mix(value, haze + vec3(FAR_LIFT), far * FAR_SHARE) + glow * mix(FOOT_SHADE, 1.0, light)) * lane;
}

// How much of its light the sea keeps in this `haze` (HOLD_BACK).
float mcloud_level(vec3 haze) {
	return 1.0 / (1.0 + HOLD_BACK * dot(vec3(LIT_TONE.x) + haze * LIT_TONE.y, vec3(0.2126, 0.7152, 0.0722)));
}

// `color` of a surface at `world`, `dir` from the eye, sunk into the sea where it lies below the sea's surface there.
vec3 under_cloud(vec3 color, vec3 haze, vec3 world, vec3 dir) {
	vec3 local = (mcloud_world_to_local * vec4(world, 1.0)).xyz;
	vec4 data = texture(mcloud_surface_map, (local.xz - mcloud_bounds.xy) / mcloud_bounds.zw);
	float radius = length(local.xz);
	float covered = max(data.b, 0.000001);
	float height = mix(mcloud_height_range.x, mcloud_height_range.y, (data.r * 65280.0 + data.g * 255.0) / 65535.0 / covered);
	float share = smoothstep(-SINK_SOFT, SINK_SOFT, height - local.y) * step(0.001, data.b) * step(radius, SEA_RADIUS);
	return mix(color, mcloud_tone(haze, data.a / covered, smoothstep(FAR_FROM, SEA_RADIUS, radius), mcloud_lane(dir),
			mcloud_slab_glow(world)) * mcloud_level(haze), share);
}

// `linear_color` as the screen wants it: the sea's tones are linear, so they are encoded to sRGB where the output is.
vec3 mcloud_output(vec3 linear_color) {
	if (!OUTPUT_IS_SRGB) {
		return linear_color;
	}
	return mix(linear_color * 12.92, 1.055 * pow(max(linear_color, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055,
			step(vec3(0.0031308), linear_color));
}

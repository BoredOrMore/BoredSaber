// Monolith's cloud sea (MonolithCloudSea.gd; its swells the owner's pick, 2026-11-01, its cloud heads and light baked by
// tools/bake_cloud_sea.py after the owner found it flat, 2026-12-23): the tones of the sea's body, and `under_cloud` for
// everything that sinks into it (the slab, the valley and pillar, the hills), all looked up in the sea's baked height
// map, so nothing pokes hard through the clouds or shows beneath them. Include after the shader's `env_haze`. Untuned.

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
// form shows as light against dark, and the light on it is the air's
const vec2 SHADE_TONE = vec2(0.003, 0.03);
const vec2 LIT_TONE = vec2(0.035, 1.5);
// stylized (owner, 2026-12-23: "a little"): BAND_SHARE of the light falls in three flat tones instead of a smooth
// gradient, dark to middle at BANDS.x and middle to lit at BANDS.y (light shares), each step BAND_SOFT wide (x, y); the
// middle tone is BAND_MIDDLE of the way
const float BAND_SHARE = 0.55;
const vec2 BANDS = vec2(0.06, 0.38);
const vec2 BAND_SOFT = vec2(0.05, 0.18);
const float BAND_MIDDLE = 0.42;
// a head's outline is RIM_LIGHT lighter where it turns away from the eye, from RIM_WIDTH (cosine) on: soft and wide
// enough not to shimmer
const float RIM_LIGHT = 0.3;
const float RIM_WIDTH = 0.34;
// with distance (FAR_FROM to SEA_RADIUS metres from the centre) the tone goes FAR_SHARE of the way to the haze plus
// FAR_LIFT
const float FAR_FROM = 80.0;
const float FAR_SHARE = 0.45;
const float FAR_LIFT = 0.046;
// a surface fades into the sea over this many metres either side of its surface
const float SINK_SOFT = 8.0;

// How far `world` lies from the sea's centre, 0 at FAR_FROM metres to 1 at its rim.
float mcloud_far(vec3 world) {
	return smoothstep(FAR_FROM, SEA_RADIUS, length((mcloud_world_to_local * vec4(world, 1.0)).xz));
}

// How lit the sea shows (0 SHADE_TONE to 1 LIT_TONE, on the screen's scale) where the bake gives it `light`.
float mcloud_bands(float light) {
	vec2 bands = smoothstep(BANDS - BAND_SOFT, BANDS + BAND_SOFT, vec2(light));
	return mix(light, mix(bands.y, bands.x, BAND_MIDDLE), BAND_SHARE);
}

// How much lighter the sea's outline shows where its surface turns `facing` (cosine) to the eye.
float mcloud_rim(float facing) {
	return RIM_LIGHT * (1.0 - smoothstep(0.0, RIM_WIDTH, facing));
}

// The sea's tone where it gets `light` (0 in the baked shadows to 1), `far` off (mcloud_far).
vec3 mcloud_tone(vec3 haze, float light, float far) {
	vec3 value = mix(vec3(SHADE_TONE.x) + haze * SHADE_TONE.y, vec3(LIT_TONE.x) + haze * LIT_TONE.y, light);
	return mix(value, haze + vec3(FAR_LIFT), far * FAR_SHARE);
}

// `color` of a surface at `world`, sunk into the sea where it lies below the sea's surface there.
vec3 under_cloud(vec3 color, vec3 haze, vec3 world) {
	vec3 local = (mcloud_world_to_local * vec4(world, 1.0)).xyz;
	vec4 data = texture(mcloud_surface_map, (local.xz - mcloud_bounds.xy) / mcloud_bounds.zw);
	float radius = length(local.xz);
	float covered = max(data.b, 0.000001);
	float height = mix(mcloud_height_range.x, mcloud_height_range.y, (data.r * 65280.0 + data.g * 255.0) / 65535.0 / covered);
	float share = smoothstep(-SINK_SOFT, SINK_SOFT, height - local.y) * step(0.001, data.b) * step(radius, SEA_RADIUS);
	// squared: the bands are shares on the screen's scale, the tones here are linear
	float lit = mcloud_bands(data.a / covered);
	return mix(color, mcloud_tone(haze, lit * lit, smoothstep(FAR_FROM, SEA_RADIUS, radius)), share);
}

// `linear_color` as the screen wants it: the sea's tones are linear, so they are encoded to sRGB where the output is.
vec3 mcloud_output(vec3 linear_color) {
	if (!OUTPUT_IS_SRGB) {
		return linear_color;
	}
	return mix(linear_color * 12.92, 1.055 * pow(max(linear_color, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055,
			step(vec3(0.0031308), linear_color));
}

// Fog that breaks up into slow wisps, like vapour, yet with volume (owner, 2026-12-25): two reads of a tiling cloudy
// noise at two depths, drifting apart, so they slide over each other as the head moves; the near one bends the far one,
// so the wisps curl. It only changes the light of fog that is drawn anyway, so no see-through layer is added. Each stage
// has its own fog, read at its own scale, direction and speed: Classic's rooms (LightRoom), Metal Factory's steam in the
// window light (WindowShaft), Night City's street steam (CloudSea, EnvSolid 16), Monolith's mist up the slab
// (MonolithFace), Pulse Void's streaks (PulseVoidSky), Henge's banks (HengeSky), Neon Grid's ground haze (NeonGridFloor).
// Only in a song: the menus stay as clear as can be (owner, 2026-10-27), so vapour_on is 0 there
// (EventDriver.set_menu_focus). Untuned.
global uniform float vapour_on;
// vapour_noise.tres: few octaves, so the wisps stay simple soft shapes, warped so they curl
global uniform sampler2D vapour_noise : filter_linear_mipmap, repeat_enable;
// how far the near wisps bend the deep ones (parts of a repeat)
const float VAPOUR_CURL = 0.25;
// the noise values where a gap ends and where a wisp is full, and how much of its light the fog has in a gap and in a
// wisp (about 1 on average, so the fog is as bright as without them)
const vec2 VAPOUR_EDGE = vec2(0.2, 0.85);
const vec2 VAPOUR_LIGHT = vec2(0.25, 1.75);

// How much of its light the fog has where the noise is read at `near` and, deeper in, at `deep`; `share` (0 to 1) of the
// wisps shows.
float vapour(vec2 near, vec2 deep, float share) {
	// a branch, so no noise is read where nothing shows; a read at its edge may pick the wrong level, where the share is
	// too small to see it
	if (share * vapour_on <= 0.0) {
		return 1.0;
	}
	float front = texture(vapour_noise, near).r;
	float back = texture(vapour_noise, deep + front * VAPOUR_CURL).r;
	float wisp = smoothstep(VAPOUR_EDGE.x, VAPOUR_EDGE.y, (front + back) * 0.5);
	return mix(1.0, mix(VAPOUR_LIGHT.x, VAPOUR_LIGHT.y, wisp), share * vapour_on);
}

// Shared by the three light-and-motion stages (VeilRig, LumiaRig, MeridianRig; blockouts 2026-12-27, owner: "movement
// and light play", no detailed structure): the uniforms EventDriver._update_light_stage sets on every one of their
// materials each frame, a line helper and the bare ground they all stand over. Include after fog_light.gdshaderinc.
// BLOCKOUT, untuned.

// the light groups' colours (the beam materials' light_color: diagonal, square bars, left and right waving lasers,
// floor); `level` the show built so far or the run-up to a drop (0-1), `build` the run-up alone (0-1), `drop` the drop,
// eased (0-1), `clock` a time that runs faster as the show's intensity rises (seconds at rest)
uniform vec4 diag_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 bar_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 left_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 right_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 floor_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float level = 0.0;
uniform float build = 0.0;
uniform float drop = 0.0;
uniform float clock = 0.0;
// which chapter of the song the stage is in, 0 to 2, eased between (EventDriver.chapter_beats)
uniform float chapter = 0.0;
// the song's beat (beats since its start; 0 in the menu)
uniform float beat = 0.0;
// the map's ring events, for stages whose pieces move: `turn` the angle (radians) ring spins have turned them so far,
// `squeeze` how far ring zooms (or a drop's run-up, when the map has none) have drawn them in (0 out, 1 in), eased
uniform float turn = 0.0;
uniform float squeeze = 0.0;
// which way a stage's lines move now (`motif_to`), the one before (`motif_from`) and how far it has blended to the new
// one (0-1); EventDriver changes it every few bars
uniform float motif_from = 0.0;
uniform float motif_to = 0.0;
uniform float motif_mix = 1.0;

// the ground: a neutral grey it keeps, the haze's share at the far ground (strongest straight ahead) and where it is
// reached; the share of the haze's colour things fade to with distance, from LS_FADE_NEAR to LS_FADE_FAR metres
const float LS_BASE = 0.02;
const float LS_GLOW = 0.25;
const float LS_GLOW_DISTANCE = 900.0;
const float LS_FADE_NEAR = 60.0;
const float LS_FADE_FAR = 900.0;
const float LS_MIN_PIXELS = 1.5;

// How much of a line `width` wide, `d` from its middle, covers this pixel, at least LS_MIN_PIXELS wide, dimmed to keep
// its light.
float ls_line(float d, float width) {
	float pixel = fwidth(d) + 1e-4;
	float drawn = max(width, LS_MIN_PIXELS * pixel);
	return clamp((drawn * 0.5 - d) / pixel + 0.5, 0.0, 1.0) * width / drawn;
}

// The bare ground seen `to_world` from the eye (world, metres), in the haze `haze`: dark, taking more of the haze
// toward the far ground ahead.
vec3 ls_ground(vec3 to_world, vec3 haze) {
	float far = clamp(length(to_world.xz) / LS_GLOW_DISTANCE, 0.0, 1.0);
	float ahead = clamp(-normalize(to_world.xz).y * 0.5 + 0.5, 0.0, 1.0);
	return vec3(LS_BASE) + haze * LS_GLOW * far * far * ahead * ahead;
}

// How much light drawn on the ground `to_world` away is left after the air (1 near, toward 0 far): far light melts
// into the haze instead of shimmering (the distance blur, planned from the start: owner, 2026-10-31).
float ls_far_fade(vec3 to_world) {
	return 1.0 - smoothstep(LS_FADE_NEAR, LS_FADE_FAR, length(to_world.xz));
}

// A colour with a white-hot core where it is bright (AGENTS.md "Light", rule 2).
vec3 ls_hot(vec3 color, float core) {
	float peak = max(color.r, max(color.g, color.b));
	return mix(color, vec3(peak), core * peak);
}

shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;

// The Datum sky (DatumRig.gd): near black, a faint grey glow rising from the horizon, a pale neutral slot of horizon low ahead (under the beam), and the beam
// itself carried on past the ends of its box: worked out per pixel as the infinite beam it stands for (its front face
// and underside, the BEAM_* values, which must match DatumRig's), black fading into the air with distance exactly as
// DatumFace.gdshader fades, so the box's ends and the sky's beam meet and the beam never ends. It takes the haze's
// colour, not the lights', so the slot stays neutral; the bg_<type> uniforms EventDriver sets on every sky are left
// out on purpose. BLOCKOUT, untuned.
global uniform vec4 env_haze;
#include "res://game/env/fog_light.gdshaderinc"
// DebugView.SKY draws the sky plain black
global uniform int debug_view;

// the beam (DatumRig): its front face's z in the world (PLAYER_Z 1 less BEAM_DISTANCE), underside, top and depth (m)
const float BEAM_FRONT_Z = -449.0;
const float BEAM_BOTTOM = 90.0;
const float BEAM_TOP = 190.0;
const float BEAM_DEPTH = 150.0;
// the horizon's slot: its peak, how fast it falls off upward, how much it leans to straight ahead (larger: narrower)
const float SLOT_GLOW = 1.1;
const float SLOT_FALLOFF = 7.0;
const float SLOT_WIDTH = 1.0;
const float SKY_HAZE = 0.04;
// a neutral grey glow rising well above the horizon all round, so the black beam stands as a silhouette against the sky
// even while the lights are off (as Monolith's ridge glow); its peak and how fast it falls off upward
const float AIR_GLOW = 0.1;
const float AIR_FALLOFF = 2.5;
// the fade into the air (DatumFace.gdshader's FADE_* and AIR_TONE)
const float FADE_NEAR = 450.0;
const float FADE_FAR = 1400.0;
const float FADE_MAX = 0.9;
const float AIR_TONE = 0.35;

varying vec3 haze_v;
varying vec3 dir;
void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	dir = world - CAMERA_POSITION_WORLD;
	haze_v = fog_lit(env_haze.rgb, dir);
}

// How far along `d` (unit, from the eye at `eye`) the beam is met, or -1 where it isn't.
float beam_hit(vec3 eye, vec3 d) {
	if (d.z >= 0.0) {
		return -1.0;
	}
	float t = (BEAM_FRONT_Z - eye.z) / d.z;
	float y = eye.y + t * d.y;
	if (y >= BEAM_BOTTOM && y <= BEAM_TOP) {
		return t;
	}
	if (y < BEAM_BOTTOM && d.y > 0.0) {
		float under = (BEAM_BOTTOM - eye.y) / d.y;
		float z = eye.z + under * d.z;
		if (z <= BEAM_FRONT_Z && z >= BEAM_FRONT_Z - BEAM_DEPTH) {
			return under;
		}
	}
	return -1.0;
}

void fragment() {
	vec3 d = normalize(dir);
	float ahead = clamp(-d.z, 0.0, 1.0);
	float slot = SLOT_GLOW * exp(-abs(d.y) * SLOT_FALLOFF) * pow(ahead, SLOT_WIDTH);
	vec3 sky = vec3(AIR_GLOW * exp(-abs(d.y) * AIR_FALLOFF)) + haze_v * (SKY_HAZE + slot);
	float t = beam_hit(CAMERA_POSITION_WORLD, d);
	if (t > 0.0) {
		sky = haze_v * AIR_TONE * smoothstep(FADE_NEAR, FADE_FAR, t) * FADE_MAX;
	}
	ALBEDO = (debug_view & 16) != 0 ? vec3(0.0) : fog_dither(fog_result(sky, VERTEX), FRAGCOORD.xy);
}

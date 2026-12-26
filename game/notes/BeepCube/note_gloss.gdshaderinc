// The note looks, shared by BeepCube.gdshader and ChainLink.gdshader. The player picks one (Settings.note_style, the global
// note_softly_lit; owner, 2026-12-25): Softly lit, plain plastic (the default), or Reflective, polished and colour-coated as
// measured on Beat Saber's trailer (309 frames of its notes, doc https://claude.ai/artifact/4EKjj2qjV4at3xMr6NqACz).
// Fake light only (AGENTS.md "Light", rule 10), a few math operations per pixel, no texture:
//   1. glow: the note's colour glowing on its own, faces turned up brighter, faces turned down darker
//   2. Softly lit (note_plastic): the glow is brighter and the plastic mirrors one wide soft light over the player's
//      shoulders. A face toward the player is evenly bright and its rounded edges fall off to a darker rim
//      Reflective (note_polished): the face mirrors a room of its own (note_studio): one wide light ahead, a soft dark
//      spot to each side, dark straight above and below. The face mirrors as if slightly hollow, so the spots slide over
//      it as the note comes in and squeeze into thin lines where it turns into its rounded edge (kept: taken out and put
//      back by the owner, 2026-12-25). The mirrored light takes the note's colour, and its weaker channels fall faster in
//      the dark, so the shade is deeper in hue, never grey. The rounded edges look away from the light, so they are the
//      dark frame round the face
//   3. clear coat: Schlick's Fresnel (Schlick 1994) with F0 0.04 (plastic) blends the body toward a reflection of the
//      note's own fixed, neutral light (GLOSS_LIGHT), tinted by the body
//   4. highlight: a narrow streak on the top bevels only, in that light tinted by the body. Never white: on Beat Saber's
//      notes the edges are the body's colour and only the arrow is white (owner's reference shots, 2026-10-25)
// The light is the note's own, never the stage's: like Beat Saber's note shaders (a fixed light in the material, BSMG
// notes guide), the note keeps its colour whatever the stage's lights and haze do (owner, 2026-10-26: notes tinted
// by the stage were harder to read). It used to reflect env_light and env_haze and take an underside tint from them.
// The arrow and dot (white-hot core going to the note's colour, with a halo) are drawn by the note's own shader.
// All values untuned until a headset playtest.

global uniform bool note_softly_lit;

const float GLOSS_GLOW = 0.2;
const float STUDIO_LIGHT = 0.85;
// how hollow the face mirrors: how far its normal leans to the middle at its edge
const float STUDIO_DISH = 0.45;
// from where to where a mirrored direction runs into the light ahead (cosine)
const vec2 STUDIO_SPREAD = vec2(-0.5, 0.9);
// how much brighter the light is for a direction going down than for one going up; the hollow face turns it over, so the
// face is brighter at its top
const float STUDIO_FALL = 0.3;
const float STUDIO_FALL_SPREAD = 1.6;
const float STUDIO_FALL_TOP = 0.6;
// the dark spots: how dark, how far to each side and how low, and their size (all as parts of a mirrored direction)
const float SPOT_DARK = 0.45;
const vec2 SPOT_AT = vec2(0.45, -0.12);
const vec2 SPOT_SIZE = vec2(0.17, 0.272);
// the dark straight above and below the studio: how dark, and from where to where a mirrored direction runs into it (its
// height)
const float POLE_DARK = 0.85;
const vec2 POLE_FROM = vec2(0.52, 0.85);
// Softly lit: the body's own glow, and the wide light it mirrors: how bright, how far over the eye it hangs, and from where
// to where a mirrored direction runs into it (cosine)
const float PLASTIC_GLOW = 0.5;
const float SHEEN = 0.42;
const float SHEEN_RISE = 0.3;
const vec2 SHEEN_SPREAD = vec2(-0.7, 0.95);
const float GLOSS_FORM_TOP = 1.15;
const float GLOSS_FORM_BOTTOM = 0.55;
const float GLOSS_F0 = 0.04;
// the note's own light: neutral grey, the level of the stage's lights the reflections used to take at their usual
// brightness
const vec3 GLOSS_LIGHT = vec3(0.35);
// how far reflections and highlights take the body's colour (0 the light's own, 1 fully the body's)
const float GLOSS_TINT = 0.6;
const float GLOSS_HIGHLIGHT = 0.6;
const float GLOSS_HIGHLIGHT_BODY = 0.35;
// how far up a bevel must face to catch the highlight (world normal's y), from none to all
const vec2 GLOSS_HIGHLIGHT_UP = vec2(0.35, 0.8);

// The light of the note's own studio in the direction `dir`, 0 to about 1.3: `front` is the way the note faces.
float note_studio(vec3 dir, vec3 front) {
	float ahead = dot(dir, front);
	float side = dir.x * front.z - dir.z * front.x;
	float light = smoothstep(STUDIO_SPREAD.x, STUDIO_SPREAD.y, ahead)
			* (1.0 - STUDIO_FALL * clamp(dir.y * STUDIO_FALL_SPREAD, -1.0, STUDIO_FALL_TOP));
	vec2 off = (vec2(abs(side), dir.y) - SPOT_AT) / SPOT_SIZE;
	light *= 1.0 - SPOT_DARK * step(0.0, ahead) * exp(-dot(off, off));
	return light * (1.0 - POLE_DARK * smoothstep(POLE_FROM.x, POLE_FROM.y, abs(dir.y)));
}

// The Softly lit look's colour for a face: `form` the shade for how far it faces up, the rest as in note_gloss.
vec3 note_plastic(vec3 body, vec3 n, vec3 v, float form) {
	float ahead = dot(reflect(-v, n), normalize(v + vec3(0.0, SHEEN_RISE, 0.0)));
	return body * (PLASTIC_GLOW * form + SHEEN * smoothstep(SHEEN_SPREAD.x, SHEEN_SPREAD.y, ahead));
}

// The Reflective look's colour for a face: `form` the shade for how far it faces up, the rest as in note_gloss.
vec3 note_polished(vec3 body, vec3 n, vec3 v, float form, float bevel, vec3 place, vec3 front) {
	vec3 mirror = normalize(n - STUDIO_DISH * (1.0 - bevel) * (place - n * dot(place, n)));
	float light = GLOSS_GLOW * form + STUDIO_LIGHT * note_studio(reflect(-v, mirror), front);
	return body * light * mix(vec3(light), vec3(1.0), body / max(max(body.r, body.g), max(body.b, 1e-4)));
}

// The glossy note's colour for a face: `body` the note colour (Darker Notes already applied), `n` the face's world
// normal, `v` the world direction toward the eye, `bevel` 0 on flat faces to 1 on the bevels,
// `place` the world offset from the note's middle (1 at a face), `front` the way the note faces.
vec3 note_gloss(vec3 body, vec3 n, vec3 v, float bevel, vec3 place, vec3 front) {
	float form = mix(GLOSS_FORM_BOTTOM, GLOSS_FORM_TOP, n.y * 0.5 + 0.5);
	vec3 lit;
	if (note_softly_lit) {
		lit = note_plastic(body, n, v, form);
	} else {
		lit = note_polished(body, n, v, form, bevel, place, front);
	}
	float fresnel = GLOSS_F0 + (1.0 - GLOSS_F0) * pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 5.0);
	vec3 tint = mix(vec3(1.0), body, GLOSS_TINT);
	vec3 reflection = GLOSS_LIGHT * tint;
	vec3 color = mix(lit, reflection, fresnel);
	float up = smoothstep(GLOSS_HIGHLIGHT_UP.x, GLOSS_HIGHLIGHT_UP.y, n.y);
	color += (GLOSS_LIGHT * tint + body * GLOSS_HIGHLIGHT_BODY) * bevel * up * GLOSS_HIGHLIGHT;
	return color;
}

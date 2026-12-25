// The note look: polished, colour-coated, as measured on Beat Saber's trailer (owner's pick 2026-12-25; 309 frames of its
// notes, doc https://claude.ai/artifact/4EKjj2qjV4at3xMr6NqACz). Shared by BeepCube.gdshader and ChainLink.gdshader.
// Fake light only (AGENTS.md "Light", rule 10), a few math operations per pixel, no texture:
//   1. glow: the note's colour glowing on its own, faces turned up brighter, faces turned down darker
//   2. studio: the face mirrors a room of its own (note_studio): one wide light ahead, a soft dark spot to each side. The
//      face mirrors as if slightly hollow, so the spots slide over it as the note comes in. The mirrored light takes the
//      note's colour, and its weaker channels fall faster in the dark, so the shade is deeper in hue, never grey. The
//      rounded edges look away from the light, so they are the dark frame round the face
//   3. clear coat: Schlick's Fresnel (Schlick 1994) with F0 0.04 (plastic) blends the body toward a reflection of the
//      note's own fixed, neutral light (GLOSS_LIGHT), tinted by the body
//   4. highlight: a narrow streak on the top bevels only, in that light tinted by the body. Never white: on Beat Saber's
//      notes the edges are the body's colour and only the arrow is white (owner's reference shots, 2026-10-25)
// The light is the note's own, never the stage's: like Beat Saber's note shaders (a fixed light in the material, BSMG
// notes guide), the note keeps its colour whatever the stage's lights and haze do (owner, 2026-10-26: notes tinted
// by the stage were harder to read). It used to reflect env_light and env_haze and take an underside tint from them.
// The arrow and dot (white-hot core going to the note's colour, with a halo) are drawn by the note's own shader.
// All values untuned until a headset playtest.

const float GLOSS_GLOW = 0.2;
const float STUDIO_LIGHT = 0.85;
// how hollow the face mirrors: how far its normal leans to the middle at its edge
const float STUDIO_DISH = 0.38;
// from where to where a mirrored direction runs into the light ahead (cosine)
const vec2 STUDIO_SPREAD = vec2(-0.5, 0.9);
// how much brighter the light is for a direction going down than for one going up; the hollow face turns it over, so the
// face is brighter at its top
const float STUDIO_FALL = 0.3;
const float STUDIO_FALL_SPREAD = 1.6;
// the dark spots: how dark, how far to each side and how low, and their size (all as parts of a mirrored direction)
const float SPOT_DARK = 0.45;
const vec2 SPOT_AT = vec2(0.38, -0.12);
const vec2 SPOT_SIZE = vec2(0.2, 0.32);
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

// The light of the note's own studio in the direction `dir`, 0 to about 1.3: `front` is the way the note faces, `rim` 0 on
// the face to 1 on its rounded edges, where the dark spots would squeeze into thin lines and are left out.
float note_studio(vec3 dir, vec3 front, float rim) {
	float ahead = dot(dir, front);
	float side = dir.x * front.z - dir.z * front.x;
	float light = smoothstep(STUDIO_SPREAD.x, STUDIO_SPREAD.y, ahead)
			* (1.0 - STUDIO_FALL * clamp(dir.y * STUDIO_FALL_SPREAD, -1.0, 1.0));
	vec2 off = (vec2(abs(side), dir.y) - SPOT_AT) / SPOT_SIZE;
	return light * (1.0 - SPOT_DARK * (1.0 - rim) * step(0.0, ahead) * exp(-dot(off, off)));
}

// The glossy note's colour for a face: `body` the note colour (Darker Notes already applied), `n` the face's world
// normal, `v` the world direction toward the eye, `bevel` 0 on flat faces to 1 on the bevels, `rim` the same but starting
// well inside the face, `place` the world offset from the note's middle (1 at a face), `front` the way the note faces.
vec3 note_gloss(vec3 body, vec3 n, vec3 v, float bevel, float rim, vec3 place, vec3 front) {
	vec3 mirror = normalize(n - STUDIO_DISH * (1.0 - rim) * (place - n * dot(place, n)));
	float light = GLOSS_GLOW * mix(GLOSS_FORM_BOTTOM, GLOSS_FORM_TOP, n.y * 0.5 + 0.5)
			+ STUDIO_LIGHT * note_studio(reflect(-v, mirror), front, rim);
	vec3 lit = body * light * mix(vec3(light), vec3(1.0), body / max(max(body.r, body.g), max(body.b, 1e-4)));
	float fresnel = GLOSS_F0 + (1.0 - GLOSS_F0) * pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 5.0);
	vec3 tint = mix(vec3(1.0), body, GLOSS_TINT);
	vec3 reflection = GLOSS_LIGHT * tint;
	vec3 color = mix(lit, reflection, fresnel);
	float up = smoothstep(GLOSS_HIGHLIGHT_UP.x, GLOSS_HIGHLIGHT_UP.y, n.y);
	color += (GLOSS_LIGHT * tint + body * GLOSS_HIGHLIGHT_BODY) * bevel * up * GLOSS_HIGHLIGHT;
	return color;
}

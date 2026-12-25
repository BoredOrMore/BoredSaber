// The note look: glossy coloured plastic as in Beat Saber, so the
// notes stop reading as painted tin cans (owner, 2026-10-25). Shared by BeepCube.gdshader and ChainLink.gdshader.
// Fake light only (AGENTS.md "Light", rule 10), a few math operations per pixel, no texture:
//   1. body: the note's colour glowing on its own. Each face is a bright glass panel sunk in a frame, a dark groove with
//      broken reflections between them (note_face; owner's pick, 2026-12-25). Measured on Beat Saber's store trailer, in
//      shares of a note's width: frame 8% a side, groove 7%, panel 70%
//   2. form: faces turned up brighter, faces turned down darker
//   3. clear coat: Schlick's Fresnel (Schlick 1994) with F0 0.04 (plastic) blends the body toward a reflection of the
//      note's own fixed, neutral light (GLOSS_LIGHT), tinted by the body
//   4. highlight: a narrow streak on the top bevels only, in that light tinted by the body. Never white: on Beat Saber's
//      notes the edges are the body's colour and only the arrow is white (owner's reference shots, 2026-10-25)
// The light is the note's own, never the stage's: like Beat Saber's note shaders (a fixed light in the material, BSMG
// notes guide), the note keeps its colour whatever the stage's lights and haze do (owner, 2026-10-26: notes tinted
// by the stage were harder to read). It used to reflect env_light and env_haze and take an underside tint from them.
// The arrow and dot (white-hot core going to the note's colour, with a halo) are drawn by the note's own shader.
// All values untuned until a headset playtest.

// the frame's light, the groove's and its brightest reflections'
const float FACE_FRAME = 0.62;
const float FACE_GROOVE = 0.14;
const float FACE_GLINT = 0.45;
// the glass panel's light at its rim and in its middle
const float FACE_GLASS = 1.0;
const float FACE_GLASS_MIDDLE = 0.72;
// how far in from the face's edge the frame and the groove end, the rounding of the corners at that edge, the softness of
// the lines, and how deep the panel lies: it slides as the eye moves (metres on a note)
const float FACE_FRAME_END = 0.046;
const float FACE_GROOVE_END = 0.07;
const float FACE_CORNER = 0.11;
const float FACE_SOFT = 0.005;
const float FACE_DEPTH = 0.03;
// the face's mean light, all that is left where a screen pixel is as wide as its lines (far off, edge-on; from none to all)
const float FACE_MEAN = 0.72;
const vec2 FACE_BLUR = vec2(0.02, 0.05);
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

// How far p is inside the edge of a face `size` in half width and height, with corners rounded by `corner`.
float face_inset(vec2 p, vec2 size, float corner) {
	vec2 q = abs(p) - size + corner;
	return corner - length(max(q, vec2(0.0))) - min(max(q.x, q.y), 0.0);
}

// The light of a box's face, a glass panel in a frame: `at` the place on the box from its middle, `eye` the direction to
// the eye (both along the box's own axes), `size` the box's half size, `lines` how wide the lines are against a note's,
// `pixel` the width of a screen pixel at that place.
float note_face(vec3 at, vec3 eye, vec3 size, float lines, float pixel) {
	vec3 side = abs(at) / size;
	if (side.x > max(side.y, side.z)) {
		at = at.zyx;
		eye = eye.zyx;
		size = size.zyx;
	} else if (side.y > side.z) {
		at = at.xzy;
		eye = eye.xzy;
		size = size.xzy;
	}
	pixel /= lines;
	float soft = clamp(pixel, FACE_SOFT, FACE_BLUR.x);
	vec2 lean = clamp(eye.xy / max(abs(eye.z), 0.001), vec2(-1.5), vec2(1.5));
	vec2 deep = at.xy - lean * FACE_DEPTH * lines;
	float frame = smoothstep(soft, -soft, face_inset(at.xy, size.xy, FACE_CORNER * lines) / lines - FACE_FRAME_END);
	float panel = smoothstep(-soft, soft, face_inset(deep, size.xy, FACE_CORNER * lines) / lines - FACE_GROOVE_END);
	float glass = mix(FACE_GLASS_MIDDLE, FACE_GLASS, smoothstep(0.0, 0.8, length(deep / size.xy - vec2(0.08, -0.12))));
	vec2 streak = sin(at.yx * vec2(31.0, 23.0) - lean * 9.0 + vec2(1.3, 0.4));
	float groove = FACE_GROOVE + max(streak.x * streak.y, 0.0) * FACE_GLINT;
	return mix(mix(mix(groove, glass, panel), FACE_FRAME, frame), FACE_MEAN, smoothstep(FACE_BLUR.x, FACE_BLUR.y, pixel));
}

// The glossy note's colour for a face: `body` the note colour (Darker Notes already applied), `light` how brightly it
// glows there (note_face), `n` the face's world normal, `v` the world direction toward the eye, `bevel` 0 on flat faces
// to 1 on the bevels.
vec3 note_gloss(vec3 body, float light, vec3 n, vec3 v, float bevel) {
	vec3 lit = body * light * mix(GLOSS_FORM_BOTTOM, GLOSS_FORM_TOP, n.y * 0.5 + 0.5);
	float fresnel = GLOSS_F0 + (1.0 - GLOSS_F0) * pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 5.0);
	vec3 tint = mix(vec3(1.0), body, GLOSS_TINT);
	vec3 reflection = GLOSS_LIGHT * tint;
	vec3 color = mix(lit, reflection, fresnel);
	float up = smoothstep(GLOSS_HIGHLIGHT_UP.x, GLOSS_HIGHLIGHT_UP.y, n.y);
	color += (GLOSS_LIGHT * tint + body * GLOSS_HIGHLIGHT_BODY) * bevel * up * GLOSS_HIGHLIGHT;
	return color;
}

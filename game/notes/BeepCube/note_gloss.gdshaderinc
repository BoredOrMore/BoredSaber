// The note look: a block of clear glass with rounded edges round a glowing core, as Beat Saber's notes are (owner, 2026-12-25:
// "with a material, not a texture"). Shared by BeepCube.gdshader and ChainLink.gdshader. Nothing on the face is drawn: its frame,
// the dark line inside it and the streaks in it are what the rounded edges bend and mirror, so they slide as the note or the
// head moves. No texture. In layers, from the eye:
//   1. coat: the glass mirrors the note's own studio (note_studio) by Schlick's Fresnel (Schlick 1994, F0 0.04)
//   2. glass: the line of sight bends as it enters (Snell's law), through the rounded edge toward the middle, and meets the core
//      The rounded edges also gather the core's light and glow (the frame)
//   3. core: a satin block in the note's colour, glowing on its own; seen flat on it is bright, along its side it mirrors the
//      dark studio (the dark line)
// The light is the note's own, never the stage's: like Beat Saber's note shaders (a fixed light in the material, BSMG
// notes guide), the note keeps its colour whatever the stage's lights and haze do (owner, 2026-10-26: notes tinted
// by the stage were harder to read). Edges are the body's colour, only the arrow is white (owner's reference shots,
// 2026-10-25): every mirrored light is tinted by the body.
// The arrow and dot lie on the core and are drawn by the note's own shader. All values untuned until a headset playtest.

// one over the glass's index of refraction (1.5)
const float GLASS_BEND = 0.667;
const float GLASS_F0 = 0.04;
// how brightly the coat mirrors the studio
const float COAT_LIGHT = 1.8;
// the core's light the glass gathers in its rounded edges, as edge-lit acrylic does: how bright, and how far the edge has
// turned from the face where it starts and is full (0 flat, 0.29 at the middle of an edge)
const float EDGE_GLOW = 0.42;
const vec2 EDGE_TURN = vec2(0.05, 0.16);
// the core's own glow, what the studio adds to it, and how much darker its underside is
const float CORE_GLOW = 0.5;
const float CORE_SHEEN = 0.42;
const float CORE_UNDERSIDE = 0.35;
// how mirror-like the core is seen along its side (0 satin all over, 1 a full mirror there)
const float CORE_MIRROR = 0.95;
// how round the core's own edges are, against the glass's
const float CORE_ROUND = 0.57;
// the studio: the light all round, the wide soft light behind the player, the player standing dark before it, the lamp
// overhead, and the strips at the sides
const float STUDIO_ROOM = 0.06;
const float STUDIO_FRONT = 0.95;
const float STUDIO_PLAYER = 0.55;
const float STUDIO_OVERHEAD = 0.9;
const float STUDIO_STRIPS = 0.7;
// the studio's mean light, all that is left where a screen pixel is as wide as the rounded edge (far off; from none to all)
const float STUDIO_MEAN = 0.4;
const vec2 STUDIO_BLUR = vec2(0.15, 0.5);

// The light a note sees in the direction `dir`: to its right, up, and toward the player.
float note_studio(vec3 dir) {
	vec2 off = (dir.xy - vec2(0.06, -0.12)) * vec2(4.0, 3.0);
	float front = smoothstep(-0.1, 0.75, dir.z) * (1.0 - STUDIO_PLAYER * clamp(1.0 - dot(off, off), 0.0, 1.0));
	float overhead = smoothstep(0.35, 0.85, dir.y);
	float strips = smoothstep(0.4, 0.8, sin(dir.x * 6.0 + dir.y * 2.0 + 1.0) * cos(dir.y * 5.0 + dir.z * 3.0));
	return STUDIO_ROOM + max(max(STUDIO_FRONT * front, STUDIO_OVERHEAD * overhead), STUDIO_STRIPS * strips * (0.6 + 0.4 * dir.z));
}

// Turns a block's own axes to its studio's: right, up (the world's), and toward the player (the block's front). A cut half
// may tumble until its front points straight up, where right would be undefined: a little is added so it never is.
mat3 block_studio(mat3 to_world) {
	vec3 front = normalize(to_world[2]);
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), front) + vec3(0.0001, 0.0, 0.0));
	return transpose(mat3(right, cross(front, right), front)) * to_world / length(to_world[0]);
}

// The colour of a glass block of half size `size` with edges rounded by `corner`, in `body` (Darker Notes already applied), at
// the place `at` on it, seen along `ray` (from the eye, unit length, both along the block's own axes). `core` is its core's
// half size, `to_studio` turns the block's axes to the studio's (block_studio), `pixel` is the width of a screen pixel at
// that place. Gives back in `seen` where the line of sight meets the core and in `front` how much of the core's front is
// seen there.
vec3 note_glass(vec3 body, vec3 at, vec3 ray, vec3 size, float corner, vec3 core, mat3 to_studio, float pixel,
		out vec3 seen, out float front) {
	vec3 normal = normalize(at - clamp(at, corner - size, size - corner));
	float facing = clamp(-dot(normal, ray), 0.0, 1.0);
	float blur = smoothstep(STUDIO_BLUR.x, STUDIO_BLUR.y, pixel / corner);
	vec3 mirror = to_studio * reflect(ray, normal);
	float fresnel = GLASS_F0 + (1.0 - GLASS_F0) * pow(1.0 - facing, 5.0);
	float coat = mix(fresnel * note_studio(mirror), GLASS_F0 * STUDIO_MEAN, blur) * COAT_LIGHT;
	float turned = 1.0 - max(abs(normal.x), max(abs(normal.y), abs(normal.z)));
	float gathered = EDGE_GLOW * smoothstep(EDGE_TURN.x, EDGE_TURN.y, turned);
	// into the glass, to the core: the last of its three near sides the line of sight crosses
	vec3 inside = refract(ray, normal, GLASS_BEND);
	vec3 toward = mix(vec3(-1.0), vec3(1.0), step(vec3(0.0), inside));
	vec3 enter = (-toward * core - at) / (toward * max(abs(inside), vec3(0.0001)));
	float depth = max(enter.x, max(enter.y, enter.z));
	seen = at + inside * depth;
	// near the core's edge two sides count, so the edge is round and never jagged
	float edge = max(CORE_ROUND * corner, pixel * 1.5) * 0.5;
	vec3 weight = clamp(1.0 - (abs(core) - abs(seen)) / edge, 0.0, 1.0);
	vec3 core_normal = normalize(-toward * weight * weight + vec3(0.0, 0.0, 0.0001));
	front = max(core_normal.z, 0.0);
	float along = clamp(1.0 + dot(core_normal, inside), 0.0, 1.0);
	// past the core there is only glass, and the studio behind the note
	vec3 past = abs(seen) - core;
	float miss = smoothstep(0.0, edge, max(past.x, max(past.y, past.z)));
	vec3 onward = mix(reflect(inside, core_normal), inside, miss);
	float studio = mix(note_studio(to_studio * onward), STUDIO_MEAN, blur);
	float satin = CORE_GLOW + CORE_SHEEN * studio;
	satin *= 1.0 - CORE_UNDERSIDE * clamp(-(to_studio * core_normal).y, 0.0, 1.0);
	return body * (mix(satin, studio, max(CORE_MIRROR * along * along * along, miss)) * (1.0 - gathered) + gathered + coat);
}

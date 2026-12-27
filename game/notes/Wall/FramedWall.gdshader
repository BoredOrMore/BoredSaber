shader_type spatial;
render_mode unshaded, cull_back, blend_mix;
#include "res://game/env/portal_mask.gdshaderinc"

// The wall. The older wall's (DangerWall.gdshader, removed 2026-10-31) two
// blended faces, wide halo and dense frame filled the screen with red fog when a wall came near (owner, 2026-10-25).
// One mesh (Wall.frame_mesh: a unit box and twelve bars on its edges, scaled to the wall), one material, so still one
// draw call per wall. Layers:
//   1. frame: bars on all twelve edges carrying the laser (5), a white-hot core going to the danger colour at its sides. Their
//      width is kept in metres here (the mesh is scaled to the wall), never under MIN_FRAME_PIXELS on screen, and dimmed
//      when widened, so far walls don't break up (as the classic wall's frame)
//   2. glass: front faces only, so one layer. Dark danger colour, faint where it faces the player and denser toward
//      grazing angles (Schlick's Fresnel), so notes behind it read and it still looks like a dark slab
//   3. halo: a narrow, faint glow in the danger colour along the glass's edges (Light rule 2: small bright areas)
//   5. energy: the frame itself is an unstable laser: inside a bar LASER_ROOM times the frame's width, the beam sways
//      across (SWAY), swells and thins (WIDTH_*, FLICKER) along each edge and over time by value noise (JITTER_*), with
//      a faint glow round it, and bright packets run along it (ENERGY_*). Live, never still, a motion no stage light
//      has, so a wall still reads apart when the map's own lights are red (owner 2026-12-27, after the EF review)
//   4. near fade: the glass and halo fade out within NEAR_FADE metres of the eye, so a wall at the head never fills
//      the view; the frame stays, so the player still sees where the wall is
// All values untuned until a headset playtest.
uniform vec4 danger_color : source_color = vec4(1.0, 0.188, 0.188, 1.0);
// 1. frame: half its width (metres), the core's share of white and how far across the bar it reaches
const float FRAME_HALF = 0.0125;
const float MIN_FRAME_PIXELS = 1.5;
// the dimmest a widened frame gets: a wall flying in from far away (mixed reality, Wall._fly) dimmed to nothing against
// the black space and vanished (Bored, 2026-11-03); at a wall's usual jump distance it is barely dimmed. UNTUNED
const float MIN_FRAME_DIM = 0.6;
const float FRAME_WHITE = 0.9;
const float FRAME_CORE = 0.6;
// 2. glass: its brightness (part of the danger colour) and alpha facing the player and edge-on
const float GLASS_BRIGHTNESS = 0.1;
const float GLASS_ALPHA_FACING = 0.18;
const float GLASS_ALPHA_GRAZING = 0.6;
// 3. halo: how far in it fades (metres) and its alpha at the frame
const float HALO_WIDTH = 0.09;
const float HALO_ALPHA = 0.35;
// 5. energy: the room the laser moves in (times FRAME_HALF), how far it sways from the edge's line and its narrowest
// and widest (times FRAME_HALF), how much its whole width flickers (+- share) and how fast; the noise's features per
// metre along the edge and their speed (m/s); its glow's width (times FRAME_HALF) and alpha; the packets' spacing
// (metres) and speed (m/s), how sharp they are, and the core's brightness between them
const float LASER_ROOM = 3.0;
const float SWAY = 1.2;
const float WIDTH_MIN = 0.4;
const float WIDTH_MAX = 1.6;
const float FLICKER = 0.3;
const float FLICKER_SPEED = 9.0;
const float JITTER_FREQ = 6.0;
const float JITTER_SPEED = 1.5;
const float GLOW_WIDTH = 0.8;
const float GLOW_ALPHA = 0.5;
const float ENERGY_SPACING = 0.8;
const float ENERGY_SPEED = 2.5;
const float ENERGY_SHARP = 6.0;
const float ENERGY_BASE = 0.55;
// 4. near fade: none closer than x metres, all from y
const vec2 NEAR_FADE = vec2(0.3, 1.0);

// DebugView.WALLS leaves walls out (no area, so nothing is drawn)
global uniform int debug_view;

// the box's corner this vertex sits at, in metres from the centre, and the wall's half size
varying vec3 pos;
varying vec3 half_size;
// on the bars: the vertex's offset from its edge (-1 to 1 in the bar's two cross directions, 0 along it); 0 on the glass
varying vec3 bar;
// the frame's brightness after widening to MIN_FRAME_PIXELS, and the bar's half width (metres)
varying float frame_dim;
varying float bar_half;

void vertex() {
	if ((debug_view & 1) != 0) {
		VERTEX = vec3(0.0);
	}
	vec3 size = max(vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz)), vec3(1e-4));
	half_size = size * 0.5;
	// the mesh keeps the bar offset in its UVs (Wall.frame_mesh)
	bar = vec3(UV, UV2.x);
	pos = VERTEX * size;
	// how wide a pixel is at this corner, metres
	float depth = -(VIEW_MATRIX * MODEL_MATRIX * vec4(VERTEX, 1.0)).z;
	float pixel = max(depth, 0.0) * 2.0 / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
	float min_half = pixel * MIN_FRAME_PIXELS * 0.5;
	frame_dim = max(FRAME_HALF / max(FRAME_HALF, min_half), MIN_FRAME_DIM);
	bar_half = max(FRAME_HALF * LASER_ROOM, min_half);
	VERTEX += bar * bar_half / size;
}

// Smooth value noise, 0-1, along x.
float value_noise(float x) {
	float i = floor(x);
	float f = fract(x);
	return mix(fract(sin(i * 127.1) * 43758.5), fract(sin((i + 1.0) * 127.1) * 43758.5), f * f * (3.0 - 2.0 * f));
}

// the middle one of the three values
float middle(vec3 v) {
	return v.x + v.y + v.z - max(v.x, max(v.y, v.z)) - min(v.x, min(v.y, v.z));
}

void fragment() {
	if (dot(bar, bar) > 0.0) {
		// 1. a bar, 5. its laser: along the bar (metres) on the axis its offset never leaves; across this face (metres) on
		// the other axis that isn't at the face
		vec3 on_axis = step(abs(bar), vec3(1e-5));
		float along = dot(pos, on_axis);
		vec3 a = abs(bar) + on_axis * 10.0;
		float x = (a.x <= min(a.y, a.z) ? bar.x : (a.y <= a.z ? bar.y : bar.z)) * bar_half;
		float centre = (value_noise(along * JITTER_FREQ - TIME * JITTER_SPEED) * 2.0 - 1.0) * SWAY * FRAME_HALF;
		float swell = value_noise(along * JITTER_FREQ * 2.3 + TIME * JITTER_SPEED * 1.7 + 17.0);
		float flicker = 1.0 + FLICKER * (value_noise(TIME * FLICKER_SPEED + along) * 2.0 - 1.0);
		float width = FRAME_HALF * mix(WIDTH_MIN, WIDTH_MAX, swell) * flicker;
		float pixel = fwidth(x) + 1e-5;
		float drawn = max(width, pixel * MIN_FRAME_PIXELS * 0.5);
		float dist = abs(x - centre);
		float body = clamp((drawn - dist) / pixel + 0.5, 0.0, 1.0);
		float glow = exp(-max(dist - drawn, 0.0) / (FRAME_HALF * GLOW_WIDTH)) * GLOW_ALPHA;
		float core = (1.0 - smoothstep(drawn * FRAME_CORE * 0.5, drawn * FRAME_CORE, dist)) * body;
		float energy = pow(0.5 + 0.5 * sin(TAU * (along - TIME * ENERGY_SPEED) / ENERGY_SPACING), ENERGY_SHARP);
		core *= mix(ENERGY_BASE, 1.0, energy);
		ALPHA = max(body, glow);
		if (ALPHA < 0.01) {
			discard;
		}
		ALBEDO = mix(danger_color.rgb, vec3(1.0), FRAME_WHITE * core) * frame_dim;
	} else {
		// 2. glass, 3. halo: distance to the nearest edge of this face, as the classic wall
		vec3 d = half_size - abs(pos);
		float to_edge = middle(d);
		float halo = exp(-max(to_edge - FRAME_HALF, 0.0) / HALO_WIDTH) * HALO_ALPHA;
		float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		float fresnel = pow(1.0 - facing, 5.0);
		float alpha = mix(GLASS_ALPHA_FACING, GLASS_ALPHA_GRAZING, fresnel);
		vec3 col = mix(danger_color.rgb * GLASS_BRIGHTNESS, danger_color.rgb, halo);
		alpha = alpha + (1.0 - alpha) * halo;
		// 4. near fade
		alpha *= smoothstep(NEAR_FADE.x, NEAR_FADE.y, length(VERTEX));
		if (alpha < 0.01) {
			discard;
		}
		ALBEDO = col;
		ALPHA = alpha;
	}
	// mixed reality: beyond the room's walls, only through a portal (portal_mask.gdshaderinc); last, after the derivatives
	if (!portal_mask_shows(CAMERA_POSITION_WORLD, (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz)) {
		discard;
	}
}

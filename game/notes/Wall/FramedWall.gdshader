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
//   3. halo: a narrow, faint glow in the danger colour along the glass's edges; off (HALO_ALPHA 0) since the frame
//      became a wave: a straight glow beside it read as a straight line (owner 2026-12-27: no straight line)
//   5. energy: the frame itself is an unstable laser wave, no straight line: inside a bar LASER_ROOM times the frame's
//      width (each bar drawn as a ribbon turned to face the eye, so it is one strand from any side), the beam keeps no
//      regular wave at any distance (WAVE_RADIUS 0: the owner found sway alone calm and intimidating, a sine wave funny;
//      a far-wall minimum wave height made walls wave too much as they spawned, owner 2026-12-27),
//      wobbles off it (SWAY), swells and thins (WIDTH_*, FLICKER) along the edge and over time by value noise
//      (JITTER_*), with a faint glow round it, and bright packets run along it (ENERGY_*). Live, never still, a motion no stage light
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
const float HALO_ALPHA = 0.0;
// 5. energy: the room the laser moves in (times FRAME_HALF); the wave's height (times FRAME_HALF), length (metres) and
// speed (m/s); how far noise sways it more and its narrowest and widest (times FRAME_HALF; owner: 25% thicker; the full motion again once far walls lost their minimum wave height), how much its whole width flickers (+- share) and how fast; the noise's features per
// metre along the edge and their speed (m/s); its glow's width (times FRAME_HALF) and alpha; the packets' spacing
// (metres) and speed (m/s), how sharp they are, and the core's brightness between them
const float LASER_ROOM = 5.5;
const float WAVE_RADIUS = 0.0;
const float WAVE_LENGTH = 0.25;
const float WAVE_SPEED = 0.6;
const float SWAY = 1.2;
// far away the wave grows to at least WAVE_PIXELS_LONG pixels per wavelength, so far walls' sway isn't zig-zag noise
const float WAVE_PIXELS_LONG = 12.0;
const float WIDTH_MIN = 0.5;
const float WIDTH_MAX = 2.0;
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
// 6. variations (owner 2026-12-28: more variety in how the line moves): each wall moves its laser in one of
// STYLE_COUNT ways, picked from its size and place, and each of its twelve edges runs its own noise (EDGE_SEED):
// 0 drift (the sway, swell and flicker above); 1 tremor, a fine nervous buzz (TREMOR_*); 2 surge, a thin line with
// thick bulges of current running along it (SURGE_*); 3 arc, calm with short kinked bursts like arcing, about
// ARC_RATE a second (motion, not a flash; WCAG 2.3.1 needs fewer than 3 flashes a second); 4 breath, the whole edge's
// unrest swelling and settling over a few seconds (BREATH_*); 5 string, the edge bowing like a taut string, still at
// the corners, most in the middle (STRING_*). Amounts in FRAME_HALF, untuned.
// each wall's own random number, 0-1 (Wall.spawn), so walls out at the same time never move alike (owner 2026-12-28:
// walls spawned together all looked the same: the noise ran on the shared clock and the edge's length alone)
instance uniform float wall_seed = 0.0;
const float SEED_SPREAD = 97.0;
const float STYLE_COUNT = 6.0;
const float EDGE_SEED = 5.0;
const float TREMOR_SWAY = 0.6;
const float TREMOR_FREQ = 3.0;
const float TREMOR_SPEED = 4.0;
const vec2 TREMOR_WIDTH = vec2(0.6, 1.3);
const float SURGE_SWAY = 0.4;
const float SURGE_FREQ = 1.5;
const float SURGE_SPEED = 2.0;
const float SURGE_SHARP = 3.0;
const vec2 SURGE_WIDTH = vec2(0.4, 2.6);
const float ARC_RATE = 1.5;
const float ARC_SHARE = 0.85;
const float ARC_FREQ = 9.0;
const float ARC_SPEED = 3.0;
const float ARC_SWAY = 2.0;
const float ARC_CALM = 0.5;
const float BREATH_SPEED = 0.4;
const vec2 BREATH_SWAY = vec2(0.2, 1.8);
const float STRING_SWAY = 1.8;
const float STRING_SPEED = 6.0;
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
// the wave's length and radius at this distance (metres)
varying float wave_length;
varying float wave_radius;
// which way this wall's laser moves (6.)
varying float style;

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
	float pixel = max(depth, 0.0) * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float min_half = pixel * MIN_FRAME_PIXELS * 0.5;
	frame_dim = max(FRAME_HALF / max(FRAME_HALF, min_half), MIN_FRAME_DIM);
	wave_length = max(WAVE_LENGTH, pixel * WAVE_PIXELS_LONG);
	wave_radius = WAVE_RADIUS * FRAME_HALF;
	style = floor(fract(wall_seed * 7.0) * STYLE_COUNT);
	bar_half = max(FRAME_HALF * LASER_ROOM, wave_radius + min_half * 2.0);
	// 5. each bar becomes a ribbon turned to face the eye: its first cross axis spreads across the view, its second
	// folds onto it (one of the two faces it makes faces the eye, the other is culled; the side faces collapse)
	vec3 on_axis = step(abs(bar), vec3(1e-5));
	if (dot(bar, bar) > 0.0) {
		vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec3 edge = normalize(mat3(MODEL_MATRIX) * on_axis);
		vec3 across = normalize(cross(edge, CAMERA_POSITION_WORLD - world));
		float spread = on_axis.x > 0.5 ? bar.y : bar.x;
		VERTEX += inverse(mat3(MODEL_MATRIX)) * across * spread * bar_half;
	}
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
		// 1. a bar, 5. its laser: along the bar (metres) on the axis its offset never leaves; the bar's cross section on
		// the other two, of which this face shows the one not at the face's ±1
		vec3 on_axis = step(abs(bar), vec3(1e-5));
		float along = dot(pos, on_axis);
		float x = (on_axis.x > 0.5 ? bar.y : bar.x) * bar_half;
		float phase = TAU * (along - TIME * WAVE_SPEED) / wave_length;
		// 6. this edge's own noise, and this wall's way of moving
		float seed = dot(sign(pos) * (1.0 - on_axis), vec3(1.3, 2.7, 4.1)) * EDGE_SEED + wall_seed * SEED_SPREAD;
		float a = along + seed;
		float t = TIME + wall_seed * SEED_SPREAD;
		float sway = (value_noise(a * JITTER_FREQ - t * JITTER_SPEED) * 2.0 - 1.0) * SWAY;
		float swell = value_noise(a * JITTER_FREQ * 2.3 + t * JITTER_SPEED * 1.7 + 17.0);
		vec2 widths = vec2(WIDTH_MIN, WIDTH_MAX);
		if (style > 0.5 && style < 1.5) {
			sway = (value_noise(a * JITTER_FREQ * TREMOR_FREQ - t * TREMOR_SPEED) * 2.0 - 1.0) * TREMOR_SWAY;
			swell = value_noise(a * JITTER_FREQ * TREMOR_FREQ * 1.3 + t * TREMOR_SPEED * 1.2);
			widths = TREMOR_WIDTH;
		} else if (style < 2.5) {
			if (style > 1.5) {
				sway = (value_noise(a * JITTER_FREQ - t * JITTER_SPEED) * 2.0 - 1.0) * SURGE_SWAY;
				swell = pow(value_noise(a * SURGE_FREQ - t * SURGE_SPEED), SURGE_SHARP);
				widths = SURGE_WIDTH;
			}
		} else if (style < 3.5) {
			float burst = step(ARC_SHARE, value_noise(t * ARC_RATE + seed * 7.0));
			float kink = (abs(fract(a * ARC_FREQ + t * ARC_SPEED) - 0.5) * 4.0 - 1.0) * ARC_SWAY * burst;
			sway = sway * ARC_CALM + kink;
		} else if (style < 4.5) {
			float unrest = mix(BREATH_SWAY.x, BREATH_SWAY.y, smoothstep(0.0, 1.0, value_noise(t * BREATH_SPEED + seed)));
			sway = (value_noise(a * JITTER_FREQ - t * JITTER_SPEED) * 2.0 - 1.0) * unrest;
			swell *= unrest / BREATH_SWAY.y;
		} else {
			float edge_length = 2.0 * dot(half_size, on_axis);
			float bow = sin(PI * clamp(along / edge_length + 0.5, 0.0, 1.0));
			sway = (value_noise(t * STRING_SPEED + seed * 3.0) * 2.0 - 1.0) * STRING_SWAY * bow;
		}
		float centre = sin(phase) * (wave_radius + sway * FRAME_HALF);
		float flicker = 1.0 + FLICKER * (value_noise(t * FLICKER_SPEED + a) * 2.0 - 1.0);
		float width = FRAME_HALF * mix(widths.x, widths.y, swell) * flicker;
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

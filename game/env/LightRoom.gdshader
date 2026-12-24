shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// Classic's light rooms (ClassicRig): the block of lit, foggy air under a hanging scaffold, an area of light instead of
// a line. In layers, each a grid of the room's mesh (ClassicRig._light_room_mesh, UV.x says which), added over what is
// behind it:
//   1. panels (PANEL): the row of lamps flush under the deck. They are the source, so they are crisp where the fog is
//      soft (owner, 2026-12-23): each ends sharply at its own outline, a thin rim in the light's colour round an even
//      core burning toward white (AGENTS.md "Light", rule 2). UV.y is 0 on the outline, 1 on the core
//   2. air (AIR): the lit fog hanging under the panel, brightest at it, thinning going down, wider toward the floor and
//      thick again in the low fog there. Drawn on the block's near face: each vertex adds up the light along its line of
//      sight through the block, AIR_STEPS samples. After Wronski, "Volumetric fog" (SIGGRAPH 2014), light times fog
//      density summed along the view, but at the vertices, as the light is too smooth to need every pixel
//   3. fog mass: slow crossing waves in the air's density, two sizes, so it reads as fog that hangs there, not as glass
//   4. vapour: the air breaks up into slow wisps (owner, 2026-12-25: fog like vapour, yet with volume). Two noise reads
//      at two depths of the block, drifting apart, so they slide over each other as the head moves; the near one bends the
//      far one, so the wisps curl. Drawn in the pixels the air covers anyway: no see-through layer is added. Only in a
//      song: the menus stay as clear as can be (owner, 2026-10-27)
//   5. pool (POOL): the light that lands on the floor
// The notes' corridor stays clear: a dark arch is left in the light round the track, and the arch turns with the track on
// 90/360 maps (track_turn.gdshaderinc). The light is worked out per vertex, and a pixel only adds the vapour and the
// dither: all of it per pixel came to 488 instructions over most of the view (Adreno compiler, 2026-12-23), over 3 times
// the cost. Values untuned on the headset.
#include "res://game/env/fog_light.gdshaderinc"
#include "res://game/env/track_turn.gdshaderinc"

uniform vec4 light_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
// half the room's size (metres), set with the mesh
uniform vec3 half_size = vec3(1.0);
// tiling cloudy noise the vapour is read from (ClassicRig._vapour_noise)
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
// the vapour on (1, in a song) or off (0, in the menus)
uniform float vapour_on = 1.0;

// DebugView.LASERS and DebugView.LIGHT_ROOMS leave the rooms out
global uniform int debug_view;
const int HIDE_BITS = 4 | 268435456;

// UV.x: which layer a vertex belongs to (ClassicRig._light_room_mesh)
const float AIR = 0.0;
const float PANEL = 1.0;
// the dark arch round the track: metres from the track's middle where the light starts and is full, and how much of its
// height counts as distance (under 1 a tall arch)
const vec2 ARCH = vec2(3.0, 7.0);
const float ARCH_HEIGHT = 0.6;
// the light's outer end, as parts of the room's half width: full up to x, gone at y
const vec2 END = vec2(0.72, 0.98);
// 1. how bright a lamp's core is, its rim's share of that, and how far the core goes toward white
const float PANEL_LIGHT = 0.85;
const float PANEL_RIM = 0.8;
const float PANEL_WHITE = 0.7;
// 2. how much light a metre of air sends to the eye; how fast it fades going down (per metre), the low fog's extra
// density and how fast that thins going up (per metre); half its depth along the track at the panel (metres; the room's
// half depth at the floor); the samples along the line of sight
const float AIR_LIGHT = 0.12;
const float AIR_FADE = 0.09;
const float LOW_FOG = 0.5;
const float LOW_FOG_FADE = 0.35;
const float AIR_TOP_DEPTH = 1.5;
const int AIR_STEPS = 6;
// 3. how deep the fog's waves are, how long the large ones are (per metre), how much smaller the small ones, and how
// fast they drift (per second)
const float MASS = 0.8;
const vec3 MASS_SCALE = vec3(0.35, 0.3, 0.4);
const float MASS_SMALL = 2.3;
const float MASS_SPEED = 0.15;
// 4. the noise's repeats per metre across and up, and its drift per second, where the line of sight enters the block (xy)
// and VAPOUR_DEPTH metres farther along the track (zw)
const vec4 VAPOUR_SCALE = vec4(0.020, 0.034, 0.036, 0.055);
const vec4 VAPOUR_DRIFT = vec4(0.006, -0.008, -0.009, -0.014);
const float VAPOUR_DEPTH = 5.0;
// how far a metre along the track shifts the noise across (metres), so the rooms differ, and how far the near wisps bend
// the deep ones (parts of a repeat)
const float VAPOUR_SHIFT = 0.37;
const float VAPOUR_CURL = 0.25;
// the noise values where a gap ends and where a wisp is full, and how much of its light the air has in a gap and in a
// wisp (about 1 on average, so a room is as bright as without them)
const vec2 VAPOUR_EDGE = vec2(0.2, 0.85);
const vec2 VAPOUR_LIGHT = vec2(0.25, 1.75);
// 5. how bright the pool on the floor is
const float POOL_LIGHT = 0.22;
// how much of the air and the pool is lost on the way to the eye, per metre (the lamps, small and hot, shine through)
const float AIR_LOSS = 0.012;

varying vec3 light;
// where the noise is read, near (xy) and deep (zw), and how much of the vapour shows (only on the air)
varying vec4 vapour_uv;
varying float vapour_share;

// How much of the light reaches this far across the room: none in the arch over the track, soft at the room's ends.
// p from the room's centre, world the same point.
float across(vec3 p, vec3 world) {
	vec2 from_track = vec2(track_xz(world).x, (p.y + half_size.y) * ARCH_HEIGHT);
	return smoothstep(ARCH.x, ARCH.y, length(from_track)) * (1.0 - smoothstep(END.x, END.y, abs(p.x) / half_size.x));
}

// 3. the fog's waves at a point, one size, -1 to 1.
float waves(vec3 w) {
	return sin(w.x + w.y + TIME * MASS_SPEED) * sin(w.z - w.y * 1.7 - TIME * MASS_SPEED * 0.7);
}

// 2 and 3. How much lit fog hangs at p (from the room's centre; world the same point).
float air(vec3 p, vec3 world) {
	float down = half_size.y - p.y;
	float up = half_size.y + p.y;
	float z = p.z / mix(AIR_TOP_DEPTH, half_size.z, down / (2.0 * half_size.y));
	float along = max(1.0 - z * z, 0.0);
	vec3 w = world * MASS_SCALE;
	float mass = 1.0 + MASS * (waves(w) + 0.5 * waves(w.yzx * MASS_SMALL)) / 1.5;
	return along * along * (exp(-down * AIR_FADE) + LOW_FOG * exp(-up * LOW_FOG_FADE)) * across(p, world) * mass;
}

// 4. How much of its light the air has at this pixel.
float vapour() {
	float near = texture(noise, vapour_uv.xy).r;
	float deep = texture(noise, vapour_uv.zw + near * VAPOUR_CURL).r;
	return mix(VAPOUR_LIGHT.x, VAPOUR_LIGHT.y, smoothstep(VAPOUR_EDGE.x, VAPOUR_EDGE.y, (near + deep) * 0.5));
}

void vertex() {
	vapour_uv = vec4(0.0);
	vapour_share = 0.0;
	// INSTANCE_CUSTOM.x: how lit this room is (0 while its scaffold is hoisted)
	float lit = INSTANCE_CUSTOM.x;
	vec3 centre = MODEL_MATRIX[3].xyz;
	vec3 world = VERTEX + centre;
	vec3 ray = world - CAMERA_POSITION_WORLD;
	if (UV.x == AIR) {
		// from the near face to where the line of sight leaves the block
		vec3 out_at = (sign(ray) * half_size - VERTEX) / ray;
		vec3 leg = ray * (clamp(min(out_at.x, min(out_at.y, out_at.z)), 0.0, 1.0) / float(AIR_STEPS));
		float amount = 0.0;
		for (int i = 0; i < AIR_STEPS; i++) {
			vec3 along = leg * (float(i) + 0.5);
			amount += air(VERTEX + along, world + along);
		}
		light = light_color.rgb * (amount * length(leg) * AIR_LIGHT);
		vec3 deep = world + ray * (VAPOUR_DEPTH / max(abs(ray.z), 0.001));
		vapour_uv = vec4(world.x + world.z * VAPOUR_SHIFT, world.y, deep.x + deep.z * VAPOUR_SHIFT, deep.y) * VAPOUR_SCALE
				+ TIME * VAPOUR_DRIFT;
		vapour_share = vapour_on;
	} else if (UV.x == PANEL) {
		float peak = max(light_color.r, max(light_color.g, light_color.b));
		light = mix(light_color.rgb, vec3(peak), PANEL_WHITE * UV.y) * (PANEL_LIGHT * mix(PANEL_RIM, 1.0, UV.y));
	} else {
		float z = VERTEX.z / half_size.z;
		light = light_color.rgb * (across(VERTEX, world) * (1.0 - z * z) * (1.0 - z * z) * POOL_LIGHT);
	}
	light *= lit * (UV.x == PANEL ? 1.0 : exp(-length(ray) * AIR_LOSS));
	if (lit <= 0.0 || (debug_view & HIDE_BITS) != 0) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	ALBEDO = max(fog_dither(light * mix(1.0, vapour(), vapour_share), FRAGCOORD.xy), 0.0);
	ALPHA = 0.0;
}

shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;

// Henge's strips up the slabs' inner edges (HengeRig.gd): each takes the map's left lasers' colour when its slab stands
// left of where the track points now, the right lasers' when right (owner, 2026-10-29), so left stays left of where the
// notes come from as the track turns. Off (black) stays black.
// The build-up lights the slabs one by one round the ring (lit: the share of the ring lit, from straight ahead outward
// to both sides alike, meeting behind; EventDriver._update_henge), each fading in over its own step so nothing flashes.
// The slabs wear it too (slab_width above 0): black, lit beside each strip by that strip's light (strip_glow.gdshaderinc).
// Mirrored (owner, 2026-10-31): the one-way sweep left the left half dark outside a build-up or drop. BLOCKOUT, untuned.
#include "res://game/env/track_turn.gdshaderinc"
#include "res://game/env/strip_glow.gdshaderinc"
// the lane's way from the player (xy) and how dark the notes' zone round it is (z), EventDriver's
global uniform vec4 lane_air;
uniform vec4 left_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 right_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float lit = 1.0;
// slabs from straight ahead to behind on each side (HengeRig.SLAB_COUNT / 2): each fades in over its share of `lit`
const float SIDE_SLABS = 12.0;
// on a slab: its width in metres; 0 on the strips
uniform float slab_width = 0.0;
// the slabs' faces washed from a lamp along their feet, in the diagonal lasers' light (eased: EventDriver._wash): the
// slab's height and the lamp's, in metres, the lamp's share of the slab's width, how far up its light carries and how
// bright it lands, and how much of it is left at the slab's edges, which the strips light
uniform vec4 foot_light = vec4(0.0, 0.0, 0.0, 1.0);
uniform float slab_height = 120.0;
const float LAMP_HEIGHT = 0.8;
const float LAMP_WIDTH = 0.7;
const float FOOT_CARRY = 22.0;
const float FOOT_WASH = 0.5;
const float FOOT_EDGE = 0.35;
// how far a strip's bright light carries on the slab, in metres
const float GLOW_REACH = 0.8;
// the edges are thin lines of the light's own colour, no white core, dimmer than a wall to dodge and gone by EDGE_TOP
// metres up; the slab behind the lane's end, where the notes come out, stays black: from NOTE_ZONE.y to NOTE_ZONE.x (cosines
// of 9 and 5 degrees from the lane's way, lane_air) (stage review, 2026-12-24). Untuned.
const float EDGE_LIGHT = 1.0;
const float EDGE_TOP = 75.0;
const vec2 NOTE_ZONE = vec2(0.9962, 0.9877);

varying vec3 color;
varying float across;
varying float inner_face;
// 0 on the slab behind the lane's end, 1 on the others
varying float clear;
// metres up the slab
varying float height;

// the lighting runs round from straight ahead to this far either side (radians, 60 deg), everything beyond lit with
// the last: round to behind, the build-up played out where the player can't see it (stage review, 2026-12-24)
const float VIEW_REACH = 1.0471976;

void vertex() {
	across = VERTEX.x * 2.0;
	height = (VERTEX.y + 0.5) * slab_height;
	inner_face = step(0.5, NORMAL.z);
	// the strip's middle, in the unturned track's space: left of the track's line or right of it; on a slab, each side's
	// own strip
	vec3 centre = (MODEL_MATRIX * vec4(slab_width > 0.0 ? sign(VERTEX.x) * 0.5 : 0.0, 0.0, 0.0, 1.0)).xyz;
	color = track_xz(centre).x < 0.0 ? left_color.rgb : right_color.rgb;
	// its place round the ring, 0 straight ahead (-z) to 1 at VIEW_REACH and beyond, from the player's standing point;
	// the slab behind is full at lit 1
	float around = min(abs(atan(centre.x, TRACK_PIVOT_Z - centre.z)) / VIEW_REACH, 1.0);
	color *= clamp((lit * (1.0 + 1.0 / SIDE_SLABS) - around) * SIDE_SLABS, 0.0, 1.0);
	vec2 way = normalize(MODEL_MATRIX[3].xz - CAMERA_POSITION_WORLD.xz);
	clear = 1.0 - smoothstep(NOTE_ZONE.y, NOTE_ZONE.x, dot(way, lane_air.xy)) * lane_air.z;
	color *= clear;
}

void fragment() {
	float edge = EDGE_LIGHT * (1.0 - smoothstep(0.0, EDGE_TOP, height));
	if (slab_width > 0.0) {
		vec3 wash = foot_light.rgb * (exp(-height / FOOT_CARRY) * FOOT_WASH * mix(1.0, FOOT_EDGE, across * across));
		vec3 lamp = strip_light(foot_light.rgb, height / LAMP_HEIGHT * 2.0 - 1.0);
		wash = height < LAMP_HEIGHT && abs(across) < LAMP_WIDTH ? lamp : wash;
		ALBEDO = (strip_glow(color, (1.0 - abs(across)) * slab_width * 0.5, GLOW_REACH) * edge + wash * clear) * inner_face;
	} else {
		ALBEDO = color * (edge * (1.0 - across * across));
	}
}

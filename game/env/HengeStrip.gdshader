shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;

// Henge's strips up the slabs' inner edges (HengeRig.gd): each takes the map's left lasers' colour when its slab stands
// left of where the track points now, the right lasers' when right (owner, 2026-10-29), so left stays left of where the
// notes come from as the track turns. Off (black) stays black. A white-hot line up its middle.
// The build-up lights the slabs one by one round the ring (lit: the share of the ring lit, from straight ahead outward
// to both sides alike, meeting behind; EventDriver._update_henge), each fading in over its own step so nothing flashes.
// The slabs wear it too (slab_width above 0): black, lit beside each strip by that strip's light (strip_glow.gdshaderinc).
// Mirrored (owner, 2026-10-31): the one-way sweep left the left half dark outside a build-up or drop. BLOCKOUT, untuned.
#include "res://game/env/track_turn.gdshaderinc"
#include "res://game/env/strip_glow.gdshaderinc"
uniform vec4 left_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 right_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float lit = 1.0;
// slabs from straight ahead to behind on each side (HengeRig.SLAB_COUNT / 2): each fades in over its share of `lit`
const float SIDE_SLABS = 12.0;
// on a slab: its width in metres; 0 on the strips
uniform float slab_width = 0.0;
// how far a strip's bright light carries on the slab, in metres
const float GLOW_REACH = 0.8;

varying vec3 color;
varying float across;
varying float inner_face;

void vertex() {
	across = VERTEX.x * 2.0;
	inner_face = step(0.5, NORMAL.z);
	// the strip's middle, in the unturned track's space: left of the track's line or right of it; on a slab, each side's
	// own strip
	vec3 centre = (MODEL_MATRIX * vec4(slab_width > 0.0 ? sign(VERTEX.x) * 0.5 : 0.0, 0.0, 0.0, 1.0)).xyz;
	color = track_xz(centre).x < 0.0 ? left_color.rgb : right_color.rgb;
	// its place round the ring, 0 straight ahead (-z) to 1 behind on either side, from the player's standing point;
	// the slab behind is full at lit 1
	float around = abs(atan(centre.x, TRACK_PIVOT_Z - centre.z)) / 3.14159265359;
	color *= clamp((lit * (1.0 + 1.0 / SIDE_SLABS) - around) * SIDE_SLABS, 0.0, 1.0);
}

void fragment() {
	if (slab_width > 0.0) {
		ALBEDO = strip_glow(color, (1.0 - abs(across)) * slab_width * 0.5, GLOW_REACH) * inner_face;
	} else {
		ALBEDO = strip_light(color, across);
	}
}

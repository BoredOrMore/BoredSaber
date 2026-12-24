shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
#include "res://game/env/portal_mask.gdshaderinc"
// Notes keep their own colour whatever the stage's lights do, as Beat Saber's notes do (their shaders carry their own
// fixed light, BSMG notes guide): no haze or light colour in the reflections, and no fog (owner, 2026-10-26: notes
// tinted by the stage and its haze were harder to read).

// The look is a block of glass round a glowing core: note_gloss.gdshaderinc, with the arrow and dot below, on the core. The
// scene has no lights, so the glass has its own.
// Darker Notes: the body colour's HSV value is capped here, so hue and saturation stay (1.0 = off)
global uniform float note_max_value;
// DebugView.PLAIN_NOTES draws notes in their flat colour
global uniform int debug_view;
#include "res://game/notes/BeepCube/note_gloss.gdshaderinc"
// the arrow and the dot: how far they go toward white, their brightness, and their halo's brightness and reach (metres)
const float MARK_WHITE = 0.75;
const float MARK_GAIN = 1.4;
const float MARK_HALO = 0.5;
const float MARK_HALO_REACH = 0.04;
// the round mesh (tools/models/note_round.py): its half size, how round its edges are, and its core's half size
const vec3 ROUND_SIZE = vec3(0.25);
const float ROUND_CORNER = 0.0875;
const vec3 ROUND_CORE = vec3(0.173);
const float DOT_RADIUS = 0.054;
// the arrow, drawn from its shape (a signed distance) so its edge stays sharp however close the note comes. From the face's
// middle, y up (metres): half its width, how steeply the V falls, the point at the bottom, the inner corner on top, and
// the flat top of the wings
const float ARROW_HALF_WIDTH = 0.133;
const float ARROW_SLOPE = 0.5;
const float ARROW_TIP_Y = 0.034;
const float ARROW_NOTCH_Y = 0.105;
const float ARROW_TOP_Y = 0.138;

// how far p is outside the arrow (metres, negative inside)
float arrow_distance(vec2 p) {
	float x = abs(p.x);
	float slope_len = sqrt(1.0 + ARROW_SLOPE * ARROW_SLOPE);
	float side = x - ARROW_HALF_WIDTH;
	float bottom = (ARROW_TIP_Y + ARROW_SLOPE * x - p.y) / slope_len;
	float top = p.y - ARROW_TOP_Y;
	float notch = (p.y - ARROW_NOTCH_Y - ARROW_SLOPE * x) / slope_len;
	return max(max(side, bottom), max(top, notch));
}

uniform vec4 color : source_color;

uniform float metallic;
uniform float roughness;
uniform float sub_emission_energy;

uniform bool cutted = false;
uniform float cut_vanish = 0.0;
uniform float cut_white_margin = 0.04;
// A cut half's cut edge glows white-hot and cools to the note's colour as the half flies off (1 to 0, CutPiece);
// the inside seen through the cut is dark, as in Beat Saber, glowing only at the cut.
uniform float cut_glow = 1.0;
const float CUT_EDGE_GAIN = 1.5;
const float CUT_INSIDE_DARK = 0.12;

uniform bool is_dot = false;
uniform bool arrows_enabled = true;
uniform bool is_chain_head = false;

uniform vec3 cut_plane_normal = vec3(0,0,0);
uniform float cut_plane_dist = 0;

varying float cut_interp;
varying float chain_interp;
varying vec3 local_pos;
// toward the eye, along the note's own axes
varying vec3 local_eye;
void vertex() {
	local_pos = VERTEX;
	local_eye = (CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz) * mat3(MODEL_MATRIX);
	if (is_chain_head) {
		chain_interp = 0.1 + VERTEX.y;
	}
	if (cutted) {
		cut_interp = dot(VERTEX, cut_plane_normal) - cut_plane_dist - cut_vanish;
	}
}

void fragment() {
	// one screen pixel on the note; taken before any branch or discard
	vec3 pixel_size = fwidth(local_pos);
	float pixel = max(pixel_size.x, max(pixel_size.y, pixel_size.z));
	// Discard all pixels "in the cut"
	if (
		(cutted && cut_interp < 0.0)
		|| (is_chain_head && chain_interp < 0.0)
	) {
		discard;
	}

	if ((debug_view & 2) != 0) {
		ALBEDO = color.rgb;
	} else if (FRONT_FACING) {
		vec3 body = color.rgb * min(1.0, note_max_value / max(max(color.r, color.g), max(color.b, 1e-4)));
		vec3 seen;
		float front;
		vec3 base = note_glass(body, local_pos, -normalize(local_eye), ROUND_SIZE, ROUND_CORNER, ROUND_CORE,
				block_studio(mat3(MODEL_MATRIX)), pixel, seen, front);
		if ((is_dot || arrows_enabled) && front > 0.0) {
			float outside = is_dot ? length(seen.xy) - DOT_RADIUS : arrow_distance(seen.xy);
			float halo = clamp(1.0 - outside / MARK_HALO_REACH, 0.0, 1.0);
			base += body * halo * halo * MARK_HALO * front;
			base = mix(base, mix(body, vec3(1.0), MARK_WHITE) * MARK_GAIN, clamp(0.5 - outside / pixel, 0.0, 1.0) * front);
		}

		if (is_chain_head) {
			base += vec3( smoothstep(cut_white_margin+0.01,cut_white_margin,chain_interp) );
		}

		if (cutted){
			// soft glowing margin along the cut
			base += mix(color.rgb, vec3(1.0), cut_glow) * (CUT_EDGE_GAIN * (0.5 + cut_glow))
				* smoothstep(cut_white_margin + 0.01, cut_white_margin, cut_interp);
			// hard white margin
			//base += vec3( float(cut_white_margin < cut_interp) );
		}
		ALBEDO = base;
	} else if (cutted) {
		// the inside, seen through the cut: dark, lit along the cut's edge
		float edge = smoothstep(cut_white_margin * 2.0, 0.0, cut_interp);
		ALBEDO = color.rgb * CUT_INSIDE_DARK + mix(color.rgb, vec3(1.0), cut_glow) * edge * (0.5 + cut_glow);
	} else {
		ALBEDO = vec3(1.0);
	}
	// mixed reality: beyond the room's walls, only through a portal (portal_mask.gdshaderinc); last, after the derivatives
	if (!portal_mask_shows(CAMERA_POSITION_WORLD, (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz)) {
		discard;
	}
}

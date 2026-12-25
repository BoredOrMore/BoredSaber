shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
#include "res://game/env/portal_mask.gdshaderinc"
// Notes keep their own colour whatever the stage's lights do, as Beat Saber's notes do (their shaders carry their own
// fixed light, BSMG notes guide): no haze or light colour in the reflections, and no fog (owner, 2026-10-26: notes
// tinted by the stage and its haze were harder to read).

// The look is glossy plastic as in Beat Saber: note_gloss.gdshaderinc, with the arrow and dot below (the older Solid
// and Neon looks were removed, owner 2026-10-31). The scene has no lights, so the gloss fakes its own.
// Darker Notes: the body colour's HSV value is capped here, so hue and saturation stay (1.0 = off)
global uniform float note_max_value;
// DebugView.PLAIN_NOTES draws notes in their flat colour
global uniform int debug_view;
// a blurred copy of the arrow drawn under it as a faint halo, using a smaller mipmap of the same texture
const float ARROW_HALO_BLUR = 3.0;

#include "res://game/notes/BeepCube/note_gloss.gdshaderinc"
// the glossy look's arrow and dot: how far the core goes toward white, its brightness, the halo's, and the dot's disc
// (the texture's dot is a ring; Beat Saber's is solid) in the dot's UVs: its centre and radius, and its soft edge
const float MARK_WHITE = 0.75;
const float MARK_GAIN = 1.4;
const float MARK_HALO = 0.6;
const vec2 DOT_CENTRE = vec2(0.75, 0.25);
// the round mesh's bevels (tools/models/note_round.py: flat to 0.1625, rounded out to 0.25)
const vec3 ROUND_SIZE = vec3(0.25);
const float ROUND_BEVEL_START = 0.16;
const float ROUND_BEVEL_FULL = 0.21;
const float DOT_RADIUS = 0.065;
const float DOT_EDGE = 0.01;
// the arrow, drawn from its shape (a signed distance) so its edge stays sharp however close the note comes; the texture
// only gives the halo. In the texture's UVs (traced from BeepCubeEmission.png, the same chevron): its middle, half its
// width, how steeply the V falls, the point at the bottom, the inner corner on top, and the flat top of the wings
const float ARROW_CENTRE_X = 0.25;
const float ARROW_HALF_WIDTH = 0.16;
const float ARROW_SLOPE = 0.5;
const float ARROW_TIP_Y = 0.1875;
const float ARROW_NOTCH_Y = 0.1016;
const float ARROW_TOP_Y = 0.0625;
// the arrow is drawn lower and narrower than in the texture, inside the face's glass panel (note_face): how much lower, and
// the texture's half width, to fit the halo to it
const float ARROW_DROP = 0.022;
const float ARROW_TEXTURE_HALF_WIDTH = 0.1875;

// the middle one of the three values
float middle(vec3 v) {
	return v.x + v.y + v.z - max(v.x, max(v.y, v.z)) - min(v.x, min(v.y, v.z));
}

// how far uv is outside the arrow, in UV units (negative inside)
float arrow_distance(vec2 uv) {
	float x = abs(uv.x - ARROW_CENTRE_X);
	float slope_len = sqrt(1.0 + ARROW_SLOPE * ARROW_SLOPE);
	float side = x - ARROW_HALF_WIDTH;
	float bottom = (uv.y + ARROW_SLOPE * x - ARROW_TIP_Y) / slope_len;
	float top = ARROW_TOP_Y - uv.y;
	float notch = (ARROW_NOTCH_Y - ARROW_SLOPE * x - uv.y) / slope_len;
	return max(max(side, bottom), max(top, notch));
}

uniform vec4 color : source_color;
uniform sampler2D texture_emission : hint_default_black;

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
	// one screen pixel in UV units, for the arrow's edge, and on the note, for its face's lines; taken before any branch or
	// discard
	vec2 uv_pixel = fwidth(UV);
	vec3 pixel = fwidth(local_pos);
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
		vec3 world_normal = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		vec3 view_world = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
		float bevel = smoothstep(ROUND_BEVEL_START, ROUND_BEVEL_FULL, middle(abs(local_pos)));
		float light = note_face(local_pos, local_eye, ROUND_SIZE, 1.0, max(pixel.x, max(pixel.y, pixel.z)));
		vec3 base = note_gloss(body, light, world_normal, view_world, bevel);
		if (is_dot || arrows_enabled) {
			vec2 dot_uv = vec2(UV.x+0.5, UV.y);
			vec2 mark_uv = is_dot ? dot_uv : UV - vec2(0.0, ARROW_DROP);
			float mark = is_dot ? smoothstep(DOT_RADIUS + DOT_EDGE, DOT_RADIUS, distance(dot_uv, DOT_CENTRE))
				: clamp(0.5 - arrow_distance(mark_uv) / max(uv_pixel.x, uv_pixel.y), 0.0, 1.0);
			vec2 halo_uv = mark_uv;
			if (!is_dot) {
				halo_uv.x = ARROW_CENTRE_X + (mark_uv.x - ARROW_CENTRE_X) * ARROW_TEXTURE_HALF_WIDTH / ARROW_HALF_WIDTH;
			}
			float halo = texture(texture_emission, halo_uv, ARROW_HALO_BLUR).r;
			base += body * halo * MARK_HALO;
			base = mix(base, mix(body, vec3(1.0), MARK_WHITE) * MARK_GAIN, mark);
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

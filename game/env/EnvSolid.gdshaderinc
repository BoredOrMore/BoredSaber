// Dark solid scenery (tunnel frames, rings, floor lines, buildings), drawn as Beat Saber's: dark matte metal that
// takes on the colour of the lights that are on, so the whole set turns red or blue with the show. In layers:
//   1. base: the dark metal (albedo)
//   2. form: faces shaded by which way they point, as if lit from above (top lighter, bottom darker)
//   3. light spill: the lights' colour (env_light, set by EventDriver) on every face, more on faces turned toward
//      the track, where the lights are
//   4. lit edge (rings only): the hole's edge glows in the lights' colour, like the lit edge of a real ring. It is
//      light, so it goes on after the haze and the haze only dims it
//   5. haze: fades into the air's colour with distance and more so near the floor (Quilez, "Better fog", 2010).
//      Rings take less of it, so they stay dark shapes against the sky instead of turning haze-grey (headset,
//      2026-10-24: at 30 m the full haze left them flat grey and hid their lit edge)
//   6. vents (Metal Factory's wall panels only): the louvers the model marks in vertex colour (green the upper row,
//      blue the lower, tools/models/wall_kit.py) glow in their light group's colour, set each frame by the rig: the
//      upper row in vent_upper_color, the lower in vent_left_color or vent_right_color by the panel's wall (which side
//      of the track its origin is; MultiMesh custom data would do, but in the Compatibility renderer turning it on lost
//      the mesh's vertex colours, desktop capture 2026-10-25). A white-hot line along each louver, its colour
//      at its edges, and its light on the panel round it (strip_glow.gdshaderinc). Light, so after the haze, which only
//      dims it; black on every other material (the colours default to black)
//   7. ambient occlusion: models bake it into vertex colour red (tools/models/model_export.py; green and blue are the
//      vents' marks); it darkens the metal, form, spill and sheen in creases and where pieces meet. A mesh without vertex
//      colours (plain boxes, older meshes) reads white, so it isn't darkened
//   8. metal sheen (matcap, metal > 0: Metal Factory's metal pieces): a small grey picture of a lit sphere
//      (tools/make_matcap.py) looked up by the face's view-space normal, giving a soft highlight from above and a rim
//      toward grazing angles, as polished metal shows. Grey only: tinted with a neutral grey and the lights' colour
//      (env_light), kept well under the fixtures in the brightness order (Light rules 1, 3 and 4). Off (0) elsewhere
//   2b. Night City's canyon (side_shade, depth_shade > 0; 0 elsewhere): upright faces turned along the track darker
//      than faces turned to it, so pilasters and setbacks read in relief, and walls darker toward the street than
//      at their top (window_span), as the canyon's floor in shadow
//   5b. a stage's own fog (canyon_fog.w > 0: Night City's canyon): a thick layer measured from canyon_fog.x (the
//      cloud sea's level, CloudSea.gdshader), canyon_fog.y per metre there, thinning by canyon_fog.z per metre going up,
//      so the towers' feet vanish into it where the clouds meet them; its density rolls with a slow drifting noise
//      (fog_roll), so its edge moves instead of lying flat. Per vertex like the rest of the haze: NightCityRig cuts its
//      boxes at heights close together near the clouds (FOG_CUTS), so the faces have vertices where the fog changes
//      (per pixel cost ~4 ms with the windows in real play, 2026-10-26)
//   9. windows (windows > 0: Night City's canyon, NightCityRig): real-size windows on the buildings' upright faces
//      farther than window_min_x from the track, worked out per pixel from the face's position (a texture or vertex
//      mask would need too many vertices for towers of 57 floors): WINDOW_PITCH apart, FLOOR_HEIGHT a floor, each
//      room lit or not by a hash. window_level (0-1, the show's build-up) lights the rooms in order, bottom to top and
//      near before far; window_glow dims them in quiet parts but never to dark; the colour is the map's light colour
//      on that side of the track (window_left_color, window_right_color) with a warm room tint. Where a room is
//      smaller than a pixel the windows blend into their average, so far walls don't sparkle. Light, after the haze,
//      kept well under the notes (Light rule 1)
//   10. soft far edges (SHELL: Night City's landmark and tower bodies, Henge's slabs, Neon Grid's arches, Pulse Void's
//      rim): a second, see-through copy of a box, blown up and drawn from inside (only its back faces, so the box itself hides it wherever the box shows), whose
//      pixels fade out with how far their line of sight passes from the box (silhouette_gap), so a far box's outline
//      melts into the sky over SHELL_BLUR_ANGLE, as distant things blur in the air, with no read of the screen (rule
//      10). Its colour is the box's own at the outline (a side face's form). Nothing from SHELL_NEAR in, full at
//      SHELL_FAR. Boxes only (BoxMesh, scaled and turned, not sheared)
//   11. portal mask (PORTAL_MASK: the track's pieces, TrackDeck, the only scenery mixed reality shows): drops what the
//      room's walls hide (portal_mask.gdshaderinc). Only there, as the discard it needs stops the GPU's early depth test
//      for the whole material
//   12. room light (ROOMS: Classic's tunnel): the light of the rooms of lit air under the scaffolds (LightRoom.gdshader)
//      landing on the walls, ribs and floor round them, from the nearest point of the block of air they fill, so the
//      tunnel is lit where the light is and dark elsewhere
//   13. seam light (SEAMS: Pulse Void's dish panels): the seam strips' light (ArchStrip.gdshader) on the panel each one
//      sits on and on the next panel out, lit and dark with its strip (level, drop)
//   14. floodlights (FLOODS: Neon Grid's arches and crane): a wash up from every footing, and one down from the crane
//   17. hall shading (METAL: Metal Factory's walls): the side walls darker toward the floor, as their light comes from the
//      windows high up, and walls and vault darker down the hall (stage review, 2026-12-24)
//   16. street light (CANYON): the light of the street under the cloud sea, up the towers' faces out of the clouds and in
//      the fog between them, an area of light from below (owner, 2026-12-25); per vertex, NightCityRig's FOG_CUTS
//   15. beacons (BEACONS: Pulse Void's dish panels): the rim masts' light on the dish, a colour for each side of the track
// The scene has no real lights (AGENTS.md "Light", rule 10), so layers 2-4 are faked here. Everything but the edge's
// falloff is worked out per vertex: the faces are flat, so per pixel would give the same picture. Values untuned.
// Each stage's shader (EnvSolid*.gdshader) defines only the layers it uses, so the GPU runs none of the others: one
// shader with them all cost Night City ~4 ms and Metal Factory ~3 ms a frame (bench, 2026-10-26). RING: 4;
// VENTS: 6; METAL: 8, 17; CANYON: 2b, 5b and 16, with WINDOWS 9; SHELL: 10; PORTAL_MASK: 11; ROOMS: 12; SEAMS: 13; FLOODS: 14; BEACONS: 15. A layer left out is the same as its uniforms at their off values.

global uniform vec4 env_haze;
global uniform vec4 env_light;
#ifdef PORTAL_MASK
#include "res://game/env/portal_mask.gdshaderinc"
// mixed reality: true for what runs into the room from a portal (the track's curbs, TrackDeck), false for what shows
// only through one
uniform bool portal_room_side = false;
#endif
#include "res://game/env/fog_light.gdshaderinc"
#ifdef CANYON
#include "res://game/env/vapour.gdshaderinc"
#endif
#include "res://game/env/height_fog.gdshaderinc"
#if defined(VENTS) || defined(SEAMS)
#include "res://game/env/strip_glow.gdshaderinc"
#endif
// DebugView.RINGS leaves these out (no area, so nothing is drawn); DebugView.FLAT_SCENERY draws them one flat colour
global uniform int debug_view;

// 1. base
uniform vec4 albedo : source_color = vec4(0.094, 0.094, 0.094, 1.0);

// 2. form: brightness of a face pointing straight up, sideways and straight down
const float FORM_TOP = 1.0;
const float FORM_SIDE = 0.7;
const float FORM_BOTTOM = 0.45;

// 3. light spill: how much of the lights' colour a face takes when turned away from the track and toward it.
// Kept low so scenery stays below fixtures and beams in the brightness order (AGENTS.md "Light", rule 1).
const float SPILL_AWAY = 0.04;
const float SPILL_TOWARD = 0.14;
// all of the spill, per material: lower for an environment whose large faces would otherwise read as grey sheets
uniform float light_spill = 1.0;
// the track's axis the lights gather around: x 0, this high (metres)
const float TRACK_AXIS_Y = 2.0;

#ifdef RING
// 4. lit edge: rings only. Half the size of the hole in the ring mesh's own units (game/data/ring.obj: 0.936);
// 0 leaves the edge off.
uniform float ring_hole = 0.0;
// how much of the lights' colour the very edge takes, and how tight the glow hugs it (higher = thinner)
const float EDGE_LIGHT = 0.7;
const float EDGE_TIGHTNESS = 2.0;
#endif

#ifdef SEAMS
// 13. seam light: the strips' colour and how far in from the rim they are lit (as ArchStrip.gdshader's), a strip's
// width in metres, the dish's radius, its rings' width and one ring's share of the order; how far a strip's bright light
// carries, in metres
uniform vec4 light_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float level = 0.0;
uniform float drop = 0.0;
uniform float seam_width = 1.2;
uniform vec3 seam_dish = vec3(250.0, 16.43, 0.0714);
const float SEAM_REACH = 1.0;
const float SEAM_ORDER_SLACK = 0.001;
// near the rim every second ring has no strip (PulseVoid.has_seam)
const float SEAM_THIN = 4.0;
#endif

#ifdef METAL
// 17. hall shading: the share of their light the side walls keep at the floor and the hall's walls and vault at its far end
// ((1, 1) is off), where the side walls start, how high the vault does, how high up the walls are fully lit, and how long
// the hall is (metres)
uniform vec2 hall_shade = vec2(1.0);
const float HALL_SIDE_X = 15.0;
const float HALL_OVER_Y = 16.0;
const float HALL_LIT_Y = 14.0;
const float HALL_LENGTH = 68.0;
#endif

#ifdef VENTS
// 6. vents: the light groups' colours (black is off) and how bright the louvers burn
uniform vec4 vent_upper_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 vent_left_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 vent_right_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
// the same colours eased over time, for the light on the panel: a wide area glides, it doesn't flash with the louvers
// (Light rule 8)
// the run-up to a drop: lit from the far end up to world z vent_fill_to, as WindowShaft.gdshader's fill_to and fill are
uniform float vent_fill_to = 0.0;
uniform vec2 vent_fill = vec2(0.0);
const float VENT_FILL_REST = 0.15;
const float VENT_FILL_SOFT = 8.0;
uniform vec4 vent_upper_glow : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 vent_left_glow : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 vent_right_glow : source_color = vec4(0.0, 0.0, 0.0, 1.0);
const float VENT_GLOW = 1.0;
// the louvers' rows up the panel (tools/models/wall_kit.py PANEL, LOUVERS): the rows' spacing, how many, the first of
// the upper group, half a louver's height and length; how far a louver's bright light carries on the panel. In metres
const float VENT_PITCH = 1.52;
const float VENT_ROWS = 4.0;
const float VENT_UPPER_ROW = 3.0;
const vec2 VENT_HALF = vec2(0.125, 3.0);
const float VENT_REACH = 0.18;
#endif

#ifdef ROOMS
// 12. room light: the rooms' light (their colour, times how many of them are lit), the block of air they fill (half its
// width and its top, and the middle and half length of its run along the track, metres), how far the light carries
// and how bright it lands. What stands inside the block (the unlit scaffolds) stays a dark shape in front of the light
uniform vec4 room_light = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 room_block = vec4(0.0);
const float ROOM_CARRY = 14.0;
const float ROOM_WASH = 0.3;
#endif
#ifdef FLOODS
// 14. floodlights: the footings' light and the crane's (their colours, eased: EventDriver._wash) and where the crane's
// hang; how far each carries, metres up from the ground and metres from the crane, how bright they land, and what of
// them the faces turned away from the track's start still get
uniform vec4 footing_light = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 crane_light = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec3 crane_at = vec3(0.0);
const float FOOTING_CARRY = 45.0;
const float CRANE_CARRY = 170.0;
const float FLOOD_WASH = 0.9;
const float FLOOD_AWAY = 0.25;
// and the light of the strip under each arch stone on that stone (ArchStrip.gdshader's light_color, level, drop and run),
// brightest beside it (stage review, 2026-12-24): how bright it lands and where the drop's run starts (NeonGridRig.DROP_FROM)
uniform vec4 light_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float level = 0.0;
uniform float drop = 0.0;
uniform vec2 run = vec2(0.0);
const float STRIP_WASH = 0.5;
const float STRIP_FROM = 760.0;
const float RUN_REST = 0.6;
const float RUN_WIDTH = 0.18;
#endif
#ifdef BEACONS
// 15. beacons: the left masts' light and the right ones' (eased: EventDriver._wash); how far it carries in from the rim,
// metres, and how bright it lands; the masts' angles from straight ahead, radians (the first, and the step between:
// PulseVoid.MAST_FROM_DEG, MAST_TO_DEG), where the last one's light ends, and how much dimmer the dish is between two
uniform vec4 beacon_left = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 beacon_right = vec4(0.0, 0.0, 0.0, 1.0);
const float BEACON_CARRY = 70.0;
const float BEACON_WASH = 1.0;
const float BEACON_FIRST = 0.349;
const float BEACON_STEP = 0.436;
const vec2 BEACON_END = vec2(1.3, 1.8);
const float BEACON_DIP = 0.6;
#endif

// 7. ambient occlusion: how much of the baked occlusion shows (0 none, 1 all)
const float AO_STRENGTH = 0.8;
#ifdef METAL
// 8. metal sheen: how much (0 off), the matcap picture, and the sheen's neutral grey and share of the lights' colour
uniform float metal = 0.0;
uniform sampler2D matcap : hint_default_black, filter_linear_mipmap;
const float METAL_GREY = 0.04;
const float METAL_LIGHT = 0.12;
#endif
#ifdef CANYON
// 9. windows: on (1) or off (0), the lights' colours either side, how far through the build-up the rooms are lit and how
// bright, the faces nearer the track than window_min_x left plain, and the street and top the rooms count up between
// 2b. the canyon's shading
uniform float side_shade = 0.0;
uniform float depth_shade = 0.0;
uniform float windows = 0.0;
uniform vec4 window_left_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 window_right_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float window_level = 0.0;
uniform float window_glow = 0.0;
uniform float window_min_x = 8.0;
uniform vec2 window_span = vec2(-45.0, 200.0);
// every this many cells along a wall a pilaster stands (Night City's canyon: cells 4k), so those cells get no window; 0 none
uniform int window_pier_cells = 0;
const float WINDOW_PITCH = 2.0;
const float FLOOR_HEIGHT = 3.5;
// the window inside its cell (parts of the cell, from the cell's corner), the rooms that ever light, the warm tint
const vec4 WINDOW_RECT = vec4(0.125, 0.25, 0.875, 0.85);
// from x to y metres the windows turn into their average (per vertex, no screen derivatives; owner 2026-10-26: from
// closer than before, which switched where a window was under about a pixel)
const vec2 WINDOW_FAR = vec2(90.0, 150.0);
const float WINDOW_OCCUPIED = 0.65;
const vec3 ROOM_WARM = vec3(1.0, 0.8, 0.6);
const float ROOM_WARMTH = 0.5;
// at most about the darker half of a note's face (0.5, note_gloss.gdshaderinc), so they stay the brightest (Light rule 1)
// 0.35 since the stage review (2026-12-24): at 0.6, warmed only a quarter, the windows matched the notes
const float WINDOW_LIGHT = 0.35;
// how the build-up orders the rooms: height, distance along the track (over WINDOW_REACH metres) and chance
const vec3 WINDOW_ORDER = vec3(0.6, 0.3, 0.1);
const float WINDOW_REACH = 200.0;
#endif

#ifdef SHELL
// 10. soft far edges: how wide the blur is as an angle (radians), and the distances it grows over (untuned)
const float SHELL_BLUR_ANGLE = 0.007;
const vec2 SHELL_NEAR_FAR = vec2(60.0, 200.0);
// the steps of the search for the line of sight's nearest pass to the box
const int SHELL_STEPS = 12;
// a flat colour for the outline instead of the shading, as much as its alpha: for boxes drawn flat (Henge's black
// slabs, whose haze would otherwise ring them in a light line)
uniform vec4 shell_color = vec4(0.0);
#endif

// 5. haze: per metre
uniform float fog_density = 0.015;
// how fast the extra floor haze thins out going up, per metre
uniform float floor_haze_falloff = 0.35;
// how much of the height fog the solids take: less than the air, so buildings and frames read as dark shapes
const float SOLID_HEIGHT_FOG = 0.55;
// the most of the haze distance and height fog give anything, so far scenery stays a dark shape against a black
// background instead of turning the fog's colour (owner, 2026-10-26: halved; the black background had too much fog colour)
const float FAR_HAZE_MAX = 0.6;
#ifdef CANYON
// 5b. a stage's own fog: [level, density there, thinning per metre up, how much], how much its density rolls
uniform vec4 canyon_fog = vec4(0.0);
uniform float fog_roll = 0.0;
// 16. the street's light (eased: EventDriver._wash), how far up it carries (metres), how bright it is on the walls and in
// the fog (with the density there), and what faces turned along the street take of it
uniform vec4 street_light : source_color = vec4(0.0, 0.0, 0.0, 1.0);
const float STREET_CARRY = 16.0;
const float STREET_WASH = 0.3;
const float STREET_FOG = 0.2;
const float STREET_ALONG = 0.4;
// 16. the steam climbing the walls in that light (vapour.gdshaderinc): the noise's repeats per metre along the wall and up,
// two sizes (xy, zw), its drift per second (it climbs, about 0.6 m/s), and the share of the street's light under which no
// steam is worked out
const vec4 WALL_STEAM_SCALE = vec4(0.016, 0.014, 0.027, 0.024);
const vec4 WALL_STEAM_DRIFT = vec4(0.003, -0.008, -0.004, -0.013);
const float WALL_STEAM_FROM = 0.06;
// the steam breaks up only near: all of it from x metres in, none from y on, where its wisps shrink to a busy pattern
// (the landmark, 800 m away, dazzled; owner, 2026-12-25) and the light in the haze stays smooth
const vec2 WALL_STEAM_FAR = vec2(40.0, 140.0);
varying vec3 street_air;
// where the steam is read, two sizes (xy, zw), and how much of the street's light is there
varying vec4 steam_uv;
varying float steam_from;
const float ROLL_SCALE = 0.04;
const float ROLL_SPEED = 0.12;
#endif
// the part of the haze the rings take
const float RING_FOG = 0.5;
// full haze from fade_z.x to fade_z.y metres out along the track (-z), for pieces that run on into the distance (the
// track's edges, TrackDeck.gd); off (0, 0) for the rest
uniform vec2 fade_z = vec2(0.0);
#include "res://game/env/track_turn.gdshaderinc"

varying float fog;
varying float form;
varying float spill;
#ifdef RING
// 1 at the ring's hole, 0 at its outside; 0 for anything that isn't a ring
varying float edge;
#endif
#ifdef VENTS
// 6. 1 on a louver; the place on the panel (up, along) in metres; the two rows' colours; 1 on faces turned outward
varying float louver;
varying vec2 vent_at;
varying vec3 vent_upper;
varying vec3 vent_lower;
varying float vent_out;
#endif
// 7. how lit this vertex is after its baked occlusion
varying float ao;
#ifdef SEAMS
// 13. how far down the panel from its outer edge (metres), the seam strips lighting it: its own and the next ring's in
varying float seam_at;
varying float seam_length;
varying vec2 seam_lit;
#endif
#ifdef ROOMS
// 12. how much of the rooms' light lands on this vertex
varying float wash;
#endif
#if defined(FLOODS) || defined(BEACONS) || defined(CANYON)
// 14, 15: the floodlights' and beacons' light landing here
varying vec3 flood_v;
#endif
// 5. the haze lit from the stage's key light, seen from the eye, per vertex like the rest of the haze (per pixel it cost
// Classic's song a share of the scenery's 0.5 ms shading, bench --only parts, 2026-11-04)
varying vec3 haze_v;
// where it is from the lane's way (lane_air_place)
varying vec3 lane_at;
#ifdef SHELL
// 10. the eye and this point in the box's own axes from its centre, and the box's half size, in metres
varying vec3 box_eye;
varying vec3 box_point;
varying vec3 box_half;
#endif
#ifdef CANYON
// 9. the position and the face's direction in the world, for the windows
varying vec3 world_pos;
varying vec3 world_normal;
#ifdef WINDOWS
// 0 near, where each window is drawn, to 1 far, where the windows' average is
varying float window_far;
#endif
#endif

// 5. how much of the haze covers a point at world, seen from cam
float fog_at(vec3 world, vec3 cam, float time) {
	float dist = length(world - cam);
	float distance_fog = 1.0 - exp(-fog_density * dist);
	float floor_haze = exp(-max(world.y, 0.0) * floor_haze_falloff);
	float f = clamp(distance_fog * mix(0.5, 1.0, floor_haze), 0.0, 1.0);
	// height fog lifts the solids' bottoms into the fog, but they stay darker than the air around them (silhouettes)
	f = min(max(f, height_fog(world, cam) * SOLID_HEIGHT_FOG), FAR_HAZE_MAX);
#ifdef CANYON
	if (canyon_fog.w > 0.0) {
		// 5b. the stage's own fog, its density rolling with two slow drifting waves
		vec3 p = world * ROLL_SCALE;
		float roll = sin(p.x * 1.3 + p.y * 0.7 + time * ROLL_SPEED) * sin(p.z * 1.1 - p.y * 0.9 - time * ROLL_SPEED * 0.8);
		float density = canyon_fog.y * max(1.0 + fog_roll * roll, 0.0);
		f = max(f, height_fog_from(world, cam, canyon_fog.x, density, canyon_fog.z) * canyon_fog.w);
	}
#endif
#ifdef RING
	if (ring_hole > 0.0) {
		f *= RING_FOG;
	}
#endif
	if (fade_z.y > fade_z.x) {
		f = max(f, smoothstep(fade_z.x, fade_z.y, -track_xz(world).y));
	}
	return f;
}

#ifdef SHELL
// 10. how wide the blur is (metres) at this many metres from the eye
float shell_blur(float dist) {
	return dist * SHELL_BLUR_ANGLE * smoothstep(SHELL_NEAR_FAR.x, SHELL_NEAR_FAR.y, dist);
}

// 10. how far the line of sight from eye along ray passes outside a box of half size half (metres, the largest of
// the three axes' gaps; 0 or less where it goes through), up to reach: the deepest point of a convex function, by a
// three-way split of the stretch where the line runs within reach of the box
float silhouette_gap(vec3 eye, vec3 ray, vec3 half, float reach) {
	vec3 inv = 1.0 / ray;
	vec3 a = (-half - reach - eye) * inv;
	vec3 b = (half + reach - eye) * inv;
	vec3 near = min(a, b);
	vec3 far = max(a, b);
	float t0 = max(max(near.x, near.y), max(near.z, 0.0));
	float t1 = min(min(far.x, far.y), far.z);
	if (t0 > t1) {
		return reach;
	}
	for (int i = 0; i < SHELL_STEPS; i++) {
		float m0 = mix(t0, t1, 1.0 / 3.0);
		float m1 = mix(t0, t1, 2.0 / 3.0);
		vec3 g0 = abs(eye + ray * m0) - half;
		vec3 g1 = abs(eye + ray * m1) - half;
		if (max(g0.x, max(g0.y, g0.z)) < max(g1.x, max(g1.y, g1.z))) {
			t1 = m1;
		} else {
			t0 = m0;
		}
	}
	vec3 g = abs(eye + ray * (t0 + t1) * 0.5) - half;
	return max(g.x, max(g.y, g.z));
}
#endif

void vertex() {
	if ((debug_view & 8) != 0) {
		VERTEX = vec3(0.0);
	}
#ifdef SHELL
	// 10. blown up by the widest blur any part of it can need, so the fade has room around the outline
	box_half = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz)) * 0.5;
	box_eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz * box_half * 2.0;
	float reach = shell_blur(length(box_eye) + length(box_half));
	VERTEX *= 1.0 + reach / box_half;
	box_point = VERTEX * box_half * 2.0;
#endif
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);

	// 2. form
	form = normal.y > 0.0 ? mix(FORM_SIDE, FORM_TOP, normal.y) : mix(FORM_SIDE, FORM_BOTTOM, -normal.y);
#ifdef SHELL
	// 10. the faces seen from inside are the box's far ones: shade it as a side face, as most of an outline is
	form = FORM_SIDE;
#endif
#ifdef METAL
	// 17. hall shading: floors keep their light, only what stands by the walls or over the hall takes it
	float hall_side = step(HALL_SIDE_X, abs(world.x)) * step(normal.y, 0.5);
	float hall_over = step(HALL_OVER_Y, world.y);
	form *= mix(1.0, mix(hall_shade.x, 1.0, clamp(world.y / HALL_LIT_Y, 0.0, 1.0)), hall_side);
	form *= mix(1.0, mix(1.0, hall_shade.y, clamp(-world.z / HALL_LENGTH, 0.0, 1.0)), max(hall_side, hall_over));
#endif
#ifdef CANYON
	// 2b. the canyon's shading
	form *= 1.0 - side_shade * abs(normal.z);
	form *= 1.0 - depth_shade * (1.0 - smoothstep(window_span.x, window_span.y, world.y));
#endif

	// 3. light spill: dot of the face's direction with the way to the track (1 facing it, -1 facing away)
	vec2 to_track = vec2(-world.x, TRACK_AXIS_Y - world.y);
	float facing = length(to_track) > 1e-3 ? dot(normal.xy, normalize(to_track)) : 0.0;
	spill = mix(SPILL_AWAY, SPILL_TOWARD, facing * 0.5 + 0.5) * light_spill;

#ifdef RING
	// 4. lit edge: the ring mesh is flat in its own xz plane; vertices around the hole are marked 1
	edge = ring_hole > 0.0 && max(abs(VERTEX.x), abs(VERTEX.z)) < ring_hole + 0.01 ? 1.0 : 0.0;
#endif

	// 5. haze
	fog = fog_at(world, CAMERA_POSITION_WORLD, TIME);
	haze_v = fog_lit(env_haze.rgb, world - CAMERA_POSITION_WORLD);
	lane_at = lane_air_place(world - CAMERA_POSITION_WORLD);
#ifdef CANYON
#ifdef WINDOWS
	window_far = smoothstep(WINDOW_FAR.x, WINDOW_FAR.y, length(world - CAMERA_POSITION_WORLD));
#endif
#endif

#ifdef SEAMS
	// 13. the panel's outer edge is at -z (PulseVoid._panel); its strips' order from the rim, as their custom data
	seam_length = length(MODEL_MATRIX[2].xyz);
	seam_at = (VERTEX.z + 0.5) * seam_length;
	float ring = floor((seam_dish.x - length(MODEL_MATRIX[3].xz)) / seam_dish.y);
	float order = ring * seam_dish.z;
	vec2 turn = vec2(order, order + seam_dish.z);
	seam_lit = max(step(turn, vec2(level + SEAM_ORDER_SLACK)), step(max(turn, vec2(0.01)), vec2(drop)));
	vec2 rings = vec2(ring, ring + 1.0);
	seam_lit *= max(step(vec2(SEAM_THIN), rings), step(mod(rings, 2.0), vec2(0.5)));
#endif

#ifdef ROOMS
	// 12. room light: from the nearest point of the lit air, less with distance, most on faces turned toward it
	vec3 to_room = vec3(clamp(world.x, -room_block.x, room_block.x), clamp(world.y, 0.0, room_block.y),
			clamp(world.z, room_block.z - room_block.w, room_block.z + room_block.w)) - world;
	float room_dist = length(to_room);
	float toward = room_dist > 1e-3 ? dot(normal, to_room / room_dist) * 0.5 + 0.5 : 0.0;
	wash = toward * toward / (1.0 + room_dist * room_dist / (ROOM_CARRY * ROOM_CARRY)) * ROOM_WASH;
#endif

#ifdef FLOODS
	// 14. floodlights: standing on the player's side of the arches, so the faces turned that way take most
	float flood_facing = mix(FLOOD_AWAY, 1.0, clamp(normal.z, 0.0, 1.0));
	float crane_near = length(world - crane_at) / CRANE_CARRY;
	flood_v = (footing_light.rgb * exp(-max(world.y, 0.0) / FOOTING_CARRY) + crane_light.rgb * exp(-crane_near * crane_near))
			* (flood_facing * FLOOD_WASH);
	// the stone's own way along the curve gives its height on the arch; what stands upright is no stone (footings, crane)
	vec3 curve = normalize(MODEL_MATRIX[1].xyz);
	float turn = 1.0 + MODEL_MATRIX[3].z / STRIP_FROM;
	float strip_on = max(step(sqrt(1.0 - curve.y * curve.y), level), step(turn, drop) * step(turn, 1.0)) * step(abs(curve.y), 0.9995);
	float off_run = (turn - run.x) / RUN_WIDTH;
	strip_on *= mix(1.0, mix(RUN_REST, 1.0, exp(-off_run * off_run)), run.y);
	// the strip runs along the stone's inner face (NeonGridRig.ARCH_SECTION_AXES: inward is the model's -z)
	float beside = clamp(0.5 - VERTEX.z, 0.0, 1.0);
	flood_v += light_color.rgb * (strip_on * beside * beside * STRIP_WASH);
#endif

#ifdef BEACONS
	// 15. beacons: by the panel's side of the track, so none is lit by both; brightest under each mast; on its
	// face only, or the edges between the panels draw as bright lines
	float beacon_angle = atan(abs(world.x), -world.z);
	float beacon_off = max(beacon_angle - BEACON_FIRST, -0.5 * BEACON_STEP) / BEACON_STEP;
	flood_v = (MODEL_MATRIX[3].x < 0.0 ? beacon_left.rgb : beacon_right.rgb) * (exp(-max(seam_dish.x - length(world.xz), 0.0) / BEACON_CARRY)
			* (1.0 - BEACON_DIP * (0.5 - 0.5 * cos(TAU * beacon_off))) * (1.0 - smoothstep(BEACON_END.x, BEACON_END.y, beacon_angle)) * BEACON_WASH
			* step(0.5, NORMAL.y));
#endif

#ifdef CANYON
	// 16. street light: strongest where the walls leave the clouds
	float street_up = exp(-max(world.y - canyon_fog.x, 0.0) / STREET_CARRY);
	flood_v = street_light.rgb * (street_up * STREET_WASH * mix(STREET_ALONG, 1.0, abs(normal.x)));
	street_air = street_light.rgb * (street_up * STREET_FOG);
	steam_uv = vec4(world.x + world.z, world.y, world.x + world.z, world.y) * WALL_STEAM_SCALE + TIME * WALL_STEAM_DRIFT;
	steam_from = street_up;
#endif

	// 7. ambient occlusion
	ao = mix(1.0, COLOR.r, AO_STRENGTH);
#ifdef CANYON
	world_pos = world;
	world_normal = normal;
#endif

#ifdef VENTS
	// 6. vents: the model marks the louvers; the panel's side of the track picks the wall
	louver = COLOR.g + COLOR.b;
	vent_at = VERTEX.yz;
	float right = step(0.0, MODEL_MATRIX[3].x);
	vent_upper = louver > 0.5 ? vent_upper_color.rgb : vent_upper_glow.rgb;
	vent_lower = louver > 0.5 ? mix(vent_left_color.rgb, vent_right_color.rgb, right)
			: mix(vent_left_glow.rgb, vent_right_glow.rgb, right);
	vent_out = step(0.5, NORMAL.x);
	// one level a panel, by its middle
	float vent_level = mix(1.0, mix(vent_fill.y, VENT_FILL_REST, smoothstep(vent_fill_to, vent_fill_to + VENT_FILL_SOFT, MODEL_MATRIX[3].z)),
			vent_fill.x);
	vent_upper *= vent_level;
	vent_lower *= vent_level;
#endif
}

#ifdef WINDOWS
float window_hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

// 9. the windows' light on this pixel (black off the buildings' upright faces)
vec3 windows_light() {
	if (windows <= 0.0 || abs(world_normal.y) > 0.5 || abs(world_pos.x) < window_min_x) {
		return vec3(0.0);
	}
	float along = abs(world_normal.x) > 0.5 ? world_pos.z : world_pos.x;
	vec2 g = vec2(along / WINDOW_PITCH, (world_pos.y - window_span.x) / FLOOR_HEIGHT);
	vec2 cell = floor(g);
	vec2 f = fract(g);
	// which face it is goes into the hash too, so the rooms of opposite faces differ
	vec2 room = cell + sign(world_normal.xz) * 97.0;
	float occupied = step(window_hash(room), WINDOW_OCCUPIED);
	if (window_pier_cells > 0 && mod(cell.x, float(window_pier_cells)) < 0.5) {
		occupied = 0.0;
	}
	float height = clamp((world_pos.y - window_span.x) / (window_span.y - window_span.x), 0.0, 1.0);
	float order = dot(WINDOW_ORDER, vec3(height, clamp(-world_pos.z / WINDOW_REACH, 0.0, 1.0), window_hash(room + 31.0)));
	float on = occupied * step(order, window_level);
	// hard edges (no smoothing: cheaper, owner's pick 2026-10-26)
	vec2 inside = step(WINDOW_RECT.xy, f) * step(f, WINDOW_RECT.zw);
	float shape = inside.x * inside.y * on;
	// far (WINDOW_FAR): the windows' average instead (the lit share of the area the build-up has reached)
	float average = (WINDOW_RECT.z - WINDOW_RECT.x) * (WINDOW_RECT.w - WINDOW_RECT.y) * WINDOW_OCCUPIED * clamp(window_level / max(order, 1e-3), 0.0, 1.0);
	float m = mix(shape, average, window_far);
	vec3 color = world_pos.x < 0.0 ? window_left_color.rgb : window_right_color.rgb;
	return mix(color, color * ROOM_WARM, ROOM_WARMTH) * m * window_glow * WINDOW_LIGHT * windows;
}
#endif

void fragment() {
	if ((debug_view & 32) != 0) {
		ALBEDO = albedo.rgb;
	} else {
		// the haze lit from the stage's key light, seen this way (fog_light.gdshaderinc)
#ifdef CANYON
		float steam = vapour(steam_uv.xy, steam_uv.zw, smoothstep(WALL_STEAM_FROM, WALL_STEAM_FROM * 4.0, steam_from)
				* (1.0 - smoothstep(WALL_STEAM_FAR.x, WALL_STEAM_FAR.y, length(VERTEX))));
		vec3 haze = lane_air_lit(haze_v + street_air, lane_at) * steam;
#else
		vec3 haze = lane_air_lit(haze_v, lane_at);
#endif
		// light on top of the haze, which only dims it: the ring's lit edge and the vents
		vec3 light = vec3(0.0);
#ifdef RING
		// edge is interpolated linearly across the ring's band; the power pulls the glow in tight against the hole
		light += env_light.rgb * (pow(edge, EDGE_TIGHTNESS) * EDGE_LIGHT);
#endif
		vec3 lit = (albedo.rgb * form + env_light.rgb * spill * form) * ao;
#ifdef ROOMS
		lit += room_light.rgb * (wash * ao);
#endif
#if defined(FLOODS) || defined(BEACONS) || defined(CANYON)
		light += flood_v * ao;
#endif
#ifdef METAL
		if (metal > 0.0) {
			// view-space normal to the matcap's picture: x right, y up (the picture's rows run down)
			float sheen = texture(matcap, NORMAL.xy * vec2(0.5, -0.5) + 0.5).r;
			lit += metal * sheen * ao * (vec3(METAL_GREY) + env_light.rgb * METAL_LIGHT);
		}
#endif
#ifdef VENTS
		float row = clamp(round(vent_at.x / VENT_PITCH), 1.0, VENT_ROWS);
		vec3 vent = (row >= VENT_UPPER_ROW ? vent_upper : vent_lower) * VENT_GLOW;
		float up = vent_at.x - row * VENT_PITCH;
		vec3 on_louver = strip_light(vent, up / VENT_HALF.x);
		vec3 on_panel = strip_glow(vent, length(max(abs(vec2(up, vent_at.y)) - VENT_HALF, vec2(0.0))), VENT_REACH) * vent_out;
		light += louver > 0.5 ? on_louver : on_panel;
#endif
#ifdef SEAMS
		// on both sides of each strip, which lies just inside its panel's outer edge
		light += strip_glow(light_color.rgb, abs(seam_at - seam_width * 0.5) - seam_width * 0.5, SEAM_REACH) * seam_lit.x
				+ strip_glow(light_color.rgb, seam_length - seam_at, SEAM_REACH) * seam_lit.y;
#endif
#ifdef CANYON
		float haze_amount = fog;
#ifdef WINDOWS
		// the windows: light, so on top of the haze, which only dims them
		vec3 windows_on = windows_light() * (1.0 - haze_amount);
#else
		vec3 windows_on = vec3(0.0);
#endif
#else
		float haze_amount = fog;
		vec3 windows_on = vec3(0.0);
#endif
		ALBEDO = fog_dither(fog_result(mix(lit, haze, haze_amount) + light * (1.0 - haze_amount) + windows_on, VERTEX), FRAGCOORD.xy);
	}
#ifdef SHELL
	// 10. opaque at the outline, gone a blur's width out
	float blur = shell_blur(length(box_point - box_eye));
	if (blur <= 0.0) {
		discard;
	}
	float gap = silhouette_gap(box_eye, normalize(box_point - box_eye), box_half, blur);
	ALPHA = 1.0 - smoothstep(0.0, blur, gap);
	ALBEDO = mix(ALBEDO, shell_color.rgb, shell_color.a);
#endif
#ifdef PORTAL_MASK
	// 11. mixed reality: only beyond the room's walls, through a portal, except the curbs, which run into the room with
	// their light strips (Bored, 2026-11-03; portal_mask.gdshaderinc); last, after the derivatives
	vec3 world_point = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (!(portal_room_side ? portal_mask_shows(CAMERA_POSITION_WORLD, world_point)
			: portal_mask_through_any(CAMERA_POSITION_WORLD, world_point))) {
		discard;
	}
#endif
}

shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// The air glowing round a stage's light strips (Classic's ribs, Neon Grid's arches): the second pass of their material
// (ArchStrip.gdshader), so the same MultiMesh is drawn again. In Beat Saber the fog is lit where the lamps are and dark away
// from them (owner, 2026-12-25, from its trailer); this is that light without a full-screen glow pass.
//   1. each segment's box becomes one flat ribbon along it, turned to face the eye (the box's top face; the others shrink to
//      nothing)
//   2. a segment's ribbon runs on over half its neighbours' and fades along the way, so the two add up to an even light
//      with no seam between segments
//   3. lit as its strip is (level, drop, run: ArchStrip.gdshader), in a light that glides instead of flashing
// The falloff is plain multiplications: it covers wide areas. Untuned.
uniform vec4 light_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float level = 0.0;
uniform float drop = 0.0;
uniform vec2 run = vec2(0.0);
// how far the glow reaches to either side of its strip (in segment lengths, so a small arch gets a small glow: wider than
// its bend it broke into rays), and how bright it is right at the strip
uniform float reach = 1.0;
uniform float glow = 0.3;
// from one segment's middle to the next, in segment lengths
uniform float pitch = 1.0;
// the share of the glow that hugs the strip
const float NEAR_SHARE = 0.4;
// as ArchStrip.gdshader's
const float RUN_REST = 0.6;
const float RUN_WIDTH = 0.18;
const float LANE_REST = 0.3;
// how much light the air takes on the way to the eye, per metre
const float LOSS = 0.001;

varying vec3 light;
// how far along its segment (0 the middle, 1 the next one's) and across the glow (0 the strip, 1 its reach)
varying vec2 at;

void vertex() {
	float lit = max(step(INSTANCE_CUSTOM.x, level), step(0.001, INSTANCE_CUSTOM.y) * step(INSTANCE_CUSTOM.y, drop));
	lit *= mix(1.0, LANE_REST, INSTANCE_CUSTOM.z);
	float off_run = (INSTANCE_CUSTOM.y - run.x) / RUN_WIDTH;
	lit *= mix(1.0, mix(RUN_REST, 1.0, exp(-off_run * off_run)), run.y);
	// the segment runs along the longer of its x and z (its y is its thickness)
	bool along_x = dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz) > dot(MODEL_MATRIX[2].xyz, MODEL_MATRIX[2].xyz);
	vec3 along = along_x ? MODEL_MATRIX[0].xyz : MODEL_MATRIX[2].xyz;
	at = (along_x ? VERTEX.xz : VERTEX.zx) * 2.0;
	vec3 to_eye = CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz;
	vec3 side = normalize(cross(along, to_eye));
	light = light_color.rgb * (lit * glow * exp(-length(to_eye) * LOSS));
	vec3 world = MODEL_MATRIX[3].xyz + along * (at.x * pitch) + side * (at.y * reach * length(along));
	// the other faces, and an unlit segment, draw nothing
	world = NORMAL.y > 0.5 && lit > 0.0 ? world : MODEL_MATRIX[3].xyz;
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(world, 1.0));
}

void fragment() {
	vec2 w = max(1.0 - abs(at), vec2(0.0));
	float near = w.y * w.y;
	ALBEDO = light * (w.x * near * mix(w.y, near * near * near, NEAR_SHARE));
	ALPHA = 0.0;
}

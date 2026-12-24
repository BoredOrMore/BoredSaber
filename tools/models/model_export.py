# Shared by the model scripts here: bakes ambient occlusion into vertex colour red and exports one object as .glb for
# the game (Y up, transforms applied, no cameras or lights). Edges sharper than SMOOTH_ANGLE stay hard (boxes, plates)
# and gentler ones are smoothed (round parts); a script can pass its own angle. Faces a script marks in an integer face
# attribute "glow" are written into green (1) or blue (2), for the shader to light (EnvSolid's vents).
# Occlusion only counts what is within AO_DISTANCE (Zhukov's obscurance), so long parts don't darken each other from
# metres away, and hits on the back of a face are skipped, so a corner buried inside another part isn't black.
# Import it from a script run by Blender with: sys.path.append(os.path.dirname(__file__)).
import math

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

SMOOTH_ANGLE = 50.0  # degrees: 12- and 8-sided cylinders smooth, 6-sided tubes and boxes stay faceted
AO_SAMPLES = 128  # rays per corner
AO_DISTANCE = 0.5  # metres: a hit this far away or more occludes nothing; untuned, checked on desktop renders only
AO_RAY_OFFSET = 0.001  # metres: rays start this far off the surface so they don't hit their own face
AO_MAX_BACKFACES = 4  # back faces a ray may pass through before it counts as open


def _hemisphere(samples):
	"""Returns cosine-weighted directions around +Z (Hammersley points), the same set on every run."""
	dirs = []
	for i in range(samples):
		u = (i + 0.5) / samples
		bits, v, f = i, 0.0, 0.5
		while bits:
			v += f * (bits & 1)
			bits >>= 1
			f *= 0.5
		r = math.sqrt(u)
		phi = 2.0 * math.pi * v
		dirs.append(Vector((r * math.cos(phi), r * math.sin(phi), math.sqrt(1.0 - u))))
	return dirs


def _openness(bvh, origin, normal, dirs):
	"""Returns how open the hemisphere above origin is, 0 (closed within AO_DISTANCE) to 1 (open)."""
	rot = normal.to_track_quat("Z", "Y")
	total = 0.0
	for d in dirs:
		ray = rot @ d
		start = origin + normal * AO_RAY_OFFSET
		left = AO_DISTANCE
		open_part = 1.0
		for _ in range(AO_MAX_BACKFACES + 1):
			hit, hit_normal, _index, dist = bvh.ray_cast(start, ray, left)
			if hit is None:
				break
			if hit_normal.dot(ray) > 0.0:
				start = hit + ray * AO_RAY_OFFSET
				left -= dist + AO_RAY_OFFSET
				if left <= 0.0:
					break
				continue
			open_part = (AO_DISTANCE - left + dist) / AO_DISTANCE
			break
		total += open_part
	return total / len(dirs)


def bake_and_export(obj, out_dir, file_name, smooth_angle=SMOOTH_ANGLE):
	"""Bakes occlusion into red and the glow marks into green and blue, then exports obj alone to out_dir/file_name.glb
	and prints its triangle count."""
	bpy.ops.object.select_all(action="DESELECT")
	obj.select_set(True)
	bpy.context.view_layer.objects.active = obj
	mesh = obj.data
	mesh.shade_smooth()
	mesh.set_sharp_from_angle(angle=math.radians(smooth_angle))
	to_world = obj.matrix_world
	normal_to_world = to_world.to_3x3().inverted().transposed()
	verts = [to_world @ v.co for v in mesh.vertices]
	bvh = BVHTree.FromPolygons(verts, [p.vertices for p in mesh.polygons])
	dirs = _hemisphere(AO_SAMPLES)
	ao = {}
	for loop in mesh.loops:
		normal = (normal_to_world @ mesh.corner_normals[loop.index].vector).normalized()
		key = (loop.vertex_index, tuple(round(c, 4) for c in normal))
		if key not in ao:
			ao[key] = _openness(bvh, verts[loop.vertex_index], normal, dirs)
		ao[loop.index] = ao[key]
	col = mesh.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
	glow = mesh.attributes.get("glow")
	for poly in mesh.polygons:
		mark = glow.data[poly.index].value if glow else 0
		for loop in poly.loop_indices:
			col.data[loop].color = (ao[loop], 1.0 if mark == 1 else 0.0, 1.0 if mark == 2 else 0.0, 1.0)
	if glow:
		mesh.attributes.remove(glow)
	mesh.materials.append(bpy.data.materials.new(file_name))
	mesh.color_attributes.active_color = col
	mesh.color_attributes.render_color_index = mesh.color_attributes.active_color_index
	bpy.ops.export_scene.gltf(
		filepath=out_dir + "/" + file_name + ".glb",
		export_format="GLB",
		export_yup=True,
		export_apply=True,
		export_vertex_color="ACTIVE",
		export_cameras=False,
		export_lights=False,
		use_selection=True,
	)
	print("%s triangles: %d" % (file_name, sum(len(p.vertices) - 2 for p in mesh.polygons)))

#!/usr/bin/env python3
"""Bakes Monolith's cloud sea: the sheet's model, and the height map everything that sinks into it reads.

The swells are the owner's pick (GPT's sheet, 2026-11-01), kept as doc/assets/monolith_cloud/base_height.npz. On them this
script heaps round cloud heads in two sizes, bigger farther out, and works out how much light each point gets: one low
light from the side past the slab, with the shadows the heads throw on each other, brighter tops and darker gaps
between them. That light share is stored in the model's vertex colours and in the height map's alpha, so the headset
works out no lighting at all (monolith_cloud_sea.gdshaderinc). Values untuned.

Rerun after changing a value here (needs numpy; a few seconds), then import the project again:
    python3 tools/bake_cloud_sea.py
"""
import json
import struct
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent
BASE = ROOT / "doc" / "assets" / "monolith_cloud" / "base_height.npz"
OUT = ROOT / "game" / "models" / "monolith_cloud"

# the sheet reaches this far from the player (metres, SEA_RADIUS in the shader); the bake's grid cell; the map's size
RADIUS = 980.0
CELL = 2.0
MAP_SIZE = 512
SEED = 7
# the swells are smoothed over this many metres, so the old sheet's facets don't show
SWELL_SMOOTH = 4.0
# the cloud heads, (large, small): a head's radius is x + y * sqrt(metres from the player), their centres stand
# HEAD_SPACING radii apart, sizes vary by HEAD_SIZES, and they stand up by HEAD_HEIGHT of a half ball; two that meet
# melt together over HEAD_MELT of a radius
HEAD_RADIUS = ((5.0, 1.35), (2.5, 0.55))
HEAD_SPACING = 1.12
HEAD_SIZES = (0.75, 0.9, 1.0, 1.15)
HEAD_HEIGHT = (0.85, 0.3)
HEAD_MELT = 0.05
# the heads are sunk by this share of their radius, so the sea keeps its level
HEAD_SINK = 0.75
# nothing above CLEAR_TOP within CLEAR_RADIUS (the notes' 300 m fly-in, owner's rule), nor above SEA_TOP anywhere; the
# swells stay ROOM metres lower than that, for the heads on them
CLEAR_RADIUS = 325.0
CLEAR_RAMP = 60.0
CLEAR_TOP = -10.5
SEA_TOP = 66.0
ROOM = 9.0
CAP_SOFT = 3.0
# the light: degrees left of straight ahead (the slab stands at 30) and above the horizon, and how soft its shadows are
LIGHT_YAW = 60.0
LIGHT_HEIGHT = 18.0
SHADOW_SOFT = 0.35
SHADOW_STEPS = np.r_[np.arange(4, 60, 4), np.arange(60, 260, 12)]
# light wraps this far round a head; tops get up to TOP_LIGHT on top; the share is raised to CONTRAST
WRAP = 0.15
TOP_LIGHT = 0.2
TOP_SIZE = 12.0
CONTRAST = 1.5
# this share of the light comes from how high a point stands on its own head (over RISE_SIZE metres), so a head keeps a
# light top and a dark foot in the shadows too (stylized, owner 2026-12-23)
RISE_LIGHT = 0.12
RISE_SIZE = 14.0
RISE_MIDDLE = 0.45
# gaps darken by the depth below the sea around them: (metres averaged over, share per metre)
GAPS = ((6.0, 0.045), (16.0, 0.03), (45.0, 0.016))
GAP_DARKEST = 0.15
# the model: points round each ring, a ring's distance from the last (share of its radius, at least RING_MIN metres),
# the innermost ring (inside the player's pillar) and how far the rim hangs down
SEGMENTS = 320
RING_STEP = 0.026
RING_MIN = 1.6
RING_FIRST = 9.0
RIM_Y = -120.0


def sample(grid, x, z, cell):
    """`grid` (cells of `cell` metres round the player) read at x, z, blended between cells."""
    column = np.clip((x + RADIUS) / cell - 0.5, 0, grid.shape[1] - 1.001)
    row = np.clip((z + RADIUS) / cell - 0.5, 0, grid.shape[0] - 1.001)
    i, j = row.astype(int), column.astype(int)
    v, u = row - i, column - j
    return ((grid[i, j] * (1 - u) + grid[i, j + 1] * u) * (1 - v)
            + (grid[i + 1, j] * (1 - u) + grid[i + 1, j + 1] * u) * v)


def blur(grid, metres):
    """`grid` averaged over about `metres` (Gaussian), its edges held."""
    sigma = metres / CELL
    reach = int(np.ceil(sigma * 3))
    kernel = np.exp(-0.5 * (np.arange(-reach, reach + 1) / sigma) ** 2)
    kernel /= kernel.sum()
    for _ in range(2):
        padded = np.pad(grid, ((reach, reach), (0, 0)), mode="edge")
        summed = np.zeros_like(grid)
        for k, weight in enumerate(kernel):
            summed += weight * padded[k:k + grid.shape[0]]
        grid = summed.T
    return grid


def heads(rng, grid_x, grid_z, first, growth):
    """The height of a layer of round heads over the grid, and the radius a head has at each cell."""
    tries = rng.uniform(-RADIUS - 40, RADIUS + 40, (150000, 2))
    size = first + growth * np.sqrt(np.hypot(tries[:, 0], tries[:, 1]))
    bucket = HEAD_SPACING * size.max()
    buckets, centres, radii = {}, [], []
    for (x, z), r in zip(tries.tolist(), size.tolist()):
        i, j = int(x // bucket), int(z // bucket)
        near = [m for a in (-1, 0, 1) for b in (-1, 0, 1) for m in buckets.get((i + a, j + b), ())]
        if all((centres[m][0] - x) ** 2 + (centres[m][1] - z) ** 2 >= (HEAD_SPACING * 0.5 * (r + radii[m])) ** 2
               for m in near):
            buckets.setdefault((i, j), []).append(len(centres))
            centres.append((x, z))
            radii.append(r)
    around = first + growth * np.sqrt(np.hypot(grid_x, grid_z))
    melt = HEAD_MELT * around
    total = np.ones_like(grid_x)
    for (x, z), r in zip(centres, radii):
        r *= rng.choice(HEAD_SIZES) * rng.uniform(0.9, 1.1)
        a, b = (int(np.clip((z + s * r + RADIUS) / CELL, 0, len(grid_x))) for s in (-1, 1))
        c, d = (int(np.clip((x + s * r + RADIUS) / CELL, 0, len(grid_x))) for s in (-1, 1))
        if a >= b or c >= d:
            continue
        part = np.s_[a:b + 1, c:d + 1]
        away = (grid_x[part] - x) ** 2 + (grid_z[part] - z) ** 2
        total[part] += np.exp(np.sqrt(np.clip(r * r - away, 0, None)) / melt[part]) - 1
    return np.log(total) * melt, around


def light_share(height, large):
    """How much light each cell gets, 0 to 1: the low light, its shadows, the bright tops and the dark gaps."""
    yaw, up = np.radians(LIGHT_YAW), np.radians(LIGHT_HEIGHT)
    way_x, way_z = -np.sin(yaw), -np.cos(yaw)
    axis = -RADIUS + (np.arange(len(height)) + 0.5) * CELL
    grid_x, grid_z = np.meshgrid(axis, axis)
    steepest = np.full_like(height, -9.0)
    for step in SHADOW_STEPS:
        steepest = np.maximum(steepest, (sample(height, grid_x + way_x * step, grid_z + way_z * step, CELL) - height) / step)
    seen = 1 - np.clip((steepest - np.tan(up)) / SHADOW_SOFT + 0.5, 0, 1)
    slope_z, slope_x = np.gradient(height, CELL)
    facing = (-slope_x * way_x * np.cos(up) + np.sin(up) - slope_z * way_z * np.cos(up)) / np.sqrt(1 + slope_x**2 + slope_z**2)
    light = seen * np.clip((facing + WRAP) / (1 + WRAP), 0, 1)
    top = np.clip((height - blur(height, TOP_SIZE)) / (0.22 * large), 0, 1) ** 1.5
    light = blur(light + TOP_LIGHT * top * (1 - light), CELL)
    gap = np.ones_like(height)
    for metres, share in GAPS:
        gap *= np.clip(1 + share * (height - blur(height, metres)), GAP_DARKEST, 1.25)
    rise = np.clip(RISE_MIDDLE + (height - blur(height, RISE_SIZE)) / (0.5 * large), 0, 1) ** 1.5
    light = (1 - RISE_LIGHT) * np.clip(light, 0, 1) + RISE_LIGHT * rise
    return light ** CONTRAST * np.clip(gap / 1.25, 0, 1)


def write_model(path, height, light):
    """The sheet as rings of triangles round the player, the light share in its vertex colours, as a GLB."""
    rings = [RING_FIRST]
    while rings[-1] < RADIUS:
        rings.append(rings[-1] + max(RING_MIN, RING_STEP * rings[-1]))
    rings[-1] = RADIUS
    count = len(rings)
    turn = np.arange(SEGMENTS) / SEGMENTS * 2 * np.pi + (np.arange(count) % 2)[:, None] * np.pi / SEGMENTS
    x = (np.array(rings)[:, None] * np.cos(turn)).ravel()
    z = (np.array(rings)[:, None] * np.sin(turn)).ravel()
    y = sample(height, x, z, CELL)
    y[-SEGMENTS:] = RIM_Y
    points = np.c_[x, y, z].astype("<f4")
    slope_z, slope_x = np.gradient(height, CELL)
    normals = np.c_[-sample(slope_x, x, z, CELL), np.ones_like(x), -sample(slope_z, x, z, CELL)]
    normals = (normals / np.linalg.norm(normals, axis=1, keepdims=True)).astype("<f4")
    share = np.clip(sample(light, x, z, CELL) * 255 + 0.5, 0, 255).astype(np.uint8)
    colours = np.c_[share, share, share, np.full_like(share, 255)]
    triangles = []
    here, following = np.arange(SEGMENTS), (np.arange(SEGMENTS) + 1) % SEGMENTS
    for ring in range(count - 1):
        a, b = ring * SEGMENTS + here, ring * SEGMENTS + following
        c, d = a + SEGMENTS, b + SEGMENTS
        # every other ring is turned by half a step, so the quads' diagonals turn with them
        triangles += [np.c_[a, b, c], np.c_[b, d, c]] if ring % 2 == 0 else [np.c_[a, b, d], np.c_[a, d, c]]
    triangles = np.concatenate(triangles)
    assert len(points) < 65536, "keep the sheet within 16-bit indices"
    chunks = [points.tobytes(), normals.tobytes(), colours.tobytes(), triangles.astype("<u2").tobytes()]
    views, offset = [], 0
    for chunk, target in zip(chunks, (34962, 34962, 34962, 34963)):
        views.append({"buffer": 0, "byteOffset": offset, "byteLength": len(chunk), "target": target})
        offset += len(chunk)
    vertices = {"count": len(points), "type": "VEC3", "componentType": 5126}
    gltf = {
        "asset": {"version": "2.0", "generator": "tools/bake_cloud_sea.py"},
        "scene": 0, "scenes": [{"nodes": [0]}], "nodes": [{"mesh": 0, "name": "cloud_sea"}],
        "meshes": [{"name": "cloud_sea", "primitives": [
            {"attributes": {"POSITION": 0, "NORMAL": 1, "COLOR_0": 2}, "indices": 3}]}],
        "accessors": [
            vertices | {"bufferView": 0, "min": points.min(0).tolist(), "max": points.max(0).tolist()},
            vertices | {"bufferView": 1},
            {"bufferView": 2, "count": len(points), "type": "VEC4", "componentType": 5121, "normalized": True},
            {"bufferView": 3, "count": triangles.size, "type": "SCALAR", "componentType": 5123}],
        "bufferViews": views, "buffers": [{"byteLength": offset}],
    }
    text = json.dumps(gltf).encode()
    text += b" " * (-len(text) % 4)
    body = b"".join(chunks)
    body += b"\0" * (-len(body) % 4)
    path.write_bytes(struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(body))
                     + struct.pack("<I4s", len(text), b"JSON") + text + struct.pack("<I4s", len(body), b"BIN\0") + body)
    print(f"{path.name}: {len(triangles)} triangles, {len(points)} vertices")


def write_map(height, light):
    """The height map (RG the height, high byte first, B inside the sea, A the light share) and its description."""
    cell = 2 * RADIUS / MAP_SIZE
    axis = -RADIUS + (np.arange(MAP_SIZE) + 0.5) * cell
    x, z = np.meshgrid(axis, axis)
    inside = np.hypot(x, z) < RADIUS
    heights = sample(height, x, z, CELL)
    low, high = float(heights[inside].min()), float(heights[inside].max())
    share = np.round(np.clip((heights - low) / (high - low), 0, 1) * 65535).astype(int)
    data = np.zeros((MAP_SIZE, MAP_SIZE, 4), np.uint8)
    data[..., 0], data[..., 1], data[..., 2] = share >> 8, share & 255, 255
    data[..., 3] = np.round(sample(light, x, z, CELL) * 255)
    data[~inside] = 0
    data.tofile(OUT / "heightfield.bin")
    (OUT / "heightfield.json").write_text(json.dumps({
        "version": 2, "resolution": MAP_SIZE,
        "format": "RGBA8; RG=packed normalized uint16 height; B=valid mask; A=light share",
        "bounds_xz_m": [-RADIUS, -RADIUS, 2 * RADIUS, 2 * RADIUS], "height_range_m": [low, high],
        "generator": "tools/bake_cloud_sea.py", "data_bytes": data.size}, indent=2) + "\n")


def main():
    """Builds the sea and writes its three files."""
    rng = np.random.default_rng(SEED)
    axis = -RADIUS + (np.arange(int(2 * RADIUS / CELL)) + 0.5) * CELL
    grid_x, grid_z = np.meshgrid(axis, axis)
    away = np.hypot(grid_x, grid_z)
    base = np.load(BASE)
    swells = base["height"] / 65535.0 * (base["range"][1] - base["range"][0]) + base["range"][0]
    swells = blur(sample(swells, grid_x, grid_z, 2 * RADIUS / len(swells)), SWELL_SMOOTH)
    cap = CLEAR_TOP + np.clip((away - CLEAR_RADIUS) / CLEAR_RAMP, 0, 1) * (SEA_TOP - CLEAR_TOP)

    def under(height, top):
        """`height` held under `top`, bending over CAP_SOFT metres."""
        return -CAP_SOFT * np.logaddexp(-height / CAP_SOFT, -top / CAP_SOFT)

    height = under(swells, cap - ROOM)
    large = None
    for (first, growth), tall in zip(HEAD_RADIUS, HEAD_HEIGHT):
        layer, around = heads(rng, grid_x, grid_z, first, growth)
        height = height + tall * (layer - HEAD_SINK * around)
        large = around if large is None else large
    height = under(height, cap)
    print(f"highest within the notes' fly-in (320 m): {height[away < 320].max():.1f} m, anywhere {height[away < RADIUS].max():.1f} m")
    light = light_share(height, large)
    write_model(OUT / "cloud.glb", height, light)
    write_map(height, light)


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Bakes the Night City sky into two mask textures: a skyline of dark towers with windows, all around the track.

As with tools/bake_neon_grid_sky.py, nothing is worked out per pixel on the headset: NightCitySky.gdshader adds
mask * tint * intensity for each light group. The towers stand in two rows (near and far, the far one hazier),
lower straight ahead so the view down the track stays open. Each window stores its own random number, which the
shader uses to switch a few windows on and off over time.

Rerun after changing a value here (needs numpy and Pillow):
    python3 tools/bake_night_city_sky.py
"""
from pathlib import Path

import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parent.parent / "game" / "env"
SHARP_SIZE = (4096, 1024)
SOFT_SIZE = (1024, 256)
# 75 degrees above the horizon to 5 below: the tallest towers reach far overhead
V_TOP = 0.5 - 75.0 / 180.0
V_BOTTOM = 0.5 + 5.0 / 180.0
HAZE_SCALE = 1.5
RIM_SCALE = 1.0
BAND_SCALE = 0.25
GLOW_SCALE = 0.5
SEED = 7

SKY_HAZE = 0.25  # same as the other skies, so all share one air colour
HORIZON_SHARPNESS = 10.0
# towers: angular width range (radians) and height range (sine of elevation) for each row. The near towers rise up
# to 45 degrees and a few giants far higher, so the player stands at the foot of the city looking up
NEAR_ROW = dict(width=(0.08, 0.22), height=(0.30, 0.70), shade=0.10, gap=(0.0, 0.04))
FAR_ROW = dict(width=(0.04, 0.10), height=(0.12, 0.40), shade=0.40, gap=(0.0, 0.01))
GIANT_SHARE = 0.15
GIANT_HEIGHT = (0.80, 0.93)
# the lower part of each tower fades into the haze, as tall buildings do in thick air
BASE_HAZE = 0.25
BASE_HAZE_HEIGHT = 0.08
# towers straight ahead are this much lower, so the track's end stays in view
FRONT_HEIGHT = 0.35
FRONT_WIDTH = 0.6  # radians either side of straight ahead where they are lowered
# windows: size and spacing in radians across and in sine of elevation up, and the share that exists at all
WINDOW_COLUMN = 0.0075
WINDOW_ROW = 0.011
WINDOW_FILL = (0.5, 0.55)  # fraction of a cell the window covers, across and up
WINDOW_SHARE = 0.55
FAR_WINDOW_DIM = 0.5
RIM_STRENGTH = 0.5
# long neon strips up the edges of some near towers, lit with the roof rims
STRIP_SHARE = 0.35
STRIP_STRENGTH = 0.8
STRIP_WIDTH = 0.0025
RIM_WIDTH = 0.004
STREET_GLOW = 0.6  # light rising from the streets between the towers
STREET_SHARPNESS = 25.0
BAND_ELEVATION = 0.45
BAND_SHARPNESS = 10.0
BAND_STRENGTH = 0.15
CENTRE_GLOW = 0.35  # glow over the city straight ahead
CENTRE_WIDTH = 0.35
# the towers' outlines and their lights (windows, rims, strips) blurred over this much (radians, a Gaussian's sigma), as far things soften in the air;
# the same width as the landmark's and the towers' soft edges (EnvSolid.gdshaderinc SHELL_BLUR_ANGLE). Untuned.
EDGE_BLUR = 0.007


# to the sides the towers' windows go on below eye level, fading into the street's haze, instead of stopping along one
# straight line (stage review, 2026-12-24): from this far round (radians, 30 degrees) down to this sine of elevation
LOW_FROM = np.pi / 6.0
LOW_WINDOWS = -0.08


def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def skyline(rng, row):
    """Tower edges around the full circle: a list of (start azimuth, end azimuth, height)."""
    towers = []
    az = -np.pi
    while az < np.pi:
        w = rng.uniform(*row["width"])
        h = rng.uniform(*row["height"])
        if row is NEAR_ROW and rng.random() < GIANT_SHARE:
            h = rng.uniform(*GIANT_HEIGHT)
        towers.append((az, az + w, h))
        az += w + rng.uniform(*row["gap"])
    return towers


def tower_heights(towers, az):
    """Height of the skyline and the index of the tower at each azimuth (-1 where there is none)."""
    height = np.zeros_like(az)
    index = np.full(az.shape, -1)
    for i, (a0, a1, h) in enumerate(towers):
        inside = (az >= a0) & (az < a1)
        # lowered as a whole, by where its middle is, so its roof stays flat
        middle = abs(0.5 * (a0 + a1))
        height[inside] = h * (FRONT_HEIGHT + (1.0 - FRONT_HEIGHT) * smoothstep(FRONT_WIDTH * 0.5, FRONT_WIDTH, middle))
        index[inside] = i
    return height, index


def windows(rng, towers, index, az, y, top, px):
    """How lit each texel is by a window, and that window's random number."""
    starts = np.array([t[0] for t in towers])
    local_x = az - starts[np.maximum(index, 0)]
    col = np.floor(local_x / WINDOW_COLUMN)
    row = np.floor(y / WINDOW_ROW)
    fx = local_x / WINDOW_COLUMN - col
    fy = y / WINDOW_ROW - row
    # each window centred in its cell, its edges soft over EDGE_BLUR but never past its own cell: the light switches
    # on and off with its cell's random number, so light spread into a neighbour's cell would switch with the
    # neighbour's and show as squares (owner on the headset, 2026-10-31: "pixelated")
    shape_x = window_shape(fx, WINDOW_FILL[0], max(px, EDGE_BLUR) / WINDOW_COLUMN)
    shape_y = window_shape(fy, WINDOW_FILL[1], max(px, EDGE_BLUR) / WINDOW_ROW)
    # a hash of tower, column and row gives each window its own random number
    h = np.sin(index * 127.1 + col * 311.7 + row * 74.7) * 43758.5453
    rand = h - np.floor(h)
    lowest = np.where(np.abs(az) > LOW_FROM, LOW_WINDOWS, 0.004)
    exists = (rand < WINDOW_SHARE) & (index >= 0) & (y > lowest) & (y < top - WINDOW_ROW)
    # the random number fills the whole cell, so filtering at a window's edge doesn't blend it with a neighbour's
    sunk = smoothstep(LOW_WINDOWS, 0.0, (row + 0.5) * WINDOW_ROW)
    return np.where(exists, shape_x * shape_y * sunk, 0.0), np.clip(rand / WINDOW_SHARE, 0.0, 1.0)


def window_shape(f, fill, soft):
    """How lit a window filling fill of its cell is at f across the cell (0-1), its edges soft over soft (cells), at
    most up to the cell's edge."""
    soft = min(soft, 1.0 - fill) * 0.5
    return 1.0 - smoothstep(fill * 0.5 - soft, fill * 0.5 + soft, np.abs(f - 0.5))


def masks(width, height):
    rng = np.random.default_rng(SEED)
    near, far = skyline(rng, NEAR_ROW), skyline(rng, FAR_ROW)
    u = (np.arange(width) + 0.5) / width
    v = V_TOP + (np.arange(height) + 0.5) / height * (V_BOTTOM - V_TOP)
    u, v = np.meshgrid(u, v)
    ring = np.sin(np.pi * v)
    x = np.sin(2 * np.pi * u) * ring
    y = np.cos(np.pi * v)
    z = np.cos(2 * np.pi * u) * ring
    az = np.arctan2(x, -z)
    px = max(np.pi * (V_BOTTOM - V_TOP) / height, 2 * np.pi / width)

    near_top, near_i = tower_heights(near, az)
    far_top, far_i = tower_heights(far, az)
    in_near = 1.0 - smoothstep(near_top - px, near_top + px, y)
    in_far = (1.0 - smoothstep(far_top - px, far_top + px, y)) * (1.0 - in_near)
    open_sky = 1.0 - in_near - in_far

    near_win, near_rand = windows(rng, near, near_i, az, y, near_top, px)
    far_win, far_rand = windows(rng, far, far_i, az, y, far_top, px)

    haze_sky = SKY_HAZE + np.exp(-np.abs(y) * HORIZON_SHARPNESS)
    base_haze = BASE_HAZE * np.exp(-np.maximum(y, 0.0) / BASE_HAZE_HEIGHT)
    haze = haze_sky * open_sky + (NEAR_ROW["shade"] + base_haze) * in_near + (FAR_ROW["shade"] + base_haze) * in_far
    lit = near_win * in_near + far_win * in_far * FAR_WINDOW_DIM
    rand = np.where(in_near > 0.5, near_rand, far_rand)
    rim = RIM_STRENGTH * (np.exp(-np.maximum(near_top - y, 0.0) / RIM_WIDTH) * in_near
                          + 0.5 * np.exp(-np.maximum(far_top - y, 0.0) / RIM_WIDTH) * in_far)
    starts = np.array([t[0] for t in near])
    ends = np.array([t[1] for t in near])
    has_strip = np.random.default_rng(SEED + 1).random(len(near)) < STRIP_SHARE
    i = np.maximum(near_i, 0)
    to_edge = np.minimum(az - starts[i], ends[i] - az)
    strip = (1.0 - smoothstep(STRIP_WIDTH - px, STRIP_WIDTH + px, to_edge)) * has_strip[i] * (near_i >= 0) * smoothstep(0.0, 0.03, y)
    rim += STRIP_STRENGTH * strip * in_near
    rim += STREET_GLOW * np.exp(-np.maximum(y, 0.0) * STREET_SHARPNESS) * open_sky
    band = BAND_STRENGTH * np.exp(-np.abs(y - BAND_ELEVATION) * BAND_SHARPNESS) * open_sky
    glow = CENTRE_GLOW * np.exp(-np.abs(az) / CENTRE_WIDTH) * np.exp(-np.maximum(y, 0.0) * 6.0) * open_sky
    # everything at that distance soft alike, lights too (owner, 2026-10-31); the windows are softened in their own
    # cells (windows), not here
    sigma = (EDGE_BLUR / (2 * np.pi / width), EDGE_BLUR / (np.pi * (V_BOTTOM - V_TOP) / height))
    haze, rim = blur(haze, *sigma), blur(rim, *sigma)
    return dict(haze=haze, lit=lit, rand=rand, rim=rim, band=band, glow=glow)


def blur(mask, sigma_x, sigma_y):
    """The mask blurred by a Gaussian of sigma_x, sigma_y texels; wrapping around the circle across, clamped up and down."""
    for axis, sigma, mode in ((1, sigma_x, "wrap"), (0, sigma_y, "edge")):
        r = int(np.ceil(sigma * 3.0))
        k = np.exp(-0.5 * (np.arange(-r, r + 1) / sigma) ** 2)
        k /= k.sum()
        pad = [(0, 0), (0, 0)]
        pad[axis] = (r, r)
        padded = np.pad(mask, pad, mode=mode)
        mask = sum(k[i] * np.take(padded, np.arange(i, i + mask.shape[axis]), axis=axis) for i in range(2 * r + 1))
    return mask


def to_bytes(mask, scale):
    return np.clip(np.round(mask / scale * 255.0), 0, 255).astype(np.uint8)


def main():
    m = masks(*SHARP_SIZE)
    sharp = np.stack([to_bytes(m["haze"], HAZE_SCALE), to_bytes(m["lit"], 1.0), to_bytes(m["rand"], 1.0),
                      to_bytes(m["rim"], RIM_SCALE)], axis=-1)
    Image.fromarray(sharp, "RGBA").save(OUT / "night_city_sky_sharp.png", optimize=True)
    m = masks(*SOFT_SIZE)
    soft = np.stack([to_bytes(m["band"], BAND_SCALE), to_bytes(m["glow"], GLOW_SCALE), np.zeros(m["band"].shape, np.uint8)], axis=-1)
    Image.fromarray(soft, "RGB").save(OUT / "night_city_sky_soft.png", optimize=True)


if __name__ == "__main__":
    main()

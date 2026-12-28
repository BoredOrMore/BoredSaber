"""Writes game/env/city_signs.png: the faces of Night City's shop and hotel signs (NightCityRig SIGNS, CitySign.gdshader).

Each face is a distance field: grey 128 is the edge of a lit letter, tube or picture, lighter is inside it and darker
outside, RANGE metres from black to 128. The shader draws the crisp light and its glow from that at any distance.
Words say what a place is (HOTEL, CAFE), never a brand (owner, 2026-10-25 and 2026-12-23). A sign's size keeps to Hong
Kong's rule for signs that stick out of a wall, a face of at most 20 square metres
(https://bd.gov.hk/en/building-works/signboards/signboards-eligible-for-validation/index_vsus_type1.html).
Prints each face's place in the picture for NightCityRig.SIGNS.
Run from the repo root: python3 tools/bake_city_signs.py   (numpy, scipy, Pillow)
"""
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy.ndimage import distance_transform_edt

OUT = "game/env/city_signs.png"
FONT = "game/ui/fonts/Roboto-Variable.ttf"
# pixels a metre in the picture, how many times finer the faces are drawn first, metres from black to the edge's grey
SCALE = 48
FINE = 4
RANGE = 0.3
SIZE = (512, 640)
# the tube round a face's edge: how far in it runs and how thick it is, in metres
TUBE_IN = 0.16
TUBE = 0.07
# marquee bulbs (the cinema): their distance apart and radius, in metres
BULB_STEP = 0.42
BULB = 0.08

# name: words, picture above them, width, height (metres), written downward, round the edge ("tube", "bulbs", "none"),
# place in the picture (pixels)
FACES = {
	"cinema": ("CINEMA", None, 2.0, 10.0, True, "bulbs", (0, 0)),
	"karaoke": ("KARAOKE", "note", 2.0, 10.0, True, "tube", (100, 0)),
	"ramen": ("RAMEN", "bowl", 1.6, 7.6, True, "tube", (200, 0)),
	"cafe": ("CAFE", "cup", 1.6, 6.4, True, "tube", (280, 0)),
	"bar": ("BAR", "glass", 1.6, 5.2, True, "tube", (360, 0)),
	"pharmacy": ("", "cross", 2.4, 2.4, False, "none", (200, 368)),
	"open24": ("24H", None, 1.6, 0.8, False, "none", (280, 316)),
	# the roof sign: drawn at half the size it stands (NightCityRig.SIGNS)
	"hotel": ("HOTEL", None, 7.0, 2.2, False, "none", (0, 492)),
}
# the letters' weight
WORD_WEIGHT = 700


def font(height_px):
	"""Roboto Bold with capitals height_px tall."""
	f = ImageFont.truetype(FONT, 100)
	f.set_variation_by_axes([WORD_WEIGHT, 100])
	top, bottom = f.getbbox("H")[1::2]
	f = ImageFont.truetype(FONT, round(100 * height_px / (bottom - top)))
	f.set_variation_by_axes([WORD_WEIGHT, 100])
	return f


def picture(d, kind, cx, cy, s):
	"""Draws a sign's picture centred at cx, cy in a square s wide (all in fine pixels)."""
	w = max(round(s * 0.09), 1)
	box = lambda x0, y0, x1, y1: [cx + x0 * s, cy + y0 * s, cx + x1 * s, cy + y1 * s]
	if kind == "note":
		for x in (-0.24, 0.26):
			d.ellipse(box(x - 0.17, 0.2, x + 0.1, 0.42), fill=1)
			d.rectangle(box(x + 0.02, -0.36, x + 0.1, 0.3), fill=1)
		d.polygon([(cx - 0.22 * s, cy - 0.36 * s), (cx + 0.36 * s, cy - 0.46 * s), (cx + 0.36 * s, cy - 0.26 * s),
				(cx - 0.22 * s, cy - 0.16 * s)], fill=1)
	elif kind == "cup":
		d.rounded_rectangle(box(-0.36, -0.1, 0.2, 0.32), radius=s * 0.12, outline=1, width=w)
		d.arc(box(0.08, -0.04, 0.42, 0.22), -90, 90, fill=1, width=w)
		d.rectangle(box(-0.42, 0.4, 0.3, 0.48), fill=1)
		for x in (-0.2, 0.0):
			d.arc(box(x - 0.06, -0.46, x + 0.06, -0.3), 90, 270, fill=1, width=w)
			d.arc(box(x - 0.06, -0.32, x + 0.06, -0.16), -90, 90, fill=1, width=w)
	elif kind == "bowl":
		d.pieslice(box(-0.44, -0.4, 0.44, 0.44), 0, 180, fill=1)
		d.rectangle(box(-0.18, 0.4, 0.18, 0.48), fill=1)
		for x in (0.02, 0.16):
			d.line([(cx + x * s, cy - 0.04 * s), (cx + (x + 0.26) * s, cy - 0.48 * s)], fill=1, width=w)
		for x in (-0.3, -0.17, -0.04):
			d.arc(box(x - 0.07, -0.3, x + 0.07, -0.04), 180, 360, fill=1, width=w)
	elif kind == "glass":
		d.line([(cx - 0.36 * s, cy - 0.38 * s), (cx + 0.36 * s, cy - 0.38 * s), (cx, cy + 0.06 * s),
				(cx - 0.36 * s, cy - 0.38 * s)], fill=1, width=w, joint="curve")
		d.line([(cx, cy), (cx, cy + 0.42 * s)], fill=1, width=w)
		d.rectangle(box(-0.22, 0.38, 0.22, 0.46), fill=1)
		d.ellipse(box(-0.09, -0.3, 0.07, -0.14), fill=1)
	elif kind == "cross":
		# two nested outlines, as pharmacy crosses are tubed
		for arm, half in ((0.46, 0.17), (0.32, 0.06)):
			points = [(-half, -arm), (half, -arm), (half, -half), (arm, -half), (arm, half), (half, half),
					(half, arm), (-half, arm), (-half, half), (-arm, half), (-arm, -half), (-half, -half)]
			points = [(cx + x * s, cy + y * s) for x, y in points]
			d.line(points + points[:2], fill=1, width=round(s * 0.045), joint="curve")


def face(words, kind, width, height, down, edge):
	"""A face as a distance field in metres (inside positive), SCALE pixels a metre."""
	k = SCALE * FINE
	size = (round(width * SCALE) * FINE, round(height * SCALE) * FINE)
	img = Image.new("1", size)
	d = ImageDraw.Draw(img)
	border = 0.0
	if edge == "tube":
		inset = TUBE_IN * k
		d.rounded_rectangle([inset, inset, size[0] - inset, size[1] - inset], radius=0.14 * k, outline=1, width=round(TUBE * k))
		border = TUBE_IN + TUBE
	elif edge == "bulbs":
		border = TUBE_IN + BULB
		w, h = width - TUBE_IN * 2.0, height - TUBE_IN * 2.0
		for a, b, length in (((0, 0), (1, 0), w), ((1, 0), (1, 1), h), ((1, 1), (0, 1), w), ((0, 1), (0, 0), h)):
			n = round(length / BULB_STEP)
			for i in range(n):
				x = (TUBE_IN + w * (a[0] + (b[0] - a[0]) * i / n)) * k
				y = (TUBE_IN + h * (a[1] + (b[1] - a[1]) * i / n)) * k
				d.ellipse([x - BULB * k, y - BULB * k, x + BULB * k, y + BULB * k], fill=1)
	pad = 0.18
	top = border + pad if border else 0.14
	if kind == "cross":
		picture(d, kind, size[0] / 2, size[1] / 2, size[0])
	elif kind:
		s = width - top * 2.0 + 0.1
		picture(d, kind, size[0] / 2, (top + s / 2) * k, s * k)
		top += s + 0.12
	if down:
		# the letters one under another, evenly spread
		step = (height - top - border - pad) / len(words)
		f = font(min(step * 0.74, (width - border * 2.0 - pad * 2.0) * 1.15) * k)
		for i, letter in enumerate(words):
			d.text((size[0] / 2, (top + step * (i + 0.5)) * k), letter, fill=1, font=f, anchor="mm")
	elif words:
		f = font((height - top * 2.0) * k)
		if f.getlength(words) > (width - top * 2.0) * k:
			f = font((height - top * 2.0) * k * (width - top * 2.0) * k / f.getlength(words))
		box = d.textbbox((0, 0), words, font=f)
		d.text((size[0] / 2 - (box[0] + box[2]) / 2, size[1] / 2 - (box[1] + box[3]) / 2), words, fill=1, font=f)
	lit = np.asarray(img)
	field = (distance_transform_edt(lit) - distance_transform_edt(~lit)) / k
	return field.reshape(size[1] // FINE, FINE, size[0] // FINE, FINE).mean(axis=(1, 3))


def main():
	atlas = np.full((SIZE[1], SIZE[0]), -RANGE)
	for name, (words, kind, width, height, down, edge, at) in FACES.items():
		f = face(words, kind, width, height, down, edge)
		h, w = f.shape
		assert at[0] + w <= SIZE[0] and at[1] + h <= SIZE[1], name
		assert (atlas[at[1]:at[1] + h, at[0]:at[0] + w] == -RANGE).all(), f"{name} overlaps"
		atlas[at[1]:at[1] + h, at[0]:at[0] + w] = f
		print(f"{name}: Rect2({at[0]}, {at[1]}, {w}, {h})")
	Image.fromarray(np.round(np.clip(0.5 + atlas / (2.0 * RANGE), 0.0, 1.0) * 255).astype(np.uint8)).save(OUT)


main()

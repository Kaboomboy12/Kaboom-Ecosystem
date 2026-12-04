# Erzeugt KaboomKit/Media/tab_leather.tga: edles Leder-Etikett als Wimpel (abgerundete Spitze).
# Glattes Leder mit feiner Narbung, leichter Glanz oben, geprägte Kante, Ziernaht innen.
# Hell gehalten, wird per SetVertexColor satt eingefärbt (Naht = hellerer Ton derselben Farbe).
# 256x128 (Seitenverhältnis 2:1 wie im Spiel, 96x48), ganze Fläche. Aufruf: python3 tools/make-tab.py
import numpy as np
from PIL import Image, ImageFilter
import os, math

W, H, S = 256, 128, 4
CANVAS_H = 128
w, h = W * S, H * S
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "KaboomKit", "Media")
rng = np.random.default_rng(3)

def blur(a, r):
    return np.asarray(Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(r)), np.float32) / 255
def noise(sx, sy=None):
    sy = sy or sx
    n = rng.random((h // sy + 2, w // sx + 2)).astype(np.float32)
    return np.asarray(Image.fromarray((n * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC), np.float32) / 255

yy, xx = np.mgrid[0:h, 0:w].astype(np.float32) + 0.5
cy = h / 2
def sdf_shape(inset):
    i = inset * S
    top, bot = 5 * S + i, h - 5 * S - i
    half = (bot - top) / 2
    be = 168 * S
    tip = (W - 5) * S - i
    r = 20 * S
    body = (np.abs(yy - cy) <= half) & (xx <= be)
    L = tip - be
    t = (xx - be) / L
    tri = (xx > be) & (np.abs(yy - cy) <= half * (1 - t))
    ang = math.atan2(half, L)
    ccx = tip - r / math.sin(ang)
    circ = (xx - ccx) ** 2 + (yy - cy) ** 2 <= r * r
    tri = np.where(xx > ccx + r * math.sin(ang), circ, tri)
    return (body | tri).astype(np.float32)

outer = sdf_shape(0)
# Narbung: feine Zellen (kleine Poren) + weiche Wolken
pores = blur((rng.random((h, w)) > 0.985).astype(np.float32), 1.0 * S)
grain = 0.5 * noise(3) + 0.5 * noise(7)
lum = 0.86 + 0.06 * (grain - 0.5) - 0.18 * pores + 0.05 * (noise(60) - 0.5)
# geprägte Kante: Wulst innen, außen dunkler
d_in = blur(outer, 3.5 * S)
bevel = np.clip((1 - d_in) * 2.2, 0, 1)
lum *= 1 - 0.40 * bevel
# Licht von oben auf der Prägung
light = blur(outer, 2 * S)
gy = np.gradient(light, axis=0)
lum += np.clip(gy * 60, -0.15, 0.15) * -1
# Glanz: weiche Lichtkante im oberen Drittel
gloss = np.exp(-((yy - (cy - 26 * S)) / (12 * S)) ** 2) * 0.14 * outer
lum += gloss
# Ziernaht: gestrichelte Linie innen entlang der Kontur (oben, unten, Spitze)
n1, n2 = sdf_shape(7.5), sdf_shape(9.0)
seam = np.clip(n1 - n2, 0, 1)
seam[:, : 14 * S] = 0
# Strichelung entlang der Länge (über Winkel/Position grob, reicht optisch)
phase = (xx + np.abs(yy - cy) * 0.6) / (7 * S)
dash = ((phase % 1.0) < 0.62).astype(np.float32)
seam = blur(seam * dash, 0.4 * S)
hole = blur(np.clip(sdf_shape(8.25) - sdf_shape(8.25 + 0.01), 0, 1), 0.1)
lum = lum * (1 - 0.10 * blur(seam, 1.2 * S)) + 0.30 * seam   # Faden heller, kleine Vertiefung daneben
# Schatten links (steckt hinter dem Fenster)
lum *= 1 - np.clip(1 - xx / (16 * S), 0, 1) * 0.35
lum = np.clip(lum, 0, 1.2) / 1.2 * 1.08
rgb = np.clip(np.dstack([lum, lum * 0.97, lum * 0.93]), 0, 1)
img = np.dstack([rgb, outer])
im = Image.fromarray((np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").resize((W, H), Image.LANCZOS)
canvas = Image.new("RGBA", (W, CANVAS_H), (0, 0, 0, 0))
canvas.paste(im, (0, (CANVAS_H - H) // 2))
canvas.save(os.path.join(OUT, "tab_leather.tga"))

tints = [(0.50, 0.06, 0.14), (0.12, 0.24, 0.62), (0.06, 0.42, 0.24), (0.78, 0.54, 0.10), (0.32, 0.14, 0.56), (0.70, 0.30, 0.08)]
bg = Image.new("RGBA", (130, 7 * 54 + 10), (60, 40, 25, 255))
for i in range(7):
    t = tints[i] if i < 6 else (0.36, 0.24, 0.14)
    k = 1 if i == 0 else 0.85
    ww = 106 if i == 0 else 96
    arr = np.asarray(im, np.float32) / 255
    sh = arr.copy(); sh[..., :3] = 0; sh[..., 3] *= 0.5
    shi = Image.fromarray((sh * 255).astype(np.uint8), "RGBA").resize((ww, 48), Image.LANCZOS).filter(ImageFilter.GaussianBlur(2))
    arr[..., :3] *= np.array(t, np.float32) * k * 1.25
    col = Image.fromarray((np.clip(arr, 0, 1) * 255).astype(np.uint8), "RGBA").resize((ww, 48), Image.LANCZOS)
    bg.alpha_composite(shi, (12, 11 + i * 54))
    bg.alpha_composite(col, (10, 8 + i * 54))
bg.resize((bg.width * 2, bg.height * 2), Image.LANCZOS).save("/tmp/tabs_preview.png")
print("ok")

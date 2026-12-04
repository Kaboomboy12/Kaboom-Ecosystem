# Erzeugt die Wimpel-Grafiken für W.PaperTabs (KaboomKit/Media):
#   tab_fill.tga  helle, verwitterte Fläche in Graustufen -> wird per SetVertexColor kräftig eingefärbt
#   tab_edge.tga  dunkler Lederrand + feine Goldlinie, bleibt ungefärbt (liegt darüber)
# Form: links gerade (steckt hinter dem Fenster), rechts Spitze mit abgerundetem Ende.
# Leinwand 256x128 (Zweierpotenz), Wimpel in den Zeilen 16..112 (TexCoord 0.125..0.875).
# Aufruf: python3 tools/make-tab.py
import numpy as np
from PIL import Image, ImageFilter
import os, math

W, H, S = 256, 96, 4            # Wimpelgröße, Überabtastung
CANVAS_H = 128
w, h = W * S, H * S
rng = np.random.default_rng(11)
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "KaboomKit", "Media")

def shape(inset):
    i = inset * S
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32) + 0.5
    cy = h / 2
    body_end = 180 * S
    tip = (W - 4) * S - i
    r = 20 * S
    top, bot = 4 * S + i, h - 4 * S - i
    half = (bot - top) / 2
    body = (yy >= top) & (yy <= bot) & (xx <= body_end)
    L = tip - body_end
    t = (xx - body_end) / L
    tri = (xx > body_end) & (np.abs(yy - cy) <= half * (1 - t))
    ang = math.atan2(half, L)
    ccx = tip - r / math.sin(ang)
    circ = (xx - ccx) ** 2 + (yy - cy) ** 2 <= r * r
    tri = np.where(xx > ccx, circ, tri)
    return (body | tri).astype(np.float32)

def noise(sx, sy=None):
    sy = sy or sx
    n = rng.random((h // sy + 2, w // sx + 2)).astype(np.float32)
    img = Image.fromarray((n * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC)
    return np.asarray(img, dtype=np.float32) / 255

def blur(a, r):
    return np.asarray(Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(r)), dtype=np.float32) / 255

outer = shape(0)
inner = shape(5)
gold_o = shape(8.5)
gold_i = shape(10.5)

# Fläche: hell, mit Flecken, Fasern, abgegriffenen Stellen und dunkleren Rändern
lum = 0.97 + 0.10 * (noise(80) - 0.5) + 0.08 * (noise(20) - 0.5) + 0.05 * (noise(5) - 0.5)
lum += 0.05 * (noise(64, 4) - 0.5)                            # Fasern quer
spots = np.clip((noise(40) - 0.72) * 4, 0, 1)
lum -= 0.22 * blur(spots, 3 * S)                              # Flecken
worn = np.clip((noise(28) - 0.75) * 5, 0, 1)
lum += 0.10 * blur(worn, 2 * S)                               # abgegriffen, heller
age = np.clip((1 - blur(outer, 9 * S)) * 1.8, 0, 1)
lum *= 1 - 0.50 * age                                         # Ränder nachgedunkelt
xs = np.linspace(0, 1, w, dtype=np.float32)[None, :]
lum *= 1 - np.clip(1 - xs * w / (16 * S), 0, 1) * 0.45        # Schatten links (steckt im Buch)
lum = np.clip(lum, 0, 1)

fill = np.dstack([lum, lum, lum, outer])

edge_a = np.clip(outer - inner, 0, 1)
gold_a = np.clip(gold_o - gold_i, 0, 1) * 0.85
dark = np.array([0.16, 0.09, 0.04], np.float32)
goldc = np.array([0.93, 0.74, 0.34], np.float32) * (0.85 + 0.3 * (noise(6)[..., None] - 0.5))
rgb = dark * edge_a[..., None] + goldc * gold_a[..., None]
a = np.clip(edge_a + gold_a, 0, 1)
rgb = np.where(a[..., None] > 0, rgb / np.maximum(a[..., None], 1e-4), 0)
edge = np.dstack([np.clip(rgb, 0, 1), a])

def save(arr, name):
    im = Image.fromarray((np.clip(arr, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").resize((W, H), Image.LANCZOS)
    canvas = Image.new("RGBA", (W, CANVAS_H), (0, 0, 0, 0))
    canvas.paste(im, (0, (CANVAS_H - H) // 2))
    canvas.save(os.path.join(OUT, name))
    return im

f = save(fill, "tab_fill.tga")
e = save(edge, "tab_edge.tga")

# Vorschau mit den Farben aus Paper.lua
tints = [(0.82, 0.10, 0.08), (0.14, 0.32, 0.85), (0.05, 0.58, 0.32), (0.92, 0.66, 0.08), (0.52, 0.16, 0.66), (0.88, 0.40, 0.10)]
bg = Image.new("RGBA", (200, 6 * 46 + 10), (40, 30, 22, 255))
for i, t in enumerate(tints):
    k = 1 if i == 0 else 0.8
    arr = np.asarray(f, dtype=np.float32) / 255
    arr[..., :3] *= np.array(t, np.float32) * k
    col = Image.fromarray((arr * 255).astype(np.uint8), "RGBA")
    col.alpha_composite(e)
    ww = 124 if i == 0 else 112
    bg.alpha_composite(col.resize((ww, 42), Image.LANCZOS), (10, 8 + i * 46))
bg.resize((bg.width * 2, bg.height * 2), Image.LANCZOS).save("/tmp/tabs_preview.png")
print("ok")

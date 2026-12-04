# Erzeugt die Wimpel-Grafiken für W.PaperTabs (KaboomKit/Media/tab_fill1..3.tga):
# gefärbtes Pergament statt glatter Fläche: Fasern, Flecken, ungleichmäßig ausgeblichen,
# ausgefranste Kanten, jede Variante mit leicht anderer Form. Die Grafik ist warm-hell
# und wird per SetVertexColor eingefärbt. Leinwand 256x128, Wimpel in Zeilen 16..112.
# Aufruf: python3 tools/make-tab.py
import numpy as np
from PIL import Image, ImageFilter
import os, math

W, H, S = 256, 96, 4
CANVAS_H = 128
w, h = W * S, H * S
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "KaboomKit", "Media")

def make(seed, body_end, tip_shift, slant):
    rng = np.random.default_rng(seed)
    def noise(sx, sy=None):
        sy = sy or sx
        n = rng.random((h // sy + 2, w // sx + 2)).astype(np.float32)
        return np.asarray(Image.fromarray((n * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC), np.float32) / 255
    def blur(a, r):
        return np.asarray(Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(r)), np.float32) / 255

    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32) + 0.5
    # Rand verbiegen: Koordinaten mit Rauschen verschieben -> unregelmäßige, ausgefranste Kante
    jx = (noise(24) - 0.5) * 3.5 * S + (noise(6) - 0.5) * 1.8 * S
    jy = (noise(24) - 0.5) * 3.5 * S + (noise(6) - 0.5) * 1.8 * S
    X, Y = xx + jx, yy + jy
    cy = h / 2 + slant * (X / w - 0.5) * S
    top, bot = 6 * S, h - 6 * S
    half = (bot - top) / 2
    be = body_end * S
    tip = (W - 6 + tip_shift) * S
    r = 15 * S
    body = (np.abs(Y - cy) <= half) & (X <= be)
    L = tip - be
    t = (X - be) / L
    tri = (X > be) & (np.abs(Y - cy) <= half * (1 - t))
    ang = math.atan2(half, L)
    ccx = tip - r / math.sin(ang)
    circ = (X - ccx) ** 2 + (Y - cy) ** 2 <= r * r
    tri = np.where(X > ccx + r * math.sin(ang), circ, tri)
    shape = (body | tri).astype(np.float32)
    # winzige Ausrisse an der Kante
    bites = (noise(3) > 0.80).astype(np.float32) * (1 - blur(shape, 1.5 * S) > 0.25)
    shape = np.clip(shape - bites * 0.9, 0, 1)
    shape = blur(shape, 0.4 * S)

    # Pergament-Struktur
    lum = 0.80 + 0.16 * (noise(90) - 0.5) + 0.12 * (noise(22) - 0.5) + 0.07 * (noise(5) - 0.5)
    lum += 0.10 * (noise(70, 3) - 0.5)                            # lange Fasern
    lum += 0.06 * (noise(3, 40) - 0.5)                            # Querfasern
    blot = np.clip((noise(36) - 0.70) * 4, 0, 1)
    lum -= 0.20 * blur(blot, 3 * S)                               # Flecken
    fadep = np.clip((noise(60) - 0.45) * 2.5, 0, 1)
    fade = blur(fadep, 6 * S) * np.clip((xx / w - 0.35) * 1.6, 0, 1)  # zur Spitze hin ausgeblichen
    edge = np.clip((1 - blur(shape, 7 * S)) * 2.0, 0, 1)
    lum *= 1 - 0.45 * edge                                        # Ränder angegilbt/dunkler
    xs = xx / w
    lum *= 1 - np.clip(1 - xs * w / (18 * S), 0, 1) * 0.40        # Schatten links (steckt im Buch)
    crease = np.exp(-((xx - (be - 30 * S)) / (1.2 * S)) ** 2) * 0.10
    lum -= crease                                                  # leichte Knickfalte
    lum = np.clip(lum, 0, 1)
    # ausgeblichen = Richtung Pergamentgelb statt Farbe: hell und leicht entsättigt (über RGB, nicht über Tönung)
    base = np.array([1.0, 0.92, 0.78], np.float32)
    rgb = lum[..., None] * base
    rgb = rgb * (1 - 0.30 * fade[..., None]) + np.array([1.0, 0.95, 0.85]) * 0.30 * fade[..., None]
    return np.dstack([np.clip(rgb, 0, 1), shape])

def save(arr, name):
    im = Image.fromarray((np.clip(arr, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").resize((W, H), Image.LANCZOS)
    canvas = Image.new("RGBA", (W, CANVAS_H), (0, 0, 0, 0))
    canvas.paste(im, (0, (CANVAS_H - H) // 2))
    canvas.save(os.path.join(OUT, name))
    return im

ims = [save(make(21, 176, 0, 3), "tab_fill1.tga"),
       save(make(42, 170, -4, -3), "tab_fill2.tga"),
       save(make(77, 182, 2, 1.5), "tab_fill3.tga")]

tints = [(0.62, 0.10, 0.20), (0.20, 0.34, 0.78), (0.12, 0.56, 0.34), (0.88, 0.64, 0.16), (0.42, 0.22, 0.70), (0.84, 0.42, 0.16)]
bg = Image.new("RGBA", (220, 7 * 48 + 10), (60, 40, 25, 255))
for i in range(7):
    t = tints[i] if i < 6 else (0.45, 0.32, 0.20)
    im = ims[i % 3]
    k = 1 if i == 0 else 0.85
    ww = 136 if i == 0 else (124 if i < 6 else 96)
    arr = np.asarray(im, np.float32) / 255
    sh = arr.copy(); sh[..., :3] = 0; sh[..., 3] *= 0.45
    shi = Image.fromarray((sh * 255).astype(np.uint8), "RGBA").resize((ww, 44), Image.LANCZOS).filter(ImageFilter.GaussianBlur(2))
    arr[..., :3] *= np.array(t, np.float32) * k
    col = Image.fromarray((np.clip(arr, 0, 1) * 255).astype(np.uint8), "RGBA").resize((ww, 44), Image.LANCZOS)
    bg.alpha_composite(shi, (13, 11 + i * 48))
    bg.alpha_composite(col, (10, 8 + i * 48))
bg.resize((bg.width * 2, bg.height * 2), Image.LANCZOS).save("/tmp/tabs_preview.png")
print("ok")

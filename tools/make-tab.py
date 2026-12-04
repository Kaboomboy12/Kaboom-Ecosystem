# Erzeugt KaboomKit/Media/tab.tga: Pergament-Lasche mit spitzem, abgerundetem Ende (Wimpel/Lesezeichen).
# Hell gehalten, damit SetVertexColor sie einfärben kann. Aufruf: python3 tools/make-tab.py
import numpy as np
from PIL import Image, ImageFilter
import os, math

W, H, S = 256, 64, 4            # Zielgröße, Überabtastung
w, h = W * S, H * S
rng = np.random.default_rng(7)

def shape(inset):
    """Maske der Lasche, um 'inset' Pixel (Zielmaßstab) nach innen versetzt."""
    i = inset * S
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32) + 0.5
    cy = h / 2
    body_end = 196 * S           # hier beginnt die Spitze
    tip = (W - 6) * S - i        # x der Spitze
    r = 14 * S                    # Rundung der Spitze
    top, bot = 3 * S + i, h - 3 * S - i
    half = (bot - top) / 2
    m = (yy >= top) & (yy <= bot) & (xx >= -1) & (xx <= body_end)
    # Dreieck: Halbhöhe nimmt linear bis zur Spitze ab
    L = tip - body_end
    t = (xx - body_end) / L
    tri = (xx > body_end) & (np.abs(yy - cy) <= half * (1 - t))
    # Spitze abrunden: Kreis, der beide Schrägen berührt
    ang = math.atan2(half, L)
    d = r / math.sin(ang)
    ccx = tip - d
    circ = (xx - ccx) ** 2 + (yy - cy) ** 2 <= r * r
    cut = xx > ccx + r * math.sin(ang) * 0  # Bereich hinter Kreismittelpunkt
    tri = np.where(xx > ccx, circ | (tri & (xx <= ccx)), tri)
    # obere/untere Ecken am Körper leicht abrunden ist nicht nötig (linke Seite steckt hinterm Fenster)
    return (m | tri).astype(np.float32)

outer = shape(0)
inner = shape(4.5)
inner2 = shape(9)
gold_in = shape(7.5)

# Pergament: weiches Rauschen + Fasern
def noise(scale):
    n = rng.random((h // scale + 2, w // scale + 2)).astype(np.float32)
    img = Image.fromarray((n * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC)
    return np.asarray(img, dtype=np.float32) / 255
base = 0.86 + 0.08 * (noise(64) - 0.5) + 0.06 * (noise(16) - 0.5) + 0.03 * (noise(4) - 0.5)
fib = np.asarray(Image.fromarray((rng.random((h, w)) * 255).astype(np.uint8)).filter(ImageFilter.BoxBlur(0)).resize((w, h)), dtype=np.float32) / 255
streak = np.asarray(Image.fromarray((rng.random((h // 8, w // 2)) * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC), dtype=np.float32) / 255
base += 0.04 * (streak - 0.5)

# verbrannte/gealterte Ränder: Abstand zum Rand über Weichzeichnen der Maske
soft = np.asarray(Image.fromarray((outer * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(10 * S)), dtype=np.float32) / 255
age = np.clip((1 - soft) * 1.6, 0, 1)
lum = base * (1 - 0.45 * age)

r_ = lum * 1.00
g_ = lum * 0.92
b_ = lum * 0.74
rgb = np.stack([r_, g_, b_], -1)

# dunkler Lederrand (außen) und feine Goldlinie innen
edge = np.clip(outer - inner, 0, 1)
gold = np.clip(gold_in - inner2, 0, 1) * 0.9
dark = np.array([0.20, 0.12, 0.05], np.float32)
goldc = np.array([0.80, 0.62, 0.28], np.float32)
rgb = rgb * (1 - edge[..., None]) + dark * edge[..., None]
rgb = rgb * (1 - gold[..., None]) + goldc * gold[..., None]
# linke Kante (steckt hinter dem Fenster) ohne Rand
lm = np.zeros((h, w), np.float32); lm[:, : 8 * S] = 1
# leichter Schatten links, als stecke die Lasche im Buch
xs = np.linspace(0, 1, w, dtype=np.float32)[None, :]
shade = np.clip(1 - xs * w / (18 * S), 0, 1) * 0.35
rgb = rgb * (1 - shade[..., None])

alpha = outer
img = np.dstack([np.clip(rgb, 0, 1), alpha])
im = Image.fromarray((img * 255 + 0.5).astype(np.uint8), "RGBA").resize((W, H), Image.LANCZOS)
out = os.path.join(os.path.dirname(__file__), "..", "KaboomKit", "Media", "tab.tga")
im.save(out)
im.resize((W * 2, H * 2), Image.NEAREST).save("/tmp/tab_preview.png")
print("ok", out)

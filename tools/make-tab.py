# Erzeugt KaboomKit/Media/tab_leather.tga: edles, älteres Leder-Etikett als Wimpel (abgerundete Spitze).
# Deutliche Narbung und Poren, Patina (dunklere, abgegriffene Ränder, hellere abgenutzte Stellen),
# tiefe Prägelinie am Rand, Sattlernaht mit einzelnen Stichen. Kanten glatt und sauber.
# Hell gehalten, wird per SetVertexColor eingefärbt. Naht separat: tab_thread.tga (ungefärbt). 256x128 (= 96x48 im Spiel, 2:1).
# Aufruf: python3 tools/make-tab.py
import numpy as np
from PIL import Image, ImageFilter, ImageDraw
import os, math

W, H, S = 256, 128, 4
w, h = W * S, H * S
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "KaboomKit", "Media")
rng = np.random.default_rng(9)

def blur(a, r):
    """Gauß-Weichzeichner in Fließkomma (trennbar, Ränder gespiegelt)."""
    a = np.asarray(a, np.float32)
    k = int(max(1, round(r * 3)))
    x = np.arange(-k, k + 1, dtype=np.float32)
    g = np.exp(-(x / max(r, 1e-3)) ** 2 / 2); g /= g.sum()
    p = np.pad(a, ((0, 0), (k, k)), mode="reflect")
    a = np.stack([np.convolve(row, g, mode="valid") for row in p])
    p = np.pad(a, ((k, k), (0, 0)), mode="reflect")
    return np.stack([np.convolve(col, g, mode="valid") for col in p.T]).T.astype(np.float32)
def noise(sx, sy=None):
    sy = sy or sx
    n = rng.random((h // sy + 2, w // sx + 2)).astype(np.float32)
    return np.asarray(Image.fromarray(n, "F").resize((w, h), Image.BICUBIC), np.float32)

# Geometrie (überabgetastet)
yy, xx = np.mgrid[0:h, 0:w].astype(np.float32) + 0.5
cy = h / 2
top, bot = 6 * S, h - 6 * S
half = (bot - top) / 2
be = 168 * S
tip = (W - 5) * S
r = 20 * S
L = tip - be
nl = math.hypot(L, half)
ang = math.atan2(half, L)
ccx = tip - r / math.sin(ang)
# Abstand nach innen (konvexe Form): Minimum der Abstände zu allen Kanten
d_top = yy - top
d_bot = bot - yy
# obere Schräge: Gerade durch (be, top) und (tip, cy); Normale nach innen
nx, ny = -half / nl, L / nl
d_up = (xx - be) * nx + (yy - top) * ny
d_lo = (xx - be) * nx + (bot - yy) * ny
sdf = np.minimum.reduce([d_top, d_bot, np.where(xx > be, d_up, 1e9), np.where(xx > be, d_lo, 1e9)])
tx = ccx + r * math.sin(ang)
circ_d = r - np.hypot(xx - ccx, yy - cy)
sdf = np.where(xx > tx, circ_d, sdf)
alpha = np.clip(sdf / S + 0.5, 0, 1)

# Leder: Narbung (Faltennetz) + Poren + Wolken
n1 = rng.random((h, w)).astype(np.float32)
dog = blur(n1, 1.6 * S) - blur(n1, 4.5 * S)
wrinkle = np.clip(1 - np.abs(dog) * 22, 0, 1)            # feine Linien zwischen den Narben
pores = blur((rng.random((h, w)) > 0.992).astype(np.float32), 0.7 * S)
lum = 0.80 + 0.10 * (noise(70) - 0.5) + 0.05 * (noise(14) - 0.5)
lum -= 0.10 * wrinkle
lum -= 0.25 * np.clip(pores * 3, 0, 1)
lum += 0.06 * np.clip(dog * 10, -1, 1)                    # Narben leicht gewölbt
# Patina: Ränder abgegriffen dunkler, Mitte stellenweise heller abgenutzt
dist = np.clip(sdf / S, 0, 40)
lum *= 0.62 + 0.38 * np.clip(dist / 9, 0, 1) ** 0.8
worn = np.clip((noise(40) - 0.55) * 3, 0, 1) * np.clip((dist - 8) / 8, 0, 1)
lum += 0.12 * blur(worn, 4 * S)
lum *= 1 - 0.10 * np.clip((noise(24) - 0.6) * 4, 0, 1)    # leichte dunkle Flecken der Zeit
# tiefe Prägelinie: Rinne bei 3.5 px, Licht von oben
g = 5.0
groove = np.exp(-((dist - g) / 0.55) ** 2)
lum -= 0.38 * groove
lum += 0.14 * np.exp(-((dist - g - 1.0) / 0.5) ** 2) * (yy > cy)     # Lichtkante unten innen
lum += 0.14 * np.exp(-((dist - g + 1.0) / 0.5) ** 2) * (yy < cy)     # Lichtkante oben außen
# Glanz (dezent, oberes Drittel)
lum += 0.08 * np.exp(-((yy - (cy - 24 * S)) / (12 * S)) ** 2) * np.clip(dist / 6, 0, 1)
# Schatten links (steckt hinter dem Fenster)
lum *= 1 - np.clip(1 - xx / (14 * S), 0, 1) * 0.35

# Sattlernaht: einzelne schräge Stiche entlang der Kontur bei 7.5 px
d0 = 10.0 * S
pts = []
def line(p0, p1, step):
    n = max(1, int(math.hypot(p1[0] - p0[0], p1[1] - p0[1]) / step))
    return [(p0[0] + (p1[0] - p0[0]) * i / n, p0[1] + (p1[1] - p0[1]) * i / n) for i in range(n)]
step = 11.0 * S
ri = r - d0
# Ecke oben: Schnitt von y = top + d0 mit der nach innen versetzten oberen Schräge
def slant_x(y, upper=True):
    # Punkte mit d_up == d0: (x-be)*nx + (y-top)*ny = d0
    yy_ = (y - top) if upper else (bot - y)
    return be + (d0 - yy_ * ny) / nx
ytop, ybot = top + d0, bot - d0
cx_top = slant_x(ytop, True)
tan_up = (ccx + ri * (half / nl), cy - ri * (L / nl))
tan_lo = (ccx + ri * (half / nl), cy + ri * (L / nl))
path = line((14 * S, ytop), (cx_top, ytop), step)
path += line((cx_top, ytop), tan_up, step)
a0 = math.atan2(tan_up[1] - cy, tan_up[0] - ccx)
a1 = math.atan2(tan_lo[1] - cy, tan_lo[0] - ccx)
na = max(2, int(abs(a1 - a0) * ri / step))
path += [(ccx + ri * math.cos(a0 + (a1 - a0) * i / na), cy + ri * math.sin(a0 + (a1 - a0) * i / na)) for i in range(na)]
path += line(tan_lo, (cx_top, ybot), step)
path += line((cx_top, ybot), (14 * S, ybot), step)
path.append((14 * S, ybot))

thread = Image.new("F", (w, h), 0)
holes = Image.new("F", (w, h), 0)
dt, dh = ImageDraw.Draw(thread), ImageDraw.Draw(holes)
for i in range(len(path) - 1):
    (x0, y0), (x1, y1) = path[i], path[i + 1]
    dx, dy = x1 - x0, y1 - y0
    ln = math.hypot(dx, dy) or 1
    ux, uy = dx / ln, dy / ln
    # Stich: 70 % der Schrittweite, leicht schräg (Sattlerstich)
    sl = 0.6
    ax, ay = x0 + ux * step * 0.12, y0 + uy * step * 0.12
    bx, by = x0 + ux * step * 0.82, y0 + uy * step * 0.82
    ax, ay = ax - uy * sl * S * 2, ay + ux * sl * S * 2
    bx, by = bx + uy * sl * S * 2, by - ux * sl * S * 2
    dt.line([(ax, ay), (bx, by)], fill=1.0, width=int(2.8 * S))
    for (hx, hy) in ((ax, ay), (bx, by)):
        dh.ellipse([hx - 1.7 * S, hy - 1.7 * S, hx + 1.7 * S, hy + 1.7 * S], fill=1.0)
thread = np.asarray(thread, np.float32)
holes = np.asarray(holes, np.float32)
lum -= 0.45 * np.clip(blur(holes, 0.8 * S), 0, 1)              # Stichlöcher
tshade = blur(thread, 0.9 * S)
lum = lum * (1 - 0.30 * tshade)                                 # Schatten unter dem Faden
# Faden kommt als eigene, ungefärbte Ebene (tab_thread.tga): natürliches, ungefärbtes Leinen-/Hanfgarn
tl = np.clip(0.80 + 0.22 * (noise(2) - 0.5) + 0.10 * (blur(thread, 0.5 * S) - 0.5), 0, 1)
thr_rgb = np.dstack([tl * 0.93, tl * 0.86, tl * 0.70])        # cremig-beige
thr = np.dstack([thr_rgb, np.clip(thread, 0, 1) * alpha])
Image.fromarray((np.clip(thr, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").resize((W, H), Image.LANCZOS).save(os.path.join(OUT, "tab_thread.tga"))

lum = np.clip(lum, 0, 1)
rgb = np.dstack([lum, lum * 0.97, lum * 0.92])
img = np.dstack([rgb, alpha])
im = Image.fromarray((np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").resize((W, H), Image.LANCZOS)
im.save(os.path.join(OUT, "tab_leather.tga"))

tints = [(0.62, 0.08, 0.18), (0.15, 0.30, 0.78), (0.08, 0.52, 0.30), (0.98, 0.68, 0.12), (0.40, 0.18, 0.70), (0.88, 0.38, 0.10)]
bg = Image.new("RGBA", (130, 7 * 54 + 10), (60, 40, 25, 255))
for i in range(7):
    t = tints[i] if i < 6 else (0.45, 0.30, 0.18)
    k = 1 if i == 0 else 0.82
    ww = 106 if i == 0 else 96
    arr = np.asarray(im, np.float32) / 255
    sh = arr.copy(); sh[..., :3] = 0; sh[..., 3] *= 0.5
    shi = Image.fromarray((sh * 255).astype(np.uint8), "RGBA").resize((ww, 48), Image.LANCZOS).filter(ImageFilter.GaussianBlur(2))
    arr[..., :3] *= np.array(t, np.float32) * k
    col = Image.fromarray((np.clip(arr, 0, 1) * 255).astype(np.uint8), "RGBA")
    col.alpha_composite(Image.open(os.path.join(OUT, "tab_thread.tga")).convert("RGBA"))
    col = col.resize((ww, 48), Image.LANCZOS)
    bg.alpha_composite(shi, (12, 11 + i * 54))
    bg.alpha_composite(col, (10, 8 + i * 54))
bg.resize((bg.width * 3, bg.height * 3), Image.LANCZOS).save("/tmp/tabs_preview.png")
print("ok")

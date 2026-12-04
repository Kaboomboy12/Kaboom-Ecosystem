# Erzeugt KaboomKit/Media/strike.tga: handgezogener Strich wie von altem, schwarzem Bleistift/Kreide.
# 512x32, leicht gewellt, ungleich dick, körnig, Enden ausgefranst. Aufruf: python3 tools/make-strike.py
import numpy as np
from PIL import Image, ImageFilter
import os, math
W, H, S = 512, 32, 4
w, h = W * S, H * S
rng = np.random.default_rng(5)
xx = np.arange(w, dtype=np.float32)
t = xx / w
# Mittellinie: sanft gewellt und leicht schräg
cy = h / 2 + (1.2 * S) * np.sin(t * 2 * math.pi * 1.3 + 0.7) + (0.8 * S) * np.sin(t * 2 * math.pi * 3.1) + (t - 0.5) * 1.5 * S
# Dicke schwankt, Enden laufen aus
thick = (2.6 * S) * (0.85 + 0.25 * np.sin(t * 2 * math.pi * 2.2 + 1.0))
fade = np.clip(np.minimum(t, 1 - t) / 0.03, 0, 1)
thick *= 0.5 + 0.5 * fade
yy = np.arange(h, dtype=np.float32)[:, None]
d = np.abs(yy - cy[None, :]) / thick[None, :]
core = np.clip(1.2 - d, 0, 1) ** 0.8
# Körnung wie Graphit auf Papier
grain = rng.random((h, w)).astype(np.float32)
grain = np.asarray(Image.fromarray((grain * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2 * S / 4)), np.float32) / 255
streak = rng.random((h // 2, w // 24 + 1)).astype(np.float32)
streak = np.asarray(Image.fromarray((streak * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC), np.float32) / 255
a = core * np.clip(0.55 + 0.9 * (grain - 0.5) * 2.2 + 0.35 * (streak - 0.5), 0, 1)
a *= 0.75 + 0.25 * fade[None, :]
a = np.clip(a * 1.45, 0, 0.97)
lum = 0.10 + 0.08 * grain        # fast schwarz, leicht grau wie Graphit
img = np.dstack([lum, lum, lum * 0.95, a])
im = Image.fromarray((img * 255 + 0.5).astype(np.uint8), "RGBA").resize((W, H), Image.LANCZOS)
im.save(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "KaboomKit", "Media", "strike.tga"))
# Vorschau auf Pergament
bg = Image.new("RGBA", (W, H * 3), (222, 199, 153, 255))
bg.alpha_composite(im, (0, H))
bg.resize((W, H * 3)).save("/tmp/strike_preview.png")
print("ok")

# Erzeugt die einfachen Grafiken für Diagramme (weiß, Form nur über Alpha), unkomprimiertes 32-Bit-TGA:
#   Media/dot.tga  32×32  runder Punkt mit weichem Rand
#   Media/line.tga  8×32  waagrechter Strich, oben und unten weich auslaufend
# Aufruf: python3 tools/make-media.py   (schreibt nach KaboomKit/Media und KaboomCapital/Media)
import math, struct, os

def tga(path, w, h, alpha):
    head = struct.pack('<BBBHHBHHHHBB', 0, 0, 2, 0, 0, 0, 0, 0, w, h, 32, 8 | 0x20)  # oben links beginnend
    body = bytearray()
    for y in range(h):
        for x in range(w):
            body += bytes((255, 255, 255, alpha(x, y)))
    with open(path, 'wb') as f:
        f.write(head + body)

def dot(x, y, size=32, radius=11.6, soft=2.2, sub=4):
    # Mittel aus sub×sub Abtastpunkten je Pixel, Rand weich über "soft" Pixel
    total = 0.0
    c = size / 2
    for i in range(sub):
        for j in range(sub):
            px, py = x + (i + 0.5) / sub - c, y + (j + 0.5) / sub - c
            d = math.hypot(px, py)
            t = min(1.0, max(0.0, (radius + soft / 2 - d) / soft))
            total += t * t * (3 - 2 * t)
    return round(255 * total / (sub * sub))

def line(x, y, h=32, core=18, soft=7):
    # Mitte voll, je "soft" Pixel oben/unten weich ausblenden (glatte S-Kurve)
    centre = (y + 0.5) - h / 2
    edge = core / 2
    if abs(centre) <= edge:
        return 255
    t = max(0.0, 1 - (abs(centre) - edge) / soft)
    return round(255 * t * t * (3 - 2 * t))

here = os.path.dirname(os.path.abspath(__file__))
for addon in ('KaboomKit', 'KaboomCapital'):
    media = os.path.join(here, '..', addon, 'Media')
    tga(os.path.join(media, 'dot.tga'), 32, 32, dot)
    tga(os.path.join(media, 'line.tga'), 8, 32, line)
print('ok')

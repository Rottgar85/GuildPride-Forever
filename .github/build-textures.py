# Malt die Flächen-Texturen des Designs neu (Media/*.tga, ohne Zusatzpakete).
# Aufruf aus dem Hauptordner: python .github/build-textures.py
# Farben wie in UI/GuildPrideTheme.lua. Rahmen zeichnet das Addon selbst (ns.Edge), damit sie beim
# Strecken der Texturen scharf bleiben; nur toast_bg trägt seinen Rahmen im Bild.
import random, struct
random.seed(7)

def rgb(h): return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))
def mix(a, b, t): return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))

def tga(name, w, h, fn):
    """fn(x, y) mit y = 0 oben -> (r, g, b)"""
    out = bytearray(struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, w, h, 32, 8))
    for y in range(h - 1, -1, -1):   # TGA beginnt unten
        for x in range(w):
            r, g, b = (max(0, min(255, int(v + 0.5))) for v in fn(x, y))
            out += bytes((b, g, r, 255))
    with open("Media/%s.tga" % name, "wb") as f: f.write(out)

def grad(top, bottom, h, noise=0.0):
    a, b = rgb(top), rgb(bottom)
    def fn(x, y):
        n = random.uniform(-noise, noise)
        return tuple(v + n for v in mix(a, b, y / (h - 1)))
    return fn

tga("bg", 512, 512, grad("191B1F", "15171B", 512, 1.2))
tga("sidebar", 256, 512, grad("1E2126", "1A1C21", 512, 1.0))
tga("header", 1024, 128, grad("2A2D33", "1D2025", 128, 0.8))
tga("nav", 256, 64, grad("3A3D43", "272A30", 64))
tga("nav_active", 256, 64, grad("6B5A36", "4A3E26", 64))
tga("input", 256, 32, grad("0E1013", "121418", 32))

def toast(x, y):
    w, h = 512, 128
    if x < 2 or y < 2 or x >= w - 2 or y >= h - 2: return rgb("C6A15B")
    if x in (5, w - 6) and 5 <= y <= h - 6 or y in (5, h - 6) and 5 <= x <= w - 6: return rgb("4A4130")
    return mix(rgb("2A2D33"), rgb("17191D"), y / (h - 1))
tga("toast_bg", 512, 128, toast)
print("Texturen geschrieben")

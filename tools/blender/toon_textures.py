"""Erzeugt helle, nahtlos kachelbare Cartoon-Texturen (Farbe + Normal-Map) fuer MaterialVariants.

Die Farbtexturen sind fast weiss/grau, damit BasePart.Color sie einfaerbt (Roblox multipliziert).
Alles ist periodisch (FFT-Rauschen, Worley mit Wrap, Modulo-Muster) -> keine sichtbaren Kanten.

Aufruf: blender --background --factory-startup --python tools/blender/toon_textures.py -- <ausgabeordner>
Ergebnis: <ordner>/tex_<name>_color.png und tex_<name>_normal.png
"""
import os
import sys

import bpy
import numpy as np

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "."
N = 512
yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def pnoise(seed, fx, fy=None):
    """Periodisches Rauschen 0..1; fx/fy = ungefaehre Anzahl Wellen pro Kachel."""
    fy = fx if fy is None else fy
    rng = np.random.default_rng(seed)
    spec = np.fft.fft2(rng.standard_normal((N, N)))
    kx = np.fft.fftfreq(N) * N
    ky = np.fft.fftfreq(N) * N
    KX, KY = np.meshgrid(kx, ky)
    filt = np.exp(-((KX / fx) ** 2 + (KY / fy) ** 2))
    n = np.real(np.fft.ifft2(spec * filt))
    n -= n.min()
    return (n / n.max()).astype(np.float32)


def worley(seed, count):
    """Periodisches Worley: F1, F2 (Pixel) und Index der naechsten Zelle."""
    rng = np.random.default_rng(seed)
    pts = rng.random((count, 2)) * N
    f1 = np.full((N, N), 1e9, np.float32)
    f2 = np.full((N, N), 1e9, np.float32)
    idx = np.zeros((N, N), np.int32)
    for i, (px, py) in enumerate(pts):
        dx = np.abs(xx - px)
        dx = np.minimum(dx, N - dx)
        dy = np.abs(yy - py)
        dy = np.minimum(dy, N - dy)
        d = np.sqrt(dx * dx + dy * dy)
        closer = d < f1
        f2 = np.where(closer, f1, np.minimum(f2, d))
        idx = np.where(closer, i, idx)
        f1 = np.where(closer, d, f1)
    return f1, f2, idx, pts


def rounded_rect_inside(lx, ly, w, h, r):
    """Abstand nach innen (Pixel) in einem abgerundeten Rechteck, <0 = draussen."""
    qx = np.abs(lx - w / 2) - (w / 2 - r)
    qy = np.abs(ly - h / 2) - (h / 2 - r)
    outside = np.sqrt(np.maximum(qx, 0) ** 2 + np.maximum(qy, 0) ** 2) + np.minimum(np.maximum(qx, qy), 0) - r
    return -outside


def save(name, color, height, strength):
    color = np.clip(color, 0, 1)
    # Normal-Map aus Hoehe (periodische Ableitung, OpenGL-Konvention: +Y = oben)
    dhx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * 0.5 * strength
    dhy = -(np.roll(height, -1, 0) - np.roll(height, 1, 0)) * 0.5 * strength
    nz = np.ones_like(height)
    length = np.sqrt(dhx * dhx + dhy * dhy + nz * nz)
    normal = np.stack([-dhx / length, -dhy / length, nz / length], -1) * 0.5 + 0.5
    for suffix, rgb in (("color", np.stack([color] * 3, -1) if color.ndim == 2 else color), ("normal", normal)):
        img = bpy.data.images.new(f"{name}_{suffix}", N, N, alpha=False)
        if suffix == "normal":
            img.colorspace_settings.name = "Non-Color"
        rgba = np.concatenate([rgb, np.ones((N, N, 1), np.float32)], -1)
        img.pixels.foreach_set(np.flipud(rgba).astype(np.float32).ravel())  # Blender: Zeile 0 = unten
        path = os.path.join(OUT, f"tex_{name}_{suffix}.png")
        img.filepath_raw = path
        img.file_format = "PNG"
        img.save()
        print("TEXTUR:", path)


def stamp_strokes(target, height, rng, count, length, value, width=1):
    """Kurze, leicht schraege Striche (Grashalme); value: Helligkeit des Halms."""
    for _ in range(count):
        x0, y0 = rng.random() * N, rng.random() * N
        ang = rng.normal(0, 0.35)
        ln = rng.uniform(*length)
        val = value if np.isscalar(value) else rng.uniform(*value)
        steps = int(ln * 1.5)
        for s in range(steps):
            t = s / steps
            px = int(x0 + np.sin(ang) * ln * t) % N
            py = int(y0 - np.cos(ang) * ln * t) % N
            for w in range(width):
                target[py, (px + w) % N] = val
                height[py, (px + w) % N] = 0.4 + 0.6 * t  # Spitze hoeher
    return target


def grass():
    rng = np.random.default_rng(11)
    base = 0.86 + 0.10 * (pnoise(1, 4) - 0.5) + 0.05 * (pnoise(2, 14) - 0.5)
    height = 0.15 * pnoise(3, 10)
    col = base.copy()
    blades = np.full((N, N), np.nan, np.float32)
    h2 = np.zeros((N, N), np.float32)
    stamp_strokes(blades, h2, rng, 2600, (6, 13), (0.70, 0.80), 2)
    stamp_strokes(blades, h2, rng, 1400, (5, 10), (0.97, 1.0), 2)
    col = np.where(np.isnan(blades), col, blades)
    height = height + h2 * 0.6
    save("grass", col, height, 3.0)


def leaves():
    """Viele ueberlappende, runde Blatt-Buschel (Maler-Reihenfolge), Licht von oben links."""
    rng = np.random.default_rng(22)
    col = np.full((N, N), 0.62, np.float32)
    height = np.zeros((N, N), np.float32)
    for i in range(480):
        cx, cy = rng.random() * N, rng.random() * N
        r = rng.uniform(17, 32)
        dx = (xx - cx + N / 2) % N - N / 2
        dy = (yy - cy + N / 2) % N - N / 2
        # leicht spitzes Blatt: in Laengsrichtung gestreckt
        a = rng.uniform(0, np.pi)
        u = dx * np.cos(a) + dy * np.sin(a)
        v = -dx * np.sin(a) + dy * np.cos(a)
        d = np.sqrt((u / 1.35) ** 2 + v * v) / r
        mask = d < 1
        light = np.clip(0.5 - (dx + dy * 1.2) / (r * 2.4), 0, 1)
        shade = rng.uniform(0.84, 0.98) * (0.80 + 0.20 * light) * (0.78 + 0.22 * smoothstep(1.0, 0.75, d))
        # Mittelrippe
        rib = (np.abs(v) < 1.1) & (d < 0.8)
        shade = np.where(rib, shade * 0.9, shade)
        col = np.where(mask, shade, col)
        height = np.where(mask, np.sqrt(np.clip(1 - d, 0, 1)), height)
    save("leaves", col, height * 5, 2.0)


def bark():
    grooves = pnoise(31, 22, 2.5)
    fine = pnoise(32, 60, 6)
    h = 0.75 * grooves + 0.25 * fine
    col = 0.62 + 0.38 * smoothstep(0.25, 0.7, h)
    col *= 0.94 + 0.06 * pnoise(33, 5)
    save("bark", col, h * 14, 3.0)


def planks():
    rng = np.random.default_rng(41)
    rows = 4
    rh = N / rows
    row = (yy // rh).astype(np.int32)
    ly = yy - row * rh
    seams = rng.uniform(0, N, rows).astype(np.float32)
    lx = (xx - seams[row]) % N
    bright = rng.uniform(0.86, 1.0, rows).astype(np.float32)[row]
    grain = pnoise(42, 3, 40)
    col = bright * (0.93 + 0.09 * grain)
    # Maserungslinien
    lines = np.abs(np.sin((yy + 18 * pnoise(43, 2, 3)) * 0.35)) < 0.07
    col = np.where(lines, col * 0.88, col)
    inside = np.minimum(np.minimum(ly, rh - ly), np.minimum(lx, N - lx))
    bevel = smoothstep(0, 7, inside)
    col = col * (0.5 + 0.5 * bevel)
    # Naegel nahe der Stossfuge
    for r in range(rows):
        for nx in (14, N - 14):
            for ny in (rh * 0.3, rh * 0.7):
                cx = (seams[r] + nx) % N
                cy = r * rh + ny
                d = np.sqrt(((xx - cx + N / 2) % N - N / 2) ** 2 + (yy - cy) ** 2)
                col = np.where(d < 3.2, 0.55, col)
    save("planks", col, bevel * 6 + grain * 1.5, 2.5)


def stone():
    rng = np.random.default_rng(51)
    rows = 6
    rh = N / rows
    col = np.full((N, N), 0.58, np.float32)  # Moertel
    height = np.zeros((N, N), np.float32)
    noise = pnoise(52, 18)
    for r in range(rows):
        widths = []
        while sum(widths) < N - 150:
            widths.append(rng.uniform(70, 130))
        widths.append(N - sum(widths))
        x = rng.uniform(0, N)
        y0 = r * rh
        band = (yy >= y0) & (yy < y0 + rh)
        for w in widths:
            lx = (xx - x) % N
            ly = yy - y0
            d = rounded_rect_inside(lx, ly, w - 6, rh - 6, 16)
            d = np.where(band & (lx < w), rounded_rect_inside(lx - 3, ly - 3, w - 6, rh - 6, 16), -1)
            mask = d > 0
            b = rng.uniform(0.80, 1.0)
            shade = b * (0.92 + 0.12 * noise) * (0.78 + 0.22 * smoothstep(0, 9, d))
            col = np.where(mask, shade, col)
            height = np.where(mask, smoothstep(0, 10, d), height)
            x += w
    save("stone", col, height * 8 + noise * 1.5, 2.5)


def roof():
    rows, cols = 8, 8
    rh, cw = N / rows, N / cols
    row = (yy // rh).astype(np.int32)
    ly = (yy - row * rh) / rh  # 0 oben .. 1 unten
    off = np.where(row % 2 == 1, cw / 2, 0)
    lx = ((xx + off) % cw) / cw  # 0..1
    curve = 0.74 + 0.26 * np.sqrt(np.clip(1 - (2 * lx - 1) ** 2, 0, 1))  # runder unterer Rand (Mitte tiefer)
    rng = np.random.default_rng(61)
    bright = rng.uniform(0.86, 1.0, (rows, cols * 2)).astype(np.float32)
    ci = (((xx + off) // cw).astype(np.int32)) % (cols * 2)
    b = bright[row, ci]
    shade = 0.80 + 0.20 * (1 - ly)  # oben heller, unten dunkler
    col = b * shade
    gap = np.minimum(lx, 1 - lx) * cw
    col = np.where(gap < 2.5, col * 0.6, col)
    col = np.where(ly > curve, col * 0.62, col)  # Schatten unter der Rundung
    height = ly * np.where(ly > curve, 0.2, 1.0)
    save("roof", col, height * 8, 2.5)


def paving():
    rng = np.random.default_rng(71)
    cells = 4
    cs = N / cells
    cx = (xx // cs).astype(np.int32)
    cy = (yy // cs).astype(np.int32)
    lx, ly = xx - cx * cs, yy - cy * cs
    d = rounded_rect_inside(lx - 4, ly - 4, cs - 8, cs - 8, 12)
    bright = rng.uniform(0.86, 1.0, (cells, cells)).astype(np.float32)[cy, cx]
    noise = pnoise(72, 20)
    col = np.where(d > 0, bright * (0.93 + 0.08 * noise) * (0.82 + 0.18 * smoothstep(0, 8, d)), 0.62)
    height = np.where(d > 0, smoothstep(0, 9, d), 0)
    save("paving", col, height * 7 + noise, 2.5)


def rock():
    f1, f2, idx, pts = worley(81, 36)
    rng = np.random.default_rng(82)
    bright = rng.uniform(0.78, 1.0, len(pts)).astype(np.float32)[idx]
    tilt = rng.normal(0, 0.5, (len(pts), 2)).astype(np.float32)
    cx, cy = pts[idx, 0].astype(np.float32), pts[idx, 1].astype(np.float32)
    dx = (xx - cx + N / 2) % N - N / 2
    dy = (yy - cy + N / 2) % N - N / 2
    plane = tilt[idx, 0] * dx + tilt[idx, 1] * dy
    crack = smoothstep(0, 3.0, f2 - f1)
    col = bright * (0.62 + 0.38 * crack) * (0.95 + 0.05 * pnoise(83, 30))
    save("rock", col, plane * 0.05 + crack * 4, 1.5)


def plaster():
    col = 0.93 + 0.05 * (pnoise(91, 6) - 0.5) + 0.04 * (pnoise(92, 70) - 0.5)
    save("plaster", col, pnoise(93, 50) * 1.5, 1.0)


for fn in (grass, leaves, bark, planks, stone, roof, paving, rock, plaster):
    fn()
print("FERTIG")

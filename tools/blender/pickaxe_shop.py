"""Baut den Spitzhacken-Shop (Holz-Fachwerk, Steinmauer, Schild, Faesser, Kisten, Kristalle)
und exportiert ihn als GLB fuer Roblox. Optional zusaetzlich ein Vorschaubild.

Aufruf (ohne Oberflaeche):
  blender --background --factory-startup --python tools/blender/pickaxe_shop.py -- <ausgabe.glb> [vorschau.png]

Masse im Skript sind in Roblox-Studs; beim Export wird auf Meter umgerechnet (1 Stud = 0.28 m).
Blender-Achsen: X = rechts, Y = Tiefe (Front/Eingang zeigt nach -Y), Z = oben.
Asymmetrie zum Pruefen nach dem Import: Tuer links (-X), grosses Fenster rechts (+X), Front nach -Y.
"""
import math
import random
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT_GLB = argv[0] if argv else "pickaxe_shop.glb"
OUT_PNG = argv[1] if len(argv) > 1 else None

STUD = 0.28
random.seed(7)

bpy.ops.wm.read_factory_settings(use_empty=True)

# ── Materialien (Name = spaeter Name des MeshParts in Roblox) ──────────────
COLORS = {
    "StoneA": (0.36, 0.36, 0.37),
    "StoneB": (0.27, 0.27, 0.29),
    "Mortar": (0.12, 0.11, 0.10),
    "Wood": (0.42, 0.23, 0.10),
    "WoodDark": (0.24, 0.12, 0.05),
    "Metal": (0.30, 0.30, 0.32),
    "Glass": (0.60, 0.80, 0.90),
    "SignBoard": (0.50, 0.30, 0.13),
    "Chalkboard": (0.05, 0.06, 0.05),
    "Crystal": (0.15, 0.75, 1.00),
    "Interior": (0.10, 0.06, 0.03),
    "Glow": (1.00, 0.70, 0.30),
}
meshes = {name: bmesh.new() for name in COLORS}


def matrix(loc, rot=(0, 0, 0), size=(1, 1, 1)):
    return (
        Matrix.Translation(Vector(loc))
        @ Euler([math.radians(a) for a in rot]).to_matrix().to_4x4()
        @ Matrix.Diagonal((size[0], size[1], size[2], 1))
    )


def box(mat, size, loc, rot=(0, 0, 0)):
    bmesh.ops.create_cube(meshes[mat], size=1.0, matrix=matrix(loc, rot, size))


def cylinder(mat, radius, depth, loc, rot=(0, 0, 0), segments=12, radius2=None):
    bmesh.ops.create_cone(
        meshes[mat], cap_ends=True, cap_tris=False, segments=segments,
        radius1=radius, radius2=radius if radius2 is None else radius2, depth=depth,
        matrix=matrix(loc, rot),
    )


def gem(mat, radius, loc, stretch=(1, 1, 1.6), rot=(0, 0, 0)):
    bmesh.ops.create_icosphere(meshes[mat], subdivisions=1, radius=radius, matrix=matrix(loc, rot, stretch))


# ── Steinmauern: einzelne Steine in Reihen, Luecken fuer Tuer & Fenster ────
def free_intervals(a0, a1, z_lo, z_hi, holes):
    cuts = sorted((h[0], h[1]) for h in holes if h[2] < z_hi and h[3] > z_lo)
    result, start = [], a0
    for lo, hi in cuts:
        if lo > start:
            result.append((start, min(lo, a1)))
        start = max(start, hi)
    if start < a1:
        result.append((start, a1))
    return result


def stone_wall(axis, fixed, a0, a1, z0, z1, thick, outward, holes=()):
    z = z0
    row = 0
    while z < z1 - 0.05:
        h = min(random.uniform(1.2, 1.7), z1 - z)
        for lo, hi in free_intervals(a0, a1, z, z + h, holes):
            # Fugenmasse dahinter (keine Loecher zwischen den Steinen)
            mid, length = (lo + hi) / 2, hi - lo
            back = fixed - outward * 0.35
            if axis == "x":
                box("Mortar", (length, thick * 0.5, h), (mid, back, z + h / 2))
            else:
                box("Mortar", (thick * 0.5, length, h), (back, mid, z + h / 2))
            a = lo - (random.uniform(0, 1.2) if row % 2 else 0)
            while a < hi - 0.05:
                w = random.uniform(1.6, 3.0)
                s_lo, s_hi = max(a, lo), min(a + w, hi)
                if s_hi - s_lo > 0.3:
                    depth = thick + random.uniform(-0.1, 0.3)
                    push = outward * random.uniform(0.0, 0.18)
                    tilt = random.uniform(-2, 2)
                    mat = "StoneA" if random.random() < 0.6 else "StoneB"
                    center_a = (s_lo + s_hi) / 2
                    size_a, size_z = s_hi - s_lo - 0.14, h - 0.14
                    if axis == "x":
                        box(mat, (size_a, depth, size_z), (center_a, fixed + push, z + h / 2), (0, tilt, 0))
                    else:
                        box(mat, (depth, size_a, size_z), (fixed + push, center_a, z + h / 2), (tilt, 0, 0))
                a += w
        z += h
        row += 1


W, D = 30, 20  # Grundflaeche (x -15..15, y -10..10)
FLOOR = 1.0
WALL_TOP = 14.0
DOOR = (-10.0, -3.0, FLOOR, 10.0)  # x0, x1, z0, z1
WINDOW = (1.0, 12.0, 4.0, 11.0)

# Fundament
box("StoneB", (W + 2, D + 2, FLOOR), (0, 0, FLOOR / 2))
# Innenraum (dunkel, sieht durch Tuer und Fenster nach "drinnen" aus)
box("Interior", (W - 1.2, D - 3.6, WALL_TOP - FLOOR), (0, 1.8, FLOOR + (WALL_TOP - FLOOR) / 2))

stone_wall("x", -10.0, -15, 15, FLOOR, WALL_TOP, 1.2, -1, holes=[DOOR, WINDOW])
stone_wall("x", 10.0, -15, 15, FLOOR, WALL_TOP, 1.2, 1)
stone_wall("y", -15.0, -10, 10, FLOOR, WALL_TOP, 1.2, -1)
stone_wall("y", 15.0, -10, 10, FLOOR, WALL_TOP, 1.2, 1)

# ── Fachwerk ────────────────────────────────────────────────────────────
for x in (-15.2, 15.2):
    for y in (-10.4, 10.4):
        box("WoodDark", (1.8, 1.8, WALL_TOP + 1.5), (x, y, (WALL_TOP + 1.5) / 2))
for x in (DOOR[0] - 0.8, DOOR[1] + 0.8):  # Tuerpfosten
    box("WoodDark", (1.6, 1.6, DOOR[3] + 1.0), (x, -10.6, (DOOR[3] + 1.0) / 2))
box("WoodDark", (DOOR[1] - DOOR[0] + 4.0, 1.7, 1.3), ((DOOR[0] + DOOR[1]) / 2, -10.7, DOOR[3] + 0.6))  # Sturz
box("WoodDark", (W + 3.0, 1.8, 1.5), (0, -10.8, WALL_TOP + 0.6))  # Balken oben vorne
box("WoodDark", (W + 3.0, 1.8, 1.5), (0, 10.8, WALL_TOP + 0.6))
for x in (-15.6, 15.6):
    box("WoodDark", (1.8, D + 3.0, 1.5), (x, 0, WALL_TOP + 0.6))
# Schraege Stuetzen neben der Tuer (wie auf dem Bild)
box("WoodDark", (1.0, 1.0, 5.2), (DOOR[0] - 2.4, -10.9, DOOR[3] + 1.9), (0, -45, 0))
box("WoodDark", (1.0, 1.0, 5.2), (DOOR[1] + 2.4, -10.9, DOOR[3] + 1.9), (0, 45, 0))

# Fensterrahmen, Sprossen, Glas, Fensterbank
wx0, wx1, wz0, wz1 = WINDOW
box("Wood", (wx1 - wx0 + 1.6, 1.4, 0.8), ((wx0 + wx1) / 2, -10.5, wz1 + 0.4))
box("Wood", (wx1 - wx0 + 2.4, 2.2, 0.8), ((wx0 + wx1) / 2, -10.8, wz0 - 0.4))  # Fensterbank
for x in (wx0 - 0.4, wx1 + 0.4):
    box("Wood", (0.8, 1.4, wz1 - wz0 + 1.6), (x, -10.5, (wz0 + wz1) / 2))
for i in (1, 2):
    box("Wood", (0.35, 0.5, wz1 - wz0), (wx0 + (wx1 - wx0) * i / 3, -10.2, (wz0 + wz1) / 2))
box("Wood", (wx1 - wx0, 0.5, 0.35), ((wx0 + wx1) / 2, -10.2, (wz0 + wz1) / 2))
box("Glass", (wx1 - wx0, 0.15, wz1 - wz0), ((wx0 + wx1) / 2, -9.9, (wz0 + wz1) / 2))

# Auslage hinter dem Fenster: Regal mit Spitzhacken und Kristallen
box("Wood", (wx1 - wx0, 2.2, 0.4), ((wx0 + wx1) / 2, -8.6, wz0 + 1.2))
box("Interior", (wx1 - wx0, 0.3, wz1 - wz0), ((wx0 + wx1) / 2, -7.3, (wz0 + wz1) / 2))


def pickaxe(loc, angle, scale=1.0):
    """Spitzhacke: Stiel (WoodDark) + gebogener Kopf (Metal), in der XZ-Ebene gedreht."""
    x, y, z = loc
    rad = math.radians(angle)
    up = (math.sin(rad), 0, math.cos(rad))  # Stielrichtung
    side = (math.cos(rad), 0, -math.sin(rad))
    box("WoodDark", (0.35 * scale, 0.35 * scale, 4.0 * scale), (x, y, z), (0, angle, 0))
    head = (x + up[0] * 2.0 * scale, y, z + up[2] * 2.0 * scale)
    for s in (-1, 1):
        hx = head[0] + side[0] * 1.0 * s * scale
        hz = head[2] + side[2] * 1.0 * s * scale - 0.25 * scale
        box("Metal", (2.2 * scale, 0.4 * scale, 0.5 * scale), (hx, y, hz), (0, angle - 12 * s, 0))


for i, x in enumerate((3.0, 6.5, 10.0)):
    pickaxe((x, -8.6, wz0 + 3.6), (-25, 10, 30)[i], 0.75)
gem("Crystal", 0.5, (4.8, -8.6, wz0 + 1.9))
gem("Crystal", 0.45, (8.4, -8.6, wz0 + 1.85))
gem("Glow", 0.35, (6.5, -7.6, wz1 - 0.8), (1, 1, 1))  # Lampe in der Auslage

# Tuer: zwei offene Fluegel mit Planken und Z-Strebe
door_w = (DOOR[1] - DOOR[0]) / 2
for side, hinge_x in ((-1, DOOR[0]), (1, DOOR[1])):
    angle = 65 * side  # nach aussen geoeffnet
    rad = math.radians(angle)
    # Fluegelmitte: von der Angel aus um door_w/2 in die gedrehte Richtung
    dx = -side * math.cos(rad) * door_w / 2
    dy = -abs(math.sin(rad)) * door_w / 2
    center = (hinge_x + dx, -10.6 + dy, FLOOR + 4.4)
    box("Wood", (door_w, 0.35, 8.6), center, (0, 0, angle))
    box("WoodDark", (door_w * 0.9, 0.2, 0.5), (center[0], center[1] - 0.25, FLOOR + 2.0), (0, 0, angle))
    box("WoodDark", (door_w * 0.9, 0.2, 0.5), (center[0], center[1] - 0.25, FLOOR + 7.0), (0, 0, angle))
    cylinder("Metal", 0.3, 0.2, (center[0], center[1] - 0.35, FLOOR + 4.4), (90, 0, 0), 8)  # Ring

# ── Dach: leicht geneigte Bretter mit Ueberstand ────────────────────────
roof_tilt = math.degrees(math.atan2(2.5, 24.0))
for i in range(-9, 10):
    x = i * 1.75
    lift = random.uniform(-0.08, 0.08)
    box("Wood", (1.6, 25.0, 0.5), (x, 0, WALL_TOP + 2.6 + lift), (-roof_tilt, 0, 0))
box("WoodDark", (W + 4.0, 1.0, 1.2), (0, -12.5, WALL_TOP + 1.6))  # Dachkante vorne

# ── Grosses Schild ueber dem Eingang (gerade, damit der Text in Roblox draufpasst) ──
SIGN_W, SIGN_H = 22.0, 6.5
SIGN_C = (-2.0, -12.2, WALL_TOP + 6.2)
box("SignBoard", (SIGN_W, 0.8, SIGN_H), SIGN_C)
for dx in (-1, 1):  # Rahmen links/rechts + oben/unten
    box("WoodDark", (0.6, 1.0, SIGN_H + 0.6), (SIGN_C[0] + dx * SIGN_W / 2, SIGN_C[1], SIGN_C[2]))
for dz in (-1, 1):
    box("WoodDark", (SIGN_W + 0.6, 1.0, 0.6), (SIGN_C[0], SIGN_C[1], SIGN_C[2] + dz * SIGN_H / 2))
for dx in (-1, 1):  # Metallbeschlaege an den Ecken
    for dz in (-1, 1):
        box("Metal", (1.6, 1.2, 1.6), (SIGN_C[0] + dx * (SIGN_W / 2 - 0.3), SIGN_C[1] - 0.1, SIGN_C[2] + dz * (SIGN_H / 2 - 0.3)))
# Ketten zum Dachbalken (Glieder abwechselnd gedreht)
for dx in (-7.0, 7.0):
    top = SIGN_C[2] + SIGN_H / 2
    for k in range(4):
        rot = (0, 0, 0) if k % 2 == 0 else (0, 0, 90)
        box("Metal", (0.25, 0.7, 1.0), (SIGN_C[0] + dx, SIGN_C[1] + 0.2 + k * 0.3, top + 0.5 + k * 0.8), rot)
# Spitzhacke rechts am Schild
pickaxe((SIGN_C[0] + SIGN_W / 2 - 1.5, SIGN_C[1] - 0.9, SIGN_C[2] + 0.5), 35, 1.6)

# ── Laterne neben der Tuer ──────────────────────────────────────────────
lx, ly, lz = DOOR[1] + 1.8, -11.3, 8.0
box("Metal", (1.0, 1.0, 0.25), (lx, ly, lz + 0.9))
box("Metal", (1.0, 1.0, 0.25), (lx, ly, lz - 0.9))
gem("Glow", 0.45, (lx, ly, lz), (1, 1, 1.3))
box("Metal", (0.2, 1.4, 0.2), (lx, ly + 0.6, lz + 1.1))

# ── Aufsteller "Upgrades!" (gerade Tafel auf zwei Beinen) ────────────────
cx, cy = 14.0, -15.5
box("Chalkboard", (4.6, 0.3, 5.0), (cx, cy, 4.2))
for dx in (-1, 1):
    box("Wood", (0.5, 0.5, 6.8), (cx + dx * 2.5, cy, 3.4))
box("Wood", (5.6, 0.5, 0.5), (cx, cy, 6.9))
box("Wood", (5.6, 0.5, 0.5), (cx, cy, 1.5))

# ── Faesser, Kisten, Kristalle, Steine ──────────────────────────────────
def barrel(x, y, scale=1.0):
    r, h = 1.5 * scale, 3.6 * scale
    cylinder("Wood", r, h, (x, y, h / 2), segments=14)
    cylinder("Wood", r * 1.08, h * 0.35, (x, y, h / 2), segments=14)  # Bauch
    for z in (0.18, 0.82):
        cylinder("Metal", r * 1.04, 0.25, (x, y, h * z), segments=14)


def crate(x, y, size, rot=0.0):
    box("Wood", (size, size, size), (x, y, size / 2), (0, 0, rot))
    rad = math.radians(rot)
    for s in (-1, 1):  # diagonale Latten auf Vorder- und Rueckseite
        oy = s * (size / 2 + 0.05)
        ox, oy2 = -math.sin(rad) * oy, math.cos(rad) * oy
        box("WoodDark", (size * 1.25, 0.15, 0.45), (x + ox, y + oy2, size / 2), (0, 45, rot))
        box("WoodDark", (size, 0.18, 0.4), (x + ox, y + oy2, size - 0.25), (0, 0, rot))
        box("WoodDark", (size, 0.18, 0.4), (x + ox, y + oy2, 0.25), (0, 0, rot))


barrel(-17.0, -13.0)
barrel(-19.8, -11.5, 0.9)
barrel(-17.5, -9.0, 1.0)
crate(-13.0, -13.8, 2.8, 8)
crate(-20.5, -15.0, 2.4, -12)
crate(17.5, -12.5, 3.2, -6)
crate(18.0, -16.2, 2.6, 15)
crate(17.8, -12.4, 2.0, 30)  # gestapelt
for (x, y, r) in ((15.3, -14.0, 0.8), (16.3, -14.8, 0.6), (-11.0, -14.5, 0.6), (19.5, -18.0, 0.7)):
    gem("Crystal", r, (x, y, r * 0.9), (1, 1, 1.6), (random.uniform(-20, 20), random.uniform(-20, 20), 0))
for (x, y, r) in ((-8.0, -15.5, 0.9), (2.0, -14.5, 0.7), (11.0, -17.5, 1.0), (-22.0, -13.0, 1.1)):
    gem("StoneB", r, (x, y, r * 0.5), (1.2, 1.0, 0.7), (0, 0, random.uniform(0, 90)))

# ── Objekte erzeugen, auf Meter skalieren, Materialien ──────────────────
collection = bpy.context.scene.collection
objects = []
for name, bm in meshes.items():
    if not bm.verts:
        continue
    bmesh.ops.scale(bm, vec=(STUD, STUD, STUD), verts=bm.verts)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*COLORS[name], 1.0)
    bsdf.inputs["Roughness"].default_value = 0.85
    if name == "Glow":
        bsdf.inputs["Emission Color"].default_value = (*COLORS[name], 1.0)
        bsdf.inputs["Emission Strength"].default_value = 4.0
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    objects.append(obj)

# Werte fuer die Pruefung nach dem Import
mins = Vector((1e9, 1e9, 1e9))
maxs = Vector((-1e9, -1e9, -1e9))
for obj in objects:
    tris = sum(len(p.vertices) - 2 for p in obj.data.polygons)
    print(f"MESH {obj.name}: {tris} Dreiecke")
    for v in obj.data.vertices:
        for i in range(3):
            mins[i] = min(mins[i], v.co[i])
            maxs[i] = max(maxs[i], v.co[i])
size_m = maxs - mins
print(f"GROESSE m: {size_m.x:.2f} x {size_m.y:.2f} x {size_m.z:.2f}  (Studs: {size_m.x / STUD:.1f} x {size_m.y / STUD:.1f} x {size_m.z / STUD:.1f})")

bpy.ops.export_scene.gltf(filepath=OUT_GLB, export_format="GLB", export_apply=True, export_yup=True)
print("EXPORT:", OUT_GLB)

# ── Optionales Vorschaubild ────────────────────────────────────────────
if OUT_PNG:
    scene = bpy.context.scene
    world = bpy.data.worlds.new("Sky")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.55, 0.75, 1.0, 1)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.6
    scene.world = world
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy = 4.0
    sun.rotation_euler = Euler((math.radians(50), math.radians(-20), math.radians(-35)))
    collection.objects.link(sun)
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    collection.objects.link(cam)
    cam.location = Vector((12, -42, 14)) * STUD
    target = Vector((0, 0, 9)) * STUD
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = 26
    scene.camera = cam
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 24
    scene.render.resolution_x, scene.render.resolution_y = 960, 640
    scene.render.filepath = OUT_PNG
    bpy.ops.render.render(write_still=True)
    print("VORSCHAU:", OUT_PNG)

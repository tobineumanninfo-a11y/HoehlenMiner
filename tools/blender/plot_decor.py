"""Baut die Deko fuer ein Grundstueck (40 x 34 Studs) und exportiert sie als GLB.

Aufruf (ohne Oberflaeche):
  blender --background --factory-startup --python tools/blender/plot_decor.py -- <ausgabe.glb> [vorschau.png]

Alle Positionen sind in Roblox-Koordinaten des Grundstuecks angegeben (Y oben, Boden-Oberkante y = 1,
Eingang bei z = -17, Saeurekanister bei x = -11 / z = 6, Raffinerie bei x = 11 / z = 6, Spawn bei z = -11).
Am Ende wird auf Blender-Achsen umgerechnet: (x, y, z)_Roblox -> (-x, z, y)_Blender; so steht das
importierte Modell in Roblox ohne Drehung richtig. Das winzige Teil "Anchor" markiert den Ursprung
(Mitte des Grundstuecks), damit das Spiel die Deko exakt platzieren kann.
"""
import math
import random
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT_GLB = argv[0] if argv else "plot_decor.glb"
OUT_PNG = argv[1] if len(argv) > 1 else None
STUD = 0.28
random.seed(7)

bpy.ops.wm.read_factory_settings(use_empty=True)

COLORS = {
    "Tile1": (0.55, 0.53, 0.50), "Tile2": (0.42, 0.40, 0.38),
    "BedWood": (0.35, 0.20, 0.09), "Soil": (0.16, 0.09, 0.04),
    "Stem": (0.10, 0.45, 0.08),
    "FlowerRed": (0.90, 0.10, 0.10), "FlowerYellow": (1.0, 0.80, 0.05), "FlowerPink": (1.0, 0.40, 0.70),
    "FlowerCenter": (1.0, 0.85, 0.30),
    "Leaves": (0.12, 0.50, 0.10), "Trunk": (0.30, 0.18, 0.08), "Bush": (0.10, 0.40, 0.10),
    "Metal": (0.10, 0.10, 0.12), "Glow": (1.0, 0.80, 0.45), "Accent": (0.9, 0.9, 0.9),
    "BenchWood": (0.50, 0.30, 0.14), "CartBody": (0.30, 0.28, 0.27), "Ore": (0.30, 0.75, 1.0),
    "Crate": (0.60, 0.40, 0.18), "Barrel": (0.45, 0.25, 0.10), "Anchor": (1, 0, 1),
}
meshes = {name: bmesh.new() for name in COLORS}
FLOOR = 1.0
UP = Euler((math.radians(-90), 0, 0)).to_matrix().to_4x4()  # Kegel/Zylinder-Achse Z -> Y (oben)


def mat_at(pos, rot_y=0.0, size=(1, 1, 1), extra=Matrix.Identity(4)):
    return (Matrix.Translation(Vector(pos)) @ Euler((0, math.radians(rot_y), 0)).to_matrix().to_4x4()
            @ extra @ Matrix.Diagonal((size[0], size[1], size[2], 1)))


def box(mat, size, pos, rot_y=0.0, tilt=(0, 0, 0)):
    extra = Euler([math.radians(a) for a in tilt]).to_matrix().to_4x4()
    bmesh.ops.create_cube(meshes[mat], size=1.0, matrix=mat_at(pos, rot_y, size, extra))


def ball(mat, pos, radii, seg=(10, 6)):
    bmesh.ops.create_uvsphere(meshes[mat], u_segments=seg[0], v_segments=seg[1], radius=1.0,
                              matrix=mat_at(pos, 0, radii))


def blob(mat, pos, radius, subdiv=2):
    bm = meshes[mat]
    before = set(bm.verts)
    bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=radius, matrix=Matrix.Translation(Vector(pos)))
    for v in set(bm.verts) - before:  # etwas unregelmaessig, wirkt natuerlicher
        v.co += (v.co - Vector(pos)).normalized() * random.uniform(-0.12, 0.12) * radius


def cyl(mat, pos, radius, height, seg=10, radius2=None, rot_y=0.0, tilt=None):
    """Senkrechter Zylinder/Kegel, pos = Mitte unten."""
    extra = UP if tilt is None else Euler([math.radians(a) for a in tilt]).to_matrix().to_4x4() @ UP
    center = Vector(pos) + (extra @ Vector((0, 0, height / 2, 0))).to_3d() if False else Vector(pos)
    m = Matrix.Translation(center) @ Euler((0, math.radians(rot_y), 0)).to_matrix().to_4x4() @ extra \
        @ Matrix.Translation(Vector((0, 0, height / 2)))
    bmesh.ops.create_cone(meshes[mat], cap_ends=True, cap_tris=False, segments=seg, radius1=radius,
                          radius2=radius if radius2 is None else radius2, depth=height, matrix=m)


# ── Steinweg vom Eingang und Platz unter den Maschinen ──────────────────
def tiles(x0, x1, z0, z1, size=1.9):
    nx, nz = int((x1 - x0) / 2), int((z1 - z0) / 2)
    for i in range(nx):
        for k in range(nz):
            x = x0 + 1 + i * 2 + random.uniform(-0.06, 0.06)
            z = z0 + 1 + k * 2 + random.uniform(-0.06, 0.06)
            s = size * random.uniform(0.9, 1.0)
            box(random.choice(("Tile1", "Tile1", "Tile2")), (s, 0.16, s), (x, FLOOR + 0.06, z), random.uniform(-6, 6))


tiles(-3, 3, -17, -1)      # Weg (Spawn steht darauf)
tiles(-16, 16, -1, 13)     # Platz

# ── Blumenbeete an den Seiten ──────────────────────────────────────────
FLOWERS = ("FlowerRed", "FlowerYellow", "FlowerPink")


def flower(x, z, color):
    h = random.uniform(0.7, 1.1)
    cyl("Stem", (x, FLOOR + 0.4, z), 0.06, h, seg=5)
    top = FLOOR + 0.4 + h
    ball(color, (x, top, z), (0.32, 0.12, 0.32), seg=(8, 4))
    ball("FlowerCenter", (x, top + 0.08, z), (0.11, 0.07, 0.11), seg=(6, 4))
    ball("Stem", (x + 0.15, FLOOR + 0.6, z), (0.18, 0.05, 0.1), seg=(6, 3))  # Blatt


def bed(x0, x1, z0, z1):
    cx, cz, w, d = (x0 + x1) / 2, (z0 + z1) / 2, x1 - x0, z1 - z0
    box("Soil", (w - 0.3, 0.5, d - 0.3), (cx, FLOOR + 0.2, cz))
    for dz in (-1, 1):
        box("BedWood", (w, 0.6, 0.3), (cx, FLOOR + 0.3, cz + dz * (d / 2 - 0.15)))
    for dx in (-1, 1):
        box("BedWood", (0.3, 0.6, d), (cx + dx * (w / 2 - 0.15), FLOOR + 0.3, cz))
    nx, nz = max(1, int(w / 1.1)), max(1, int(d / 1.1))
    for i in range(nx):
        for k in range(nz):
            fx = x0 + 0.55 + (i + 0.5) * (w - 1.1) / nx + random.uniform(-0.15, 0.15)
            fz = z0 + 0.55 + (k + 0.5) * (d - 1.1) / nz + random.uniform(-0.15, 0.15)
            flower(fx, fz, random.choice(FLOWERS))


for s in (-1, 1):
    bed(min(s * 16.4, s * 19.3), max(s * 16.4, s * 19.3), -11, -2)   # Seitenbeete
    bed(min(s * 8.8, s * 15.2), max(s * 8.8, s * 15.2), -16.4, -14.4)  # vorne am Zaun

# ── Baeume vorne in den Ecken, Bueschchen hinten ──────────────────────
for s in (-1, 1):
    x, z = s * 17.2, -14.6
    cyl("Trunk", (x, FLOOR, z), 0.6, 6.0, seg=8, radius2=0.4)
    for (dx, dy, dz, r) in ((0, 7.2, 0, 2.6), (0.9 * s, 8.6, 0.6, 2.0), (-1.0 * s, 8.4, -0.7, 1.9), (0, 9.8, 0, 1.6)):
        blob("Leaves", (x + dx, FLOOR + dy, z + dz), r)
    for (dx, dz, r) in ((0, 0, 1.5), (-1.6 * s, 0.4, 1.1), (0.3 * s, -1.4, 1.0)):
        blob("Bush", (s * 17.6 + dx, FLOOR + r * 0.6, 14.6 + dz), r, subdiv=2)
for x in (-7.5, 7.5):
    blob("Bush", (x, FLOOR + 0.6, 15.6), 1.0, subdiv=2)

# ── Laternen am Weg, mit Wimpel in Grundstuecksfarbe (Accent) ──────────
for s in (-1, 1):
    x, z = s * 4.3, -15.6
    cyl("Metal", (x, FLOOR, z), 0.35, 0.4, seg=8)
    cyl("Metal", (x, FLOOR + 0.4, z), 0.15, 6.2, seg=8)
    box("Metal", (1.0, 0.15, 1.0), (x, FLOOR + 6.7, z))
    box("Glow", (0.7, 0.9, 0.7), (x, FLOOR + 6.15, z))
    for dx in (-1, 1):
        for dz in (-1, 1):
            box("Metal", (0.08, 0.9, 0.08), (x + dx * 0.36, FLOOR + 6.15, z + dz * 0.36))
    cyl("Metal", (x, FLOOR + 6.75, z), 0.4, 0.4, seg=4, radius2=0.0)
    # Wimpel: Dreieck seitlich an der Stange
    bm = meshes["Accent"]
    yb = FLOOR + 4.3
    verts = [bm.verts.new(Vector(p)) for p in ((x, yb, z), (x, yb + 1.2, z), (x + s * 1.6, yb + 0.6, z))]
    bm.faces.new(verts)
    verts2 = [bm.verts.new(Vector(p)) for p in ((x, yb, z + 0.02), (x + s * 1.6, yb + 0.6, z + 0.02), (x, yb + 1.2, z + 0.02))]
    bm.faces.new(verts2)

# ── Bank hinten in der Mitte (Blick zum Eingang) ───────────────────────
BZ = 14.6
for dx in (-2.2, 2.2):
    box("Metal", (0.25, 1.1, 1.3), (dx, FLOOR + 0.55, BZ))
    box("Metal", (0.25, 1.4, 0.2), (dx, FLOOR + 1.6, BZ + 0.55))
for i in range(3):
    box("BenchWood", (5.4, 0.18, 0.4), (0, FLOOR + 1.15, BZ - 0.45 + i * 0.45))
for i in range(2):
    box("BenchWood", (5.4, 0.35, 0.15), (0, FLOOR + 1.7 + i * 0.5, BZ + 0.62))

# ── Lore mit Erzen neben dem Kanister (links) ───────────────────────────
CX, CZ = -17.2, 7.0
box("CartBody", (2.4, 1.4, 3.4), (CX, FLOOR + 1.3, CZ))
box("Soil", (2.0, 0.2, 3.0), (CX, FLOOR + 1.95, CZ))
for dx in (-1, 1):
    for dz in (-1, 1):
        cyl("Metal", (CX + dx * 1.25, FLOOR + 0.5, CZ + dz * 1.1), 0.5, 0.25, seg=10, tilt=(0, 0, 90))
for i in range(7):
    ox, oz = random.uniform(-0.7, 0.7), random.uniform(-1.2, 1.2)
    h = random.uniform(0.6, 1.2)
    cyl("Ore", (CX + ox, FLOOR + 1.9, CZ + oz), random.uniform(0.2, 0.32), h, seg=6, radius2=0.0,
        tilt=(random.uniform(-25, 25), 0, random.uniform(-25, 25)))

# ── Kisten und Faesser neben der Raffinerie (rechts) ───────────────────
for (x, y, z, s, r) in ((17.4, 0, 9.5, 1.8, 8), (17.2, 0, 11.6, 1.6, -12), (17.3, 1.8, 10.3, 1.4, 20)):
    box("Crate", (s, s, s), (x, FLOOR + y + s / 2, z), r)
    box("BenchWood", (s + 0.05, 0.2, s + 0.05), (x, FLOOR + y + s / 2, z), r)
for (x, z) in ((17.6, 3.2), (16.1, 2.4)):
    cyl("Barrel", (x, FLOOR, z), 0.75, 1.9, seg=12)
    for y in (0.35, 1.5):
        cyl("Metal", (x, FLOOR + y, z), 0.79, 0.12, seg=12)

# ── Anker (Ursprung des Grundstuecks) ──────────────────────────────────
box("Anchor", (0.2, 0.2, 0.2), (0, 0, 0))

# ── Achsen umrechnen (Roblox -> Blender), Objekte erzeugen ─────────────
TO_BLENDER = Matrix(((-1, 0, 0, 0), (0, 0, 1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
collection = bpy.context.scene.collection
objects = []
for name, bm in meshes.items():
    if not bm.verts:
        continue
    bmesh.ops.transform(bm, matrix=Matrix.Scale(STUD, 4) @ TO_BLENDER, verts=bm.verts)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    smooth = name in ("Leaves", "Bush", "FlowerRed", "FlowerYellow", "FlowerPink", "FlowerCenter", "Barrel")
    for p in mesh.polygons:
        p.use_smooth = smooth
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*COLORS[name], 1.0)
    bsdf.inputs["Roughness"].default_value = 0.7
    if name in ("Glow", "Ore"):
        bsdf.inputs["Emission Color"].default_value = (*COLORS[name], 1.0)
        bsdf.inputs["Emission Strength"].default_value = 3.0
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    objects.append(obj)

for obj in objects:
    print(f"MESH {obj.name}: {sum(len(p.vertices) - 2 for p in obj.data.polygons)} Dreiecke")

bpy.ops.export_scene.gltf(filepath=OUT_GLB, export_format="GLB", export_apply=True, export_yup=True)
print("EXPORT:", OUT_GLB)

if OUT_PNG:
    scene = bpy.context.scene
    # Vorschau: Rasen + grobe Platzhalter fuer Zaun-Umriss und Maschinen
    bpy.ops.mesh.primitive_plane_add(size=1, location=(0, 0, 1 * STUD - 0.005))
    ground = bpy.context.active_object
    ground.scale = (40 * STUD, 34 * STUD, 1)
    gmat = bpy.data.materials.new("Grass")
    gmat.use_nodes = True
    gmat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.18, 0.38, 0.10, 1)
    ground.data.materials.append(gmat)
    for (x, z, w, h, d, col) in ((-11, 6, 6, 9, 6, (0.5, 0.9, 0.6, 1)), (11, 6, 9, 9, 7, (0.08, 0.08, 0.08, 1))):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(-x * STUD, z * STUD, (1 + h / 2) * STUD))
        o = bpy.context.active_object
        o.scale = (w * STUD, d * STUD, h * STUD)
        m = bpy.data.materials.new("Ph")
        m.use_nodes = True
        m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = col
        o.data.materials.append(m)
    world = bpy.data.worlds.new("Sky")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.6, 0.8, 1.0, 1)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.9
    scene.world = world
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy = 3.5
    sun.rotation_euler = Euler((math.radians(40), math.radians(10), math.radians(30)))
    collection.objects.link(sun)
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    collection.objects.link(cam)
    cam.location = Vector((0, -40, 30)) * STUD   # von vorne (Eingang) schraeg oben
    target = Vector((0, -1, 2)) * STUD
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = 26
    scene.camera = cam
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 24
    scene.render.resolution_x, scene.render.resolution_y = 960, 620
    scene.render.filepath = OUT_PNG
    bpy.ops.render.render(write_still=True)
    print("VORSCHAU:", OUT_PNG)

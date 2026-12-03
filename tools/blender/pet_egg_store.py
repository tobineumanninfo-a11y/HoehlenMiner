"""Baut den Pet-Egg-Store (blaues Ladengeschaeft mit Glasfront, gelben Saeulen, Neon-Schild,
drei Sockeln mit Eiern, Theke, Regal, Bannern, rotem Teppich) und exportiert ihn als GLB.

Aufruf (ohne Oberflaeche):
  blender --background --factory-startup --python tools/blender/pet_egg_store.py -- <ausgabe.glb> [vorschau.png]

Masse in Roblox-Studs, Export in Metern (1 Stud = 0.28 m). Front/Eingang zeigt nach -Y.
Jedes Teil, das in Roblox eigene Farbe/Material/Funktion bekommt, ist ein eigenes Objekt
(Name = MeshPart-Name in Roblox): Pedestal1..3 + Egg1..3 (links, Mitte, rechts) werden
vom Spiel aus der PetConfig eingefaerbt und beschriftet.
Asymmetrie zum Pruefen: Theke hinten rechts (+X), Regal hinten links (-X), Teppich vorne (-Y).
"""
import math
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT_GLB = argv[0] if argv else "pet_egg_store.glb"
OUT_PNG = argv[1] if len(argv) > 1 else None
STUD = 0.28

bpy.ops.wm.read_factory_settings(use_empty=True)

# Vorschaufarben (in Roblox werden Farben/Materialien neu gesetzt)
COLORS = {
    "Floor": (0.85, 0.85, 0.88), "Carpet": (0.55, 0.03, 0.03), "CarpetGold": (0.9, 0.65, 0.1),
    "WallBlue": (0.10, 0.30, 0.75), "WallInner": (0.55, 0.75, 0.95), "FrameDark": (0.05, 0.08, 0.20),
    "Glass": (0.70, 0.85, 0.95), "Pillar": (0.95, 0.75, 0.10), "Roof": (0.12, 0.35, 0.80),
    "RoofTrim": (0.30, 0.35, 0.45), "SignBox": (0.04, 0.06, 0.10), "SignNeon": (0.1, 0.9, 1.0),
    "CeilingLight": (1, 1, 0.95), "Counter": (0.92, 0.92, 0.95), "CounterTop": (0.15, 0.40, 0.85),
    "Register": (0.15, 0.15, 0.18), "Shelf": (0.95, 0.95, 0.97), "MiniEggs": (1.0, 0.85, 0.4),
    "BannerRed": (0.80, 0.10, 0.10), "BannerPurple": (0.45, 0.15, 0.75), "Bunting": (1.0, 0.8, 0.2),
    "Poster": (0.30, 0.60, 0.95),
    "Pedestal1": (0.2, 0.8, 0.3), "Pedestal2": (0.95, 0.75, 0.15), "Pedestal3": (0.55, 0.2, 0.85),
    "Egg1": (0.95, 0.95, 0.9), "Egg2": (1.0, 0.8, 0.2), "Egg3": (0.9, 0.1, 0.1),
}
meshes = {name: bmesh.new() for name in COLORS}


def matrix(loc, rot=(0, 0, 0), size=(1, 1, 1)):
    return (Matrix.Translation(Vector(loc)) @ Euler([math.radians(a) for a in rot]).to_matrix().to_4x4()
            @ Matrix.Diagonal((size[0], size[1], size[2], 1)))


def box(mat, size, loc, rot=(0, 0, 0)):
    bmesh.ops.create_cube(meshes[mat], size=1.0, matrix=matrix(loc, rot, size))


def prism(mat, radius, depth, loc, segments=8, radius2=None, rot=(0, 0, 22.5)):
    bmesh.ops.create_cone(meshes[mat], cap_ends=True, cap_tris=False, segments=segments, radius1=radius,
                          radius2=radius if radius2 is None else radius2, depth=depth, matrix=matrix(loc, rot))


def egg(mat, radius, loc, stretch=1.35):
    bm = meshes[mat]
    before = set(bm.verts)
    bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=12, radius=radius, matrix=matrix(loc, (0, 0, 0), (1, 1, stretch)))
    # Eiform: oben schmaler als unten
    for v in set(bm.verts) - before:
        t = (v.co.z - loc[2]) / (radius * stretch)
        k = 1.0 - 0.18 * max(t, 0)
        v.co.x = loc[0] + (v.co.x - loc[0]) * k
        v.co.y = loc[1] + (v.co.y - loc[1]) * k


W, D = 36.0, 26.0
HX, HY = W / 2, D / 2
FLOOR = 1.0
WALL_TOP = 16.0
ENTRY = 6.0  # Eingang x -6..6

# Boden (Marmor) mit Vorbau, roter Teppich mit Goldkanten nach vorne
box("Floor", (W + 2, D + 4, FLOOR), (0, -2, FLOOR / 2))
box("Carpet", (7, 14, 0.25), (0, -HY - 4 - 7 + 2, 0.12))
box("Carpet", (7, D - 4, 0.12), (0, -1, FLOOR + 0.06))  # Teppich drinnen
for s in (-1, 1):
    box("CarpetGold", (0.6, 14, 0.28), (s * 2.6, -HY - 4 - 7 + 2, 0.14))

# Waende: aussen blau, innen hellblau
box("WallBlue", (W, 1.0, WALL_TOP - FLOOR), (0, HY - 0.5, FLOOR + (WALL_TOP - FLOOR) / 2))
for s in (-1, 1):
    box("WallBlue", (1.0, D, WALL_TOP - FLOOR), (s * (HX - 0.5), 0, FLOOR + (WALL_TOP - FLOOR) / 2))
    box("WallBlue", (2.0, 1.0, WALL_TOP - FLOOR), (s * (HX - 1.0), -HY + 0.5, FLOOR + (WALL_TOP - FLOOR) / 2))  # Ecken vorne
box("WallBlue", (W, 1.0, 3.0), (0, -HY + 0.5, WALL_TOP - 1.5))  # Band ueber Fenstern und Eingang
box("WallInner", (W - 2.2, 0.2, WALL_TOP - FLOOR - 0.2), (0, HY - 1.1, FLOOR + (WALL_TOP - FLOOR) / 2))
for s in (-1, 1):
    box("WallInner", (0.2, D - 2.2, WALL_TOP - FLOOR - 0.2), (s * (HX - 1.1), 0, FLOOR + (WALL_TOP - FLOOR) / 2))

# Glasfront links und rechts mit dunklem Rahmen
for s in (-1, 1):
    x0, x1 = s * ENTRY, s * (HX - 2.0)
    cx, w = (x0 + x1) / 2, abs(x1 - x0)
    z0, z1 = FLOOR, WALL_TOP - 3.0
    box("Glass", (w, 0.2, z1 - z0), (cx, -HY + 0.5, (z0 + z1) / 2))
    box("FrameDark", (w + 0.8, 0.8, 0.6), (cx, -HY + 0.5, z1))
    box("FrameDark", (w + 0.8, 0.8, 0.8), (cx, -HY + 0.5, z0 + 0.4))
    for x in (x0, x1):
        box("FrameDark", (0.6, 0.8, z1 - z0), (x, -HY + 0.5, (z0 + z1) / 2))

# Gelbe Saeulen am Eingang
for s in (-1, 1):
    x = s * (ENTRY + 0.2)
    box("Pillar", (3.0, 3.0, 1.2), (x, -HY - 1.2, 0.6))
    box("Pillar", (2.2, 2.2, WALL_TOP - 1.2), (x, -HY - 1.2, 1.2 + (WALL_TOP - 1.2) / 2))
    box("Pillar", (3.0, 3.0, 1.0), (x, -HY - 1.2, WALL_TOP + 0.3))

# Flachdach mit Ueberstand und Kante
box("Roof", (W + 4, D + 5, 1.6), (0, -1.5, WALL_TOP + 1.6))
box("RoofTrim", (W + 4.4, D + 5.4, 0.5), (0, -1.5, WALL_TOP + 2.6))

# Schild oben: dunkler Kasten mit Neonrahmen (Text kommt in Roblox drauf)
SIGN_W, SIGN_H, SIGN_Y, SIGN_Z = 26.0, 6.0, -HY - 3.2, WALL_TOP + 6.0
box("SignBox", (SIGN_W, 1.6, SIGN_H), (0, SIGN_Y, SIGN_Z))
for dz in (-1, 1):
    box("SignNeon", (SIGN_W - 1.0, 0.3, 0.35), (0, SIGN_Y - 0.85, SIGN_Z + dz * (SIGN_H / 2 - 0.6)))
for dx in (-1, 1):
    box("SignNeon", (0.35, 0.3, SIGN_H - 1.2), (dx * (SIGN_W / 2 - 0.5), SIGN_Y - 0.85, SIGN_Z))
for dx in (-8, 8):  # Halter aufs Dach
    box("RoofTrim", (0.6, 0.6, 3.0), (dx, SIGN_Y + 0.6, WALL_TOP + 3.5))

# Deckenlampen
for x in (-8, 0, 8):
    for y in (-6, 2):
        box("CeilingLight", (4.0, 1.4, 0.2), (x, y, WALL_TOP - 0.1))

# Drei Sockel (achteckig) mit Eiern: links, Mitte (weiter hinten), rechts
PEDESTALS = [(-10.5, -6.0), (0.0, 1.5), (10.5, -6.0)]
for i, (x, y) in enumerate(PEDESTALS, start=1):
    name = f"Pedestal{i}"
    prism(name, 3.0, 0.8, (x, y, FLOOR + 0.4))
    prism(name, 2.4, 3.4, (x, y, FLOOR + 0.8 + 1.7))
    prism(name, 2.8, 0.7, (x, y, FLOOR + 4.2 + 0.35))
    egg(f"Egg{i}", 1.7, (x, y, FLOOR + 4.9 + 1.7 * 1.35 - 0.1))

# Theke hinten rechts mit Kasse, Regal hinten links mit kleinen Eiern
box("Counter", (12, 3.2, 3.6), (8.5, HY - 5.5, FLOOR + 1.8))
box("CounterTop", (12.6, 3.8, 0.4), (8.5, HY - 5.5, FLOOR + 3.8))
box("Register", (2.2, 1.6, 1.4), (11.0, HY - 5.5, FLOOR + 4.7))
box("Register", (1.6, 0.3, 1.2), (11.0, HY - 6.2, FLOOR + 5.6), (-20, 0, 0))
box("Shelf", (8, 2.0, 8), (-10, HY - 2.2, FLOOR + 4))
for z in (2.6, 5.2, 7.8):
    box("FrameDark", (8.2, 2.2, 0.3), (-10, HY - 2.6, FLOOR + z - 1.0))
    for k in range(4):
        egg("MiniEggs", 0.55, (-13 + k * 2.0, HY - 3.0, FLOOR + z - 0.2))

# Banner an den Seitenwaenden, Poster, Wimpelkette
for s, mat in ((-1, "BannerRed"), (1, "BannerPurple")):
    for y in (-6, 4):
        x = s * (HX - 1.4)
        box(mat, (0.2, 2.6, 5.0), (x, y, 10.5))
        prism(mat, 1.3, 0.2, (x, y, 7.6), segments=3, rot=(0, 90, 0))
box("Poster", (0.2, 6.0, 4.0), (-(HX - 1.3), 0, 7.5))
box("Poster", (0.2, 6.0, 4.0), (HX - 1.3, -1, 7.5))
for k in range(13):
    x = -12 + k * 2.0
    sag = 0.8 * math.sin(math.pi * k / 12)
    prism("Bunting", 0.7, 0.15, (x, HY - 1.4, 13.2 - sag), segments=3, rot=(90, 0, 0))

# ── Objekte erzeugen, auf Meter skalieren ──────────────────────────────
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
    bsdf.inputs["Roughness"].default_value = 0.6
    if name in ("SignNeon", "CeilingLight"):
        bsdf.inputs["Emission Color"].default_value = (*COLORS[name], 1.0)
        bsdf.inputs["Emission Strength"].default_value = 5.0
    if name == "Glass":
        bsdf.inputs["Alpha"].default_value = 0.35
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    objects.append(obj)

mins, maxs = Vector((1e9,) * 3), Vector((-1e9,) * 3)
for obj in objects:
    print(f"MESH {obj.name}: {sum(len(p.vertices) - 2 for p in obj.data.polygons)} Dreiecke")
    for v in obj.data.vertices:
        for i in range(3):
            mins[i], maxs[i] = min(mins[i], v.co[i]), max(maxs[i], v.co[i])
size = maxs - mins
print(f"GROESSE Studs: {size.x / STUD:.1f} x {size.y / STUD:.1f} x {size.z / STUD:.1f}")

bpy.ops.export_scene.gltf(filepath=OUT_GLB, export_format="GLB", export_apply=True, export_yup=True)
print("EXPORT:", OUT_GLB)

if OUT_PNG:
    scene = bpy.context.scene
    world = bpy.data.worlds.new("Sky")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.55, 0.75, 1.0, 1)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.7
    scene.world = world
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy = 4.0
    sun.rotation_euler = Euler((math.radians(50), math.radians(-15), math.radians(-25)))
    collection.objects.link(sun)
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    collection.objects.link(cam)
    cam.location = Vector((0, -50, 13)) * STUD
    target = Vector((0, 0, 10)) * STUD
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = 24
    scene.camera = cam
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 24
    scene.render.resolution_x, scene.render.resolution_y = 960, 560
    scene.render.filepath = OUT_PNG
    bpy.ops.render.render(write_still=True)
    print("VORSCHAU:", OUT_PNG)

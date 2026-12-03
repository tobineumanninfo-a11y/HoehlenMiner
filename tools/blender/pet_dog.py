"""Baut ein niedliches, sitzendes Hunde-Pet (Low-Poly, Cartoon) und exportiert es als GLB.

Aufruf (ohne Oberflaeche):
  blender --background --factory-startup --python tools/blender/pet_dog.py -- <ausgabe.glb> [vorschau.png]

Masse in Roblox-Studs (ca. 3.4 Studs hoch), Export in Metern (1 Stud = 0.28 m). Gesicht zeigt nach -Y.
Ein Objekt pro Farbe (Name = MeshPart-Name in Roblox): Fur, Cream, Ears, Nose, Eyes, Shine, Tongue, Collar, Tag.
"""
import math
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT_GLB = argv[0] if argv else "pet_dog.glb"
OUT_PNG = argv[1] if len(argv) > 1 else None
STUD = 0.28

bpy.ops.wm.read_factory_settings(use_empty=True)

COLORS = {
    "Fur": (0.45, 0.22, 0.08),     # braun
    "Cream": (0.95, 0.85, 0.65),   # heller Bauch / Schnauze
    "Ears": (0.22, 0.10, 0.04),    # dunkle Schlappohren
    "Nose": (0.03, 0.03, 0.03),
    "Eyes": (0.02, 0.02, 0.03),
    "Shine": (1.0, 1.0, 1.0),
    "Tongue": (1.0, 0.35, 0.45),
    "Collar": (0.85, 0.05, 0.05),
    "Tag": (1.0, 0.75, 0.1),
}
meshes = {name: bmesh.new() for name in COLORS}


def matrix(loc, rot=(0, 0, 0), size=(1, 1, 1)):
    return (Matrix.Translation(Vector(loc)) @ Euler([math.radians(a) for a in rot]).to_matrix().to_4x4()
            @ Matrix.Diagonal((size[0], size[1], size[2], 1)))


def ball(mat, loc, radii, rot=(0, 0, 0), seg=(16, 10)):
    bmesh.ops.create_uvsphere(meshes[mat], u_segments=seg[0], v_segments=seg[1], radius=1.0,
                              matrix=matrix(loc, rot, radii))


def ring(mat, loc, major, minor, rot=(0, 0, 0), seg=24, seg2=8):
    bm = meshes[mat]
    before = set(bm.verts)
    m = matrix(loc, rot)
    verts = []
    for i in range(seg):
        a = 2 * math.pi * i / seg
        row = []
        for j in range(seg2):
            b = 2 * math.pi * j / seg2
            r = major + minor * math.cos(b)
            row.append(bm.verts.new(m @ Vector((r * math.cos(a), r * math.sin(a), minor * math.sin(b)))))
        verts.append(row)
    for i in range(seg):
        for j in range(seg2):
            bm.faces.new((verts[i][j], verts[(i + 1) % seg][j], verts[(i + 1) % seg][(j + 1) % seg2], verts[i][(j + 1) % seg2]))


# Koerper (sitzend), heller Bauch
ball("Fur", (0, 0.05, 0.95), (0.85, 0.82, 0.95))
ball("Cream", (0, -0.45, 0.9), (0.55, 0.4, 0.72))
for s in (-1, 1):
    ball("Fur", (s * 0.58, 0.15, 0.42), (0.4, 0.62, 0.42))    # Hinterbeine
    ball("Cream", (s * 0.58, -0.38, 0.12), (0.27, 0.32, 0.14))
    ball("Fur", (s * 0.3, -0.52, 0.5), (0.21, 0.21, 0.45))    # Vorderbeine
    ball("Cream", (s * 0.3, -0.64, 0.14), (0.24, 0.32, 0.16))  # Vorderpfoten

# Halsband mit Marke
ring("Collar", (0, -0.12, 1.72), 0.62, 0.09, rot=(12, 0, 0))
ball("Tag", (0, -0.78, 1.55), (0.15, 0.05, 0.15), seg=(12, 8))

# Kopf, lange Schnauze, Schlappohren
HEAD = Vector((0, -0.2, 2.4))
ball("Fur", HEAD, (0.95, 0.88, 0.85), seg=(20, 12))
ball("Cream", HEAD + Vector((0, -0.7, -0.3)), (0.5, 0.45, 0.36))   # Schnauze
ball("Cream", HEAD + Vector((0, -0.55, 0.35)), (0.16, 0.3, 0.3))   # Blesse auf der Stirn
ball("Nose", HEAD + Vector((0, -1.12, -0.15)), (0.18, 0.12, 0.13), seg=(12, 8))
ball("Tongue", HEAD + Vector((0.05, -1.0, -0.62)), (0.14, 0.1, 0.18), seg=(10, 8))
for s in (-1, 1):
    ball("Ears", HEAD + Vector((s * 0.92, 0.0, -0.05)), (0.22, 0.42, 0.6), rot=(0, s * -18, 0))
    eye = HEAD + Vector((s * 0.36, -0.72, 0.2))
    ball("Eyes", eye, (0.15, 0.08, 0.19))
    ball("Shine", eye + Vector((0.04, -0.07, 0.07)), (0.05, 0.03, 0.055), seg=(8, 6))

# Schwanz: nach oben gebogen (Wedelschwanz), hinten
N = 24
for i in range(N):
    t = i / (N - 1)
    a = math.radians(-10 + 100 * t)
    x = 0.0
    y = 0.75 + 0.55 * math.cos(a) * 0.9
    z = 0.45 + 0.9 * math.sin(a) * 0.9
    r = 0.17 - 0.05 * t
    ball("Cream" if t > 0.85 else "Fur", (x, y, z), (r, r, r), seg=(10, 6))

# ── Objekte erzeugen ──────────────────────────────────────────────
collection = bpy.context.scene.collection
objects = []
for name, bm in meshes.items():
    bmesh.ops.scale(bm, vec=(STUD, STUD, STUD), verts=bm.verts)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for p in mesh.polygons:
        p.use_smooth = True
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*COLORS[name], 1.0)
    bsdf.inputs["Roughness"].default_value = 0.25 if name in ("Eyes", "Shine", "Nose", "Tag") else 0.7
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
print(f"GROESSE Studs: {size.x / STUD:.2f} x {size.y / STUD:.2f} x {size.z / STUD:.2f}")

bpy.ops.export_scene.gltf(filepath=OUT_GLB, export_format="GLB", export_apply=True, export_yup=True)
print("EXPORT:", OUT_GLB)

if OUT_PNG:
    scene = bpy.context.scene
    world = bpy.data.worlds.new("Sky")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.6, 0.8, 1.0, 1)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.8
    scene.world = world
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy = 3.5
    sun.rotation_euler = Euler((math.radians(45), math.radians(-10), math.radians(-30)))
    collection.objects.link(sun)
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    collection.objects.link(cam)
    cam.location = Vector((3.2, -6.0, 3.0)) * STUD
    target = Vector((0.0, 0, 1.55)) * STUD
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = 50
    scene.camera = cam
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 32
    scene.render.resolution_x, scene.render.resolution_y = 700, 700
    scene.render.filepath = OUT_PNG
    bpy.ops.render.render(write_still=True)
    print("VORSCHAU:", OUT_PNG)

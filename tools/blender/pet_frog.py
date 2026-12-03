"""Baut ein niedliches, hockendes Frosch-Pet (Low-Poly, Cartoon) und exportiert es als GLB.

Aufruf (ohne Oberflaeche):
  blender --background --factory-startup --python tools/blender/pet_frog.py -- <ausgabe.glb> [vorschau.png]

Masse in Roblox-Studs (ca. 2.6 Studs hoch), Export in Metern (1 Stud = 0.28 m). Gesicht zeigt nach -Y.
Ein Objekt pro Farbe (Name = MeshPart-Name in Roblox): Skin, Spots, Belly, EyeWhite, Eyes, Shine, Mouth, Cheeks, Crown.
Als legendaeres Pet traegt der Frosch eine kleine goldene Krone.
"""
import math
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT_GLB = argv[0] if argv else "pet_frog.glb"
OUT_PNG = argv[1] if len(argv) > 1 else None
STUD = 0.28

bpy.ops.wm.read_factory_settings(use_empty=True)

COLORS = {
    "Skin": (0.15, 0.60, 0.08),     # gruen
    "Spots": (0.06, 0.35, 0.04),    # dunkelgruene Flecken
    "Belly": (0.85, 0.92, 0.45),    # hellgelb-gruener Bauch
    "EyeWhite": (1.0, 1.0, 1.0),
    "Eyes": (0.02, 0.02, 0.03),
    "Shine": (1.0, 1.0, 1.0),
    "Mouth": (0.35, 0.05, 0.08),
    "Cheeks": (1.0, 0.45, 0.55),
    "Crown": (1.0, 0.72, 0.05),
}
meshes = {name: bmesh.new() for name in COLORS}


def matrix(loc, rot=(0, 0, 0), size=(1, 1, 1)):
    return (Matrix.Translation(Vector(loc)) @ Euler([math.radians(a) for a in rot]).to_matrix().to_4x4()
            @ Matrix.Diagonal((size[0], size[1], size[2], 1)))


def ball(mat, loc, radii, rot=(0, 0, 0), seg=(16, 10)):
    bmesh.ops.create_uvsphere(meshes[mat], u_segments=seg[0], v_segments=seg[1], radius=1.0,
                              matrix=matrix(loc, rot, radii))


def cone(mat, loc, radius, depth, rot=(0, 0, 0), seg=4):
    bmesh.ops.create_cone(meshes[mat], cap_ends=True, cap_tris=False, segments=seg, radius1=radius,
                          radius2=0.0, depth=depth, matrix=matrix(loc, rot))


# Koerper: breit und rund, leicht nach vorne geneigt; Bauch vorne
ball("Skin", (0, 0.1, 0.95), (1.15, 1.0, 0.9), rot=(-12, 0, 0), seg=(20, 12))
ball("Belly", (0, -0.55, 0.8), (0.75, 0.45, 0.62), rot=(-12, 0, 0))
# Kopf geht nahtlos in den Koerper ueber (Frosch hat keinen Hals)
HEAD = Vector((0, -0.25, 1.75))
ball("Skin", HEAD, (1.1, 0.9, 0.62), seg=(20, 12))
# Flecken auf dem Ruecken
for x, y, z, r in ((-0.5, 0.55, 1.45, 0.2), (0.45, 0.65, 1.2, 0.16), (0.05, 0.85, 0.85, 0.18), (0.7, 0.2, 1.55, 0.13)):
    ball("Spots", (x, y, z), (r, r * 0.5, r), rot=(60, 0, 0), seg=(10, 6))

# Grosse Glubschaugen oben auf dem Kopf
for s in (-1, 1):
    eye = HEAD + Vector((s * 0.55, -0.15, 0.6))
    ball("Skin", eye, (0.42, 0.42, 0.4))                       # Augenhuegel
    ball("EyeWhite", eye + Vector((0, -0.2, 0.05)), (0.33, 0.28, 0.33))
    ball("Eyes", eye + Vector((s * -0.03, -0.44, 0.05)), (0.17, 0.08, 0.2))
    ball("Shine", eye + Vector((s * -0.03 + 0.05, -0.51, 0.13)), (0.06, 0.03, 0.065), seg=(8, 6))
    ball("Cheeks", HEAD + Vector((s * 0.72, -0.72, -0.12)), (0.2, 0.06, 0.12), seg=(10, 6))

# Breites Laecheln: Bogen aus kleinen Kugeln
for i in range(15):
    t = i / 14 * 2 - 1      # -1 .. 1
    x = t * 0.55
    z = -0.18 - 0.12 * (1 - t * t)
    y = -0.86 + 0.18 * t * t
    ball("Mouth", HEAD + Vector((x, y, z)), (0.06, 0.05, 0.05), seg=(8, 6))

# Vorderbeine (gerade, vorne) und grosse gefaltete Hinterbeine mit Schwimmfuessen
for s in (-1, 1):
    ball("Skin", (s * 0.5, -0.65, 0.45), (0.17, 0.17, 0.45))
    for k in (-1, 0, 1):   # Finger
        ball("Skin", (s * 0.5 + k * 0.14, -0.88, 0.06), (0.09, 0.16, 0.06), rot=(0, 0, k * 25), seg=(10, 6))
    ball("Skin", (s * 0.98, 0.15, 0.45), (0.42, 0.75, 0.42))     # Oberschenkel
    ball("Skin", (s * 1.05, -0.35, 0.12), (0.28, 0.55, 0.13))    # Unterschenkel am Boden
    for k in (-1, 0, 1):   # Zehen
        ball("Skin", (s * 1.05 + k * 0.18, -0.88, 0.06), (0.1, 0.2, 0.06), rot=(0, 0, k * 30), seg=(10, 6))

# Goldene Krone (legendaer)
CROWN = HEAD + Vector((0, 0.1, 0.82))
bmesh.ops.create_cone(meshes["Crown"], cap_ends=True, cap_tris=False, segments=16, radius1=0.33, radius2=0.33,
                      depth=0.2, matrix=matrix(CROWN))
for i in range(5):
    a = 2 * math.pi * i / 5
    cone("Crown", CROWN + Vector((0.3 * math.cos(a), 0.3 * math.sin(a), 0.2)), 0.1, 0.25, seg=4)

# ── Objekte erzeugen ──────────────────────────────────────────────
collection = bpy.context.scene.collection
objects = []
for name, bm in meshes.items():
    bmesh.ops.scale(bm, vec=(STUD, STUD, STUD), verts=bm.verts)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for p in mesh.polygons:
        p.use_smooth = name != "Crown"
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*COLORS[name], 1.0)
    bsdf.inputs["Roughness"].default_value = 0.25 if name in ("Eyes", "Shine", "Skin", "Crown") else 0.6
    if name == "Crown":
        bsdf.inputs["Metallic"].default_value = 1.0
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
    cam.location = Vector((2.6, -6.5, 3.2)) * STUD
    target = Vector((0.0, 0, 1.25)) * STUD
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

"""Baut ein niedliches, sitzendes Katzen-Pet (Low-Poly, Cartoon) und exportiert es als GLB.

Aufruf (ohne Oberflaeche):
  blender --background --factory-startup --python tools/blender/pet_cat.py -- <ausgabe.glb> [vorschau.png]

Masse in Roblox-Studs (ca. 3 Studs hoch), Export in Metern (1 Stud = 0.28 m). Gesicht zeigt nach -Y.
Ein Objekt pro Farbe (Name = MeshPart-Name in Roblox): Fur, White, Pink, Eyes, Shine, Stripes.
Asymmetrie zum Pruefen: Schwanz liegt auf der rechten Seite der Katze (+X).
"""
import math
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT_GLB = argv[0] if argv else "pet_cat.glb"
OUT_PNG = argv[1] if len(argv) > 1 else None
STUD = 0.28

bpy.ops.wm.read_factory_settings(use_empty=True)

COLORS = {
    "Fur": (1.0, 0.42, 0.10),       # orange
    "Stripes": (0.65, 0.20, 0.03),  # dunkles Orange
    "White": (0.95, 0.93, 0.88),
    "Pink": (1.0, 0.45, 0.55),
    "Eyes": (0.02, 0.02, 0.03),
    "Shine": (1.0, 1.0, 1.0),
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


# Koerper (sitzend) und weisser Bauch
ball("Fur", (0, 0.05, 0.95), (0.82, 0.78, 0.95))
ball("White", (0, -0.42, 0.95), (0.55, 0.42, 0.72))
# Hinterbeine (seitlich ausgebeult) und Vorderpfoten
for s in (-1, 1):
    ball("Fur", (s * 0.55, 0.15, 0.42), (0.38, 0.6, 0.42))
    ball("White", (s * 0.55, -0.38, 0.12), (0.26, 0.3, 0.14))
    ball("White", (s * 0.28, -0.62, 0.14), (0.22, 0.3, 0.16))  # Vorderpfoten
    ball("Fur", (s * 0.28, -0.52, 0.5), (0.2, 0.2, 0.42))      # Vorderbeine

# Kopf (gross, Chibi-Stil)
HEAD = Vector((0, -0.25, 2.35))
ball("Fur", HEAD, (1.05, 0.9, 0.88), seg=(20, 12))
# Wangen-Puschel
for s in (-1, 1):
    ball("Fur", HEAD + Vector((s * 0.85, 0.05, -0.3)), (0.35, 0.4, 0.3))
# Ohren aussen (Fell) und innen (rosa)
for s in (-1, 1):
    ear = HEAD + Vector((s * 0.55, 0.05, 0.72))
    cone("Fur", ear, 0.42, 0.75, rot=(0, s * 20, s * 45))
    cone("Pink", ear + Vector((0, -0.12, -0.04)), 0.26, 0.5, rot=(0, s * 20, s * 45))
# Schnauze, Nase, Augen mit Glanzpunkt
for s in (-1, 1):
    ball("White", HEAD + Vector((s * 0.2, -0.78, -0.25)), (0.28, 0.2, 0.22))
    eye = HEAD + Vector((s * 0.4, -0.76, 0.12))
    ball("Eyes", eye, (0.16, 0.08, 0.22))
    ball("Shine", eye + Vector((s * -0.04 + 0.04, -0.07, 0.08)), (0.055, 0.03, 0.06), seg=(8, 6))
    # Schnurrhaare
    for k, tilt in enumerate((-10, 8)):
        bmesh.ops.create_cube(meshes["Eyes"], size=1.0, matrix=matrix(
            HEAD + Vector((s * 0.78, -0.7, -0.25 + k * 0.12)), (0, tilt * s, 0), (0.55, 0.02, 0.025)))
ball("Pink", HEAD + Vector((0, -0.92, -0.1)), (0.1, 0.06, 0.07), seg=(8, 6))
# Streifen auf der Stirn und am Ruecken
for k, x in enumerate((-0.22, 0.0, 0.22)):
    bmesh.ops.create_cube(meshes["Stripes"], size=1.0, matrix=matrix(
        HEAD + Vector((x, -0.66 + abs(x) * 0.15, 0.55 - abs(x) * 0.35)), (-40, 0, 0), (0.09, 0.12, 0.34 if k == 1 else 0.26)))
for z in (1.05, 1.35):
    ball("Stripes", (0, 0.72, z), (0.5, 0.12, 0.07), seg=(12, 6))

# Schwanz: Kette aus Kugeln, liegt rechts (+X) um den Koerper und hebt die Spitze
N = 36
for i in range(N):
    t = i / (N - 1)
    angle = math.radians(95 - 105 * t)   # von hinten um die rechte Seite (endet seitlich, nicht vor den Pfoten)
    radius = 1.0 + 0.1 * t
    x = radius * math.cos(angle) + 0.05
    y = radius * math.sin(angle) * 0.85 + 0.15
    z = 0.2 + 1.1 * t ** 2.5
    r = 0.19 - 0.04 * t
    ball("Stripes" if t > 0.82 else "Fur", (x, y, z), (r, r, r), seg=(10, 6))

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
    bsdf.inputs["Roughness"].default_value = 0.25 if name in ("Eyes", "Shine") else 0.7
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
    cam.location = Vector((2.2, -6.5, 3.2)) * STUD
    target = Vector((0.1, 0, 1.55)) * STUD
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

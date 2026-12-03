"""Baut einzelne Deko-Modelle fuer Hoehle und Umgebung und exportiert sie als GLB.

Aufruf (ohne Oberflaeche):
  blender --background --factory-startup --python tools/blender/scenery_props.py -- <prop> <ausgabe.glb> [vorschau.png]

<prop>: crystal | mushroom | pine | tree | fountain
Masse in Roblox-Studs (Export: 1 Stud = 0.28 m). Jedes Modell steht mit der Unterseite auf z = 0 (Blender),
Mitte bei x = y = 0. Ein Objekt pro Farbe; der Name wird in Roblox zum MeshPart-Namen.
"""
import math
import random
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
PROP = argv[0] if argv else "crystal"
OUT_GLB = argv[1] if len(argv) > 1 else f"{PROP}.glb"
OUT_PNG = argv[2] if len(argv) > 2 else None
STUD = 0.28
random.seed({"crystal": 3, "mushroom": 5, "pine": 11, "tree": 13, "fountain": 17}.get(PROP, 1))

bpy.ops.wm.read_factory_settings(use_empty=True)
meshes = {}
COLORS = {}


def mesh(name, color):
    if name not in meshes:
        meshes[name] = bmesh.new()
        COLORS[name] = color
    return meshes[name]


def matrix(loc, rot=(0, 0, 0), size=(1, 1, 1)):
    return (Matrix.Translation(Vector(loc)) @ Euler([math.radians(a) for a in rot]).to_matrix().to_4x4()
            @ Matrix.Diagonal((size[0], size[1], size[2], 1)))


def cone(name, color, loc, r1, r2, depth, rot=(0, 0, 0), seg=8):
    """Kegel/Zylinder; loc = Mitte der Unterseite, Achse zeigt (vor Drehung) nach oben."""
    m = matrix(loc, rot) @ Matrix.Translation(Vector((0, 0, depth / 2)))
    bmesh.ops.create_cone(mesh(name, color), cap_ends=True, cap_tris=False, segments=seg,
                          radius1=r1, radius2=r2, depth=depth, matrix=m)


def ball(name, color, loc, radii, rot=(0, 0, 0), seg=(12, 8)):
    bmesh.ops.create_uvsphere(mesh(name, color), u_segments=seg[0], v_segments=seg[1], radius=1.0,
                              matrix=matrix(loc, rot, radii))


def blob(name, color, loc, radius, squash=1.0, jitter=0.14):
    bm = mesh(name, color)
    before = set(bm.verts)
    bmesh.ops.create_icosphere(bm, subdivisions=2, radius=radius, matrix=matrix(loc, size=(1, 1, squash)))
    for v in set(bm.verts) - before:
        v.co += (v.co - Vector(loc)).normalized() * random.uniform(-jitter, jitter) * radius


def crystal_spike(name, color, loc, radius, height, tilt, spin):
    """Sechseckiger Kristall: Saeule + Spitze."""
    body = height * 0.72
    rot = (tilt[0], tilt[1], spin)
    cone(name, color, loc, radius, radius * 0.92, body, rot=rot, seg=6)
    tip_base = (matrix(loc, rot) @ Vector((0, 0, body, 1))).to_3d()
    cone(name, color, tip_base, radius * 0.92, 0.0, height - body, rot=rot, seg=6)


# ── Modelle ─────────────────────────────────────────────────────────
if PROP == "crystal":
    # Kristall-Gruppe (ca. 7 Studs hoch) auf einem flachen Felssockel
    blob("Base", (0.25, 0.23, 0.22), (0, 0, 0.3), 2.4, squash=0.35, jitter=0.2)
    crystal_spike("Crystal", (0.4, 0.8, 1.0), (0, 0, 0.3), 0.75, 6.8, (0, 0), 0)
    for i, (r, h, d) in enumerate(((0.55, 4.6, 1.0), (0.5, 4.0, 1.1), (0.45, 3.4, 1.15), (0.6, 5.0, 0.9),
                                   (0.35, 2.4, 1.6), (0.3, 2.0, 1.7))):
        a = i / 6 * 2 * math.pi + random.uniform(-0.3, 0.3)
        loc = (math.cos(a) * d, math.sin(a) * d, 0.2)
        crystal_spike("Crystal", (0.4, 0.8, 1.0), loc, r, h,
                      (math.degrees(-math.sin(a)) * 0.45, math.degrees(math.cos(a)) * 0.45), random.uniform(0, 60))
    for i in range(5):  # kleine Steinchen
        a = random.uniform(0, 2 * math.pi)
        blob("Base", (0.25, 0.23, 0.22), (math.cos(a) * 2.3, math.sin(a) * 2.3, 0.15), random.uniform(0.3, 0.55), 0.7)

elif PROP == "mushroom":
    # Leuchtpilz-Gruppe: ein grosser, zwei kleine Pilze (ca. 4.5 Studs hoch)
    for (x, y, s) in ((0, 0, 1.0), (1.4, 0.6, 0.6), (-1.1, 0.9, 0.5), (0.4, -1.3, 0.42)):
        stem_h = 2.6 * s
        cone("Stem", (0.92, 0.88, 0.78), (x, y, 0), 0.38 * s, 0.28 * s, stem_h, seg=10)
        ball("Cap", (0.3, 0.9, 1.0), (x, y, stem_h + 0.1 * s), (1.35 * s, 1.35 * s, 0.75 * s), seg=(16, 8))
        ball("Gills", (0.85, 0.8, 0.7), (x, y, stem_h - 0.05 * s), (1.15 * s, 1.15 * s, 0.18 * s), seg=(16, 4))
        for k in range(6):  # Punkte auf dem Hut
            a = k / 6 * 2 * math.pi + s
            ball("Spots", (1, 1, 1), (x + math.cos(a) * 0.75 * s, y + math.sin(a) * 0.75 * s, stem_h + 0.55 * s),
                 (0.16 * s, 0.16 * s, 0.08 * s), seg=(8, 4))
        ball("Spots", (1, 1, 1), (x, y, stem_h + 0.82 * s), (0.2 * s, 0.2 * s, 0.08 * s), seg=(8, 4))

elif PROP == "pine":
    # Tanne (ca. 18 Studs hoch)
    cone("Trunk", (0.30, 0.18, 0.09), (0, 0, 0), 0.9, 0.55, 5.0, seg=8)
    for i, (r, z, h) in enumerate(((5.2, 3.0, 6.5), (4.2, 6.6, 5.6), (3.1, 9.9, 4.8), (1.9, 12.8, 4.6))):
        cone("Needles", (0.08, 0.30, 0.12), (0, 0, z), r, 0.0, h, rot=(0, 0, i * 17), seg=9)

elif PROP == "tree":
    # Laubbaum (ca. 15 Studs hoch) mit leicht schraegem Stamm und Ast
    cone("Trunk", (0.32, 0.2, 0.1), (0, 0, 0), 1.0, 0.6, 7.5, rot=(4, 0, 0), seg=8)
    cone("Trunk", (0.32, 0.2, 0.1), (0, 0.2, 4.8), 0.4, 0.25, 3.2, rot=(0, 50, 0), seg=6)
    for (x, y, z, r) in ((0, 0.5, 10.0, 4.0), (2.6, 0.2, 9.0, 2.9), (-2.4, 0.9, 9.3, 3.0),
                         (0.4, -1.8, 9.6, 2.8), (0.2, 2.4, 9.4, 2.7), (0.3, 0.6, 12.6, 2.6)):
        blob("Leaves", (0.18, 0.5, 0.12), (x, y, z), r)

elif PROP == "fountain":
    # Brunnen (Durchmesser ca. 16 Studs, 9 Studs hoch); Wasser ist ein eigenes Teil ("Water")
    stone = (0.62, 0.6, 0.57)
    cone("Stone", stone, (0, 0, 0), 8.0, 8.0, 0.6, seg=24)                # Bodenplatte
    for k in range(16):                                                   # Rand aus Steinbloecken
        a = k / 16 * 2 * math.pi
        bm = mesh("Rim", (0.75, 0.72, 0.68))
        bmesh.ops.create_cube(bm, size=1.0, matrix=matrix((math.cos(a) * 7.3, math.sin(a) * 7.3, 1.35),
                                                          (0, 0, math.degrees(a)), (1.3, 3.0, 1.5)))
    cone("Water", (0.2, 0.55, 0.9), (0, 0, 0.6), 6.8, 6.8, 1.2, seg=24)     # Wasserbecken
    cone("Stone", stone, (0, 0, 0.6), 1.3, 1.0, 4.4, seg=12)              # Saeule
    cone("Rim", (0.75, 0.72, 0.68), (0, 0, 5.0), 3.2, 3.4, 0.7, seg=16)   # obere Schale
    cone("Water", (0.2, 0.55, 0.9), (0, 0, 5.3), 2.8, 2.8, 0.5, seg=16)
    cone("Stone", stone, (0, 0, 5.7), 0.5, 0.35, 2.0, seg=10)
    ball("Crystal", (0.4, 0.8, 1.0), (0, 0, 8.3), (0.7, 0.7, 1.0), seg=(6, 4))  # Kristall obendrauf

else:
    raise SystemExit(f"unbekanntes Prop: {PROP}")

# ── Objekte erzeugen (Blender: z oben; glTF-Export dreht auf y oben) ─────
collection = bpy.context.scene.collection
GLOW = {"Crystal", "Cap", "Spots"}
objects = []
for name, bm in meshes.items():
    bmesh.ops.scale(bm, vec=(STUD, STUD, STUD), verts=bm.verts)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = name in ("Leaves", "Cap", "Gills", "Stem", "Spots", "Base")
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*COLORS[name], 1.0)
    bsdf.inputs["Roughness"].default_value = 0.3 if name in GLOW else 0.8
    if name in GLOW:
        bsdf.inputs["Emission Color"].default_value = (*COLORS[name], 1.0)
        bsdf.inputs["Emission Strength"].default_value = 2.0
    me.materials.append(mat)
    obj = bpy.data.objects.new(name, me)
    collection.objects.link(obj)
    objects.append(obj)

mins, maxs = Vector((1e9,) * 3), Vector((-1e9,) * 3)
for obj in objects:
    print(f"MESH {obj.name}: {sum(len(p.vertices) - 2 for p in obj.data.polygons)} Dreiecke")
    for v in obj.data.vertices:
        for i in range(3):
            mins[i], maxs[i] = min(mins[i], v.co[i]), max(maxs[i], v.co[i])
size = (maxs - mins) / STUD
print(f"GROESSE Studs: {size.x:.1f} x {size.y:.1f} x {size.z:.1f}")

bpy.ops.export_scene.gltf(filepath=OUT_GLB, export_format="GLB", export_apply=True, export_yup=True)
print("EXPORT:", OUT_GLB)

if OUT_PNG:
    scene = bpy.context.scene
    world = bpy.data.worlds.new("Sky")
    world.use_nodes = True
    dark = PROP in ("crystal", "mushroom")
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.05, 0.05, 0.08, 1) if dark else (0.6, 0.8, 1.0, 1)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.9
    scene.world = world
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy = 1.5 if dark else 3.5
    sun.rotation_euler = Euler((math.radians(45), math.radians(-10), math.radians(-30)))
    collection.objects.link(sun)
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    collection.objects.link(cam)
    h = size.z * STUD
    span = max(size.x, size.y, size.z) * STUD
    cam.location = Vector((span * 1.4, -span * 2.2, h * 0.9 + span * 0.5))
    target = Vector((0, 0, h * 0.45))
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = 50
    scene.camera = cam
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 24
    scene.render.resolution_x, scene.render.resolution_y = 500, 500
    scene.render.filepath = OUT_PNG
    bpy.ops.render.render(write_still=True)
    print("VORSCHAU:", OUT_PNG)

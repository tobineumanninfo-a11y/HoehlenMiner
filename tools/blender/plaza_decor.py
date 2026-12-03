"""Deko fuer den Marktplatz (Spawn-Platz) und ein Marktstand, als GLB.

Aufruf (ohne Oberflaeche):
  blender --background --factory-startup --python tools/blender/plaza_decor.py -- <plaza|stall> <ausgabe.glb> [vorschau.png]

Koordinaten wie in Roblox (Y oben, in Studs), am Ende auf Blender-Achsen umgerechnet: (x, y, z) -> (-x, z, y).
plaza: Ursprung = Mitte des Brunnens auf Bodenhoehe (Welt 0, 1, -8). Enthaelt Pflasterring um den Brunnen,
       vier Baenke, vier Blumenkuebel und ein Kompass-Mosaik am Spawn (Welt 0, -38 -> lokal z = -30).
       Das Teil "Anchor" markiert den Ursprung.
stall: Marktstand, Ursprung unten in der Mitte, Theke zeigt nach -Z. "Anchor" markiert den Ursprung.
"""
import math
import random
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
PROP = argv[0] if argv else "plaza"
OUT_GLB = argv[1] if len(argv) > 1 else f"{PROP}.glb"
OUT_PNG = argv[2] if len(argv) > 2 else None
STUD = 0.28
random.seed(21)

bpy.ops.wm.read_factory_settings(use_empty=True)
meshes, COLORS = {}, {}


def bm_of(name, color):
    if name not in meshes:
        meshes[name] = bmesh.new()
        COLORS[name] = color
    return meshes[name]


UP = Euler((math.radians(-90), 0, 0)).to_matrix().to_4x4()  # Kegel-Achse Z -> Y (oben)


def mat_at(pos, rot_y=0.0, size=(1, 1, 1), tilt=(0, 0, 0)):
    return (Matrix.Translation(Vector(pos)) @ Euler((0, math.radians(rot_y), 0)).to_matrix().to_4x4()
            @ Euler([math.radians(a) for a in tilt]).to_matrix().to_4x4()
            @ Matrix.Diagonal((size[0], size[1], size[2], 1)))


def box(name, color, size, pos, rot_y=0.0, tilt=(0, 0, 0)):
    bmesh.ops.create_cube(bm_of(name, color), size=1.0, matrix=mat_at(pos, rot_y, size, tilt))


def cyl(name, color, pos, r1, height, r2=None, seg=16):
    """Senkrechter Zylinder/Kegel, pos = Mitte unten."""
    m = Matrix.Translation(Vector(pos)) @ UP @ Matrix.Translation(Vector((0, 0, height / 2)))
    bmesh.ops.create_cone(bm_of(name, color), cap_ends=True, cap_tris=False, segments=seg, radius1=r1,
                          radius2=r1 if r2 is None else r2, depth=height, matrix=m)


def ball(name, color, pos, radii, seg=(10, 6)):
    bmesh.ops.create_uvsphere(bm_of(name, color), u_segments=seg[0], v_segments=seg[1], radius=1.0,
                              matrix=mat_at(pos, 0, radii))


def blob(name, color, pos, radius, squash=1.0):
    bm = bm_of(name, color)
    before = set(bm.verts)
    bmesh.ops.create_icosphere(bm, subdivisions=2, radius=radius, matrix=mat_at(pos, 0, (1, squash, 1)))
    for v in set(bm.verts) - before:
        v.co += (v.co - Vector(pos)).normalized() * random.uniform(-0.12, 0.12) * radius


def ring_segment(name, color, r0, r1, a0, a1, y, h, cx=0.0, cz=0.0, steps=4):
    """Flaches Ringstueck (Pflasterstein) zwischen Radius r0..r1 und Winkel a0..a1."""
    bm = bm_of(name, color)
    pts = []
    for i in range(steps + 1):
        a = a0 + (a1 - a0) * i / steps
        pts.append((math.cos(a), math.sin(a)))
    top, bot = [], []
    for (c, s) in pts:
        top.append(bm.verts.new((cx + c * r1, y + h, cz + s * r1)))
        bot.append(bm.verts.new((cx + c * r1, y, cz + s * r1)))
    for (c, s) in reversed(pts):
        top.append(bm.verts.new((cx + c * r0, y + h, cz + s * r0)))
        bot.append(bm.verts.new((cx + c * r0, y, cz + s * r0)))
    bm.faces.new(top)
    bm.faces.new(list(reversed(bot)))
    n = len(top)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((bot[i], bot[j], top[j], top[i]))


def polygon(name, color, points, y, h):
    """Flaches Prisma aus einem Umriss (x, z) - fuer die Mosaik-Sternspitzen."""
    bm = bm_of(name, color)
    top = [bm.verts.new((x, y + h, z)) for (x, z) in points]
    bot = [bm.verts.new((x, y, z)) for (x, z) in points]
    bm.faces.new(top)
    bm.faces.new(list(reversed(bot)))
    n = len(points)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((bot[i], bot[j], top[j], top[i]))


WOOD = (0.42, 0.24, 0.10)
METAL = (0.08, 0.08, 0.09)
FLOWERS = ((0.9, 0.1, 0.1), (1.0, 0.8, 0.05), (1.0, 0.4, 0.7), (0.55, 0.3, 1.0))
FLOWER_NAMES = ("FlowerRed", "FlowerYellow", "FlowerPink", "FlowerPurple")


def bench(cx, cz, rot_y):
    """Parkbank, Sitzflaeche zeigt (vor Drehung) nach -Z."""
    def at(x, y, z):
        a = math.radians(rot_y)
        return (cx + x * math.cos(a) + z * math.sin(a), y, cz - x * math.sin(a) + z * math.cos(a))
    for dx in (-2.3, 2.3):
        box("BenchMetal", METAL, (0.25, 1.1, 1.4), at(dx, 0.55, 0), rot_y)
        box("BenchMetal", METAL, (0.25, 1.5, 0.2), at(dx, 1.75, 0.6), rot_y, tilt=(-10, 0, 0))
    for i in range(3):
        box("BenchWood", (0.55, 0.32, 0.14), (5.6, 0.2, 0.42), at(0, 1.15, -0.48 + i * 0.47), rot_y)
    for i in range(2):
        box("BenchWood", (0.55, 0.32, 0.14), (5.6, 0.38, 0.14), at(0, 1.8 + i * 0.55, 0.66 + i * 0.1), rot_y, tilt=(-10, 0, 0))


def round_planter(cx, cz):
    cyl("PlanterStone", (0.55, 0.53, 0.5), (cx, 0, cz), 2.0, 1.4, r2=2.2, seg=16)
    cyl("Soil", (0.16, 0.09, 0.04), (cx, 1.25, cz), 1.85, 0.2, seg=16)
    blob("Bush", (0.12, 0.45, 0.1), (cx, 2.3, cz), 1.2, squash=0.8)
    for i in range(10):
        a = i / 10 * 2 * math.pi + random.uniform(-0.15, 0.15)
        r = random.uniform(1.2, 1.6)
        x, z = cx + math.cos(a) * r, cz + math.sin(a) * r
        h = random.uniform(0.5, 0.9)
        cyl("Stem", (0.1, 0.45, 0.08), (x, 1.4, z), 0.06, h, seg=5)
        k = i % 4
        ball(FLOWER_NAMES[k], FLOWERS[k], (x, 1.45 + h, z), (0.32, 0.13, 0.32), seg=(8, 4))
        ball("FlowerCenter", (1.0, 0.85, 0.3), (x, 1.53 + h, z), (0.11, 0.07, 0.11), seg=(6, 4))


if PROP == "plaza":
    # Pflasterring um den Brunnen (Brunnen hat Radius 8)
    n = 32
    for i in range(n):
        a0, a1 = i / n * 2 * math.pi, (i + 1) / n * 2 * math.pi
        gap = 0.012
        ring_segment("Tile1" if i % 2 == 0 else "Tile2", (0.75, 0.68, 0.55) if i % 2 == 0 else (0.55, 0.38, 0.28),
                     8.1, 11.0, a0 + gap, a1 - gap, 0.0, 0.12)
        ring_segment("Tile2" if i % 2 == 0 else "Tile1", (0.55, 0.38, 0.28) if i % 2 == 0 else (0.75, 0.68, 0.55),
                     11.1, 14.0, a0 + gap, a1 - gap, 0.0, 0.12)
    ring_segment("Border", (0.3, 0.28, 0.27), 14.0, 14.7, 0, math.pi, 0.0, 0.16, steps=48)
    ring_segment("Border", (0.3, 0.28, 0.27), 14.0, 14.7, math.pi, 2 * math.pi, 0.0, 0.16, steps=48)

    # Baenke an den Diagonalen (Blick zum Brunnen), Blumenkuebel dahinter
    for k in range(4):
        a = math.radians(45 + 90 * k)
        x, z = math.cos(a), math.sin(a)
        rot = math.degrees(math.atan2(x, z))  # Sitz (-Z lokal) zeigt zur Mitte
        bench(x * 16.5, z * 16.5, rot)
        round_planter(x * 21.0, z * 21.0)

    # Kompass-Mosaik am Spawn (lokal 0, -30)
    SX, SZ = 0.0, -30.0
    ring_segment("Mosaic1", (0.2, 0.32, 0.55), 0.0001, 7.6, 0, math.pi, 0.0, 0.1, cx=SX, cz=SZ, steps=40)
    ring_segment("Mosaic1", (0.2, 0.32, 0.55), 0.0001, 7.6, math.pi, 2 * math.pi, 0.0, 0.1, cx=SX, cz=SZ, steps=40)
    ring_segment("Gold", (1.0, 0.72, 0.1), 7.0, 7.6, 0, math.pi, 0.0, 0.14, cx=SX, cz=SZ, steps=40)
    ring_segment("Gold", (1.0, 0.72, 0.1), 7.0, 7.6, math.pi, 2 * math.pi, 0.0, 0.14, cx=SX, cz=SZ, steps=40)
    for k in range(8):  # Sternspitzen: lang (Himmelsrichtungen) und kurz
        a = k / 8 * 2 * math.pi
        length = 6.4 if k % 2 == 0 else 4.0
        w = 1.1 if k % 2 == 0 else 0.8
        tip = (SX + math.cos(a) * length, SZ + math.sin(a) * length)
        l = (SX + math.cos(a + math.pi / 2) * w, SZ + math.sin(a + math.pi / 2) * w)
        r = (SX + math.cos(a - math.pi / 2) * w, SZ + math.sin(a - math.pi / 2) * w)
        polygon("Mosaic2" if k % 2 == 0 else "Gold", (0.9, 0.9, 0.85) if k % 2 == 0 else (1.0, 0.72, 0.1),
                [l, (SX, SZ), r, tip][::-1] if False else [r, tip, l, (SX, SZ)], 0.1, 0.06)
    ring_segment("Gold", (1.0, 0.72, 0.1), 0.0001, 1.3, 0, math.pi, 0.1, 0.08, cx=SX, cz=SZ, steps=16)
    ring_segment("Gold", (1.0, 0.72, 0.1), 0.0001, 1.3, math.pi, 2 * math.pi, 0.1, 0.08, cx=SX, cz=SZ, steps=16)

elif PROP == "stall":
    # Marktstand: 9 breit (X), 5 tief (Z), Theke vorne (-Z), Markise gestreift
    for x in (-4.2, 4.2):
        for z in (-2.2, 2.2):
            box("Wood", WOOD, (0.45, 7.2 if z > 0 else 6.2, 0.45), (x, (7.2 if z > 0 else 6.2) / 2, z))
    box("Wood", WOOD, (8.8, 3.0, 1.4), (0, 1.5, -1.6))                 # Theke
    box("CounterTop", (0.62, 0.42, 0.22), (9.2, 0.25, 1.8), (0, 3.1, -1.6))
    box("Wood", WOOD, (8.8, 2.0, 0.3), (0, 1.0, 2.2))                  # Rueckwand unten
    # Markise: schraeg von hinten (7.2) nach vorne (6.2), etwas ueberstehend, 9 Streifen
    stripes = 9
    for i in range(stripes):
        x = -4.8 + (i + 0.5) * 9.6 / stripes
        box("Stripe1" if i % 2 == 0 else "Stripe2", (0.9, 0.15, 0.15) if i % 2 == 0 else (0.95, 0.95, 0.9),
            (9.6 / stripes + 0.01, 0.18, 6.4), (x, 6.75, -0.1), tilt=(-9, 0, 0))
        # Volant (Zacken) vorne
        box("Stripe1" if i % 2 == 0 else "Stripe2", (0.9, 0.15, 0.15) if i % 2 == 0 else (0.95, 0.95, 0.9),
            (9.6 / stripes + 0.01, 0.6, 0.12), (x, 5.95, -3.25))
    # Ware auf der Theke: Kisten mit Obst und Kristallen
    for (x, name, color) in ((-3.0, "Fruit1", (0.85, 0.08, 0.05)), (-1.0, "Fruit2", (1.0, 0.55, 0.05)),
                             (1.0, "Fruit3", (0.35, 0.75, 0.1))):
        box("Crate", (0.6, 0.4, 0.18), (1.7, 0.6, 1.3), (x, 3.5, -1.6))
        for i in range(7):
            ball(name, color, (x + random.uniform(-0.55, 0.55), 3.95 + random.uniform(0, 0.25),
                               -1.6 + random.uniform(-0.4, 0.4)), (0.32, 0.32, 0.32), seg=(8, 6))
    box("Crate", (0.6, 0.4, 0.18), (1.7, 0.6, 1.3), (3.0, 3.5, -1.6))
    for i in range(5):  # kleine Kristalle in der vierten Kiste
        x = 3.0 + random.uniform(-0.5, 0.5)
        z = -1.6 + random.uniform(-0.35, 0.35)
        m = Matrix.Translation(Vector((x, 3.75, z))) @ Euler((math.radians(random.uniform(-20, 20)), 0,
                                                              math.radians(random.uniform(-20, 20)))).to_matrix().to_4x4() @ UP
        bmesh.ops.create_cone(bm_of("Gems", (0.4, 0.8, 1.0)), cap_ends=True, cap_tris=False, segments=6, radius1=0.18,
                              radius2=0.0, depth=random.uniform(0.7, 1.1), matrix=m @ Matrix.Translation(Vector((0, 0, 0.4))))
    # Schild ueber der Markise vorne
    box("Sign", (0.92, 0.85, 0.7), (4.0, 1.1, 0.15), (0, 7.75, -2.9))
    box("Wood", WOOD, (4.3, 1.4, 0.12), (0, 7.75, -2.8))
    # Fass und Kisten neben dem Stand
    cyl("Barrel", (0.45, 0.25, 0.1), (5.6, 0, -1.0), 0.8, 2.0, seg=12)
    for y in (0.35, 1.6):
        cyl("Hoop", METAL, (5.6, y, -1.0), 0.84, 0.12, seg=12)
    box("Crate", (0.6, 0.4, 0.18), (1.5, 1.5, 1.5), (-5.6, 0.75, -1.2), rot_y=12)
    box("Crate", (0.6, 0.4, 0.18), (1.2, 1.2, 1.2), (-5.5, 2.1, -1.1), rot_y=-8)

box("Anchor", (1, 0, 1), (0.2, 0.2, 0.2), (0, 0, 0))

# ── Achsen umrechnen (Roblox -> Blender), Objekte erzeugen ─────────────
TO_BLENDER = Matrix(((-1, 0, 0, 0), (0, 0, 1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
collection = bpy.context.scene.collection
SMOOTH = {"Bush", "FlowerRed", "FlowerYellow", "FlowerPink", "FlowerPurple", "FlowerCenter", "Fruit1", "Fruit2", "Fruit3",
          "Barrel", "PlanterStone"}
objects = []
for name, bm in meshes.items():
    bmesh.ops.transform(bm, matrix=Matrix.Scale(STUD, 4) @ TO_BLENDER, verts=bm.verts)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = name in SMOOTH
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*COLORS[name], 1.0)
    bsdf.inputs["Roughness"].default_value = 0.7
    me.materials.append(mat)
    obj = bpy.data.objects.new(name, me)
    collection.objects.link(obj)
    objects.append(obj)

for obj in objects:
    print(f"MESH {obj.name}: {sum(len(p.vertices) - 2 for p in obj.data.polygons)} Dreiecke")

bpy.ops.export_scene.gltf(filepath=OUT_GLB, export_format="GLB", export_apply=True, export_yup=True)
print("EXPORT:", OUT_GLB)

if OUT_PNG:
    scene = bpy.context.scene
    bpy.ops.mesh.primitive_plane_add(size=1, location=(0, 0, -0.003))
    ground = bpy.context.active_object
    ground.scale = (60 * STUD, 60 * STUD, 1) if PROP == "plaza" else (20 * STUD, 20 * STUD, 1)
    if PROP == "plaza":
        ground.location = (0, -12 * STUD, -0.003)
    gm = bpy.data.materials.new("Ground")
    gm.use_nodes = True
    gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.45, 0.42, 0.38, 1)
    ground.data.materials.append(gm)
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
    if PROP == "plaza":
        cam.location = Vector((0, -58, 52)) * STUD
        target = Vector((0, -12, 0)) * STUD
    else:
        cam.location = Vector((7, -16, 9)) * STUD   # Theke (-Z Roblox = -Y Blender) zur Kamera
        target = Vector((0, 0, 3.5)) * STUD
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = 28 if PROP == "plaza" else 35
    scene.camera = cam
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 24
    scene.render.resolution_x, scene.render.resolution_y = 800, 560
    scene.render.filepath = OUT_PNG
    bpy.ops.render.render(write_still=True)
    print("VORSCHAU:", OUT_PNG)

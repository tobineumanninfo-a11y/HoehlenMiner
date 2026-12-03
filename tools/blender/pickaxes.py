"""Baut fuenf Spitzhacken (Holz, Stein, Eisen, Amethyst, Smaragd) als Low-Poly-Modelle.

Aufruf (ohne Oberflaeche):
  blender --background --factory-startup --python tools/blender/pickaxes.py -- <ausgabe-ordner>

Erzeugt im Ausgabe-Ordner:
  pickaxe_<name>.glb   je Spitzhacke ein GLB (fuer den Import nach Roblox)
  pickaxes.blend       alle fuenf nebeneinander (zum Anschauen/Bearbeiten in Blender)
  pickaxes.png         Vorschau-Render

Masse in Roblox-Studs, Export in Metern (1 Stud = 0.28 m). Stiel entlang +Z (Griff-Ende bei z = 0),
Kopf oben quer entlang X. Ein Objekt pro Farbe/Material (Name = MeshPart-Name in Roblox):
Handle, Grip, Head, Binding, Gem.
"""
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT_DIR = os.path.abspath(argv[0] if argv else "pickaxes")  # absolut, sonst schreibt der Renderer woanders hin
os.makedirs(OUT_DIR, exist_ok=True)
STUD = 0.28

HANDLE_LEN = 4.2   # Stiel-Laenge
HEAD_Z = 4.0       # Hoehe der Kopfmitte
HEAD_HALF = 1.9    # halbe Kopfbreite
HEAD_DROP = 0.75   # so weit biegen sich die Spitzen nach unten

# Farben (linear-ish RGB), Rauheit, Metall, Glas-Transmission
PICKAXES = {
    "Holz": {
        "Handle": ((0.42, 0.24, 0.11), 0.8, 0.0),
        "Grip": ((0.22, 0.12, 0.06), 0.9, 0.0),
        "Head": ((0.62, 0.40, 0.20), 0.75, 0.0),
        "Binding": ((0.75, 0.62, 0.38), 0.9, 0.0),   # Seil
    },
    "Stein": {
        "Handle": ((0.42, 0.24, 0.11), 0.8, 0.0),
        "Grip": ((0.22, 0.12, 0.06), 0.9, 0.0),
        "Head": ((0.42, 0.42, 0.44), 0.95, 0.0),
        "Binding": ((0.75, 0.62, 0.38), 0.9, 0.0),
    },
    "Eisen": {
        "Handle": ((0.35, 0.20, 0.10), 0.7, 0.0),
        "Grip": ((0.12, 0.08, 0.06), 0.85, 0.0),
        "Head": ((0.78, 0.79, 0.82), 0.3, 1.0),
        "Binding": ((0.25, 0.25, 0.28), 0.4, 1.0),
    },
    "Amethyst": {
        "Handle": ((0.20, 0.12, 0.08), 0.6, 0.0),
        "Grip": ((0.30, 0.10, 0.40), 0.8, 0.0),
        "Head": ((0.62, 0.30, 0.95), 0.15, 0.0),
        "Binding": ((1.0, 0.72, 0.18), 0.25, 1.0),   # Gold
        "Gem": ((0.85, 0.60, 1.0), 0.1, 0.0),
    },
    "Smaragd": {
        "Handle": ((0.20, 0.12, 0.08), 0.6, 0.0),
        "Grip": ((0.06, 0.25, 0.14), 0.8, 0.0),
        "Head": ((0.15, 0.80, 0.40), 0.15, 0.0),
        "Binding": ((0.85, 0.87, 0.90), 0.25, 1.0),  # Silber
        "Gem": ((0.55, 1.0, 0.70), 0.1, 0.0),
    },
}


def matrix(loc, rot=(0, 0, 0), size=(1, 1, 1)):
    return (Matrix.Translation(Vector(loc)) @ Euler([math.radians(a) for a in rot]).to_matrix().to_4x4()
            @ Matrix.Diagonal((size[0], size[1], size[2], 1)))


def cylinder(bm, loc, radius, depth, seg=10, rot=(0, 0, 0), radius2=None):
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=seg, radius1=radius,
                          radius2=radius if radius2 is None else radius2, depth=depth, matrix=matrix(loc, rot))


def sweep(bm, points, radii, seg, twist=0.0, flatten=1.0, noise=0.0, rng=None):
    """Zieht einen Querschnitt (seg Ecken) entlang points, Spitze am Ende zu einem Punkt.
    flatten < 1 macht den Querschnitt flacher (Y), noise verbeult die Ecken (Stein)."""
    rings = []
    for i, (p, r) in enumerate(zip(points, radii)):
        p = Vector(p)
        if i == 0:
            tangent = (Vector(points[1]) - p).normalized()
        elif i == len(points) - 1:
            tangent = (p - Vector(points[i - 1])).normalized()
        else:
            tangent = (Vector(points[i + 1]) - Vector(points[i - 1])).normalized()
        side = Vector((0, 1, 0))
        normal = tangent.cross(side).normalized()
        ring = []
        for k in range(seg):
            a = 2 * math.pi * k / seg + twist
            rr = r * (1 + (rng.uniform(-noise, noise) if noise and rng else 0))
            offset = normal * math.cos(a) * rr + side * math.sin(a) * rr * flatten
            ring.append(bm.verts.new(p + offset))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for k in range(seg):
            bm.faces.new((a[k], a[(k + 1) % seg], b[(k + 1) % seg], b[k]))
    # Anfang mit Deckel, Ende als Spitze
    bm.faces.new(list(reversed(rings[0])))
    tip_dir = (Vector(points[-1]) - Vector(points[-2])).normalized()
    tip = bm.verts.new(Vector(points[-1]) + tip_dir * radii[-1] * 2.5)
    last = rings[-1]
    for k in range(seg):
        bm.faces.new((last[k], last[(k + 1) % seg], tip))


def arc(side, steps=9, start=0.35):
    """Punkte einer Kopfhaelfte von der Mitte (x = side*start) bis zur Spitze."""
    pts = []
    for i in range(steps):
        t = start + (1 - start) * i / (steps - 1)
        pts.append((side * HEAD_HALF * t, 0, HEAD_Z - HEAD_DROP * t ** 2.2))
    return pts


def crystal(bm, base, direction, length, radius, seg=6):
    """Spitzer Kristall (sechseckiges Prisma mit Spitze)."""
    d = Vector(direction).normalized()
    rot = d.to_track_quat("Z", "Y").to_matrix().to_4x4()
    m = Matrix.Translation(Vector(base) + d * length * 0.3) @ rot
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=seg, radius1=radius, radius2=radius,
                          depth=length * 0.6, matrix=m)
    m2 = Matrix.Translation(Vector(base) + d * length * 0.8) @ rot
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=seg, radius1=radius, radius2=0.0,
                          depth=length * 0.4, matrix=m2)


def build(kind):
    rng = random.Random(7)
    mats = PICKAXES[kind]
    meshes = {name: bmesh.new() for name in mats}

    # Stiel: leicht konisch, unten Knauf
    cylinder(meshes["Handle"], (0, 0, HANDLE_LEN / 2), 0.16, HANDLE_LEN, seg=10, radius2=0.14)
    cylinder(meshes["Handle"], (0, 0, 0.05), 0.22, 0.18, seg=10)
    # Griff-Wicklung: Ringe im unteren Drittel
    for i in range(7):
        cylinder(meshes["Grip"], (0, 0, 0.35 + i * 0.19), 0.2, 0.15, seg=10, rot=(0, 0, 0))

    head_seg = {"Holz": 6, "Stein": 5, "Eisen": 8, "Amethyst": 6, "Smaragd": 6}[kind]
    for side in (-1, 1):
        pts = arc(side)
        n = len(pts)
        if kind == "Eisen":
            radii = [0.34 * (1 - i / n) ** 0.6 + 0.05 for i in range(n)]
            sweep(meshes["Head"], pts, radii, head_seg, flatten=0.75)
        elif kind == "Stein":
            radii = [0.42 * (1 - i / n) ** 0.5 + 0.08 for i in range(n)]
            sweep(meshes["Head"], pts, radii, head_seg, noise=0.18, rng=rng, flatten=0.85)
        elif kind == "Holz":
            radii = [0.36 * (1 - i / n) ** 0.5 + 0.1 for i in range(n)]
            sweep(meshes["Head"], pts, radii, 4, twist=math.pi / 4, flatten=0.8)
        else:  # Kristall-Kopf: facettiert und kantig
            radii = [0.38 * (1 - i / n) ** 0.7 + 0.06 for i in range(n)]
            sweep(meshes["Head"], pts, radii, head_seg, twist=math.pi / 6)

    # Mittelstueck des Kopfes (verbindet beide Haelften ueber dem Stiel)
    center_r = {"Holz": 0.42, "Stein": 0.5, "Eisen": 0.4, "Amethyst": 0.42, "Smaragd": 0.42}[kind]
    cylinder(meshes["Head"], (0, 0, HEAD_Z), center_r, HEAD_HALF * 0.75, seg=head_seg if kind != "Holz" else 4,
             rot=(0, 90, 0))

    # Befestigung um den Kopf
    if kind in ("Holz", "Stein"):
        # Seilwicklung: schraege Baender
        for k, tilt in enumerate((-30, 0, 30)):
            cylinder(meshes["Binding"], (0, 0, HEAD_Z - 0.05), 0.24, 0.1, seg=8,
                     rot=(tilt, 0, 0))
        cylinder(meshes["Binding"], (0, 0, HEAD_Z - 0.55), 0.21, 0.22, seg=8)
    else:
        # Metallmanschette mit Nieten
        cylinder(meshes["Binding"], (0, 0, HEAD_Z), 0.3, center_r * 2 + 0.12, seg=8, rot=(90, 0, 0))
        cylinder(meshes["Binding"], (0, 0, HEAD_Z - 0.6), 0.22, 0.25, seg=8)
        for s in (-1, 1):
            bmesh.ops.create_uvsphere(meshes["Binding"], u_segments=8, v_segments=5, radius=0.08,
                                      matrix=matrix((s * 0.3, -center_r - 0.05, HEAD_Z)))
            bmesh.ops.create_uvsphere(meshes["Binding"], u_segments=8, v_segments=5, radius=0.08,
                                      matrix=matrix((s * 0.3, center_r + 0.05, HEAD_Z)))

    # Edelstein-Hacken: kleine Kristalle oben auf dem Kopf und ein Stein am Knauf
    if "Gem" in mats:
        crystal(meshes["Gem"], (0, 0, HEAD_Z + center_r * 0.7), (0, 0, 1), 0.9, 0.16)
        crystal(meshes["Gem"], (0.22, 0.05, HEAD_Z + center_r * 0.6), (0.5, 0, 1), 0.6, 0.11)
        crystal(meshes["Gem"], (-0.22, -0.05, HEAD_Z + center_r * 0.6), (-0.5, 0, 1), 0.55, 0.1)
        bmesh.ops.create_icosphere(meshes["Gem"], subdivisions=1, radius=0.2, matrix=matrix((0, 0, -0.12)))

    return meshes


def make_material(name, kind, spec):
    color, rough, metal = spec
    mat = bpy.data.materials.new(f"{kind}_{name}")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    if kind in ("Amethyst", "Smaragd") and name in ("Head", "Gem"):
        bsdf.inputs["Emission Color"].default_value = (*color, 1.0)
        bsdf.inputs["Emission Strength"].default_value = 0.25
    return mat


bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
all_objects = {}

for kind in PICKAXES:
    meshes = build(kind)
    coll = bpy.data.collections.new(f"Spitzhacke_{kind}")
    scene.collection.children.link(coll)
    objs = []
    for name, bm in meshes.items():
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bmesh.ops.scale(bm, vec=(STUD, STUD, STUD), verts=bm.verts)
        mesh = bpy.data.meshes.new(f"{kind}_{name}")
        bm.to_mesh(mesh)
        bm.free()
        smooth = kind == "Eisen" and name == "Head" or name in ("Handle", "Grip")
        for p in mesh.polygons:
            p.use_smooth = smooth
        mesh.materials.append(make_material(name, kind, PICKAXES[kind][name]))
        obj = bpy.data.objects.new(name, mesh)
        coll.objects.link(obj)
        objs.append(obj)
    all_objects[kind] = (coll, objs)

    tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in objs)
    print(f"SPITZHACKE {kind}: {tris} Dreiecke")

    # Export: nur diese Spitzhacke
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    path = os.path.join(OUT_DIR, f"pickaxe_{kind.lower()}.glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True,
                              export_apply=True, export_yup=True)
    print("EXPORT:", path)

# Fuer Blend-Datei und Vorschau nebeneinander stellen (nach dem Export, damit GLBs im Ursprung bleiben)
for i, kind in enumerate(PICKAXES):
    coll, objs = all_objects[kind]
    for o in objs:
        o.location.x = (i - 2) * 5.4 * STUD

world = bpy.data.worlds.new("Sky")
world.use_nodes = True
world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.55, 0.75, 1.0, 1)
world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.35
scene.world = world
sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
sun.data.energy = 3.5
sun.rotation_euler = Euler((math.radians(50), math.radians(-15), math.radians(-25)))
scene.collection.objects.link(sun)
cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
scene.collection.objects.link(cam)
cam.location = Vector((0, -34, 5.5)) * STUD
target = Vector((0, 0, 2.6)) * STUD
cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
cam.data.lens = 42
scene.camera = cam
scene.view_settings.view_transform = "Standard"  # kraeftige Farben wie in Roblox
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = 48
scene.render.resolution_x, scene.render.resolution_y = 1600, 700
scene.render.filepath = os.path.join(OUT_DIR, "pickaxes.png")
bpy.ops.render.render(write_still=True)
print("VORSCHAU:", scene.render.filepath)

blend = os.path.abspath(os.path.join(OUT_DIR, "pickaxes.blend"))
bpy.ops.wm.save_as_mainfile(filepath=blend)
print("BLEND:", blend)

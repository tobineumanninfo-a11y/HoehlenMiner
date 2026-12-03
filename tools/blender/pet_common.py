"""Gemeinsame Helfer fuer die Pet-Skripte (Hase, Kuh, Strauss).

Ein Pet-Skript legt COLORS fest, baut mit ball/cone/cyl/box in Studs und ruft finish() auf.
Export in Metern (1 Stud = 0.28 m), Gesicht zeigt nach -Y, ein Objekt pro Farbe (= MeshPart-Name in Roblox).
"""
import math
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

STUD = 0.28


class Pet:
    def __init__(self, colors, default_name):
        argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
        self.out_glb = argv[0] if argv else default_name + ".glb"
        self.out_png = argv[1] if len(argv) > 1 else None
        bpy.ops.wm.read_factory_settings(use_empty=True)
        self.colors = colors
        self.meshes = {name: bmesh.new() for name in colors}

    @staticmethod
    def matrix(loc, rot=(0, 0, 0), size=(1, 1, 1)):
        return (Matrix.Translation(Vector(loc)) @ Euler([math.radians(a) for a in rot]).to_matrix().to_4x4()
                @ Matrix.Diagonal((size[0], size[1], size[2], 1)))

    def ball(self, mat, loc, radii, rot=(0, 0, 0), seg=(16, 10)):
        bmesh.ops.create_uvsphere(self.meshes[mat], u_segments=seg[0], v_segments=seg[1], radius=1.0,
                                  matrix=self.matrix(loc, rot, radii))

    def cone(self, mat, loc, radius, depth, rot=(0, 0, 0), seg=8, radius2=0.0):
        bmesh.ops.create_cone(self.meshes[mat], cap_ends=True, cap_tris=False, segments=seg, radius1=radius,
                              radius2=radius2, depth=depth, matrix=self.matrix(loc, rot))

    def cyl(self, mat, loc, radius, depth, rot=(0, 0, 0), seg=12):
        self.cone(mat, loc, radius, depth, rot, seg, radius2=radius)

    def box(self, mat, loc, size, rot=(0, 0, 0)):
        bmesh.ops.create_cube(self.meshes[mat], size=1.0, matrix=self.matrix(loc, rot, size))

    def finish(self, cam=(2.2, -6.5, 3.2), target=(0.1, 0, 1.55), smooth_skip=()):
        collection = bpy.context.scene.collection
        objects = []
        for name, bm in self.meshes.items():
            if not bm.verts:
                bm.free()
                continue
            bmesh.ops.scale(bm, vec=(STUD, STUD, STUD), verts=bm.verts)
            mesh = bpy.data.meshes.new(name)
            bm.to_mesh(mesh)
            bm.free()
            for p in mesh.polygons:
                p.use_smooth = name not in smooth_skip
            mat = bpy.data.materials.new(name)
            mat.use_nodes = True
            bsdf = mat.node_tree.nodes.get("Principled BSDF")
            bsdf.inputs["Base Color"].default_value = (*self.colors[name], 1.0)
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

        bpy.ops.export_scene.gltf(filepath=self.out_glb, export_format="GLB", export_apply=True, export_yup=True)
        print("EXPORT:", self.out_glb)

        if self.out_png:
            scene = bpy.context.scene
            world = bpy.data.worlds.new("Sky")
            world.use_nodes = True
            world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.6, 0.8, 1.0, 1)
            world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.8
            scene.world = world
            scene.view_settings.view_transform = "Standard"
            sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
            sun.data.energy = 3.5
            sun.rotation_euler = Euler((math.radians(45), math.radians(-10), math.radians(-30)))
            collection.objects.link(sun)
            camera = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
            collection.objects.link(camera)
            camera.location = Vector(cam) * STUD
            look = Vector(target) * STUD
            camera.rotation_euler = (look - camera.location).to_track_quat("-Z", "Y").to_euler()
            camera.data.lens = 50
            scene.camera = camera
            scene.render.engine = "CYCLES"
            scene.cycles.device = "CPU"
            scene.cycles.samples = 32
            scene.render.resolution_x, scene.render.resolution_y = 700, 700
            scene.render.filepath = self.out_png
            bpy.ops.render.render(write_still=True)
            print("VORSCHAU:", self.out_png)

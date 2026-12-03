"""Rendert ein Shop-Icon (Stapel Goldmuenzen auf gruenem Grund) als 512x512-PNG.

Aufruf: blender --background --factory-startup --python tools/blender/shop_coins_icon.py -- <ausgabe.png>
"""
import math
import random
import sys

import bpy
from mathutils import Euler, Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "shop_coins.png"
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

gold = bpy.data.materials.new("Gold")
gold.use_nodes = True
b = gold.node_tree.nodes["Principled BSDF"]
b.inputs["Base Color"].default_value = (1.0, 0.68, 0.08, 1)
b.inputs["Metallic"].default_value = 0.4
b.inputs["Roughness"].default_value = 0.3

rng = random.Random(3)
for sx, height in ((-1.1, 6), (0.0, 9), (1.1, 4)):
    for i in range(height):
        bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=0.5, depth=0.16,
                                            location=(sx + rng.uniform(-0.04, 0.04), rng.uniform(-0.04, 0.04), 0.08 + i * 0.17))
        bpy.context.object.data.materials.append(gold)
        bpy.ops.object.shade_flat()
# zwei liegende Muenzen vorne
for x, rot in ((-0.5, 20), (0.6, -35)):
    bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=0.5, depth=0.16, location=(x, -1.0, 0.3),
                                        rotation=(math.radians(70), 0, math.radians(rot)))
    bpy.context.object.data.materials.append(gold)
    bpy.ops.object.shade_flat()

world = bpy.data.worlds.new("Bg")
world.use_nodes = True
world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.08, 0.45, 0.16, 1)
world.node_tree.nodes["Background"].inputs["Strength"].default_value = 1.0
scene.world = world
scene.view_settings.view_transform = "Standard"
sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
sun.data.energy = 4
sun.rotation_euler = Euler((math.radians(40), 0, math.radians(-30)))
scene.collection.objects.link(sun)
cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
scene.collection.objects.link(cam)
cam.location = Vector((0, -6.0, 3.2))
cam.rotation_euler = (Vector((0, 0, 0.75)) - cam.location).to_track_quat("-Z", "Y").to_euler()
cam.data.lens = 45
scene.camera = cam
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = 32
scene.render.resolution_x = scene.render.resolution_y = 512
scene.render.filepath = OUT
bpy.ops.render.render(write_still=True)
print("ICON:", OUT)

# Icon fuer den Spielpass "3 Eier auf einmal": drei bunte Eier nebeneinander + "x3".
# blender --background --factory-startup --python tools/blender/triple_hatch_icon.py -- <ausgabe.png>
import sys
import math
import bpy

out = sys.argv[sys.argv.index("--") + 1]

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.samples = 64
scene.cycles.device = "CPU"
scene.render.resolution_x = 512
scene.render.resolution_y = 512
scene.render.film_transparent = False
scene.view_settings.view_transform = "Standard"
scene.render.filepath = out

world = bpy.data.worlds.new("W")
scene.world = world
world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.45, 0.25, 0.85, 1)
world.node_tree.nodes["Background"].inputs[1].default_value = 0.6


def mat(name, rgb, emission=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*rgb, 1)
    bsdf.inputs["Roughness"].default_value = 0.35
    if emission > 0:
        bsdf.inputs["Emission Color"].default_value = (*rgb, 1)
        bsdf.inputs["Emission Strength"].default_value = emission
    return m


# Hintergrund-Platte mit Verlauf-Ersatz (zwei Farben)
bpy.ops.mesh.primitive_plane_add(size=30, location=(0, 4, 0), rotation=(math.radians(90), 0, 0))
bpy.context.object.data.materials.append(mat("Bg", (0.42, 0.18, 0.85)))

# Drei Eier (Kugel, in Y gestreckt, oben spitzer)
colors = [(1.0, 0.55, 0.2), (0.35, 0.8, 1.0), (0.4, 0.95, 0.45)]
for i, rgb in enumerate(colors):
    x = (i - 1) * 2.3
    z = 0.25 if i == 1 else -0.1
    bpy.ops.mesh.primitive_uv_sphere_add(radius=1, segments=48, ring_count=24, location=(x, 0, z))
    egg = bpy.context.object
    egg.scale = (0.95, 0.95, 1.25)
    for v in egg.data.vertices:
        if v.co.z > 0:
            v.co.x *= 1 - 0.22 * v.co.z
            v.co.y *= 1 - 0.22 * v.co.z
    bpy.ops.object.shade_smooth()
    egg.data.materials.append(mat(f"Egg{i}", rgb))
    # Punkte auf der Schale
    for (dx, dz, r) in [(-0.35, 0.35, 0.22), (0.3, -0.2, 0.18), (-0.1, -0.6, 0.14)]:
        bpy.ops.mesh.primitive_uv_sphere_add(radius=r, location=(x + dx, -0.85, z + dz))
        spot = bpy.context.object
        spot.scale = (1, 0.35, 1)
        spot.data.materials.append(mat(f"Spot{i}", tuple(c * 0.75 for c in rgb)))

# "x3"
bpy.ops.object.text_add(location=(0, -1.6, -2.35))
txt = bpy.context.object
txt.data.body = "x3"
txt.data.align_x = "CENTER"
txt.data.size = 1.6
txt.data.extrude = 0.12
txt.data.bevel_depth = 0.03
txt.rotation_euler = (math.radians(90), 0, 0)
txt.data.materials.append(mat("Gold", (1.0, 0.82, 0.15), emission=0.6))

# Licht & Kamera
bpy.ops.object.light_add(type="SUN", rotation=(math.radians(50), math.radians(-20), math.radians(-30)))
bpy.context.object.data.energy = 4
bpy.ops.object.camera_add(location=(0, -12, 0.2), rotation=(math.radians(90), 0, 0))
cam = bpy.context.object
cam.data.type = "ORTHO"
cam.data.ortho_scale = 7.6
scene.camera = cam

bpy.ops.render.render(write_still=True)
print("ICON", out)

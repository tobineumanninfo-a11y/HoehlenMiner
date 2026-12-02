"""Rendert eine leuchtende Funken-Textur (transparentes PNG) fuer Roblox-ParticleEmitter.

Aufruf (ohne Oberflaeche):
  blender --background --factory-startup --python tools/blender/spark_texture.py -- <ausgabe.png> [groesse]
"""
import sys
import bpy

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
out_path = argv[0] if argv else "spark.png"
size = int(argv[1]) if len(argv) > 1 else 256

# Leere Szene
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

# Ebene mit radialem Leucht-Verlauf
bpy.ops.mesh.primitive_plane_add(size=2)
plane = bpy.context.active_object
mat = bpy.data.materials.new("Spark")
mat.use_nodes = True
nt = mat.node_tree
nt.nodes.clear()

tex = nt.nodes.new("ShaderNodeTexCoord")
grad = nt.nodes.new("ShaderNodeTexGradient")
grad.gradient_type = "SPHERICAL"
ramp = nt.nodes.new("ShaderNodeValToRGB")
ramp.color_ramp.elements[0].position = 0.0
ramp.color_ramp.elements[0].color = (0, 0, 0, 1)
ramp.color_ramp.elements[1].position = 1.0
ramp.color_ramp.elements[1].color = (1, 1, 1, 1)
emit = nt.nodes.new("ShaderNodeEmission")
emit.inputs["Color"].default_value = (1.0, 0.85, 0.4, 1)
emit.inputs["Strength"].default_value = 3.0
transp = nt.nodes.new("ShaderNodeBsdfTransparent")
mix = nt.nodes.new("ShaderNodeMixShader")
outn = nt.nodes.new("ShaderNodeOutputMaterial")

nt.links.new(tex.outputs["Object"], grad.inputs["Vector"])
nt.links.new(grad.outputs["Fac"], ramp.inputs["Fac"])
nt.links.new(ramp.outputs["Color"], mix.inputs["Fac"])
nt.links.new(transp.outputs[0], mix.inputs[1])
nt.links.new(emit.outputs[0], mix.inputs[2])
nt.links.new(mix.outputs[0], outn.inputs["Surface"])
plane.data.materials.append(mat)

# Orthografische Kamera von oben
bpy.ops.object.camera_add(location=(0, 0, 5))
cam = bpy.context.active_object
cam.data.type = "ORTHO"
cam.data.ortho_scale = 2
scene.camera = cam

# Render-Einstellungen: Cycles CPU, transparent, quadratisch
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = 16
scene.render.film_transparent = True
scene.render.resolution_x = size
scene.render.resolution_y = size
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"
scene.render.filepath = out_path

bpy.ops.render.render(write_still=True)
print("FERTIG:", out_path)

"""Speichert eine einfarbig weisse 256x256-Textur (fuer MaterialVariants im Cartoon-Look).

Aufruf: blender --background --factory-startup --python tools/blender/flat_texture.py -- <ausgabe.png>
"""
import sys

import bpy

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else "flat_white.png"
img = bpy.data.images.new("flat", 256, 256, alpha=False)
img.pixels[:] = [0.92, 0.92, 0.92, 1.0] * (256 * 256)
img.filepath_raw = OUT
img.file_format = "PNG"
img.save()
print("TEXTUR:", OUT)

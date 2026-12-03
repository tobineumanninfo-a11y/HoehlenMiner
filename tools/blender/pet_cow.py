"""Baut ein niedliches, stehendes Kuh-Pet (Low-Poly, Cartoon, Chibi) und exportiert es als GLB.

Aufruf (ohne Oberflaeche):
  blender --background --factory-startup --python tools/blender/pet_cow.py -- <ausgabe.glb> [vorschau.png]

Ca. 3 Studs hoch. Gesicht zeigt nach -Y. Teile: Hide, Spots, Snout, Horns, Hooves, Eyes, Shine, Bell.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mathutils import Vector  # noqa: E402

from pet_common import Pet  # noqa: E402

pet = Pet({
    "Hide": (0.97, 0.96, 0.94),     # weisses Fell
    "Spots": (0.06, 0.06, 0.07),    # schwarze Flecken
    "Snout": (1.0, 0.62, 0.70),     # rosa Maul
    "Horns": (0.95, 0.88, 0.65),
    "Hooves": (0.25, 0.18, 0.14),
    "Eyes": (0.02, 0.02, 0.03),
    "Shine": (1.0, 1.0, 1.0),
    "Bell": (1.0, 0.72, 0.05),
}, "pet_cow")

# Koerper (laenglich, Y = vorne/hinten)
pet.ball("Hide", (0, 0.35, 1.05), (0.85, 1.15, 0.75))
# schwarze Flecken auf dem Ruecken/Seiten (etwas aus dem Koerper heraus)
for loc, r in (((0.62, 0.1, 1.25), (0.25, 0.42, 0.32)), ((-0.6, 0.65, 1.05), (0.28, 0.38, 0.35)),
               ((0.25, 0.9, 1.6), (0.38, 0.3, 0.18)), ((-0.35, 0.0, 1.62), (0.3, 0.28, 0.15))):
    pet.ball("Spots", loc, r, seg=(12, 8))
# vier kurze Beine mit Hufen
for sx in (-1, 1):
    for y in (-0.35, 1.0):
        pet.cyl("Hide", (sx * 0.45, y, 0.42), 0.22, 0.6)
        pet.cyl("Hooves", (sx * 0.45, y, 0.1), 0.24, 0.2)
# Schwanz mit Quaste
pet.cyl("Hide", (0, 1.5, 1.0), 0.05, 0.7, rot=(25, 0, 0))
pet.ball("Spots", (0, 1.65, 0.65), (0.1, 0.1, 0.16), seg=(8, 6))

# grosser Kopf vorne
HEAD = Vector((0, -0.75, 1.85))
pet.ball("Hide", HEAD, (0.78, 0.68, 0.7), seg=(20, 12))
pet.ball("Spots", HEAD + Vector((0.42, -0.25, 0.38)), (0.25, 0.25, 0.2), seg=(12, 8))
pet.ball("Snout", HEAD + Vector((0, -0.55, -0.3)), (0.58, 0.3, 0.36), seg=(16, 10))
for s in (-1, 1):
    pet.ball("Spots", HEAD + Vector((s * 0.2, -0.84, -0.25)), (0.06, 0.03, 0.08), seg=(8, 6))  # Nasenloecher
    eye = HEAD + Vector((s * 0.33, -0.6, 0.2))
    pet.ball("Eyes", eye, (0.13, 0.07, 0.18))
    pet.ball("Shine", eye + Vector((s * -0.03 + 0.03, -0.06, 0.06)), (0.045, 0.03, 0.05), seg=(8, 6))
    # Ohren seitlich, Hoerner oben
    pet.ball("Hide", HEAD + Vector((s * 0.85, 0.05, 0.15)), (0.32, 0.12, 0.16), rot=(0, s * -15, 0))
    pet.ball("Snout", HEAD + Vector((s * 0.88, -0.03, 0.15)), (0.2, 0.06, 0.1), rot=(0, s * -15, 0))
    pet.cone("Horns", HEAD + Vector((s * 0.45, 0.05, 0.72)), 0.12, 0.42, rot=(0, s * 25, 0))
# Halsband mit Glocke
pet.cyl("Spots", (0, -0.45, 1.35), 0.55, 0.12, rot=(70, 0, 0), seg=16)
pet.ball("Bell", (0, -0.98, 1.15), (0.17, 0.17, 0.19), seg=(12, 8))

pet.finish(cam=(3.6, -7.5, 3.4), target=(0.0, 0.1, 1.3))

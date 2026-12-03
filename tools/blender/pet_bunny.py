"""Baut ein niedliches, sitzendes Hasen-Pet (Low-Poly, Cartoon) und exportiert es als GLB.

Aufruf (ohne Oberflaeche):
  blender --background --factory-startup --python tools/blender/pet_bunny.py -- <ausgabe.glb> [vorschau.png]

Ca. 3.4 Studs hoch (mit Ohren). Gesicht zeigt nach -Y. Teile: Fur, White, Pink, Eyes, Shine, Nose.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mathutils import Vector  # noqa: E402

from pet_common import Pet  # noqa: E402

pet = Pet({
    "Fur": (0.78, 0.72, 0.68),    # hellgrau-braun
    "White": (0.97, 0.96, 0.94),
    "Pink": (1.0, 0.55, 0.65),
    "Nose": (1.0, 0.35, 0.50),
    "Eyes": (0.02, 0.02, 0.03),
    "Shine": (1.0, 1.0, 1.0),
}, "pet_bunny")

# Koerper (rund, sitzend) mit weissem Bauch
pet.ball("Fur", (0, 0.15, 0.85), (0.85, 0.9, 0.85))
pet.ball("White", (0, -0.38, 0.8), (0.55, 0.42, 0.62))
# grosse Hinterpfoten und kleine Vorderpfoten
for s in (-1, 1):
    pet.ball("Fur", (s * 0.6, 0.2, 0.35), (0.38, 0.62, 0.38))
    pet.ball("White", (s * 0.55, -0.48, 0.1), (0.25, 0.42, 0.12))
    pet.ball("White", (s * 0.25, -0.6, 0.25), (0.18, 0.22, 0.2))
# Puschelschwanz hinten
pet.ball("White", (0, 1.0, 0.55), (0.32, 0.3, 0.32))

# Kopf
HEAD = Vector((0, -0.2, 1.95))
pet.ball("Fur", HEAD, (0.85, 0.75, 0.72), seg=(20, 12))
for s in (-1, 1):
    pet.ball("Fur", HEAD + Vector((s * 0.6, -0.1, -0.3)), (0.3, 0.32, 0.26))  # Wangen
    # lange Ohren, leicht nach aussen und hinten gekippt, innen rosa
    ear = HEAD + Vector((s * 0.32, 0.12, 1.05))
    pet.ball("Fur", ear, (0.22, 0.13, 0.72), rot=(-12, s * 14, 0))
    pet.ball("Pink", ear + Vector((0, -0.07, -0.02)), (0.13, 0.08, 0.58), rot=(-12, s * 14, 0))
    # Schnauze und Augen mit Glanzpunkt
    pet.ball("White", HEAD + Vector((s * 0.15, -0.66, -0.22)), (0.22, 0.16, 0.17))
    eye = HEAD + Vector((s * 0.36, -0.62, 0.1))
    pet.ball("Eyes", eye, (0.14, 0.08, 0.2))
    pet.ball("Shine", eye + Vector((s * -0.04 + 0.04, -0.07, 0.07)), (0.05, 0.03, 0.055), seg=(8, 6))
    pet.ball("Pink", HEAD + Vector((s * 0.55, -0.55, -0.22)), (0.13, 0.05, 0.08), seg=(8, 6))  # Baeckchen
pet.ball("Nose", HEAD + Vector((0, -0.8, -0.08)), (0.09, 0.06, 0.07), seg=(8, 6))
# Hasenzaehne
pet.box("White", HEAD + Vector((0, -0.74, -0.4)), (0.16, 0.05, 0.14))

pet.finish(cam=(2.4, -7.0, 3.0), target=(0.1, 0, 1.6))

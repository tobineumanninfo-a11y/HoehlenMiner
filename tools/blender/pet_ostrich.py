"""Baut ein niedliches, stehendes Strauss-Pet (Low-Poly, Cartoon) und exportiert es als GLB.

Aufruf (ohne Oberflaeche):
  blender --background --factory-startup --python tools/blender/pet_ostrich.py -- <ausgabe.glb> [vorschau.png]

Ca. 3.6 Studs hoch. Gesicht zeigt nach -Y. Teile: Feathers, White, Skin, Beak, Eyes, Shine, Crown.
Als legendaeres Pet traegt der Strauss (wie der Frosch) eine kleine goldene Krone.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mathutils import Vector  # noqa: E402

from pet_common import Pet  # noqa: E402

pet = Pet({
    "Feathers": (0.08, 0.07, 0.09),  # schwarzes Gefieder
    "White": (0.97, 0.96, 0.94),     # weisse Fluegel-/Schwanzspitzen
    "Skin": (0.98, 0.68, 0.62),      # rosa Hals und Beine
    "Beak": (1.0, 0.62, 0.15),
    "Eyes": (0.02, 0.02, 0.03),
    "Shine": (1.0, 1.0, 1.0),
    "Crown": (1.0, 0.72, 0.05),
}, "pet_ostrich")

# runder, flauschiger Koerper
BODY = Vector((0, 0.25, 1.55))
pet.ball("Feathers", BODY, (0.85, 1.0, 0.72))
# Fluegel seitlich mit weissen Spitzen, buschiger Schwanz hinten
for s in (-1, 1):
    pet.ball("Feathers", BODY + Vector((s * 0.78, 0.15, 0.05)), (0.2, 0.62, 0.42), rot=(-15, 0, 0))
    pet.ball("White", BODY + Vector((s * 0.82, 0.62, -0.05)), (0.16, 0.3, 0.26), rot=(-15, 0, 0))
for k, x in enumerate((-0.3, 0.0, 0.3)):
    pet.ball("White", BODY + Vector((x, 1.0, 0.35 + (0.1 if k == 1 else 0))), (0.2, 0.32, 0.22), rot=(-35, 0, 0), seg=(10, 8))

# lange Beine mit Knie und Fuessen
for s in (-1, 1):
    pet.cyl("Skin", (s * 0.32, 0.25, 0.55), 0.09, 1.0)
    pet.ball("Skin", (s * 0.32, 0.25, 0.95), (0.16, 0.16, 0.18), seg=(10, 8))  # Oberschenkel-Ansatz
    pet.ball("Skin", (s * 0.32, -0.05, 0.06), (0.16, 0.36, 0.08), seg=(10, 6))  # Fuss nach vorne

# langer, leicht geschwungener Hals
neck = [Vector((0, -0.5, 1.85)), Vector((0, -0.65, 2.25)), Vector((0, -0.68, 2.65)), Vector((0, -0.62, 2.95))]
for i in range(len(neck) - 1):
    a, b = neck[i], neck[i + 1]
    for t in range(6):
        p = a.lerp(b, t / 5)
        pet.ball("Skin", p, (0.15, 0.15, 0.15), seg=(10, 6))

# kleiner Kopf mit grossen Augen
HEAD = Vector((0, -0.65, 3.2))
pet.ball("Skin", HEAD, (0.42, 0.4, 0.36), seg=(16, 10))
pet.ball("Feathers", HEAD + Vector((0, 0.05, 0.3)), (0.24, 0.24, 0.14), seg=(10, 6))  # Federschopf
pet.ball("Beak", HEAD + Vector((0, -0.42, -0.08)), (0.22, 0.26, 0.09), seg=(12, 8))
for s in (-1, 1):
    eye = HEAD + Vector((s * 0.2, -0.3, 0.08))
    pet.ball("Eyes", eye, (0.11, 0.06, 0.15))
    pet.ball("Shine", eye + Vector((s * -0.03 + 0.03, -0.05, 0.05)), (0.04, 0.025, 0.045), seg=(8, 6))
# kleine goldene Krone
crown = HEAD + Vector((0, 0.05, 0.42))
pet.cyl("Crown", crown, 0.2, 0.12, seg=10)
for i in range(5):
    import math
    a = math.radians(i * 72)
    pet.cone("Crown", crown + Vector((math.cos(a) * 0.16, math.sin(a) * 0.16, 0.13)), 0.06, 0.16, seg=4)

pet.finish(cam=(3.4, -8.2, 3.8), target=(0.0, 0.0, 1.8))

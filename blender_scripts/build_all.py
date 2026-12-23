"""
Master-Exportskript für 'Mendels Kreaturen'.
Aufruf:
  blender --background --python blender_scripts/build_all.py
"""

import os
import sys

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

import build_creature
import build_egg_and_lab


def main() -> None:
    print("=== Mendels Kreaturen: Blender 5.3 Asset-Export ===")
    build_creature.build_all_creatures()
    build_egg_and_lab.build_all_egg_and_lab()
    print("=== Alle 7 GLB-Modelle erfolgreich exportiert ===")


if __name__ == "__main__":
    main()

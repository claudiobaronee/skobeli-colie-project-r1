"""Gera os modelos próprios do jogo em assets/modelos/ (.glb).

    blender --background --factory-startup --python tools/blender/modelos.py
    blender ... --python tools/blender/modelos.py -- espada peixe   (só esses)
"""
import importlib
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True

import bpy  # noqa: E402

for thing in list(bpy.data.objects):
    bpy.data.objects.remove(thing)
OUT = os.path.join(HERE, "..", "..", "assets", "modelos")
wanted = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
failed = 0
for folder, module in (("ferramentas", "armas"), ("pratos", "pratos"), ("itens", "itens")):
    if not os.path.exists(os.path.join(HERE, module + ".py")):
        continue
    for build in importlib.import_module(module).TODAS:
        try:
            model = build()
            if not wanted or any(w in model.name for w in wanted):
                model.save(os.path.join(OUT, folder), **getattr(model, "look", {}))
        except Exception:
            import traceback
            traceback.print_exc()
            failed += 1
print("FALHAS", failed)

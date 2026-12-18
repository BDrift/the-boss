# Rigged figures (assets/trellis/animated)

Each `.glb` has a skeleton and three animations: `idle`, `walk`, `attack`.
The boss also has `attack_left` (left claw), `slam` (rears up and crashes down) and `roar`
(made in `creatures.py` when the style has `extra=True`). Rebuild it with
`python build_rig.py boss` (needs the `bpy` package, Blender 5.0, Python 3.11).
`models/trellis/trellis_model.gd` plays them automatically.

- **hero, imp, minion**: rigged by Kasper on mixamo.com. `combine_mixamo.py` merges the three
  Mixamo FBX files (idle, run, attack) into one glb, makes the tail follow the hips (imp, minion),
  turns metal off and scales the figure to height 1 (feet at -0.5), like the Trellis statues.
- **brute, boss, gargoyle**: rigged in Blender by `build_rig.py` (skeleton, skin weights and the
  animations are made in code by `rigkit.py` and `creatures.py`). Wings and tails get their own bones;
  the brute's wrist chains follow the hands.

Run with Blender's Python module (pip `bpy`, Python 3.11), e.g. `python build_rig.py brute`.

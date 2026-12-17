# The Boss

A first playable prototype made in **Godot 4.8**: a reverse "arena survivor" where **you are the final
boss** of a dungeon. A hero walks in to kill you. You fight him yourself and summon minions.
Every time you kill a hero, the next one is stronger and has **learned from you**: he gets a
counter to whatever hurt him the most. Your best tactic keeps becoming your worst.

## How to run

1. Open Godot 4.8, click **Import**, and pick the `project.godot` file in this folder.
2. Press **F5** (or the ▶ Play button in the top right).

## How to play

| Input | Action |
|---|---|
| **W A S D** (or arrow keys) | Move the boss |
| **Mouse** | Aim (the boss turns towards the cursor) |
| **Left click** | Ground slam: area damage in front of the boss (has a cooldown) |
| **1** | Summon 3 Skeletons: cheap, weak, many |
| **2** | Summon a Spider: poisons the hero (damage over time) |
| **3** | Summon a Golem: expensive, slow, very tough. The hero must fight it first |
| **4** | Summon a Bat: fast and flying. Hard for the hero to hit without a bow |

You can also click the minion buttons at the bottom of the screen.

- **Mana** (blue bar) refills slowly and pays for minions.
- The slam has a short wind-up (orange circle on the ground). The hero sometimes dodges out of it.
- **A round** ends when the hero or the boss dies.
  - Hero dies → you see how much damage each of your sources did, what the hero learned,
    and you pick **1 of 3 upgrades**. The boss heals 30% and the next, stronger hero enters.
  - Boss dies → **Game Over**, showing how many rounds you survived.

### The hero learns

The game counts damage to the hero per source each round. Between rounds he gets a counter
against the biggest one. Counters stack and level up if he learns the same one again.

| You hurt him most with... | He gets... | Effect |
|---|---|---|
| Skeletons | Holy Sword | Spin attack that hits everything around him |
| Spiders (poison) | Antidote Amulet | Poison does only 25% damage (less at higher levels) |
| Golems | Hammer | Double damage (or more) against golems |
| Bats | Bow | Shoots flying enemies from range, hits them at full damage |
| The boss itself | Shield | Takes less slam damage and can parry (stuns you) |

You can see his gear on his model (gold sword, green amulet, hammer and bow on his back, blue
shield) and in the HUD under his health bar.

## What each file does

```
project.godot              Project settings and the input keys (Project > Project Settings > Input Map)
scenes/
  main.tscn                The arena, camera, lights, the boss, and the UI. The game starts here.
  boss.tscn                The boss (logic + "Model" child)
  hero.tscn                The hero (logic + "Model" child)
  minions/*.tscn           The four minions. Click the root node to tweak health/speed/damage in the Inspector
  ui/hud.tscn              Health bars, mana, round number, minion buttons
  ui/round_screen.tscn     Between-rounds screen: damage breakdown, "the hero learned...", upgrades
  ui/game_over_screen.tscn Game over screen with rounds survived and a Play again button
models/
  *_model.tscn             PLACEHOLDER LOOKS ONLY (capsules, boxes, spheres). Replace these with your own.
scripts/
  main.gd                  The game manager: round loop, hero spawning, learning, game over
  unit.gd                  Shared base for boss, hero and minions: health, damage, poison, death
  boss.gd                  Player control: movement, aiming, ground slam, mana, summoning
  minion.gd                Shared minion AI: chase the hero, attack, don't stack on each other
  minion_data.gd           Minion names, mana costs, how many appear per summon
  hero.gd                  Hero AI: target choice, attacks, dodging, scaling, and all counter effects
  hero_counters.gd         "The hero learns" rules: which counter beats which source, names, messages
  damage_tracker.gd        Counts damage to the hero per source during a round
  upgrades.gd              The list of upgrades and what each one does
  arena.gd                 Arena size and where the hero enters
  effects.gd               Simple effects made in code (ground circles, floating text)
  arrow.gd                 The hero's bow arrow
  hud.gd, round_screen.gd, game_over_screen.gd   The UI screens
  debug/autotest.gd        Automatic test bot (see below). Not used when you press F5
```

## Swapping placeholder models for your Blender models

Every unit scene has the same layout:

```
Boss (CharacterBody3D, has the script)
├── CollisionShape3D      <- the physical size, keep it roughly matching your model
└── Model                 <- ONLY the look. Replace this.
```

The scripts never look inside `Model`, so you can put anything there.

1. Export from Blender as **glTF 2.0 (.glb)** and drop it into the `models/` folder.
2. Make the model face **forward along +Z** in Godot (Blender's default glTF export with "+Y Up" does this
   when the model faces Blender's **-Y** axis, i.e. the "Front" view). Feet at the origin (y = 0).
3. Open e.g. `scenes/boss.tscn`, delete the `Model` node, drag your `.glb` into the scene as a child of
   the root, and **rename it to `Model`**.
4. Adjust `CollisionShape3D` and `body_radius` (in the Inspector on the root) if your model is a
   different size.

Extra notes:
- **Hero gear:** the hero shows/hides child nodes of `Model` named `HolySword`, `Amulet`, `Hammer`, `Bow`,
  `Shield` and `BasicSword`. Give the matching objects in Blender those names and it keeps working. If a
  name is missing, it is simply skipped.
- **Bat:** the bat model is lifted about 2 m in the air inside its model scene. Do the same with your bat.
- **Effects:** units "squash" when hit by scaling `Model`, so no animations are needed. When you add
  animations later, you can play them from the same places (search for `tween` in the scripts).

## Tweaking the balance

- Boss stats: open `scenes/boss.tscn`, select the root `Boss`, and change values in the Inspector.
- Minion stats: `scenes/minions/*.tscn` (Inspector), costs in `scripts/minion_data.gd`.
- Hero stats and how fast he grows each round: `scenes/hero.tscn` (Inspector).
- Counter strength: `scripts/hero.gd` (look for `has_counter`).
- Upgrades: `scripts/upgrades.gd`.

## Automatic test (optional)

`scripts/debug/autotest.gd` plays the boss by itself and takes screenshots. It only runs when Godot is
started with extra arguments, for example from a terminal:

```
Godot_v4.8-stable_win64_console.exe --path . -- --autotest --rounds=6 --speed=2 --shots=test_output
```

It prints each round's damage breakdown and what the hero learned, and stops after 6 rounds or at game over.

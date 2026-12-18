# The Boss 2D

The **2D version** of The Boss, as its own Godot project (the 3D version is the project in the folder above this one).
Same game, seen from above. The figures and props are sprites rendered from the 3D models (see "Sprites from the 3D figures" below).

A first playable prototype made in **Godot 4.8**: a reverse "arena survivor" where **you are the final
boss** of a dungeon. A hero walks in to kill you. You fight him yourself and summon minions.
Every time you kill a hero, the next one is stronger and has **learned from you**: he gets a
counter to whatever hurt him the most. Your best tactic keeps becoming your worst.

## How to run

1. Open Godot 4.8, click **Import**, and pick the `project.godot` file in this folder.
2. Press **F5** (or the ▶ Play button in the top right).

## Menus

- **Main menu** (first screen): Play, The Dark Altar (permanent unlocks), Settings, Quit.
- **Esc** during the game opens the pause menu (Resume, Settings, Main menu, Quit).
- **Settings**: volume, fullscreen, screen shake on/off, damage numbers on/off. Saved automatically.

## How to play

Every round has three phases:

1. **Plan your hordes** (the game is paused). You see the hero's health, damage and what he has
   learned. Spend your mana on troops for up to 3 waves, then press **Release the hordes!**
   Unspent mana is kept for when you jump in yourself.
2. **Hordes.** The waves attack the hero one at a time, from four gates around the arena. A new
   wave comes when the previous one is dead. Press **Space** to send the next wave early.
   **Left click** on the arena to jump in. The camera follows the hero and the horde around him.
3. **The boss jumps in** and lands with a big slam. The camera now follows the boss. Waves you had not
   sent yet charge in with you, and the troops that are still alive **rally** (+25% damage, faster).
   You fight yourself:

| Input | Action |
|---|---|
| **W A S D** (or arrow keys) | Move the boss |
| **Mouse** | Aim (the boss turns towards the cursor) |
| **Left click** | Ground slam: area damage in front of the boss (has a cooldown) |
| **1 - 4** | Summon troops with leftover mana (Imp, Minion, Brute, Gargoyle) |
| **Q / E** | Spells, once unlocked: Fire Rain and Fear Roar |
| **Esc** | Pause |

Your troops, from weak to strong:

| Troop | Size | Role |
|---|---|---|
| **Imp** | Small | **Swarm:** weak and cheap, comes 6 at a time. +12% damage for every imp close by (max double) |
| **Minion** | Medium | **Guard:** comes 3 at a time, poison claws. Troops near a minion take 25% less damage |
| **Gargoyle** | Medium, flying | **Diver:** comes 3 at a time. Circles the hero and dives in for 2.5x hits. Hard to hit without a bow |
| **Brute** | Large | **Bruiser:** huge, slow, tough. The hero must fight it first. Its hits knock him away and stagger him |

**Rage.** The red bar under your mana fills while the hordes fight: when your troops hurt the hero, when
troops die (brutes count extra), and while the hero is surrounded. When you jump in, rage makes the landing
hit harder (up to double) and makes you **ENRAGED** for up to 12 seconds (harder, faster slams). So the
better your hordes do, the stronger your own entrance.

**War spoils.** After a round, you get bonus mana for the next round for how much of the hero's health your
troops (not the boss) took away: up to +30 mana.

A round throws 30-40 troops at the hero in round 1 and 100+ in later rounds. The arena is big
(about 51 x 35 m, Brotato-sized), so the camera follows the action instead of showing everything.
The hero swings his sword in a wide arc (cleave), so he can fight whole swarms. He is meant to be
hard: the hordes wear him down, and then he is a real fight for the boss.

- Hero dies → you see the damage breakdown and what the hero learned, then pick **1 of 3 upgrades**.
  The boss heals 30%, your mana budget grows, and a stronger hero enters.
- Boss dies → **Game Over**, showing how many rounds you survived.

### Upgrades

After each round you pick 1 of 3 upgrade cards. They are **common** (grey), **rare** (blue) or
**epic** (purple). Percent bonuses add up (+15% twice = +30%). Some unlock spells or special effects
(exploding imps, crippling brutes, extra waves, second wind...).

**All upgrades are in one file: `scripts/upgrade_list.gd`.** Every upgrade is one line. Change
`"value"` to make it stronger or weaker, `"max"` to change how often it can be picked, or copy a
line to make a new one. The file explains every field and every stat name.

### Progression between runs

When the boss dies you earn **souls** (10 per round survived + 3 per counter the hero learned).
Spend them at **The Dark Altar** in the main menu on permanent perks: more mana, more health,
starting spells, rerolls of the upgrade cards, an extra card, an extra wave and more.
**All perks are in `scripts/progression_list.gd`**, written the same way as the upgrades.
The save file lives in Godot's user folder (`user://progress.cfg`).

### The hero learns

The game counts damage to the hero per source each round (hordes and boss). Between rounds he gets
a counter against the biggest one. Counters stack and level up if he learns the same one again.

| You hurt him most with... | He gets... | Effect |
|---|---|---|
| Imps | Holy Sword | Spin attack that hits everything around him |
| Minions (poison) | Antidote Amulet | Poison does only 25% damage (less at higher levels) |
| Brutes | Hammer | Double damage (or more) against brutes |
| Gargoyles | Bow | Shoots flying enemies from range, hits them at full damage |
| The boss itself | Shield | Takes less slam damage and can parry (stuns you) |

You can see his gear on his model and under his health bar.

## What each file does

```
project.godot              Project settings and the input keys (Project > Project Settings > Input Map)
scenes/
  ui/main_menu.tscn        The main menu (the first scene when you press F5)
  main.tscn                The game: camera, arena, boss, wave manager and all UI
  boss.tscn                The boss (logic + "Model" child)
  hero.tscn                The hero (logic + "Model" child)
  minions/*.tscn           The four troops. Click the root node to tweak health/speed/damage in the Inspector
  ui/planning_screen.tscn  The planning menu at the start of each round
  ui/hud.tscn              Health bars, mana, rage, round number, summon buttons, wave info
  ui/round_screen.tscn     Between-rounds screen: damage breakdown, "the hero learned...", upgrades
  ui/game_over_screen.tscn Game over screen with rounds survived and a Play again button
  ui/pause_menu.tscn       The Esc menu
  ui/theme.tres            Colours and styles for all buttons and panels
scripts/
  main.gd                  The game manager: the three phases, hero spawning, learning, game over
  wave_manager.gd          Sends the planned waves into the arena one by one
  planning_screen.gd       The planning menu (buying troops for the waves)
  unit.gd                  Shared base for boss, hero and troops: health, damage, poison, death
  boss.gd                  Player control: jump in, movement, aiming, slam, mana, summoning, rage
  minion.gd                Shared troop AI and the troop roles (swarm, guard, bruiser, diver)
  minion_data.gd           Troop names, mana costs, how many appear per pack
  hero.gd                  Hero AI: target choice, attacks, dodging, scaling, and all counter effects
  hero_counters.gd         "The hero learns" rules: which counter beats which source, names, messages
  damage_tracker.gd        Counts damage to the hero per source during a round
  upgrade_list.gd          ALL UPGRADES (one easy table) - edit this to change upgrades
  upgrades.gd              Picks random upgrade cards and applies them (you rarely need to touch it)
  progression_list.gd      ALL PERMANENT PERKS for the Dark Altar, and how many souls you earn
  progress.gd              Saves souls, perks and best score between runs (autoload "Progress")
  settings.gd              Saves the settings (autoload "Settings")
  main_menu.gd, pause_menu.gd, settings_panel.gd, altar_panel.gd   Menus
  arena.gd                 Arena size, where the hero enters, where the hordes come in, and PX
  arena_look.gd            The LOOK of the arena (floor, walls, gates, braziers), drawn in code
  camera.gd                The camera: follows hero + horde, then the boss
  sprite_model.gd          The LOOK of the figures: animated sprites (8 directions, idle/walk/attack)
  arena_props.gd           The props of the arena (same places as in the 3D arena)
  placeholder_sprite.gd    The old figures drawn in code (only used if the sprites are missing)
  effects.gd               Effects made in code: rings, floating text, damage numbers, hit flash,
                           sparks, fireballs, screen shake, hit-stop
  ground_circle.gd         A circle on the ground (slam rings, landing marker)
  arrow.gd                 The hero's bow arrow
  hud.gd, round_screen.gd, game_over_screen.gd   The UI screens
  debug/autotest.gd        Automatic test bot (see below). Not used when you press F5
```

**Meters and pixels:** all balance numbers (ranges, radiuses, speeds) are in **meters**.
`Arena.PX` (48) says how many pixels one meter is, and the scripts multiply by it when they draw or
move things. So `slam_radius = 3.3` means 3.3 meters, like in the 3D version.

## Sprites from the 3D figures

The figures (boss, hero, imp, minion, brute, gargoyle) and the arena props are **rendered from the 3D
game's models** by a Blender script, so each figure is only made once:

- **Make new sprites:** double-click `tools/sprites/render_sprites.bat` (in the folder above this one).
  It finds Blender by itself and takes about 3 minutes. Then open this project in Godot: the new
  pictures are imported by themselves.
- It uses the **same files and numbers as the 3D game**: `models/trellis/<name>.tscn` says which `.glb`
  each figure is, how big it is and where its feet are, the camera angle comes from the 3D camera
  in `scenes/main.tscn`, and the props stand where they stand in the 3D `scenes/arena.tscn`.
  So when a figure gets a new `.glb` in the 3D game, run the script again and the 2D game follows.
- If the `.glb` has a skeleton with `idle`, `walk` and `attack` animations, every animation is rendered,
  in **8 directions**. A model without animations gets one picture per direction.
- The pictures go to `sprites/figures/<name>/` (one `.webp` per animation: one row per direction, one
  column per frame, plus `sprite.json` with the frame size, where the feet are and the speeds) and
  `sprites/props/` (`props.json` says where each prop stands).
- Settings (sharpness, frames per animation, light, quality) are at the top of
  `tools/sprites/render_sprites.py`. To render just some figures: `render_sprites.bat --only hero,imp`.

In the game, every unit scene has a `Model` node with `scripts/sprite_model.gd`. Pick the figure with
`kind`, and make it bigger or smaller with `figure_scale` (in the Inspector). If a figure's sprites are
missing, the old figure drawn in code is shown instead. The props are visual only (units walk through
them, like in the 3D game).

## Tweaking the balance

- Boss stats: open `scenes/boss.tscn`, select the root `Boss`, and change values in the Inspector.
- Troop stats: `scenes/minions/*.tscn` (Inspector), costs in `scripts/minion_data.gd`.
- Mana budget per round: select `Main` in `scenes/main.tscn` (`mana_per_round`).
- Hero stats and how fast he grows each round (a fixed +145 health and +2.5 damage per round, not %),
  plus his cleave (how wide and far his sword swing hits): `scenes/hero.tscn` (Inspector).
- Camera (how fast it follows, how much it zooms out during the hordes): select `Camera2D` in
  `scenes/main.tscn` (`base_zoom` = how close the camera is).
- Counter strength: `scripts/hero.gd` (look for `has_counter`).
- Troop roles (swarm bonus, guard aura, brute knockback, gargoyle dives): `scenes/minions/*.tscn`, the
  "Role" groups in the Inspector.
- Rage and rally: select `Boss` in `scenes/boss.tscn`, groups "Rage" and "Rally".
- War spoils: select `Main` in `scenes/main.tscn` (`war_spoils_max`).
- Upgrades: `scripts/upgrade_list.gd`. Permanent perks: `scripts/progression_list.gd`.
- Spells (damage, cooldowns): select `Boss` in `scenes/boss.tscn`, group "Spells".


## Automatic test (optional)

`scripts/debug/autotest.gd` plays the boss by itself and takes screenshots. It only runs when Godot is
started with extra arguments, for example from a terminal:

```
Godot_v4.8-stable_win64_console.exe --path . -- --autotest --rounds=6 --speed=2 --shots=test_output
```

It plans waves, waits for the hordes, jumps in, fights, and picks upgrades. Add `--favor=brute` to buy
mostly one troop type, `--passive` to let the boss stand still (tests the game over screen), or
`--give=fire_rain,fear_roar` to start with some upgrades. The test never changes your save file.

It prints each round's damage breakdown and what the hero learned, and stops after 6 rounds or at game over.

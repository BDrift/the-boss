# The Boss

A first playable prototype made in **Godot 4.8**: a reverse "arena survivor" where **you are the final
boss** of a dungeon. A hero walks in to kill you. You fight him yourself and summon minions.
Every time you kill a hero, the next one is stronger and has **learned from you**: he gets a
counter to whatever hurt him the most. Your best tactic keeps becoming your worst.

## 2D version

The folder **`2d/`** holds the 2D version of the game as its own, separate Godot project.
Open it by importing `2d/project.godot` in Godot. See `2d/README.md`. The 3D project here ignores it.

## How to run

1. Open Godot 4.8, click **Import**, and pick the `project.godot` file in this folder.
2. Press **F5** (or the ▶ Play button in the top right).

## Menus

- **Main menu** (first screen): Play, The Dark Altar (permanent unlocks), Settings, Quit.
- **Esc** during the game opens the pause menu (Resume, Settings, Main menu, Quit).
- **Settings**: volume, fullscreen, screen shake on/off, damage numbers on/off. Saved automatically.

## Menus and their look

All menus share one look: `scenes/ui/theme.tres` (colours, fonts, button, panel and card styles).
Double-click it in Godot to change it visually; every menu updates. Titles use the Cinzel font and
text uses Alegreya Sans (both free, OFL licence, in `assets/ui/fonts`). The type variations
**Header** (big titles), **BigButton** (the red main buttons) and **Card** (the cards) are in the
same theme; pick them in a node's *Theme Type Variation* field.

Every button in the game grows when you hover it and squashes when you click it. That is done by
the autoload `scripts/ui_juice.gd` for all buttons at once (give a button the metadata `no_juice`
to leave it alone). It also has helpers for panels that pop open and cards that are dealt in.
The army shop and the hero card show live 3D pictures of the real models
(`scripts/troop_portrait.gd`).

## Game juice and sounds

Hits flash and squash the target, small troops get knocked back, dead troops hop away and leave a
dark splat on the floor (it fades after a few seconds). Packs pop into the arena in a puff of dust.
Landings and slams send out shockwaves, the screen shakes (smoothly, it adds up and calms down;
turn it off in Settings), and health bars show a light "chip" of the health just lost. A red glow
grows around the screen edge with your rage, and throbs like a heartbeat when the boss is low.

**Sounds:** the game already calls a sound at every important moment, but plays nothing until you
add files. Put a `.wav`, `.ogg` or `.mp3` with the right name in `assets/sounds/` and it plays:
`hit`, `hero_hurt`, `troop_die`, `brute_die`, `troop_spawn`, `slam`, `boss_land`, `rage_full`,
`hero_slain`, `ui_hover`, `ui_click`, `upgrade_pick`, `buy`, `sell`, `card_deal`, `no_mana`, `swing`, `roar`. The list is also in
`play_sound()` in `scripts/effects.gd`.

## How to play

Every round has three phases:

1. **The War Table** (the game is paused). You don't pick how many troops come: the hordes never
   stop. Instead you spend mana on 4 random offers that shape the endless stream: more of one
   demon type (Imp Den, Barracks, Brute Pit, Roost), faster packs (Blood Drums), more elites,
   stronger demons, faster rage. **Reroll** for new offers. The bar on the right shows the demon
   mix you will get. Prices grow each time you buy the same thing. Press **Unleash the horde!**
   All offers are in one easy table: `scripts/war_table_list.gd`.
2. **Hordes (Brotato-style chaos).** Packs of mixed demons pour in non-stop from the four gates
   and right around the hero, faster and faster (about one pack a second at the start, three a
   second after a minute). Now and then an **ELITE** demon comes (bigger, gold ring, much
   tougher). A red ring on the floor warns where the next pack appears. You wait on the
   sideline: the big **rage meter** at the bottom fills while you wait, when your demons hurt the
   hero, when they die and when they surround him. Press **Space** to send an extra pack now.
   When the meter is **FULL** (after roughly 40-60 seconds), "RAGE FULL! CLICK TO JUMP IN"
   pulses: **left click** on the arena to jump in there. The camera follows the hero and the horde.
   The hero is VERY strong (2400 health in round 1): the horde wears him down, you finish him.
3. **The boss jumps in** enraged and lands with a big slam. The camera now follows the boss. The
   demons still alive **rally** (+25% damage, faster). You fight yourself:

| Input | Action |
|---|---|
| **W A S D** (or arrow keys) | Move the boss |
| **Mouse** | Aim (the boss turns towards the cursor) |
| **Left click** | Claw swipe: the boss's normal attack. Fast, hits everything in a wide cone in front. Left and right claw take turns |
| **Right click** | Ground slam: the big second attack. The boss rears up, hops and crashes down: huge damage in a circle, cracks the floor, long cooldown. The hero can dodge or parry it |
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
hit harder (up to double) and makes you **ENRAGED** for up to 12 seconds (harder, faster claws and slams). So the
better your hordes do, the stronger your own entrance.

**War spoils.** After a round, you get bonus mana for the next round for how much of the hero's health your
troops (not the boss) took away: up to +30 mana.

A round throws about 150-250 demons at the hero before you jump in. The arena is big
(about 51 x 35 m, Brotato-sized), so the camera follows the action instead of showing everything.
The hero swings his sword in a wide arc (cleave), so he can fight whole swarms. He is meant to be
hard: the hordes wear him down, and then he is a real fight for the boss.

- Hero dies → you see the damage breakdown and what the hero learned, then pick **1 of 3 upgrades**.
  The boss heals 30%, your mana budget grows, and a stronger hero enters.
- Boss dies → **Game Over**, showing how many rounds you survived.

### Upgrades

After each round you pick 1 of 3 upgrade cards. They are **common** (grey), **rare** (blue) or
**epic** (purple). Percent bonuses add up (+15% twice = +30%). Some unlock spells or special effects
(exploding imps, crippling brutes, free imp packs, faster rage, second wind...).

**All upgrades are in one file: `scripts/upgrade_list.gd`.** Every upgrade is one line. Change
`"value"` to make it stronger or weaker, `"max"` to change how often it can be picked, or copy a
line to make a new one. The file explains every field and every stat name.

### Progression between runs

When the boss dies you earn **souls** (10 per round survived + 3 per counter the hero learned).
Spend them at **The Dark Altar** in the main menu on permanent perks: more mana, more health,
starting spells, rerolls of the upgrade cards, an extra card, free imp packs and more.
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
  main.tscn                The game: camera, light, arena, boss, wave manager and all UI
  arena.tscn               The LOOK of the big dungeon (floor tiles, walls, gates, props, lights, dark hall).
                           Purely visual: edit it freely in the editor (see "Editing the arena" below)
  dungeon/wall_*.tscn      Wall pieces (3 x 3 m) with your wall pictures on the front
  dungeon_arena.tscn       The Blender dungeon in the OLD small size. Not used any more.
  boss.tscn                The boss (logic + "Model" child)
  hero.tscn                The hero (logic + "Model" child)
  minions/*.tscn           The four troops. Click the root node to tweak health/speed/damage in the Inspector
  ui/planning_screen.tscn  The planning menu at the start of each round
  ui/hud.tscn              Health bars, mana, round number, summon buttons, big rage meter
  ui/round_screen.tscn     Between-rounds screen: damage breakdown, "the hero learned...", upgrades
  ui/game_over_screen.tscn Game over screen with rounds survived and a Play again button
  ui/pause_menu.tscn       The Esc menu
  ui/theme.tres            THE LOOK of all menus: colours, fonts, button/panel/card styles
                           (double-click it in Godot to edit it visually)
  debug/model_preview.tscn Shows all models side by side (press F6 with it open)
models/
  trellis/*.tscn           The figures in the game, made from your Trellis models (boss, hero, imp, ...)
  trellis/trellis_model.gd Plays the figures' animations (idle, walk, attack; the boss also has
                           attack_left, slam and roar), or code animation for figures without a skeleton
  props/*.tscn             All your Trellis props, scaled to a real size, ready to drag into a scene
  demons/, *_model.tscn    The older Blender and placeholder models. Not used any more, kept as backup.
  creature_animator.gd     Code animation for the old placeholders
assets/
  trellis/figures/*.glb    Your Trellis figures, made lighter for the game (see "Trellis models" below)
  trellis/props/*.glb      Your Trellis props, made lighter for the game
  dungeon/textures/*.webp  Your floor and wall pictures, cut to tiles
  dungeon/floor_tiles.tres The floor tiles you can paint with (a MeshLibrary for the GridMap)
tools/
  gen_dungeon.py           Builds models/props, the wall pieces, the floor tiles and arena.tscn from the
                           assets. WARNING: running it again OVERWRITES scenes/arena.tscn.
scripts/
  main.gd                  The game manager: the three phases, hero spawning, learning, game over
  wave_manager.gd          The endless horde stream: mixed packs, faster and faster, elites
                           (pacing numbers are in the Inspector on the WaveManager node)
  planning_screen.gd       The War Table before each round (offers, reroll, demon mix bar)
  war_table_list.gd        ALL WAR TABLE OFFERS (one easy table) - edit this to change them
  troop_portrait.gd        A live 3D picture of a figure for the menus
  ui_juice.gd              Autoload: hover/click animation on every button, pop-in and deal-in
  unit.gd                  Shared base for boss, hero and troops: health, damage, poison, death
  boss.gd                  Player control: jump in, movement, aiming, claw swipe, ground slam, mana, summoning
  minion.gd                Shared troop AI: chase the hero, attack, don't stack on each other
  minion_data.gd           Troop names, mana costs, how many appear per pack, how often each type comes
  hero.gd                  Hero AI: target choice, attacks, dodging, scaling, and all counter effects
  hero_counters.gd         "The hero learns" rules: which counter beats which source, names, messages
  damage_tracker.gd        Counts damage to the hero per source during a round
  upgrade_list.gd          ALL UPGRADES (one easy table) - edit this to change upgrades
  upgrades.gd              Picks random upgrade cards and applies them (you rarely need to touch it)
  progression_list.gd      ALL PERMANENT PERKS for the Dark Altar, and how many souls you earn
  progress.gd              Saves souls, perks and best score between runs (autoload "Progress")
  settings.gd              Saves the settings (autoload "Settings")
  main_menu.gd, pause_menu.gd, settings_panel.gd, altar_panel.gd   Menus
  arena.gd                 Walkable arena size, where the hero enters and where the hordes come in
  camera_rig.gd            The camera: follows hero + horde, then the boss
  effects.gd               Effects made in code: ground circles, floating text, damage numbers, hit
                           flash, sparks, fireballs, screen shake, hit-stop, claw slashes,
                           floor cracks, flying rocks
  arrow.gd                 The hero's bow arrow
  fx/                      Brazier fire flicker and flowing lava
  hud.gd, round_screen.gd, game_over_screen.gd   The UI screens
  debug/autotest.gd        Automatic test bot (see below). Not used when you press F5
  debug/model_preview.gd   Script for the model preview scene
```

## Trellis models

The figures and props are Kasper's Trellis models. Trellis gives very heavy files (about 230,000
triangles and 18 MB each), so they were made lighter before going into the game: about 20,000-45,000
triangles, smaller textures (webp) and metal turned off (Trellis marks everything as metal, which
renders almost black in Godot). Godot also makes simpler versions automatically for figures far away.

Every unit scene has the same layout:

```
Boss (CharacterBody3D, has the script)
├── CollisionShape3D      <- the physical size, keep it roughly matching your model
└── Model                 <- ONLY the look: an instance of models/trellis/boss.tscn
```

And every figure in `models/trellis/` looks like this:

```
BossModel (trellis_model.gd)  <- tweak walk bob, sway, lean, breathing, hover and lunge in the Inspector
├── ShadowBlob                <- the soft dark circle under the feet
└── Body                      <- moved by the script
    └── Mesh                  <- the .glb. Scale/move THIS to change the size or put the feet on the ground
```

**All six figures have a skeleton** and the animations `idle`, `walk` and `attack`
(`assets/trellis/animated/*.glb`). Hero, imp and minion were rigged on **Mixamo**; brute, boss and gargoyle
(wings, tails, chains) were rigged in Blender by the scripts in `tools/rig/` (see its README).
`trellis_model.gd` plays the animations by itself: walk speed follows the unit's speed, and the attack is
timed so the blow lands at `attack_impact_time`. The old statues without skeleton are still in
`assets/trellis/figures/`; point `Body/Mesh` back at one of them and the script falls back to moving the
whole body.

**To swap a model for a new version:** overwrite the `.glb` in `assets/trellis/figures/` with a new file
of the same name. It must be made lighter first and have metal turned off, otherwise it will be slow
and nearly black. If it has another size, change the scale of `Body/Mesh` in its `models/trellis` scene.

- **Figure light:** `main.tscn` has a `FigureLight` that only shines on the figures (render layer 2), so
  they stand out from the dark floor. Change its `light_energy` to make all figures brighter or darker.
- **Hero gear:** the hero shows/hides nodes inside `Model` named `HolySword`, `Amulet`, `Hammer`, `Bow`,
  `Shield` and `BasicSword`. The Trellis hero has none, so this is simply skipped (the gear is still
  shown under the health bar).
- Use `scenes/debug/model_preview.tscn` (open it, press F6) to check the figures side by side.

## Editing the arena

`scenes/arena.tscn` is a normal scene. Open it and change anything; the gameplay only uses the walkable
rectangle and the gates in `scripts/arena.gd`, so moving props can't break the game.

- **Floor:** select the `Floor` node (a GridMap). The tiles appear in a panel at the bottom. Pick a tile and
  paint in the 3D view. Each tile is 3 x 3 m. (`DemonSeal` is the big seal in the middle.)
- **Walls:** the `Walls` node holds wall pieces from `scenes/dungeon/`. Duplicate (Ctrl+D) and move them 3 m
  apart, or swap a piece for another type. The south wall is low on purpose, so the camera can look over it.
- **Props:** drag any scene from `models/props/` into the `Props` node and move, turn and scale it.
  Props that burn (torches, fire pits, candles, portals) bring their own flickering light.
- **Gates and door:** `Gates` holds the hero's door and the four portals. If you move a portal, also
  change `GATES` in `scripts/arena.gd` so the hordes come out where the portal is.
- **Surroundings:** the dark hall around the arena (giant pillars, far walls, lonely fires, hanging cages,
  the glowing lava trench and the doorway to the deeper dark). Only for looks. How far you can see into
  the dark is set by the fog in `main.tscn` (WorldEnvironment > Fog: `Depth Begin` and `Depth End`).
- Props don't block movement yet: units walk through them. The walkable area is about 52 x 35 m
  (x from -26.2 to 26.2, z from -17.4 to 17.4).
- `tools/gen_dungeon.py` built this scene the first time. Don't run it again unless you want to start
  over: it overwrites `scenes/arena.tscn` and everything you changed in it.

## Tweaking the balance

- Boss stats: open `scenes/boss.tscn`, select the root `Boss`, and change values in the Inspector.
- Troop stats: `scenes/minions/*.tscn` (Inspector), costs in `scripts/minion_data.gd`.
- Mana budget per round: select `Main` in `scenes/main.tscn` (`mana_per_round`).
- Hero stats and how fast he grows each round (a fixed +145 health and +2.5 damage per round, not %),
  plus his cleave (how wide and far his sword swing hits): `scenes/hero.tscn` (Inspector).
- Camera (how fast it follows, how much it zooms out during the hordes): select `Camera3D` in
  `scenes/main.tscn`.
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

It buys an army, waits until the rage is full, jumps in, fights, and picks upgrades. Add `--favor=brute` to buy
mostly one troop type, `--passive` to let the boss stand still (tests the game over screen), or
`--give=fire_rain,fear_roar` to start with some upgrades. The test never changes your save file.

```
```

It prints each round's damage breakdown and what the hero learned, and stops after 6 rounds or at game over.

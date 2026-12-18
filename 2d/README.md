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

A run is **12 rounds**. Every round a hero comes in, stronger than the last and with a memory of
what hurt him. Beat the hero of round 12 (the Chosen One) and you **win the run**.
Round 4 and 8 bring a **champion**, and round 12 brings the strongest one.

Every round has three phases:

1. **The new hero** (the game is paused). You see his name, titles and scars, his class
   (knight, ranger, cleric or berserker), what he has learned, and which demons your horde will bring.
   Press **Unleash the horde!**
2. **The horde.** An endless, mixed horde of demons pours out of the gates and attacks the hero.
   It lasts 25 seconds in round 1 and grows to a full minute. Meanwhile **you walk the sideline**:
   - **W A S D** walk the boss along the edge of the arena. The hero can't reach you there.
   - **The gate** nearest to you is where most of the horde comes in. Walk to choose it.
   - **1 - 4 give orders** to one demon type (they cost mana and have a cooldown):
     Imps **Swarm** (faster, stronger), Minions **Toxic** (much stronger poison),
     Brutes **Charge** (storm at the hero; hitting him while he swings = **COUNTER**, double damage),
     Gargoyles **Dive** (all dive at once). Mana you spend here is missing when you jump in.
   - **Left click** jumps in early. When the time is up, the boss jumps in by himself.
3. **The boss jumps in** with a big slam, in slow motion. The horde keeps coming (slower) and the
   demons that are still alive **rally**. Now you fight yourself:

| Input | Action |
|---|---|
| **W A S D** (or arrow keys) | Move the boss |
| **Mouse** | Aim (the boss turns towards the cursor) |
| **Left click** | Ground slam: area damage in front of the boss |
| **Space** | Demon Dash: a fast rush that hits the hero on the way |
| **Right click** | Hellfire Breath: a cone of fire |
| **1 - 4** | Summon troops with leftover mana (Imp, Minion, Brute, Gargoyle) |
| **Q / E** | Spells, once unlocked: Fire Rain and Fear Roar |
| **Esc** | Pause |

Your demons. The last four only join the horde in later rounds:

| Demon | From round | Role |
|---|---|---|
| **Imp** | 1 | **Swarm:** small and many. Stronger when other imps are close |
| **Minion** | 1 | **Guard:** poison claws, demons near it take less damage |
| **Gargoyle** | 1 | **Diver:** flies around the hero and dives in for big hits |
| **Brute** | 1 | **Bruiser:** huge and slow, its overhead smash knocks the hero away |
| **Hellhound** | 3 | **Charger:** runs at the hero and charges into him |
| **Fire Spitter** | 5 | **Ranged:** keeps its distance and throws fireballs |
| **Bloater** | 7 | **Bomber:** explodes next to the hero |
| **Shade** | 9 | **Blink:** teleports next to the hero and strikes |

Dead demons are **reused** (pooled) instead of deleted, so the hordes can be huge without lag.

**The hero is smart.** He fights the most dangerous demon near him (spitters and brutes first, wounded
ones to finish them), breaks out when he is surrounded, steps away from bloaters, dodges brute
charges and your slam, keeps away from walls and protects his companion.

**Companions.** The champions of round 4 and 8 bring a **Priest** (heals the hero) or an **Archer**
(shoots your demons). He is weaker and has his own health bar. Demons closer to him attack him, and
the Dive order sends gargoyles straight at him. Kill him while the hero lives for +25 blood, +30 rage,
and a grieving hero who takes 20% more damage.

**Rage.** The red bar fills while the horde fights. When you jump in, rage makes the landing hit harder
and makes you **ENRAGED** for a while.

- Hero dies → the damage breakdown and what he learned, a free **chest**, the **blood shop**, and
  **1 of 3 upgrade cards**. The boss heals 30%, your mana grows, and a stronger hero enters.
- Boss dies → **Game Over**. You still earn souls.

### Between rounds: chest, blood shop, events, evolution

All numbers are in `scripts/round_extras.gd`.

- **Blood** is your money in a run: every demon that dies gives a little (brutes more), plus 10 per round.
- **The chest** spins like a slot machine and gives 1-5 free cards (the first two chests are fixed: 3, then 2).
- **The blood shop** sells 3 cards. Rerolling it costs 5 blood, then 10, 15...
- **Events** can change the next round: Blood Moon, Hell Surge, Eclipse, Holy Day, Golden Rain, War Council.
- **Evolution:** with 5 cards of a family, its demons evolve: bigger, golden and much stronger.

### Upgrades

After each round you pick 1 of 3 upgrade cards. They are **common** (grey), **rare** (blue) or
**epic** (purple). Percent bonuses add up (+15% twice = +30%). Some unlock spells or special effects
(exploding imps, crippling brutes, extra waves, second wind...).

**All upgrades are in one file: `scripts/upgrade_list.gd`.** Every upgrade is one line. Change
`"value"` to make it stronger or weaker, `"max"` to change how often it can be picked, or copy a
line to make a new one. The file explains every field and every stat name.

### Progression between runs

When a run ends you earn **souls** (10 per round survived + 3 per counter the hero learned, +60 for a win).
Spend them at **The Dark Altar** in the main menu on permanent perks: more mana, more health,
starting spells, rerolls, a faster horde, the new demons in earlier rounds, more blood, cheaper orders, luckier chests and more.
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
| Hellhounds | Spear | Takes less damage from hellhounds |
| Shades | Lantern | Takes less damage from shades |
| Spitters and bloaters | Fire Ward | Takes less fire damage |

He carries at most 3 counters (a new one replaces the oldest). If no source stands out, he becomes a **veteran** instead (tougher).

You can see his gear on his model and under his health bar.

## What each file does

```
project.godot              Project settings and the input keys (Project > Project Settings > Input Map)
scenes/
  ui/main_menu.tscn        The main menu (the first scene when you press F5)
  main.tscn                The game: camera, arena, boss, wave manager and all UI
  boss.tscn                The boss (logic + "Model" child)
  hero.tscn                The hero (logic + "Model" child)
  minions/*.tscn           The eight demons. Click the root node to tweak health/speed/damage in the Inspector
  ui/planning_screen.tscn  The planning menu at the start of each round
  ui/hud.tscn              Health bars, mana, rage, round number, summon buttons, wave info
  ui/round_screen.tscn     Between-rounds screen: damage breakdown, "the hero learned...", upgrades
  ui/game_over_screen.tscn Game over screen with rounds survived and a Play again button
  ui/pause_menu.tscn       The Esc menu
  ui/theme.tres            Colours and styles for all buttons and panels
scripts/
  main.gd                  The game manager: the three phases, hero spawning, learning, game over
  wave_manager.gd          The endless horde: which demons, how fast, from which gate
  horde_control.gd         The boss on the sideline during the horde: orders (1-4) and gate choice
  round_extras.gd          Blood, chests, the blood shop, events and companion rounds (all numbers)
  companion.gd             The hero's companion in champion rounds (priest or archer)
  champion_list.gd         The 12-round goal, champion traits and hero classes
  synergy_list.gd          Synergies: bonuses for 3 and 5 cards of one family
  demon_bolt.gd, slash_arc.gd   The spitter's fireball and the hero's sword arc
  planning_screen.gd       The planning menu (buying troops for the waves)
  unit.gd                  Shared base for boss, hero and troops: health, damage, poison, death
  boss.gd                  Player control: jump in, movement, aiming, slam, mana, summoning, rage
  minion.gd                Demon AI, roles, orders, evolution and reuse (pooling)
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

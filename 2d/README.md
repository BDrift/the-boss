# A Hero Remembers (2D)

The **2D version** of the game, as its own Godot project (the 3D version is the project in the folder above this one).
Seen from above. The figures and props are sprites rendered from the 3D models (see "Sprites from the 3D figures" below).

A playable prototype made in **Godot 4.8**: a reverse "arena survivor" where **you are the final
boss** of a dungeon. A hero walks in to kill you. You fight him in the middle of your own demon horde.
Every time you kill a hero, the next one is stronger and has **learned from you**: he gets a
counter to whatever hurt him the most. Your best tactic keeps becoming your worst.

## How to run

1. Open Godot 4.8, click **Import**, and pick the `project.godot` file in this folder
   (or double-click `Start 2D-spillet.bat` for the editor, `Spil 2D-spillet.bat` to just play).
2. Press **F5** (or the ▶ Play button in the top right).

## Menus

- **Main menu** (first screen): a living diorama (the hero, his glowing scars, demon shadows in the fog).
  Play, Dark Altar (permanent perks for souls), Codex (your demons and what the hero learns from each),
  Settings, Quit. Play floods the screen with blood ink and starts the run.
- **Esc** during the game opens the pause menu (Resume, Settings, Main menu, Quit).
- **Settings**: volume, fullscreen, screen shake on/off, damage numbers on/off. Saved automatically.
- **The look** of all menus (colours, fonts, buttons) is in ONE file: `scripts/ui_style.gd`.
  Fonts: Cinzel (titles) and Fira Sans (text), both free (licences in `fonts/`).

## How to play

A run is **12 rounds**. Every round a hero comes in, stronger than the last and with a memory of
what hurt him. Beat the hero of round 12 (the Chosen One) and you **win the run**.
Round 4 and 8 bring a **champion**, and round 12 brings the strongest one.

Every round:

1. **A hero arrives** (the game is paused). His name, titles and scars, his class, what he remembers
   (his counters, as sigils), his strength and which demons your horde brings. Press **ENTER THE ARENA**.
2. **The fight.** The boss lands in the arena and fights **the whole round**, in the middle of an
   endless horde that pours out of the gates (faster and faster).
   - **Your demons PRIME, you DETONATE.** Every demon hit puts **MARKS** on the hero (red diamonds in a
     ring at his feet and under his health bar). A brute smash or a gargoyle dive adds more than an imp
     scratch. Each mark fades after 4 seconds.
   - **REAP** (left click) is your heavy attack. It **uses up all marks** for bonus damage (+30% per mark).
     At **6+ marks** the ring turns gold: the Reap becomes an **EXECUTION** (even more damage, a big
     hit-stop, bonus blood and rage). So: let the horde work, then strike at the right moment.
   - **Scars.** A Reap that pushes the hero past 75%, 50% or 25% health leaves a **SCAR**: he staggers,
     your whole horde goes into a frenzy, and you get blood and rage.
   - **The hero fights back.** Close to you, he goes for you. Every few seconds he winds up a
     **heavy strike** (a red cone on the floor): **dash** out of it, or Reap him during the wind-up to
     **PUNISH** him (interrupted, +50% damage).
   - **Orders (1-4)** for mana: Imps **Swarm**, Minions **Toxic**, Brutes **Charge** (hitting him while he
     swings = **COUNTER**), Gargoyles **Dive**. More hits = more marks.
   - **Shift Gates (Shift):** the gate closest to the mouse becomes the main gate. A red line warns for
     0.6 s, then a burst of demons comes out of it. Use it to cut him off.
   - **Rage** fills while your demons hurt him, when they die, and with Executions and scars.
     When it is full you are **ENRAGED** (harder, faster Reaps) for a while.
   - **His memory is visible:** a sigil above his head for each counter he carries. A sigil flashes
     when its counter does something (the shield parries, the holy sword spins, the bow shoots...).
3. **The hero falls** and you go to **THE ALTAR** (see below).

| Input | Action |
|---|---|
| **W A S D** (or arrow keys) | Move the boss |
| **Mouse** | Aim (the boss turns towards the cursor) |
| **Left click** | REAP (uses the marks; Execution at 6+) |
| **Space** | Demon Dash: a fast rush (dodges his heavy strike, hits him on the way) |
| **Right click** | Hellfire Breath: a cone of fire |
| **1 - 4** | Orders: Swarm, Toxic, Charge, Dive |
| **Shift** | Shift Gates (towards the mouse) |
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

**Turned off for now** (the code is still there, see `scripts/features.gd`): companions in rounds 4 and 8,
random events and demon evolution at 5 cards. They come back once the core fight feels right.

- Hero dies → **THE ALTAR**. The boss heals 30%, your mana grows, and a stronger hero enters.
- Boss dies → **Game Over**. You still earn souls.

### Between rounds: THE ALTAR

A full screen in the same dark look. At the top: the round, the hero's memory strip and your blood.
Then what he learned and what hurt him most. In the middle: **CHOOSE AN OFFERING**, 3 upgrade cards that
flip in one by one (pips at the bottom show how close the card brings its family to a synergy at 4 and 7).
Click one, buy offerings in the blood shop if you like, then press **DESCEND** for the next round.
All numbers are in `scripts/round_extras.gd`, the screen is `scripts/round_screen.gd` and `scripts/altar_card.gd`.

- **Blood** is your money in a run: every demon that dies gives a little (brutes more), plus 10 per round.
- **The chest** gives ONE free card after every 2nd round (rounds 2, 4, 6...). Lucky Chest makes it a rare more often.
- **The blood shop** sells 3 cards. Rerolling it costs 5 blood, then 10, 15...
- **Events** (off for now) can change the next round: Blood Moon, Hell Surge, Eclipse, Holy Day, Golden Rain, War Council.
- **Evolution** (off for now): with 5 cards of a family, its demons evolve: bigger, golden and much stronger.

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

The game counts damage to the hero per source each round (hordes and boss). The bonus damage of a
Reap counts for the demons whose marks it used, so a build that primes with gargoyles teaches him the bow.
Between rounds he gets
a counter against the biggest one. Counters stack and level up if he learns the same one again.

| You hurt him most with... | He gets... | Effect |
|---|---|---|
| Imps | Holy Sword | Spin attack that hits everything around him |
| Minions (poison) | Antidote Amulet | Poison does only 25% damage (less at higher levels) |
| Brutes | Hammer | Double damage (or more) against brutes |
| Gargoyles | Bow | Shoots flying enemies from range, hits them at full damage |
| The boss itself | Shield | Takes less Reap damage and can parry (stuns you) |
| Hellhounds | Spear | Takes less damage from hellhounds |
| Shades | Lantern | Takes less damage from shades |
| Spitters and bloaters | Fire Ward | Takes less fire damage |

He carries at most 3 counters (a new one replaces the oldest). If no source stands out, he becomes a **veteran** instead (tougher).

You can see his counters as sigils above his head and under his health bar.

## What each file does

```
project.godot              Project settings and the input keys (Project > Project Settings > Input Map)
scenes/
  ui/main_menu.tscn        The main menu (the first scene when you press F5)
  main.tscn                The game: camera, arena, boss, wave manager and all UI
  boss.tscn                The boss (logic + "Model" child)
  hero.tscn                The hero (logic + "Model" child)
  minions/*.tscn           The eight demons. Click the root node to tweak health/speed/damage in the Inspector
  ui/planning_screen.tscn  "A hero arrives" at the start of each round
  ui/hud.tscn              Health bars, mana, rage, round, marks meter, memory sigils, order buttons
  ui/round_screen.tscn     THE ALTAR between rounds (built in code by round_screen.gd)
  ui/game_over_screen.tscn Game over screen with rounds survived and a Play again button
  ui/pause_menu.tscn       The Esc menu
  ui/theme.tres            Base theme (ui_style.gd gives it the new fonts and colours when the game starts)
fonts/                     Cinzel and Fira Sans (free fonts, licences next to them)
scripts/
  main.gd                  The game manager: round start, the fight, scars, learning, the altar, game over
  features.gd              Switches for companions, events and evolution (off for now)
  ui_style.gd              THE LOOK of all menus: palette, fonts, buttons, panels (autoload "UiStyle")
  ui_widgets.gd            Small drawn menu pieces: altar emblem, memory sigils, blood/soul icons, bars
  altar_card.gd            One upgrade card on the altar (flip, hover tilt, tag pips, CHOSEN stamp)
  transition.gd            The blood-ink wipe between scenes (autoload "Transition")
  codex_panel.gd           The Codex in the main menu
  hero_memory_view.gd      On the hero: the marks ring and his memory sigils
  wave_manager.gd          The endless horde: which demons, how fast, from which gate
  horde_control.gd         Orders (1-4) and Shift Gates (Shift)
  round_extras.gd          Blood, chests, the blood shop, events and companion rounds (all numbers)
  companion.gd             The hero's companion in champion rounds (priest or archer)
  champion_list.gd         The 12-round goal, champion traits and hero classes
  synergy_list.gd          Synergies: bonuses for 4 and 7 cards of one family
  demon_bolt.gd, slash_arc.gd   The spitter's fireball and the hero's sword arc
  planning_screen.gd       "A hero arrives": who he is, what he remembers, ENTER THE ARENA
  unit.gd                  Shared base for boss, hero and troops: health, damage, poison, death
  boss.gd                  Player control: landing, movement, aiming, REAP (marks, Executions), dash, rage
  minion.gd                Demon AI, roles, orders, evolution and reuse (pooling)
  minion_data.gd           Troop names, mana costs, how many appear per pack
  hero.gd                  Hero AI: targets (demons or you), heavy strike, dodging, MARKS, scars, counters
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
  camera.gd                The camera: follows the boss, pulled towards the hero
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
- Hero stats and how fast he grows each round (health per round, plus a part that grows with the round squared),
  plus his cleave (how wide and far his sword swing hits): `scenes/hero.tscn` (Inspector).
- Camera (how fast it follows, how much it zooms out during the fight): select `Camera2D` in
  `scenes/main.tscn` (`base_zoom` = how close the camera is).
- Counter strength: `scripts/hero.gd` (look for `has_counter`).
- Troop roles (swarm bonus, guard aura, brute knockback, gargoyle dives): `scenes/minions/*.tscn`, the
  "Role" groups in the Inspector.
- Rage and rally: select `Boss` in `scenes/boss.tscn`, groups "Rage" and "Rally".
- War spoils: select `Main` in `scenes/main.tscn` (`war_spoils_max`).
- Upgrades: `scripts/upgrade_list.gd`. Permanent perks: `scripts/progression_list.gd`.
- Spells (damage, cooldowns): select `Boss` in `scenes/boss.tscn`, group "Spells".
- Reap and marks: `Boss` group "Reap (marks)" (bonus per mark, Execution power), and in `scripts/hero.gd`
  `MARK_WEIGHT` (marks per demon hit), `MARK_LIFE`, `EXECUTE_AT`, `SCAR_LINES`.
- The hero's heavy strike and how much he goes for you: `scripts/hero.gd` (`HEAVY_...`, `BOSS_THREAT`, `DAMAGE_VS_BOSS`).
- Shift Gates and orders: `scripts/horde_control.gd` (top of the file).


## Automatic test (optional)

`scripts/debug/autotest.gd` plays the boss by itself and takes screenshots. It only runs when Godot is
started with extra arguments, for example from a terminal:

```
Godot_v4.8-stable_win64_console.exe --path . -- --autotest --rounds=6 --speed=2 --shots=test_output
```

It plays like a decent player: stays near the hero, Reaps when an Execution is ready, dashes out of
most heavy strikes, gives orders, shifts gates, and picks cards on the altar. Add `--favor=brute` to pick
mostly one family, `--passive` to let the boss stand still (tests the game over screen), or
`--give=fire_rain,fear_roar` to start with some upgrades. The test never changes your save file.

It prints each round's damage breakdown and what the hero learned, and stops after 6 rounds or at game over.

## Hunt duel (Dec 19)

`scripts/features.gd` -> `duel_test_mode = true` turns the arena fight into a hunt:
a BIG, slow boss against a SMALL, fast hero (set it to `false` for the old horde fight).
The 12-round flow, The Altar and the hero memory are the same in both modes. In the duel,
The Altar only offers cards that work there (no mana, horde, brute, gargoyle, spell cards;
see `DUEL_OFF_TAGS` / `DUEL_OFF_IDS` in `scripts/upgrade_list.gd`), and "Reap" cards use duel wording.
The Boss synergy **Aftershock** (5 Boss cards) works in the duel: a wider second ring follows
your Ground Slam with 50% damage. In the Dark Altar (main menu), perks that only matter for the
horde (`ProgressionList.DUEL_OFF`) are greyed out under "Horde mode only" in the duel; levels you
already own are kept and work again when the flag is set back to the horde game.

- Hero moves: bolts (sometimes a 3-bolt volley), LEAP STRIKE from range (red circle shows
  where he lands), quick slash, heavy strike. Knight/berserker leap more, ranger shoots more,
  cleric casts Holy Nova (heal, any hit breaks it). He can't roll while leaping or casting.
- The hero never stands still: he circles you at range, shoots bolts (they fly straight,
  dodge them), tries to get behind you, ROLLS out of your attacks and DIVES IN when you
  are in RECOVERY after an attack or looking away. Every roll costs STAMINA (blue bar).
- **Left click: 3-hit combo** - Cleave, Backhand, overhead Smash (knocks him down). +1 mark per hit.
  Clicks during recovery are buffered so the combo flows.
- **Q / E / R: 3 free slots.** Start: Fire Beam, Lava, Bone Spikes. Buy more with blood at
  The Altar (WAR ARSENAL button) and swap them between rounds: Fire Thrust (cone, 2 marks),
  Horn Charge (damage dash), Earthquake (ring, safe middle), Wing Beat (throws him into
  walls/lava). See `scripts/boss_attacks.gd`.
- **Bone Spikes** - a line of spikes toward the mouse, pins him for a moment.
- **Right click: Ground Slam** - circle at the mouse, uses up all marks, knocks him down.
- **Q: Fire Beam** - steer it with the mouse (you turn slowly while it burns), marks him.
- **E: Lava** - pool at the mouse (max 3). It never kills: it closes escape lanes and
  drains his stamina. **Space: dash**, **1: Imp Rush** (imps interrupt his wind-ups).
- The boss turns slowly, can't turn during a wind-up and can't move during recovery.
- **EXECUTION**: 6+ marks AND he is exhausted or knocked down, then Slam.
- **He adapts** (3-slot strip under his health): start the same attack 3 times in a row
  and he rolls away from it the instant you start it. Never immune. See `scripts/hero_adapt.gd`.
- Feel (Dec 19): the boss turns fast while walking (slow only while attacking), leans into
  his steps, and **Space dash cancels** an attack or recovery. No screen shake on steps.
- **RAGE** fills when you hit him and drains when you are passive. Full = ENRAGED (8 s):
  bigger boss, larger attacks, shorter wind-ups.
- **Hero phase 2** at half health: SECOND WIND - a front shield (3 charges, regrows) and
  SWORD RAIN around you. Slam, Smash, Earthquake and Spikes go through the shield.
- **Sound**: generated in code (`scripts/sfx.gd`), no sound files.
- Debug: **F5** reset fight, **F6** force an adaptation, **F7** set up an Execution.
- Lava never makes him adapt (it never hits him directly).

### Slower power curve (Dec 20)

Kasper: "the build grows far too fast". Blood per round 10 -> 6, blood per scar 8 -> 4
(`round_extras.gd`); shop 35 / 60 / 85 / 110 blood (was 25 / 45 / 70 / 90); the chest only
after every 2nd round; synergies at 4 and 7 cards (was 3 and 5, `SynergyList.TIERS`);
smaller card values: Thick Hide / Heavy Fists 10 %, Imp Claws 15 %, Leathery Imps 20 %,
Unholy Vigor / Bloodlust 10 %, Demon Lord 15 %, Pact: Tyrant 30 % / 30 %. Hero scaling unchanged.

### Movement and animation feel (Dec 20)

All values are `@export`s, so you can tune them in the Inspector (group **Feel**):
- **Unit** (boss, hero, demons): `accel`, `friction` (m/s per second: smooth start and stop
  instead of snapping), `knockback_decel` (how far a push goes; the push now eases out).
  Boss 14 / 24, hero 55 / 45 (scenes), demons 40 / 30. A demon CHARGE skips the easing.
- **Boss**: `turn_rate` 16, `recovery_turn_rate` 3, `beam_turn_rate` 1.4 (radians per second,
  no turning in a wind-up), `input_buffer_time` 0.2 s: Space, right click and Q / E / R pressed
  a little too early still fire. The dash eases out and he glides out of it.
- **SpriteModel** (the picture only, never the collision): `turn_speed` 14 and
  `facing_hysteresis_deg` 9 (the 8-way picture turns smoothly and never flickers),
  `squash_amount` 0.06, `stride_bob` 0.06 m and `stride_length` 0.9 m (bob synced to the real
  ground speed), `anticipation` 0.18 m and `follow_through` 0.3 m (attack wind-up / lunge),
  `knock_lean` 0.12 rad.
- **Camera**: `look_ahead` 0.18, `look_ahead_max` 3.5 m, `velocity_lead` 0.25 s,
  `look_ahead_speed` 2.5: in the boss fight it leads a little towards your aim and walk.
- **Hit-stop** only on heavy impacts: Smash (3rd combo hit), Ground Slam, Horn Charge,
  Earthquake, the hero's heavy strike / leap landing, and Executions.

### Screen and feel (polish, Dec 19)

- **HUD**: one compact ability strip bottom-left (key, name, cooldown sweep, blood). **H** shows
  or hides the full controls text (it shows by itself for the first 10 s of round 1). Order
  buttons sit bottom-right. Soul teal is only used for souls, gold for Executions and rarity.
- **Arena**: low-contrast floor with a dark vignette, flickering brazier/gate light, layered
  contact shadows and a thin ring under the hero and the boss.
- **Telegraphs**: layered, see-through rings and arcs with a moving edge (no flat solid discs);
  the lava pool is layered too. Floating texts (REAP, EXECUTION, rolled...) stack upward and
  sideways instead of on top of each other, and fade faster.
- **A Hero Arrives**: name, what he remembers and ONE counterplay tip; "How to fight" is folded
  away (highlighted in round 1).
- **Sound**: every sound is normalised to the same peak, never louder than +1.5 dB, the same
  sound can't stack within 45 ms, an EXECUTION cuts the hit sounds of the same impact and ducks
  the rest, and a limiter sits on the Master bus.
- **Missing renders**: a figure without 8-way renders in `sprites/figures/<kind>/` shows the
  placeholder drawing and prints a warning in the Godot output. Hellhound, spitter, bloater,
  shade and the companions (priest, archer) have no 3D model yet: they BORROW the renders of
  imp, minion, brute, gargoyle and hero (tinted and scaled, `stands_in_for` on their Model) and
  print a warning once. Put renders in `sprites/figures/<name>/` and they are used automatically.

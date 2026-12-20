# The Boss

A first playable prototype made in **Godot 4.8**: a reverse "arena survivor" where **you are the final
boss** of a dungeon. A hero walks in to kill you. You walk among your endless demon hordes in
your weak normal form and steer them at him; at full rage you transform and finish him yourself.
Every time you kill a hero, the next one is stronger and has **learned from you**: he remembers
what you do MOST and gets a habit against it (which also gives you a new chance), and he forgets
what you stop doing. A run is **12 rounds**; beat the Champion of round 12 to win.

## 2D version

The folder **`2d/`** holds the 2D version of the game as its own, separate Godot project.
Open it by importing `2d/project.godot` in Godot. See `2d/README.md`. The 3D project here ignores it.

## How to run

1. Open Godot 4.8, click **Import**, and pick the `project.godot` file in this folder.
2. Press **F5** (or the ▶ Play button in the top right).

## Menus

- **Main menu** (first screen): the boss stands on the right, the menu is on the left: Play,
  The Throne Room (spend gold between runs, swear the Hero's Oath), Settings, Quit.
- **Esc** during the game opens the pause menu (Resume, Settings, Main menu, Quit).
- **Settings**: volume, fullscreen, screen shake on/off, damage numbers on/off. Saved automatically.

## Menus and their look

All menus share one look: `scenes/ui/theme.tres` (colours, fonts, button, panel and card styles).
Double-click it in Godot to change it visually; every menu updates. Titles use the Cinzel font and
text uses Alegreya Sans (both free, OFL licence, in `assets/ui/fonts`). The type variations
**Header** (big titles), **BigButton** (the red main buttons) and **Card** (the cards) are in the
same theme; pick them in a node's *Theme Type Variation* field.
The main menu, the Throne Room and Settings use `scripts/ui_style.gd` (gold/bronze colours, fonts,
thin-framed buttons and panels) and `scripts/ui_icon.gd` (the drawn icons on the Throne Room cards:
book, drum, crown, coin...). Change a colour in `ui_style.gd` and those screens follow.

Every button in the game grows when you hover it and squashes when you click it. That is done by
the autoload `scripts/ui_juice.gd` for all buttons at once (give a button the metadata `no_juice`
to leave it alone). It also has helpers for panels that pop open and cards that are dealt in.
The army shop and the hero card show live 3D pictures of the real models
(`scripts/troop_portrait.gd`).

## Game juice and sounds

Brotato-style juice: every demon that dies in the horde sends a glowing **soul** flying into the
rage meter. Quick hits on the same target add up in ONE growing damage number. Screen shake uses
"trauma" (it adds up and calms down). When the rage meter fills: slow motion, a zoom punch, a red
flash and every demon cheers. The boss landing freezes the game for a split second, zooms in and
throws rocks and cracks. Splats stay on the floor for the whole round. In the boss fight the
demons' small effects are toned down so the hero's attack warnings are always easy to read.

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

## Polish pass (telegraphs, callouts, hit feel, atmosphere)

How to see each part (start the duel as normal):

1. **Attack warnings** (`scripts/fx/telegraph.gdshader`, `spawn_telegraph_*` in `scripts/effects.gd`):
   every floor warning is a see-through rune shape with a glowing edge. A bright **timing ring** runs
   from the attacker to the edge: when it reaches the edge, the blow lands. Embers drift up from the
   edge. Figures stand in front of it and the floor shows through. Watch any hero attack (Knight's
   sweep = fan, leap = circle, shield charge = strip with arrows running forward).
2. **Callouts** (`scripts/callouts.gd`): "PUNISHED!", "BLOCKED"... are screen text that never piles
   up (a new one moves up), the same text again becomes "x2", and they stay off the hero's body.
   Colours: **gold** = your chance, **red** = danger, **grey** = small info. OPEN!/DOWN! pop on the
   label above his head instead of a second text. Max 4 at once.
3. **Hit feel** (group "Game feel" in `scripts/duel_settings.gd`): Fast Slash freezes 35 ms, Heavy
   Break 50 ms, breaking his guard 60 ms. The camera kicks in the direction of the hit and springs
   back (`kick()` in `scripts/camera_rig.gd`). He slides back short and fast and rocks back.
   Heavy Break flashes him white, then orange. Try right-click on him while he has GUARD STANCE.
4. **Atmosphere**: torches flicker unevenly (short dips like a draught), the light wobbles, and
   they get soft flames and embers (`scripts/fx/brazier_fire.gd`). Dust motes and embers float in
   the air around the camera (`scripts/fx/atmosphere.gd`). A soft contact shadow sits under the boss
   and the hero (`scripts/fx/contact_shadow.gd`).

## Duel test (current build)

Right now the game runs a **duel test** to prove the core loop: the boss (full demon form from the
start) against the hero, with only a few helper demons (max 7, mostly imps, at most 1 brute).
No rage meter and no F transform. Everything is in **`data/duel_settings.tres`**; set
`duel_test_mode` OFF to get the horde game below back (nothing was deleted).

| Input | Move |
|---|---|
| **Left click** | **Fast Slash**: an orange cone shows for a split second, then it hits |
| **Right click** | **Heavy Break**: a red circle fills up, then a heavy blow. Cracks SHIELD UP and GUARD STANCE |
| **Space / Shift** | **Dash / Parry**: a short dash; a hero blow that lands in the first moment is PARRIED (he is stunned) |
| **F5 / F6 / F7** (or **8 / 9 / 0**) | Debug: reset the round / force the hero to adapt / knock the hero DOWN |

**The hero attacks in patterns (v2).** He moves you around with 2-3 attacks in a row, each with a
red warning on the floor first, then he is **OPEN!** for a short moment:

| Pattern | Warning | How to dodge |
|---|---|---|
| **Sweep** | wide red arc in front of him | step behind him or out of reach |
| **Leap** | red circle where you are going (he aims a bit ahead) | dash out of the circle |
| **Spin** | red circle around himself | get out before it fills |

- **Outside his OPEN window he BLOCKS** hits from the front (15% damage, "BLOCKED") and answers with
  a fast orange counter cone. Hits from **behind** still do full damage.
- **While OPEN** (after a pattern, when DOWN, exhausted or staggered) your hits do 125% ("PUNISHED!").
- **Brute helper:** the brute stalks the hero: it walks to a new spot on his flank, then plants its
  feet (stomp + glare) with an orange ring around it. Get the hero into the ring: the brute knocks him
  DOWN and opens him for 2.2 s ("BRUTE OPENS HIM UP!"). Walk/plant timing is under "Helpers" in
  `data/duel_settings.tres` (brute_walk_speed, brute_walk_seconds, brute_plant_seconds, brute_stand_distance).
- Hero HP is x0.45 in the duel (he is meant to be HARD). All numbers (damage, warning times, window
  length, block %, brute reach) are under "The hero's attack patterns" in `data/duel_settings.tres`.

**Duel v3: three hero types, phases, bought attacks.**

| Hero (round 1, 2, 3, then again) | Fights like | Phase 2 attacks (below 66 % health) |
|---|---|---|
| **The Knight** | comes at you: Sweep, Leap, Spin | Chain Strike (2 quick + 1 slow HEAVY), Shield Charge (long stripe), Shield Throw (boomerang; he has NO SHIELD while it flies) |
| **The Archer** | keeps his distance: Piercing Shot (line), Arrow Rain (small circles), Sweep | Triple Shot (3 lines), Disengage (circle at his feet, he flips back) |
| **The Priest** | Holy Ring (a ring grows out: DASH THROUGH it), Light Rain, Sweep | Healing Sigil (heals him until you break it; breaking it staggers him), Spin |

- Below **33 %** health he is **ENRAGED**: red glow, faster warnings, longer combos, but his OPEN
  window lasts longer.
- **He reads your dodges**: dash the same way 3 times (out of your last 4) and his aimed attacks
  go there. Mix your dodges and he forgets.
- **Boss attacks you buy** at the War Table go into **3 slots (keys 1, 2, 3)**. There are 9, so you
  choose your build: **Fire Breath** (cone, never blocked), **Horn Charge** (rush, staggers him),
  **Earthquake** (knocks him DOWN), **Wing Gust** (blows him away, cancels his attack), **Blood Whip**
  (pulls him to you), **Shadow Step** (teleport behind him, backstab), **Demon Roar** (all demons
  storm him), **Hellfire Pillars** (a row of fire pillars), **Soul Chains** (slowed, can't block).
  Code: `scripts/boss_attacks.gd`.
- **Upgrades**: once you own an attack the War Table can offer its upgrade (Wall of Fire, Trampling
  Horns, Aftershock, Hurricane, Barbed Whip, Assassin's Mark, Legion, Inferno, Heavier Chains).
  The slot then shows a "+".
- **Move variants** (one per base move): Fast Slash = Burning Claws or Vampire Claws, Heavy Break =
  Bone Breaker (knocks him DOWN) or Wide Break, Dash = Ember Dash (fire trail) or Riposte Dash
  (a parry hits back). All War Table items are in `scripts/war_table_list.gd` (the DUEL list).
- Debug key **F8** (or **7**): the next hero type at once. `hero_type` in `data/duel_settings.tres`
  can lock one type.
- **New models for the archer and priest**: put `archer.glb` / `priest.glb` (made like `hero.glb`:
  height 1, anims idle/walk/attack) in `assets/trellis/animated/` and they are used automatically.
  Until then they use the hero model with a coloured glow and a prop (bow, halo).
- Code: hero types in `scripts/hero_types.gd`, their extra attacks in `scripts/hero_moves.gd`,
  all numbers in `data/duel_settings.tres`.

Every move is **committed**: you can't walk or turn until it is over. The strip at the bottom shows
your **last 3 moves**. Use the same move 3 times in a row and the hero **adapts** (he changes how he
fights, he never becomes immune), and every stance has a punish window ("OPEN!"):

| 3 in a row | He takes | Your answer |
|---|---|---|
| Fast Slash | GUARD STANCE: blocks slashes from the front, ripostes | Heavy Break cracks his guard (long stagger) |
| Heavy Break | LIGHT FEET: sidesteps the Break, counter-lunges | Dash/parry the lunge, or hit him while he is OPEN after it |
| Dash / Parry | PATIENT: waits out your parry, then an UNPARRYABLE overhead | Step out of the red circle, then punish (OPEN!) |

**One memory in the duel.** In the duel the hero ONLY adapts with the stances above (during the
fight). The horde game's memory (habits from what hurt him most) is switched off in the duel, so he
does not secretly become a "Boss Hunter" every round. The round screen tells you which stances he
took and why.

**Duel and the rest of the game:**
- Round 5 and 10 are still **ELITE rounds** (he brings a priest or an archer) and round 12 is the
  **Champion**; both are announced in big letters, also in the duel.
- Upgrade cards that do nothing in the duel (minion, gargoyle, rage, landing, horde speed...) are
  not offered while the duel is on (`Upgrades.works_in_duel()` in `scripts/upgrades.gd`).
- In the Throne Room, things that only work in the horde game (War Drums, Hell Portal, Imp Breeder,
  Brute Pact, Horde Master) say **HORDE MODE ONLY** while the duel is on ("horde_only" in
  `scripts/progression_list.gd`). They can still be bought for the horde game.
- The text above the hero's head is drawn as screen text (`scripts/fx/screen_label.gd`), so the
  arena fog never hides it.

## How to play

Every round has three phases:

1. **The War Table** (the game is paused). You don't pick how many troops come: the hordes never
   stop. Instead you spend mana on 4 random offers that shape the endless stream: more of one
   demon type (Imp Den, Barracks, Brute Pit, Roost), faster packs (Blood Drums), more elites,
   stronger demons, faster rage. **Reroll** for new offers. The bar on the right shows the demon
   mix you will get. Prices grow each time you buy the same thing. Press **Unleash the horde!**
   All offers are in one easy table: `scripts/war_table_list.gd`.
2. **Hordes (Brotato-style chaos).** The SPAWN DIRECTOR (`scripts/wave_manager.gd`) keeps the
   arena full: a minimum number of demons is always alive (30 in round 1, up to 110 in round 12),
   and they come in PATTERNS: a clump, a ring around the hero, a line, or both flanks. Three times
   a round (at 25 %, 55 % and 85 % rage) **THE HORDE SURGES** for a few seconds, followed by a
   short breather. Now and then an **ELITE** demon comes (bigger, gold ring, much tougher). A red
   ring on the floor warns where the next pack appears. ALL these numbers are in one file you can
   edit in the Inspector: **`data/horde_settings.tres`**.
   Dead demons are not deleted: they are re-used (`scripts/demon_pool.gd`), so hundreds of demons
   stay smooth.
   **You are on the field from the first second.** The boss starts in his small, WEAK
   **normal form**: he can't kill the hero himself, his damage comes from the horde. You steer the
   chaos with where you walk:

   | Input | Normal form (horde phase) |
   |---|---|
   | **W A S D** | Walk among your demons. Demons within 9 m (the ring around you) **follow you** while the hero is far from them; close to the hero they attack |
   | **Left click** | Shove: a short push that knocks the hero back and staggers him (small damage) |
   | **Right click** | Command Roar: every demon within 12 m storms the hero ("RIP HIM APART!"). Cooldown |
   | **E** | Blood Sacrifice: demons near the boss die and give rage |
   | **R** | War Drums (Throne Room unlock): EVERY demon charges at once |
   | **Tab** | Choose the gate the next packs come from (or all gates) |
   | **Space** | Send an extra pack now |

   Careful: if you walk too close, the hero **HUNTS YOU** and ignores your demons. Lead him through
   your horde! The big **rage meter** at the bottom fills while you wait, when your demons hurt the
   hero, when they die and when they surround him. When it is **FULL**, "PRESS F TO TRANSFORM"
   pulses: press **F** and the boss grows into his full demon form right where he stands.
   The hero is VERY strong (4500 health in round 1, +600 per round) and imps and minions barely
   scratch him on their own: the horde wins by **combos** and by the moments you create.
3. **The boss transforms** with a big blast. The demons still alive **rally** (+25% damage,
   faster). Now you fight yourself:

| Input | Action |
|---|---|
| **W A S D** (or arrow keys) | Move the boss |
| **Mouse** | Aim (the boss turns towards the cursor) |
| **Left click** | Claw swipe: the boss's normal attack. Fast, hits everything in a wide cone in front. Left and right claw take turns |
| **Right click** | Ground slam: the big second attack. The boss rears up, hops and crashes down: huge damage in a circle, cracks the floor, long cooldown. The hero can dodge or parry it |
| **1 - 4** | Summon troops with leftover mana (Imp, Minion, Brute, Gargoyle) |
| **Q / E** | Spells, once unlocked: Fire Rain and Fear Roar |
| **Esc** | Pause |

### The hero's states (shown above his head)

| State | When | What it means for you |
|---|---|---|
| **HUNTING YOU** | You come close in normal form, or you roar near him | He chases the boss, ignores demons, but takes +25% damage |
| **SHIELD UP** | After many hits in a row | Hits from the FRONT do only 25%; hits from BEHIND do 150% ("FLANKED!") |
| **EXHAUSTED** | After fighting non-stop for ~14 s (or after a Whirlwind) | Takes +50% damage for a moment |
| **DOWN!** | A brute knocks him down | Lies on the floor: IMPS deal TRIPLE damage ("PUNISHED!") |

**Combos:** brute knock-down → imps punish him (x3). Minion poison → gargoyle dive does double
("TOXIC DIVE!"). Shield up → walk demons around his back.

Your troops, from weak to strong:

| Troop | Size | Role |
|---|---|---|
| **Imp** | Small | **Swarm:** weak and cheap, comes 6 at a time. +12% damage for every imp close by (max double) |
| **Minion** | Medium | **Guard:** comes 3 at a time, poison claws. Troops near a minion take 25% less damage |
| **Gargoyle** | Medium, flying | **Diver:** comes 3 at a time. Circles the hero and dives in for 2.5x hits. Hard to hit without a bow |
| **Brute** | Large | **Bruiser:** huge, slow, tough. The hero must fight it first. Its hits knock him DOWN. Rare: at most 2 alive in round 1, up to 6 in round 12 (`max_brutes_*` in `data/horde_settings.tres`) |

**Rage.** The red bar under your mana fills while the hordes fight: when your troops hurt the hero, when
troops die (brutes count extra), and while the hero is surrounded. When you transform, rage makes the landing
hit harder (up to double) and makes you **ENRAGED** for up to 12 seconds (harder, faster claws and slams). So the
better your hordes do, the stronger your own entrance.

**War spoils.** After a round, you get bonus mana for the next round for how much of the hero's health your
troops (not the boss) took away: up to +30 mana.

A round throws about 150-250 demons at the hero before you transform. The arena is big
(about 51 x 35 m, Brotato-sized), so the camera follows the action instead of showing everything.
The hero swings his sword in a wide arc (cleave), so he can fight whole swarms. He is meant to be
hard: the hordes wear him down, and then he is a real fight for the boss.

- Hero dies → you see the damage breakdown and what the hero remembers, then pick **1 of 3 upgrades**.
  The boss heals 30%, your mana budget grows, and a stronger hero enters.
- **A run is 12 rounds.** Rounds 5 and 10 are **ELITE rounds**: the hero brings ONE companion,
  a **Priest** (heals him, pushes crowds away with a holy nova) or an **Archer** (shoots flyers and
  elites first). Demons and the boss can kill her. Round 12 is **THE CHAMPION**: bigger, tougher,
  golden. Beat him and you **WIN** the run (`scripts/companion.gd`, numbers at the top).
- Boss dies → **Game Over**, showing how many of the 12 rounds you survived.

### The hero is smart

He picks targets with a score (demons he can kill in one hit, guards, poisoners, elites; a brute
close by taunts him), fights his way OUT when too many demons surround him, and drinks a potion
once per round at low health. Against the boss he uses **telegraphed** attacks: a circle (heavy
strike) or a strip (lunge) on the floor fills up before the blow lands, so you can step out of it.
He circles you between attacks and dodges your claws and slam now and then, but never while he
winds up: that is your chance to punish him. All his numbers are in `scenes/hero.tscn` (Inspector).

### Upgrades

After each round you pick 1 of 3 upgrade cards. They are **common** (grey), **rare** (blue),
**epic** (purple) or **legendary** (gold). Rarer cards show up more in later rounds. Each card shows
the change in numbers (before → after). Percent bonuses add up (+15% twice = +30%).

- **Tags and sets.** Cards have tags (Swarm, Colossus, Sky, Plague, Fury). Owning cards of a tag
  makes more cards of that tag show up, and 2 / 4 / 6 cards of one tag give a SET BONUS.
- **Lock** a card to keep it for next round. **Reroll** new cards for a little mana from next
  round's budget (free rerolls come from the Throne Room perk Fate Weaver).
- **Rule-breakers** (pink) change how a demon works (winged imps, living bombs...). They need
  cards of two tags. **Evolutions** (green) appear when a demon's line of cards is maxed out.
  Rule-breakers, evolutions and legendaries must be unlocked in the Throne Room first.

**All upgrades are in one file: `scripts/upgrade_list.gd`.** Every upgrade is one line. Change
`"value"` to make it stronger or weaker, `"max"` to change how often it can be picked, or copy a
line to make a new one. The file explains every field and every stat name.

### Progression between runs

When a run ends you earn **gold** (10 per round won + 3 per counter the hero knew, +60 for a won run).
Spend it in **The Throne Room** in the main menu. It has three tabs of cards: UNLOCKS, PERKS
and HERO'S OATH (pick the oath you want to swear right there):

- **Unlocks** (bought once) add new OPTIONS to every later run: Forbidden Tomes (rule-breaker cards),
  War Drums (the R order), Blood Evolution (evolution cards), Hell Portal (a 5th gate in the middle of
  the arena), Crown of Ashes (legendary cards).
- **Perks** (a few levels each): more mana, more health, starting spells, free rerolls, an extra card...

After your first won run the **Hero's Oath** opens in the main menu: optional harder runs (5 levels,
each adds a rule: tougher hero, harder hits, stronger companions, less healing, an extra potion) for
+25 % gold per level. Beat an oath to open the next one.
**Everything is in `scripts/progression_list.gd`**, written the same way as the upgrades.
The save file lives in Godot's user folder (`user://progress.cfg`).

### The hero learns (habits)

The game counts damage to the hero per source each round (hordes and boss). The hero keeps a
**memory**: after each round his old memory halves and this round's damage shares are added. He
learns what you do **most** and gets a **habit** for it (level 1 to 3, at most 2 habits at once).
A habit changes his BEHAVIOUR, and every habit opens a new chance for you. Switch tactics and an
old habit fades until he **forgets** it. The round screen shows a memory bar per source, what he
learned or forgot, and "YOUR CHANCE". The rules are at the top of `scripts/hero_counters.gd`.

| You hurt him most with... | His habit | What he does | Your chance |
|---|---|---|---|
| Imps | Whirlwind | Spins and hits everything when crowded | After a spin he is EXHAUSTED |
| Minions | Guard Breaker | Goes for minions first | Brutes and gargoyles hit him while he is busy |
| Brutes | Brute Wary | Backs away from brutes, sidesteps charges | Brutes can HERD him into your swarm |
| Gargoyles | Eyes Up | Shoots gargoyles with a bow | While LOOKING UP, ground demons hit harder |
| The boss itself | Boss Hunter | Hunts you from further away | While hunting he ignores your demons |

You can see his gear on his model and under his health bar. The Trellis hero has no gear of its
own, so simple glowing props are made by code (sword, amulet, hammer, bow, shield; `hero.gd`
`_ensure_gear_props()`). A model of your own with nodes named HolySword, Amulet, Hammer, Bow and
Shield uses its own gear instead. Gargoyle hits on the hero are toned down to 60 %
(`gargoyle_damage` on the Hero node), because they did more damage than all other demons.

### Performance

Demons are re-used instead of deleted (`scripts/demon_pool.gd`). Demons don't cast shadows, their
animations update less often when there are many (`anim_lod` in `models/trellis/trellis_model.gd`),
and they find their neighbours through a grid (`Minion.near()`), so 100+ demons stay smooth.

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
  main.gd                  The game manager: the three phases, 12-round run, hero memory, victory, game over
  wave_manager.gd          The SPAWN DIRECTOR: minimum alive, patterns, surges, gates, elites
  horde_settings.gd        The settings type for the spawn director (the numbers are in
                           data/horde_settings.tres - double-click it and edit in the Inspector)
  demon_pool.gd            Re-uses dead demons instead of deleting them (smooth with hundreds)
  companion.gd             The hero's companion on elite rounds (priest or archer)
  planning_screen.gd       The War Table before each round (offers, reroll, demon mix bar)
  war_table_list.gd        ALL WAR TABLE OFFERS (one easy table) - edit this to change them
  troop_portrait.gd        A live 3D picture of a figure for the menus
  ui_juice.gd              Autoload: hover/click animation on every button, pop-in and deal-in
  unit.gd                  Shared base for boss, hero and troops: health, damage, poison, death
  boss.gd                  Player control: normal form (shove, command roar), transformation, movement, aiming, claw swipe, ground slam, mana, summoning
  minion.gd                Shared troop AI: chase the hero, attack, don't stack on each other
  minion_data.gd           Troop names, mana costs, how many appear per pack, how often each type comes
  hero.gd                  Hero AI: target choice, attacks, dodging, scaling, and all counter effects
  hero_counters.gd         "The hero learns" rules: which counter beats which source, names, messages
  damage_tracker.gd        Counts damage to the hero per source during a round
  upgrade_list.gd          ALL UPGRADES (one easy table) - edit this to change upgrades
  upgrades.gd              Picks random upgrade cards and applies them (you rarely need to touch it)
  progression_list.gd      THE THRONE ROOM: unlocks, perks, Hero's Oath, gold, run length (12 rounds)
  progress.gd              Saves gold, unlocks, perks, wins and oaths between runs (autoload "Progress")
  settings.gd              Saves the settings (autoload "Settings")
  main_menu.gd, pause_menu.gd, settings_panel.gd   Menus
  altar_panel.gd           The Throne Room (tabs of cards: unlocks, perks, oaths) in the main menu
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
- Horde pace, minimum demons alive, patterns, surges, elites: `data/horde_settings.tres` (Inspector).
- Sideline orders, War Roar, Sacrifice, War Drums: select `Boss` in `scenes/boss.tscn`.
- How fast figures turn: `turn_speed` on any unit (Inspector).
- Upgrades: `scripts/upgrade_list.gd`. Unlocks, perks, oaths, gold: `scripts/progression_list.gd`.
- Companions: the KINDS table at the top of `scripts/companion.gd`.
- Hero memory (how fast he learns and forgets): top of `scripts/hero_counters.gd`.
- Spells (damage, cooldowns): select `Boss` in `scenes/boss.tscn`, group "Spells".

## Automatic test (optional)

`scripts/debug/autotest.gd` plays the boss by itself and takes screenshots. It only runs when Godot is
started with extra arguments, for example from a terminal:

```
Godot_v4.8-stable_win64_console.exe --path . -- --autotest --rounds=6 --speed=2 --shots=test_output
```

It buys an army, walks with the horde, roars, transforms at full rage, fights, and picks upgrades. Add `--favor=brute` to buy
mostly one troop type, `--passive` to let the boss stand still (tests the game over screen), or
`--give=fire_rain,fear_roar` to start with some upgrades. `--start_round=5` starts at an elite round,
`--unlock_all` acts as if every Throne Room unlock is bought, `--oath=2` plays with Hero's Oath 2.
The test never changes your save file.

```
```

It prints each round's damage breakdown and what the hero learned, and stops after 6 rounds or at game over.

## Dungeon shooter (first-person horror mode)

A separate first-person game in the same project: `res://fps/fps_main.tscn`.
Open it and press **F6**, or double-click `play_dungeon_shooter.bat`.

Controls: WASD move, Shift sprint, Space jump, LMB fire one barrel, RMB fire both barrels,
R reload, F flashlight, Esc pause (R restart, Q quit). After death: R or click restarts instantly.

- `fps/scripts/fps_level.gd` builds the dungeon from the `ROOMS` and `CORRIDORS` lists (3 m cells),
  places torches, props with collision, pickups and portals, and bakes the NavMesh. Edit the lists to
  change the map.
- `fps/scripts/fps_demon.gd` is the demon AI (idle/patrol, sight and hearing, alert, stalk then charge,
  attack, stagger, ragdoll death). Stats per demon are in `KINDS` at the top.
- `fps/scripts/fps_game.gd` runs the waves (wave 6 is the Pit Lord). `fps_player.gd` is the player and
  shotgun, `fps_hud.gd` the HUD, `fps_sfx.gd` makes all sounds in code.
- Gun and arms: CC0 models, see `assets/thirdparty/CREDITS.md`.
- Self-test with screenshots in `test_output/fps_*.png`:
  `Godot_v4.8-stable_win64_console.exe --path . res://fps/fps_main.tscn -- --fps-autotest`

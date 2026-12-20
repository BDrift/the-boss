class_name Features
## SWITCHES for bigger systems. While the new core fight is being tuned, some
## systems are turned OFF. Their code is still there: set a switch to true to
## bring that system back.

## The hero brings a priest or archer in rounds 4 and 8 (companion.gd).
const COMPANIONS := false
## Random events before a round: Blood Moon, Holy Day... (round_extras.gd).
const EVENTS := false
## Demons evolve (bigger, golden, stronger) at 5 cards of their family (minion.gd).
const EVOLUTIONS := false

## HUNT DUEL (Dec 19): a big, slow boss against a small, fast hero (see README "Hunt duel").
## - Left click: 3-hit combo (Cleave, Backhand, Smash). Right click: Ground Slam at the mouse
##   (uses the marks). Q / E / R: your 3 War Arsenal attacks (boss_attacks.gd, bought at
##   The Altar). Space: dash (cancels an attack). 1: Imp Rush, at most DUEL_MAX_IMPS imps.
## - Orders 2-4, Shift Gates, mana, Fire Rain / Fear Roar and the horde are off; The Altar
##   only offers cards that work in the duel (UpgradeList.DUEL_OFF_TAGS / DUEL_OFF_IDS).
## - EXECUTION: 6+ marks AND the hero is exhausted (no stamina) or knocked down, then Slam.
## - The hero ADAPTS after 3 identical attacks in a row (hero_adapt.gd), never immune.
## - Debug keys: F5 reset the fight, F6 force an adaptation, F7 set up an Execution.
## Set to false to get the full horde game back.
static var duel_test_mode: bool = true
const DUEL_MAX_IMPS := 7

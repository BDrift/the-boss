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

## DUEL TEST (Dec 19): a focused 1-on-1 against the hero, to test the moment-to-moment fight.
## - At most DUEL_MAX_IMPS imps at once, as short interrupts and mark-givers (no endless horde).
## - Only ONE demon command: key 1, Imp Rush (on a cooldown). Orders 2-4, Shift Gates,
##   Q / E spells and Hellfire are off.
## - Left click = REAP (fast strike, adds a mark). Right click = HEAVY BREAK (uses the marks,
##   cracks his guard). An EXECUTION needs your setup: Heavy Break on a guard-broken
##   (staggered) hero with Hero.EXECUTE_AT marks. Marks alone never execute.
## - The hero blocks (guard) and can be staggered. He ADAPTS live after 3 identical attacks
##   in a row (hero_adapt.gd): he changes his timing and spacing, he never becomes immune.
## - Debug keys: F5 reset the fight, F6 force an adaptation, F7 set up an Execution.
## Set to false to get the full horde game back.
static var duel_test_mode: bool = true
const DUEL_MAX_IMPS := 7

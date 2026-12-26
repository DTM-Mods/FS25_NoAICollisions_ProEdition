# No AI Collisions Pro Edition - Patch Notes

## 1.5.0.8

- Fixed: with two AutoDrive vehicles going to the same destination, the second one could drive through the first while it stood there loading or unloading. It now waits until the first one has moved on. (A vehicle whose AutoDrive has switched off is parked, and is still driven through.)

## 1.5.0.7

- Fixed: a helper stopped by a traffic car that vehicles already drive through (one the mod never needs to change) waited 2 seconds again every time it was stopped. It now drives on at once.
- Fixed: loading a savegame a second time in the same game session logged the warning "No helper (base game, AutoDrive, Courseplay) could be hooked", although the helpers still drive through obstructions. The warning now only shows when no helper is hooked at all.

## 1.5.0.6

- Fixed: an AutoDrive helper pulling away from a vehicle it touched switched collision with it off and on again up to three times and logged "touching ..., passing through" each time. It now passes through once and collision comes back once.
- Fixed: a helper standing just next to a tree (0.3 to 0.5 m away) switched between solid and pass-through every 1.5 seconds, with a new log line each time. It now stays pass-through until it is clear of the tree.
- Fixed: when the game can't switch off collision between two vehicles ("setPairCollision not available" in the log), a helper blocked by a game vehicle drove on after 2 seconds and pushed into it. It now waits behind it; traffic cars are still driven through.

## 1.5.0.5

- Respects AutoDrive Overdrive's per-vehicle setting "Drive through obstructions (No AI Collisions)" (Overdrive tab of the AutoDrive settings). Set to No, that vehicle waits like normal AutoDrive while AutoDrive drives it: no driving through obstructions, no passing through touching vehicles or trees. Other helpers can still drive through it when it blocks them. With the official AutoDrive (no such setting) nothing changes.

## 1.5.0.4

- Description in GIANTS' ModHub layout (category, price, upkeep or hotkeys at the top).

## 1.5.0.3

- Updated for the current game version: modDesc descVersion 116 (the game build of 2026-10-27; GIANTS TestRunner 0.9.24 accepts only 116).

## 1.5.0.2
- Meets the GIANTS ModHub checks (TestRunner): icon and modDesc brought up to date, German description added.

## 1.5.0.1

- The author now shows as **DTM Mods, PropaineX** in the mod list.

## 1.5.0.0
- AutoDrive helpers that touch another vehicle (from any side, moving or stopped) now pass through it until they are 2 m apart, instead of getting stuck. Queues of helpers waiting at the same AutoDrive point still wait in line as normal.
- Any helper (AutoDrive, Courseplay or the base game helper) that touches a tree now drives straight through it instead of stopping first.

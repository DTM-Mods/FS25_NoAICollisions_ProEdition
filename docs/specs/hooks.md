# Hooks into the helpers (HOOK)
The mod changes each helper's decision to stop for an obstacle: AutoDrive's collision detection, Courseplay's
proximity controller and the base game helper's collision trigger handler. Each one asks the mod (HELP) and drives
on while the mod says so.

## Finding the helpers
- **HOOK-001** The helpers' classes are found as globals or inside any loaded mod's environment (for example
  `FS25_AutoDrive.ADCollisionDetectionModule`); the hooks are installed at loadMap.
- **HOOK-002** Each class is hooked only once, even when a map loads again. Each hooked helper logs one line
  ("AutoDrive helpers will drive through obstructions after 2 seconds (unless ...)", "Courseplay helpers will
  drive through obstructions after 2 seconds.", "Base game helpers will drive through obstructions after 2
  seconds.").
- **HOOK-003** When no helper class is hooked at all after a loadMap (none was found, and none was hooked by an
  earlier load), a warning says "No helper (base game, AutoDrive, Courseplay) could be hooked, helpers will not
  drive through obstructions." A second load whose classes were all hooked by an earlier load hooks nothing new and
  logs no warning (they still drive through obstructions).

## AutoDrive
- **HOOK-010** AutoDrive's obstacle check (`ADCollisionDetectionModule.hasDetectedObstable`) counts as blocked when
  its sensors see something or the helper is stuck (HELP-020). While the mod drives on it returns false and clears
  `detectedObstable`; otherwise it returns the sensors' answer.
- **HOOK-011** AutoDrive's reverse check (`checkReverseCollision`) asks the mod for a helper that reverses; while
  the mod drives on it returns false, otherwise the check's answer.
- **HOOK-012** AutoDrive's `driveToPoint` (following a combine, chasing a point) with collision checks on is
  blocked when AutoDrive's own obstacle check or the front sensor sees something; standing still (HELP-020) doesn't
  count here. While the mod drives on, it runs with collision checks off and `detectedObstable` cleared; otherwise
  it runs as asked, and the obstacle check later in the same frame returns that same answer without asking again.

## Courseplay
- **HOOK-020** Courseplay's proximity controller (`getDriveData`) is blocked when it returns a speed of 0 or less
  while the maximum speed is above 0. While the mod drives on it returns the maximum speed, sets the controller's
  state to NO_OBSTACLE, resets its blocking timers (blockingVehicle, blockingObject,
  showBlockedByObjectMessageTimer) and clears the "blocked by object" info text; otherwise its answer is unchanged.

## Base game helper
- **HOOK-030** Before each update of the base game helper's collision trigger handler, the mod is asked with the
  handler's isBlocked and its moving direction (forward unless below 0). While the mod drives on, the handler's
  blocked callback reports not blocked and its distance callback reports an infinite distance. A handler without a
  vehicle is updated as usual, without asking the mod.
- **HOOK-031** The first time a handler is updated, and whenever driving on starts or ends, the blocked callback is
  called at once with the handler's current answer (blocked and not driving on), because the game only calls it
  when something changes.

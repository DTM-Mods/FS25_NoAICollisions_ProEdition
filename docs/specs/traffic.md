# AI traffic (TRAF)
Road traffic behaves as in the base game while it moves: it stops for the player, and moving cars are solid. A
traffic car that stands still near one of the player's active vehicles becomes pass-through for vehicles, and turns
solid again once it moves on and is clear of them.

## Scanning
- **TRAF-001** Every 500 ms of game time (SCAN_INTERVAL; update adds up the frame times) the mod runs one scan: it
  updates the tracked traffic cars, turns back what helpers no longer need switched off, runs the contact and tree
  checks, and then looks for traffic around every active vehicle.
- **TRAF-002** An active vehicle is one a player is in (getIsControlled), one a helper drives (the base game helper
  or Courseplay: getIsAIActive; AutoDrive: its state module is active), or an implement or trailer attached to such
  a vehicle. Parked vehicles are not scanned around.
- **TRAF-003** Around each active vehicle it checks a sphere for the TRAFFIC_VEHICLE collision group, centered on its
  first component, with a radius of 20 m (SCAN_RADIUS) plus half the larger of its length and width (5 m when its
  size is unknown). A vehicle that is deleted or whose first component is missing is skipped.
- **TRAF-004** The vehicles come from the mission's vehicle system, or from `g_currentMission.vehicles` when there
  is none.
- **TRAF-005** Shapes found that belong to a game vehicle (their node object has a root vehicle) and nodes that
  don't exist are ignored; every other shape found is tracked as a traffic car, with its position and the time it
  was last found.

## Pass-through
- **TRAF-010** A traffic car that moves at most 0.1 m (STOP_DISTANCE) between two scans counts as standing; moving
  more starts its standing time again.
- **TRAF-011** A traffic car that has stood for 2000 ms (STOP_TIME: on the fourth scan after it was first found)
  and is still found near an active vehicle gets VEHICLE taken out of its collision mask, so vehicles pass through
  it; its original mask is kept. A moving car is never changed.
- **TRAF-012** A shape whose collision mask doesn't include VEHICLE is left as it is.

## Solid again
- **TRAF-020** A pass-through car gets its original mask back when it moves again (more than 0.1 m between scans)
  or hasn't been found near an active vehicle for more than 1000 ms, but only while no game vehicle, parked ones
  included, has its first component closer to the car than its own radius (half the larger of its length and
  width, 5 m when unknown) plus 8 m (CLEAR_DISTANCE), measured flat.
- **TRAF-021** A car not found near an active vehicle for more than 1000 ms is forgotten, once its mask is back if
  it was pass-through.
- **TRAF-022** A car whose node no longer exists is forgotten without touching its mask.

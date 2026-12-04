# Stopped helpers (HELP)
A helper (the base game helper, Courseplay or AutoDrive) that its own sensors stop for 2 seconds drives on through
what is in its path, when something physical is there. This area is the decision: when it drives on, what counts as
in its path, and when an AutoDrive helper counts as stuck. What gets switched off is in PASS, other helpers in the
path in QUEUE, how each helper is asked in HOOK.

## Driving through
- **HELP-001** A helper its sensors report as blocked keeps stopping for less than 2000 ms (BLOCK_TIME); once it
  has been blocked for 2000 ms with something in its path (HELP-010) and no waiting helper (QUEUE) among it, it
  drives on, and collisions with what is in its path are switched off (PASS).
- **HELP-002** With nothing physical in its path (for example an AutoDrive route yield), a blocked helper keeps
  waiting, however long.
- **HELP-003** The 2000 ms start again when its sensors report clear (unless another check in the same frame
  reported blocked: AutoDrive can check more than once a frame), and when the helper is not checked for more than
  1000 ms (SEEN_TIMEOUT: it was switched off or doing something else).
- **HELP-004** Once it drives through, it keeps driving on while its sensors report blocked, and whatever else it
  finds in its path is passed through too, without a new wait.
- **HELP-005** Driving through, it stops when a waiting helper (QUEUE) shows up in its path; the 2000 ms then start
  again.
- **HELP-006** A helper whose path holds only things it already passes through (it partly drove into them) drives
  on at once when it is blocked again.
- **HELP-007** While its sensors report clear, the mod never changes the helper's answer.
- **HELP-008** For a deleted vehicle, or a check that comes without a vehicle, the mod never drives on: the hook
  returns the helper's own answer, and no state is kept for it.
- **HELP-009** A traffic car whose collision mask doesn't include VEHICLE (TRAF-012: vehicles already pass through
  it) counts as one the helper already passes through (HELP-006): a helper whose path holds only such cars and
  things it already passes through drives on at once when it is blocked, every time, without the 2000 ms wait.

## What is in its path
- **HELP-010** While it is blocked, at most every 250 ms (PROBE_INTERVAL), the mod checks a box for traffic cars and
  vehicles per unit (the helper and every attached implement and trailer with a component and a size): as wide as
  the unit plus 0.3 m on each side, 3 m high from the unit's root, and as long as the unit plus 15 m (PROBE_LENGTH)
  in front of it, or behind it when it reverses, turned with the unit. A unit whose size has no width or length
  counts as 3 m wide or 4 m long.
- **HELP-011** A part of a game vehicle found there puts its root vehicle in the path (never the helper itself or a
  deleted vehicle); a shape that is not part of a game vehicle (no node object, or one without a root vehicle) whose
  collision group includes TRAFFIC_VEHICLE is a traffic car in the path; anything else found is ignored. When the
  engine has no `getCollisionFilterGroup`, every shape that is not part of a game vehicle counts as a traffic car.
- **HELP-012** When world objects can be passed through (MOD-026), the same box, starting 0.5 m (WORLD_PROBE_LIFT)
  above the root so the ground doesn't count, looks for world objects: a shape that is not a trigger and not part of
  a game vehicle is a world object in the path; a game vehicle part found by it puts that vehicle in the path.
- **HELP-013** A third box around each unit, 0.3 m (CONTACT_MARGIN) out on every side and 3 m high, finds vehicles
  touching the helper (QUEUE-002).
- **HELP-014** What was found stays in the path for 1000 ms (SEEN_TIMEOUT) after it was last found.
- **HELP-015** The helper's own load (PASS-040) is never in its path or touching it, and neither is any part of a
  vehicle whose root vehicle is part of that load (an implement attached to a tractor carried on a flatbed).

## Stuck
- **HELP-020** An AutoDrive helper whose sensors see nothing, but that is driving (not holding on purpose) and has
  stood still (at most 0.5 km/h, STUCK_SPEED) for 2000 ms (STUCK_TIME, counted from its second check in a row),
  counts as blocked, so it drives through what it is pressed against (HELP-001). Holding on purpose, moving faster,
  or a gap of more than 1000 ms between checks starts that time again.

## Helper state
- **HELP-030** The mod forgets a helper once it hasn't been checked or contact-scanned for 10 s, or is deleted, but
  only when nothing is switched off for it any more.

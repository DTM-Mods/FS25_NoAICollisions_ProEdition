# Passing through (PASS)
What the mod switches off when a helper drives through something, and when it switches it back on: traffic cars,
game vehicles (pair collision and wheels) and world objects. The helper's load passes through along with it.

## Traffic cars
- **PASS-001** A traffic car in the path becomes pass-through at once (TRAF-011). One the traffic logic doesn't
  track yet is tracked as already standing (2000 ms, STOP_TIME); one it already tracks keeps its entry. Either way the
  traffic logic turns it solid again (TRAF-020).

## Game vehicles
- **PASS-010** For a game vehicle in the path, collision is switched off (pair collision) between every body of the
  helper and every body of the vehicle: the components of every unit and of the load (PASS-040) of both; never a
  node with itself, and nodes that don't exist are skipped. The vehicle stays solid for everything else.
- **PASS-011** The pair switches are counted: a pair is switched off only by the first helper that needs it, and on
  again only when the last one releases it.
- **PASS-012** A vehicle added to a jam also stops colliding with every vehicle the same helper already passes
  through; those two collide again once the helper passes through neither of them and they are clear of each other
  (as in PASS-013), or at once when one of them is deleted.
- **PASS-013** Collision with a vehicle comes back once it hasn't been in the helper's path for 1000 ms, it hasn't
  been found touching the helper for 1000 ms (CONT-006) and no unit
  of the two is within 2 m (PAIR_CLEAR_GAP) of a unit of the other: each unit is a circle of half its larger length
  or width (5 m when unknown) around the center of its bounding box, measured flat. It comes back at once when
  either of them is deleted.

## Wheels
- **PASS-020** While a helper passes through any game vehicle, its wheels and the wheels of every vehicle in the jam
  leave VEHICLE out of their collision mask (counted per wheel; the wheel is marked for a rebuild each time). A
  vehicle's wheels turn back once it is out of the jam, the helper's once it passes through no vehicle.
- **PASS-021** The mask comes from the wheel's collisionMask, else its configCollisionMask, else
  WheelPhysics.COLLISION_MASK. The flags are left out only while the game's WheelPhysics.updateBase runs, and the
  wheel's own value is put back afterward; wheels with no count run unchanged. The first changed mask is logged
  once ("Helper wheel mask ...").
- **PASS-022** The wheel hook is installed once, even when a map loads again.

## World objects
- **PASS-030** For a world object in the path, every collision shape of the helper's units and of its load (with
  all their child nodes) has DEFAULT, STATIC_OBJECT, DYNAMIC_OBJECT, TREE and BUILDING (those the game has) taken out
  of its mask, so it passes through trees, buildings, walls and objects; triggers and shapes without any of these
  flags are left alone. Its wheels leave out the same flags except DEFAULT, so they still stand on the ground.
- **PASS-031** World collision comes back once no world object has been in the path for 1000 ms, none is inside a
  box 0.3 m around each unit (from 0.5 m above its root, checked every scan while passing through), the tree check
  has found no tree for 1000 ms (CONT-012), and at least two
  of these checks went out since it started; the original masks go back on the shapes that still exist and the
  wheels turn back. It comes back at once when the helper is deleted.

## The helper's load
- **PASS-040** The helper's load is: objects strapped down with tension belts (and strapped logs that have no
  object), objects loaded by Universal Autoload, objects mounted by a dynamic mount attacher, parked vehicles
  dynamically mounted on one of its units, and parked pallets whose center stands over one of its units (inside its
  width and length, from 1 m below to 5 m above the unit's root). Every component of these counts.
- **PASS-041** The load passes through with the helper: its bodies are in the pair collision switches (PASS-010)
  and its shapes lose their world flags (PASS-030).

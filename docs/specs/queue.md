# Other helpers in the path (QUEUE)
Another helper in the path is only driven through when it can't get free on its own: it bumped into this one, faces
it or crosses its path, or is stopped by this one too. A helper waiting its turn in line with a gap, like trucks at
an unload point, is left alone, and AutoDrive helpers going to the same map pin take turns.

## Waiting helpers
- **QUEUE-001** A vehicle in the path that no helper drives is never a waiting helper.
- **QUEUE-002** A helper that touches this one (found by the contact box, HELP-013, within the last 1000 ms) is
  driven through.
- **QUEUE-003** A helper whose forward direction is more than 45 degrees (QUEUE_ANGLE_COS) off the way this one
  drives (its forward, turned around while it reverses; each vehicle's reverser counts) faces it or crosses its
  path, and is driven through.
- **QUEUE-004** A helper facing within 45 degrees of the way this one drives but in another lane is driven through.
  Same lane: the center of this helper's bounding box lies within half the wider of two widths, this helper's own
  (its root vehicle's) and that unit's (3 m each when unknown), of the center line of any unit of the other helper.
- **QUEUE-005** A helper ahead in the same lane and facing the same way is waiting its turn, so this one keeps
  waiting, unless it is stopped by this one too: it was checked within the last 1000 ms, it is blocked or driving
  through, and it found this helper in its path within the last 1000 ms. Then the two are deadlocked and this one
  drives through.
- **QUEUE-006** When the forward direction of either helper can't be read (no component, or a reverser of 0), the
  other helper counts as waiting.

## Same destination
- **QUEUE-010** Two AutoDrive helpers driving to the same map pin (the last waypoints of their routes have the same
  id) queue: the one further from the pin waits for the other, whatever their angle and even when they touch.
- **QUEUE-011** The distance to the pin is measured along the route: from the vehicle to its current waypoint and
  on through every later waypoint to the last one; without a current waypoint, straight to the last one.
- **QUEUE-012** When the two distances are within 0.5 m (SAME_DESTINATION_TIE) they count as level, and a fixed
  order of the two vehicles makes exactly one of them wait.
- **QUEUE-013** A helper already passing through a helper that is ahead of it on the way to the same pin stops and
  lets it go first.
- **QUEUE-014** A helper without an AutoDrive route (AutoDrive not active, no route module, or a last waypoint
  without id or position) has no destination and never queues by destination.

# Contact and tree check (CONT)
Besides the stopped-helper logic, two checks run on the server every scan, whether the helper moves or not: an
AutoDrive helper touching another vehicle passes through it, so it can't push a machine off its line, and any
helper driving into a tree passes through it.

## Touching vehicles (AutoDrive)
- **CONT-001** On every scan the server sends, for each AutoDrive helper (a root vehicle that AutoDrive drives,
  with pair collision available, MOD-024, and drive-through allowed, OD-001), a box around each unit, 0.3 m
  (CONTACT_MARGIN) out on every side and 3 m high, that looks for vehicles.
- **CONT-002** A vehicle found touching it (not the helper, not deleted, not its load) has collision with the
  helper switched off at the next scan, wheels included (PASS-010, PASS-020), moving or stopped, and the server logs
  "<helper> touching <other>, passing through until 2 m apart." each time.
- **CONT-003** A helper waiting behind another on the way to the same map pin (QUEUE-010) doesn't pass through it
  on contact.
- **CONT-004** A contact not found again for more than 1000 ms is dropped; collision then comes back as in
  PASS-013.
- **CONT-005** Courseplay and base game helpers get no contact check, only the tree check.

## Trees
- **CONT-010** On every scan the server sends, for each helper (base game, Courseplay or AutoDrive, drive-through
  allowed, OD-001), a box around each unit, 0.5 m (TREE_MARGIN) out on every side and starting 0.5 m above its
  root, that looks for trees (the TREE flag). It needs world pass-through (MOD-026) and the TREE flag.
- **CONT-011** A tree found (not a trigger, not part of a vehicle, not the helper's load) within the last 1000 ms
  makes a helper that isn't passing through world objects yet pass through them at the next scan, without waiting to
  be stopped (PASS-030), and logs "<helper> driving into a tree, passing through it." once, not again while it keeps
  passing through; world collision comes back as in PASS-031.

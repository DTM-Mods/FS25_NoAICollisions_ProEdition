# AutoDrive Overdrive setting (OD)
AutoDrive Overdrive (a fork of AutoDrive) has a per-vehicle setting "Drive through obstructions (No AI
Collisions)", published on the root vehicle as `vehicle.ad.allowDriveThrough`. Set to No, that AutoDrive helper
waits like normal AutoDrive.

## The setting
- **OD-001** While AutoDrive drives a vehicle whose `ad.allowDriveThrough` is false, it never drives through: its
  checks return the sensors' answer unchanged (also when it stands still, HELP-020), no probe is sent for it and no
  collision is switched off for it.
- **OD-002** Such a helper gets no contact check and no tree check (CONT), and keeps colliding with what it touches.
- **OD-003** With the official AutoDrive (no `allowDriveThrough`) or with the setting on, it drives through as
  always.
- **OD-004** It is an AutoDrive setting: while the base game helper or Courseplay drives the vehicle, it drives
  through as always.
- **OD-005** The first time the mod finds AutoDrive driving a vehicle with the setting off, it logs once
  "<vehicle>: AutoDrive's "Drive through obstructions" is off, it waits like normal AutoDrive."; it logs again only
  after the vehicle was allowed in between (the setting on, or AutoDrive not driving it). A deleted vehicle is
  forgotten.
- **OD-006** Switched off while driving through, the helper stops for obstacles again at once, and what was switched
  off comes back as usual once it is clear.
- **OD-007** Switched on while waiting, the 2000 ms wait (HELP-001) starts then.
- **OD-008** Other helpers may still drive through a helper that has the setting off.

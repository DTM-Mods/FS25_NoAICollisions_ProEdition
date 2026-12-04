# The mod package (MOD)
What `modDesc.xml` declares, how the script starts and stops with a map, what it needs from the engine, and how it
behaves in multiplayer. The mod has no settings, no keys and no texts of its own.

## modDesc.xml
- **MOD-010** The mod is "No AI Collisions Pro Edition" by "DTM Mods, PropaineX" (descVersion 116), supports
  multiplayer, has the icon `icon_NoAICollisions.dds` and a description in English and German.
- **MOD-011** It loads one script, `scripts/NoAICollisions.lua`, which registers one mod event listener,
  `NoAICollisions`, with loadMap, deleteMap and update.
- **MOD-012** There are no settings, no key bindings and no l10n texts; the description says "Hotkeys: none".
- **MOD-013** The 2 seconds the description and the README name are the helper's wait before it drives through
  (BLOCK_TIME, 2000 ms, HELP-001) and an AutoDrive helper's stuck time (STUCK_TIME, 2000 ms, HELP-020); the 2 m in
  the patch notes is PAIR_CLEAR_GAP (2 m, PASS-013).

## Loading
- **MOD-020** When the game has no `CollisionFlag` table, or it lacks TRAFFIC_VEHICLE or VEHICLE, loadMap logs the
  error "[FS25_NoAICollisions_ProEdition] Required collision flags not found, mod disabled." and the mod does
  nothing: update makes no checks, and no helper is ever driven through.
- **MOD-021** A successful load logs "[FS25_NoAICollisions_ProEdition] Loaded - stopped AI traffic will become
  pass-through."
- **MOD-022** update does nothing before loadMap, after deleteMap, or while there is no `g_currentMission`.
- **MOD-023** deleteMap forgets every tracked traffic car, every switched-off collision, every helper and which
  helpers had the drive-through setting off, without restoring anything (the map is going away).
- ~~**MOD-024**~~ Retired in 1.5.0.6, replaced by MOD-028 (a helper drove on into a game vehicle it couldn't pass
  through).
- **MOD-025** Without `WheelPhysics.updateBase` or `bit32`, loadMap warns "WheelPhysics not available, helper wheels
  may still catch on vehicles they drive through." and wheels are never changed.
- **MOD-026** Without any of the world collision flags (DEFAULT, STATIC_OBJECT, DYNAMIC_OBJECT, TREE, BUILDING), or
  without the engine's `getHasClassId`, `ClassIds` or `getHasTrigger`, helpers never pass through world objects
  or trees.
- **MOD-027** The log lines name a vehicle by its full name (`getFullName`), or by its config file name when it has
  none.
- **MOD-028** Without the engine's `setPairCollision`, loadMap warns "setPairCollision not available, helpers will
  only drive through traffic cars." and collision with game vehicles is never switched off (no contact check
  either); traffic cars in a helper's path still become pass-through. A game vehicle in a blocked helper's path
  counts like a waiting helper (HELP-001, HELP-005): the helper keeps waiting behind it, however long, and one that
  is driving through stops when a game vehicle shows up in its path.

## Multiplayer
- **MOD-030** The mod sends no network events: every peer (server and clients) runs the traffic logic (TRAF) on
  its own copy of the traffic, with or without `g_server`.
- **MOD-031** The contact check and the tree check (CONT) only run on the server (`g_server` set); a client sends
  neither.
- **MOD-032** In a multiplayer game, a helper on the server drives through an obstruction and every client sees it
  pass the same way, and stopped traffic is pass-through for every player. [manual]

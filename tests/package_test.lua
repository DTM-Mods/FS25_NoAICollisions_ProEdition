-- The mod package: docs/specs/package.md (MOD). The modDesc.xml checks are in run_tests.py.
-- Every test runs in a fresh Lua runtime.

local tests = {}

-- An AutoDrive helper stopped by a parked machine (in its path and touching it) and a traffic car;
-- runs 3 s and returns them
local function blockedScene()
    local helper = makeADHelper("Helper", 0, 0)
    local parked = makeVehicle("Parked", 0, 10)
    local car = makeTraffic(2, 12)
    world.hits.onProbeHit = { nodeOf(parked), car }
    world.hits.onContactHit = { nodeOf(parked) }
    return helper, parked, car
end

function tests.one_listener()
    check(#modEventListeners == 1 and modEventListeners[1] == NoAICollisions, "MOD-011 one mod event listener: NoAICollisions")
    check(type(NoAICollisions.loadMap) == "function" and type(NoAICollisions.deleteMap) == "function"
        and type(NoAICollisions.update) == "function", "MOD-011 with loadMap, deleteMap and update")
    check(NoAICollisions.MOD_NAME == "FS25_NoAICollisions_ProEdition", "MOD-011 named after the mod")
end

local function disabledWithout(flagName)
    local helper, parked = blockedScene()
    makeVehicle("Driven", 50, 0).controlled = true
    CollisionFlag[flagName] = nil
    setup()
    check(logsMatching("error: [FS25_NoAICollisions_ProEdition] Required collision flags not found, mod disabled.") == 1,
        "MOD-020 an error without " .. flagName)
    check(logsMatching("Loaded") == 0, "MOD-020 not loaded")
    local last = runAD(3000, { helper })
    check(last[helper] == true and #world.overlaps == 0 and #world.pairCalls == 0,
        "MOD-020 without " .. flagName .. ": no checks, the helper is never driven through")
    check(parked ~= nil, "test setup")
end

function tests.disabled_without_traffic_flag()
    disabledWithout("TRAFFIC_VEHICLE")
end

function tests.disabled_without_vehicle_flag()
    disabledWithout("VEHICLE")
end

function tests.disabled_without_collision_flags()
    local helper = makeADHelper("Helper", 0, 0)
    CollisionFlag = nil
    NoAICollisions:loadMap("")
    check(logsMatching("Required collision flags not found, mod disabled.") == 1, "MOD-020 an error without CollisionFlag")
    check(runAD(3000, { helper })[helper] == true and #world.overlaps == 0, "MOD-020 and the mod does nothing")
end

function tests.loaded_log()
    setup()
    check(logsMatching("info: [FS25_NoAICollisions_ProEdition] Loaded - stopped AI traffic will become pass-through.") == 1,
        "MOD-021 a successful load is logged")
end

function tests.update_before_load_and_after_delete()
    makeVehicle("Driven", 0, 0).controlled = true
    advance(1000)
    check(#world.overlaps == 0, "MOD-022 update does nothing before loadMap")
    setup()
    advance(1000)
    check(#world.overlaps > 0, "test setup: scans after loadMap")
    NoAICollisions:deleteMap()
    local before = #world.overlaps
    advance(1000)
    check(#world.overlaps == before, "MOD-022 update does nothing after deleteMap")
end

function tests.update_without_mission()
    makeVehicle("Driven", 0, 0).controlled = true
    setup()
    local mission = g_currentMission
    g_currentMission = nil
    advance(1000)
    check(#world.overlaps == 0, "MOD-022 update does nothing without g_currentMission")
    g_currentMission = mission
    advance(1000)
    check(#world.overlaps > 0, "MOD-022 and scans again once there is one")
end

function tests.delete_map_forgets_everything()
    setup()
    local tractor = makeVehicle("Driven", 0, -30)
    tractor.controlled = true
    local helper, parked, car = blockedScene()
    world.hits.onTrafficOverlap = { car }
    runAD(3000, { helper })
    NoAICollisions:checkDriveThroughAllowed(makeADHelper("Off", 90, 0, false))
    check(next(NoAICollisions.tracked) and next(NoAICollisions.ghosted) and next(NoAICollisions.pairGhosts)
        and next(NoAICollisions.aiStates) and next(NoAICollisions.driveThroughOff), "test setup: something to forget")
    local masks = {}
    for node, mask in pairs(world.masks) do
        masks[node] = mask
    end
    local pairCallsBefore = #world.pairCalls
    NoAICollisions:deleteMap()
    check(next(NoAICollisions.tracked) == nil and next(NoAICollisions.ghosted) == nil and next(NoAICollisions.pairGhosts) == nil
        and next(NoAICollisions.aiStates) == nil and next(NoAICollisions.driveThroughOff) == nil,
        "MOD-023 deleteMap forgets everything")
    local same = true
    for node, mask in pairs(masks) do
        same = same and world.masks[node] == mask
    end
    check(same and #world.pairCalls == pairCallsBefore, "MOD-023 nothing is restored")
    check(parked ~= nil, "test setup")
end

function tests.without_pair_collision()
    setPairCollision = nil
    setup()
    check(logsMatching("warning: [FS25_NoAICollisions_ProEdition] setPairCollision not available, helpers will only drive through traffic cars.") == 1,
        "MOD-028 a warning without setPairCollision")
    local helper, parked, car = blockedScene()
    local original = world.masks[car]
    runAD(3000, { helper })
    check(next(stateOf(helper).ghostedVehicles) == nil and next(NoAICollisions.pairGhosts) == nil,
        "MOD-028 collision with game vehicles is never switched off")
    check(world.masks[car] == original, "MOD-028 waiting behind the game vehicle: the traffic car next to it stays solid")
    world.hits.onProbeHit = { car }                   -- the game vehicle is gone, only the traffic car is left
    runAD(2500, { helper })
    check(world.masks[car] == original - CollisionFlag.VEHICLE, "MOD-028 traffic cars in the path still become pass-through")
    world.detected = false
    helper.speed = 10
    local before = #overlapsWith("onContactHit")
    advance(2000)
    check(#overlapsWith("onContactHit") == before, "MOD-028 no contact check")
    check(parked ~= nil, "test setup")
end

function tests.without_pair_collision_waits_behind_vehicles()
    setPairCollision = nil
    setup()
    local helper = makeADHelper("Helper", 0, 0)
    local parked = makeVehicle("Parked", 0, 10)
    world.hits.onProbeHit = { nodeOf(parked) }
    check(runAD(1950, { helper })[helper] == true, "MOD-028 waits as usual while blocked for less than 2000 ms")
    check(runAD(5000, { helper })[helper] == true, "MOD-028 keeps waiting behind a game vehicle, however long")
    check(not stateOf(helper).isPushing, "MOD-028 never starts driving through")
    check(next(NoAICollisions.pairGhosts) == nil and next(stateOf(helper).ghostedVehicles) == nil
        and world.masks[nodeOf(parked)] == CollisionFlag.VEHICLE + CollisionFlag.DEFAULT + CollisionFlag.TREE,
        "MOD-028 the vehicle stays solid")
end

function tests.without_pair_collision_stops_for_vehicle_while_driving_through()
    setPairCollision = nil
    setup()
    local helper = makeADHelper("Helper", 0, 0)
    local car = makeTraffic(0, 10)
    world.hits.onProbeHit = { car }
    check(runAD(2100, { helper })[helper] == false, "MOD-028 drives through a traffic car in its path")
    local parked = makeVehicle("Parked", 0, 14)
    world.hits.onProbeHit = { car, nodeOf(parked) }
    check(runAD(300, { helper })[helper] == true, "MOD-028 stops when a game vehicle shows up in its path")
    check(runAD(5000, { helper })[helper] == true, "MOD-028 and keeps waiting behind it")
    check(next(NoAICollisions.pairGhosts) == nil, "MOD-028 the vehicle stays solid")
end

function tests.log_names()
    setup()
    local truck = makeADHelper("Truck", 0, 0, false)
    truck.getFullName = nil
    truck.configFileName = "data/vehicles/truck.xml"
    NoAICollisions:checkDriveThroughAllowed(truck)
    check(logsMatching("] data/vehicles/truck.xml: AutoDrive's \"Drive through obstructions\" is off") == 1,
        "MOD-027 without a full name: the config file name")
    local named = makeADHelper("Named", 50, 0, false)
    named.configFileName = "data/vehicles/named.xml"
    NoAICollisions:checkDriveThroughAllowed(named)
    check(logsMatching("] Named: AutoDrive's") == 1 and logsMatching("named.xml") == 0, "MOD-027 the full name first")
end

function tests.without_wheel_physics()
    WheelPhysics = nil
    setup()
    check(logsMatching("warning: [FS25_NoAICollisions_ProEdition] WheelPhysics not available, helper wheels may still catch on vehicles they drive through.") == 1,
        "MOD-025 a warning without WheelPhysics")
    local helper, parked = blockedScene()
    local wheel = addWheel(helper, 255)
    runAD(3000, { helper })
    check(pairOff(nodeOf(helper), nodeOf(parked)), "test setup: driving through")
    check(wheel.noAICollisionsVehicleCount == nil and wheel.isPositionDirty == nil, "MOD-025 wheels are never changed")
end

function tests.without_bit32()
    bit32 = nil
    local updateBase = WheelPhysics.updateBase
    setup()
    check(logsMatching("WheelPhysics not available") == 1, "MOD-025 a warning without bit32")
    check(WheelPhysics.updateBase == updateBase, "MOD-025 the wheels' update is left alone")
end

local function noWorldPassThrough()
    local helper = makeADHelper("Helper", 0, 0)
    local wall = makeWorldObject(0, 9)
    world.hits.onWorldHit = { wall }
    world.hits.onTreeContact = { wall }
    world.hits.onProbeHit = {}
    setup()
    runAD(3000, { helper })
    check(#overlapsWith("onWorldHit") == 0 and #overlapsWith("onTreeContact") == 0, "MOD-026 no world or tree checks")
    check(world.masks[nodeOf(helper)] == CollisionFlag.VEHICLE + CollisionFlag.DEFAULT + CollisionFlag.TREE,
        "MOD-026 never passes through world objects or trees")
end

function tests.world_needs_get_has_trigger()
    getHasTrigger = nil
    noWorldPassThrough()
end

function tests.world_needs_get_has_class_id()
    getHasClassId = nil
    noWorldPassThrough()
end

function tests.world_needs_class_ids()
    ClassIds = nil
    noWorldPassThrough()
end

function tests.world_needs_world_flags()
    local helper = makeADHelper("Helper", 0, 0)
    CollisionFlag = { VEHICLE = 32, TRAFFIC_VEHICLE = 64 }
    world.hits.onWorldHit = { makeWorldObject(0, 9) }
    setup()
    runAD(3000, { helper })
    check(#overlapsWith("onWorldHit") == 0 and #overlapsWith("onTreeContact") == 0 and stateOf(helper).ghostedWorld == nil,
        "MOD-026 without any world flag: never passes through world objects or trees")
end

function tests.no_network_events()
    local sent = 0
    local function count() sent = sent + 1 end
    g_server = { broadcastEvent = count }
    g_client = { getServerConnection = function() return { sendEvent = count } end }
    InitEventClass = count
    setup()
    local helper, parked = blockedScene()
    runAD(3000, { helper })
    check(sent == 0, "MOD-030 no network events, no event classes")
    check(parked ~= nil, "test setup")
end

function tests.traffic_runs_on_clients_too()
    g_server = nil
    setup()
    makeVehicle("Driven", 0, 0).controlled = true
    local car = makeTraffic(0, 20)
    local original = world.masks[car]
    world.hits.onTrafficOverlap = { car }
    advance(2600)
    check(world.masks[car] == original - CollisionFlag.VEHICLE, "MOD-030 without g_server the traffic logic runs the same")
end

function tests.contact_and_tree_checks_on_the_server_only()
    g_server = nil
    setup()
    local helper = makeADHelper("Helper", 0, 0)
    helper.speed = 10
    world.detected = false
    local harvester = makeVehicle("Harvester", 3, 0)
    world.hits.onContactHit = { nodeOf(harvester) }
    world.hits.onTreeContact = { makeWorldObject(0, 4.4) }
    advance(3000)
    check(#overlapsWith("onContactHit") == 0 and #overlapsWith("onTreeContact") == 0 and #world.pairCalls == 0,
        "MOD-031 a client sends no contact or tree checks")
    g_server = {}
    advance(1000)
    check(#overlapsWith("onContactHit") > 0 and #overlapsWith("onTreeContact") > 0, "MOD-031 the server does")
end

return tests

-- AI traffic: docs/specs/traffic.md (TRAF). Every test runs in a fresh Lua runtime.

local VEHICLE = CollisionFlag.VEHICLE
local ORIGINAL = CollisionFlag.VEHICLE + CollisionFlag.DEFAULT + CollisionFlag.TRAFFIC_VEHICLE

-- One scan: 500 ms of game time in one update
local function scan(n)
    for _ = 1, n or 1 do
        g_time = g_time + 500
        g_updateLoopIndex = g_updateLoopIndex + 1
        NoAICollisions:update(500)
    end
end

local function spheres()
    return overlapsWith("onTrafficOverlap", NoAICollisions)
end

-- A player in a tractor at the origin, and a traffic car 20 m ahead that every traffic check finds
local function drivingPastTraffic()
    setup()
    local tractor = makeVehicle("Tractor", 0, 0)
    tractor.controlled = true
    local car = makeTraffic(0, 20)
    world.hits.onTrafficOverlap = { car }
    return tractor, car
end

local tests = {}

function tests.scans_every_500_ms()
    setup()
    makeVehicle("Tractor", 0, 0).controlled = true
    local order = {}
    for _, name in ipairs({ "updateTrackedShapes", "updateHelpers", "updateContacts" }) do
        local original = NoAICollisions[name]
        NoAICollisions[name] = function(...)
            table.insert(order, name)
            return original(...)
        end
    end
    local spheresAtScan = {}
    local originalSphere = overlapSphere
    overlapSphere = function(...)
        table.insert(order, "traffic")
        return originalSphere(...)
    end
    for _ = 1, 25 do
        g_time = g_time + 100
        NoAICollisions:update(100)
        table.insert(spheresAtScan, #spheres())
    end
    -- frames of 100 ms: scans on the 1st, 6th, 11th, 16th and 21st update
    check(spheresAtScan[1] == 1 and spheresAtScan[5] == 1 and spheresAtScan[6] == 2 and spheresAtScan[11] == 3
        and spheresAtScan[25] == 5, "TRAF-001 one scan every 500 ms of game time")
    check(order[1] == "updateTrackedShapes" and order[2] == "updateHelpers" and order[3] == "updateContacts"
        and order[4] == "traffic", "TRAF-001 a scan updates the tracked cars, the helpers, the contacts, then looks for traffic")
end

function tests.active_vehicles_only()
    setup()
    local driven = makeVehicle("Driven", 0, 0)
    driven.controlled = true
    local trailer = attachUnit(driven, "Trailer", 0, -10)
    local ai = makeVehicle("AI", 100, 0)
    ai.aiActive = true
    local ad = makeADHelper("AD", 200, 0)
    local adOff = makeADHelper("AD off", 250, 0)
    adOff.adActive = false
    makeVehicle("Parked", 300, 0)
    scan()
    local centers = {}
    for _, o in ipairs(spheres()) do
        centers[o.x .. "," .. o.z] = true
    end
    check(centers["0,0"] and centers["0,-10"], "TRAF-002 a vehicle a player is in, and its trailer, are scanned around")
    check(centers["100,0"], "TRAF-002 a vehicle the base game helper or Courseplay drives is scanned around")
    check(centers["200,0"], "TRAF-002 a vehicle AutoDrive drives is scanned around")
    check(not centers["250,0"] and not centers["300,0"], "TRAF-002 parked vehicles are not scanned around")
    check(#spheres() == 4, "TRAF-002 four active vehicles, four checks")
    check(trailer.rootVehicle == driven, "test setup: the trailer is attached")
end

function tests.sphere_size_and_center()
    setup()
    local tractor = makeVehicle("Tractor", 5, 7)
    tractor.controlled = true
    world.positions[nodeOf(tractor)] = { 5, 2, 7 }
    tractor.size = { width = 3, length = 12 }
    local unknown = makeVehicle("No size", 50, 0)
    unknown.controlled = true
    unknown.size = nil
    local deleted = makeVehicle("Deleted", 80, 0)
    deleted.controlled = true
    deleted.isDeleted = true
    local noComponents = makeVehicle("No components", 90, 0)
    noComponents.controlled = true
    noComponents.components = {}
    local gone = makeVehicle("Node gone", 95, 0)
    gone.controlled = true
    world.positions[nodeOf(gone)] = nil
    scan()
    local list = spheres()
    check(#list == 2, "TRAF-003 deleted vehicles and vehicles without a component are skipped")
    check(list[1].x == 5 and list[1].y == 2 and list[1].z == 7, "TRAF-003 centered on the first component")
    check(list[1].radius == 26, "TRAF-003 radius 20 m plus half the larger of length (12) and width")
    check(list[2].radius == 25, "TRAF-003 radius 20 m plus 5 m when the size is unknown")
    check(list[1].mask == CollisionFlag.TRAFFIC_VEHICLE, "TRAF-003 looks for the TRAFFIC_VEHICLE group")
end

function tests.vehicle_list_fallback()
    setup()
    local tractor = makeVehicle("Tractor", 0, 0)
    tractor.controlled = true
    g_currentMission.vehicleSystem = nil
    scan()
    check(#spheres() == 0, "TRAF-004 no vehicle list: nothing scanned, no error")
    g_currentMission.vehicles = { tractor }
    scan()
    check(#spheres() == 1, "TRAF-004 g_currentMission.vehicles is used without a vehicle system")
end

function tests.vehicle_list_from_vehicle_system()
    setup()
    local tractor = makeVehicle("Tractor", 0, 0)
    tractor.controlled = true
    g_currentMission.vehicles = {}
    scan()
    check(#spheres() == 1, "TRAF-004 the vehicle system's list comes first")
end

function tests.only_traffic_shapes_are_tracked()
    setup()
    makeVehicle("Tractor", 0, 0).controlled = true
    local parked = makeVehicle("Parked", 0, 20)
    local car = makeTraffic(4, 30)
    world.hits.onTrafficOverlap = { nodeOf(parked), 4242, 0, car }
    scan()
    check(NoAICollisions.tracked[nodeOf(parked)] == nil, "TRAF-005 a game vehicle's shape is ignored")
    check(NoAICollisions.tracked[4242] == nil and NoAICollisions.tracked[0] == nil, "TRAF-005 missing nodes are ignored")
    local entry = NoAICollisions.tracked[car]
    check(entry ~= nil and entry.x == 4 and entry.z == 30 and entry.lastSeen == g_time,
        "TRAF-005 a traffic shape is tracked with its position and the time it was found")
end

function tests.standing_car_becomes_pass_through()
    local _, car = drivingPastTraffic()
    scan()          -- found
    scan(3)         -- standing 1500 ms
    check(world.masks[car] == ORIGINAL, "TRAF-011 still solid after 1500 ms")
    scan()          -- standing 2000 ms
    check(world.masks[car] == ORIGINAL - VEHICLE, "TRAF-011 pass-through for vehicles after 2000 ms")
    check(NoAICollisions.ghosted[car] == ORIGINAL, "TRAF-011 the original mask is kept")
end

function tests.standing_allows_a_little_movement()
    local _, car = drivingPastTraffic()
    world.positions[car] = { 20, 0, 0 }
    scan()
    for i = 1, 4 do
        world.positions[car] = { 20, 0, (i % 2 == 1) and 0.1 or 0 }   -- exactly 0.1 m every scan
        scan()
    end
    check(world.masks[car] == ORIGINAL - VEHICLE, "TRAF-010 moving 0.1 m per scan still counts as standing")
end

function tests.moving_car_stays_solid()
    local _, car = drivingPastTraffic()
    scan()
    for _ = 1, 20 do
        local p = world.positions[car]
        world.positions[car] = { p[1], p[2], p[3] + 0.11 }
        scan()
    end
    check(world.masks[car] == ORIGINAL and NoAICollisions.ghosted[car] == nil,
        "TRAF-010 TRAF-011 a car moving more than 0.1 m per scan is never changed")
end

function tests.moving_restarts_the_standing_time()
    local _, car = drivingPastTraffic()
    scan()
    scan(3)                                   -- 1500 ms standing
    world.positions[car] = { 0, 0, 21 }       -- moves 1 m
    scan()
    scan(3)                                   -- 1500 ms standing again
    check(world.masks[car] == ORIGINAL, "TRAF-010 moving starts the standing time again")
    scan()
    check(world.masks[car] == ORIGINAL - VEHICLE, "TRAF-010 then 2000 ms standing makes it pass-through")
end

function tests.not_nearby_never_becomes_pass_through()
    local _, car = drivingPastTraffic()
    scan()
    world.hits.onTrafficOverlap = {}
    scan(4)
    check(world.masks[car] == ORIGINAL, "TRAF-011 a car no longer found near an active vehicle stays solid")
end

function tests.mask_without_vehicle_is_left_alone()
    local _, car = drivingPastTraffic()
    world.masks[car] = CollisionFlag.DEFAULT
    scan(6)
    check(world.masks[car] == CollisionFlag.DEFAULT and NoAICollisions.ghosted[car] == nil,
        "TRAF-012 a mask without VEHICLE is left as it is")
end

function tests.solid_again_when_it_drives_off()
    local _, car = drivingPastTraffic()
    scan(5)
    check(world.masks[car] == ORIGINAL - VEHICLE, "test setup: pass-through")
    world.positions[car] = { 0, 0, 25 }
    scan()
    check(world.masks[car] == ORIGINAL and NoAICollisions.ghosted[car] == nil,
        "TRAF-020 moving again and clear of every vehicle: the original mask is back")
    check(NoAICollisions.tracked[car] ~= nil, "TRAF-021 still found nearby: still tracked")
end

function tests.stays_pass_through_while_inside_a_vehicle()
    local _, car = drivingPastTraffic()
    -- a parked trailer (8 m long: radius 4 m) 10 m from the car, high above it: measured flat, so it counts
    local parked = makeVehicle("Parked trailer", 0, 30)
    world.positions[nodeOf(parked)] = { 0, 50, 30 }
    scan(5)
    world.positions[car] = { 0, 0, 18.1 }     -- moves; now 11.9 m from the trailer: within 4 + 8 m
    scan()
    check(world.masks[car] == ORIGINAL - VEHICLE, "TRAF-020 a parked vehicle within its radius + 8 m keeps it pass-through")
    world.positions[car] = { 0, 0, 17.9 }     -- 12.1 m from the trailer
    scan()
    check(world.masks[car] == ORIGINAL, "TRAF-020 solid again once 12 m (radius + 8 m) away")
end

function tests.clear_distance_with_unknown_size()
    local _, car = drivingPastTraffic()
    local parked = makeVehicle("Parked", 0, 32.9)
    parked.size = nil                          -- radius 5 m
    scan(5)
    world.positions[car] = { 0, 0, 20.2 }      -- 12.7 m away: within 5 + 8 m
    scan()
    check(world.masks[car] == ORIGINAL - VEHICLE, "TRAF-020 a vehicle of unknown size counts with a radius of 5 m")
    world.positions[car] = { 0, 0, 19.8 }      -- 13.1 m away
    scan()
    check(world.masks[car] == ORIGINAL, "TRAF-020 solid again 13 m from a vehicle of unknown size")
end

function tests.solid_again_and_forgotten_when_no_longer_found()
    local _, car = drivingPastTraffic()
    scan(5)
    world.hits.onTrafficOverlap = {}
    scan(2)                                    -- last found 1000 ms ago
    check(world.masks[car] == ORIGINAL - VEHICLE, "TRAF-020 found 1000 ms ago: still pass-through")
    scan()                                     -- 1500 ms
    check(world.masks[car] == ORIGINAL, "TRAF-020 not found for more than 1000 ms: solid again")
    check(NoAICollisions.tracked[car] == nil, "TRAF-021 and forgotten")
end

function tests.not_found_but_inside_a_vehicle_stays()
    local tractor, car = drivingPastTraffic()
    world.positions[car] = { 0, 0, 5 }        -- inside the tractor's 12 m
    scan(5)
    world.hits.onTrafficOverlap = {}
    scan(4)
    check(world.masks[car] == ORIGINAL - VEHICLE and NoAICollisions.tracked[car] ~= nil,
        "TRAF-020 TRAF-021 not found, but still within a vehicle: stays pass-through and tracked")
    check(tractor ~= nil, "test setup")
end

function tests.forgotten_when_not_found()
    local _, car = drivingPastTraffic()
    scan(2)
    world.hits.onTrafficOverlap = {}
    scan(2)
    check(NoAICollisions.tracked[car] ~= nil, "TRAF-021 found 1000 ms ago: still tracked")
    scan()
    check(NoAICollisions.tracked[car] == nil, "TRAF-021 not found for more than 1000 ms: forgotten")
end

function tests.deleted_node_is_forgotten()
    local _, car = drivingPastTraffic()
    scan(5)
    local sets = 0
    local original = setCollisionFilterMask
    setCollisionFilterMask = function(...)
        sets = sets + 1
        return original(...)
    end
    world.positions[car] = nil
    world.hits.onTrafficOverlap = {}
    scan()
    check(NoAICollisions.tracked[car] == nil and NoAICollisions.ghosted[car] == nil,
        "TRAF-022 a car whose node is gone is forgotten")
    check(sets == 0, "TRAF-022 without touching its mask")
end

return tests

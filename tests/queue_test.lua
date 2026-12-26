-- Other helpers in the path: docs/specs/queue.md (QUEUE). Every test runs in a fresh Lua runtime.

-- A Courseplay helper (no contact check of its own, so only the queue rules decide)
local function makeCP(name, x, z)
    local vehicle = makeVehicle(name, x, z)
    vehicle.aiActive = true
    vehicle.controller = { vehicle = vehicle }
    return vehicle
end

-- Every frame each Courseplay helper asks its proximity controller; returns the speed each got on the last frame
local function runCP(ms, helpers, perFrame)
    local last = {}
    advance(ms, function()
        if perFrame ~= nil then
            perFrame()
        end
        for _, helper in ipairs(helpers) do
            local _, _, _, speed = ProximityController.getDriveData(helper.controller, 10, helper.forwards ~= false)
            last[helper] = speed
        end
    end)
    return last
end

-- Only answers for boxes sent for `vehicle`'s state
local function hitsFor(map)
    return function(call)
        for vehicle, nodes in pairs(map) do
            if call.target == stateOf(vehicle) then
                return nodes
            end
        end
        return {}
    end
end

-- Helper A at the origin facing +z, stopped by `other` 10 m ahead; returns whether A drove through after 3 s
local function drivesThrough(a, other, perFrame)
    world.hits.onProbeHit = hitsFor({ [a] = { nodeOf(other) } })
    local speed = runCP(3000, { a }, perFrame)[a]
    return speed == 10 and pairOff(nodeOf(a), nodeOf(other))
end

local tests = {}

function tests.queue_ahead_is_left_alone()
    setup()
    local a = makeCP("A", 0, 0)
    local b = makeCP("B", 0, 10)
    check(not drivesThrough(a, b), "QUEUE-005 a helper ahead in the same lane, facing the same way, is waiting: A waits")
    check(runCP(10000, { a })[a] == 0, "QUEUE-005 and keeps waiting")
end

function tests.parked_vehicle_is_no_queue()
    setup()
    local a = makeCP("A", 0, 0)
    local b = makeVehicle("Parked", 0, 10)
    check(drivesThrough(a, b), "QUEUE-001 a vehicle no helper drives is driven through")
end

function tests.touching_helper_is_driven_through()
    setup()
    local a = makeCP("A", 0, 0)
    local b = makeCP("B", 0, 8.2)
    world.hits.onContactHit = hitsFor({ [a] = { nodeOf(b) } })
    check(drivesThrough(a, b), "QUEUE-002 a helper touching this one is driven through")
end

function tests.facing_or_crossing_is_driven_through()
    setup()
    local a = makeCP("A", 0, 0)
    -- 10 m ahead along its own center line, so only the angle differs
    local b = makeCP("B", 10 * math.sin(math.rad(46)), 10 * math.cos(math.rad(46)))
    world.yaw[nodeOf(b)] = math.rad(46)
    check(drivesThrough(a, b), "QUEUE-003 more than 45 degrees off: crossing, driven through")
end

function tests.within_45_degrees_is_a_queue()
    setup()
    local a = makeCP("A", 0, 0)
    -- 10 m ahead along its own center line, so only the angle differs
    local b = makeCP("B", 10 * math.sin(math.rad(44)), 10 * math.cos(math.rad(44)))
    world.yaw[nodeOf(b)] = math.rad(44)
    check(not drivesThrough(a, b), "QUEUE-003 within 45 degrees and in the lane: a queue, A waits")
end

function tests.facing_each_other_by_reverser()
    setup()
    local a = makeCP("A", 0, 0)
    local b = makeCP("B", 0, 10)
    b.getReverserDirection = function() return -1 end
    check(drivesThrough(a, b), "QUEUE-003 the other's reverser turns it around: facing A, driven through")
end

function tests.own_reverser_counts()
    setup()
    local a = makeCP("A", 0, 0)
    a.getReverserDirection = function() return -1 end
    local b = makeCP("B", 0, 10)
    check(drivesThrough(a, b), "QUEUE-003 this helper's reverser turns its driving direction around")
end

function tests.reversing_into_a_helper()
    setup()
    local a = makeCP("A", 0, 0)
    a.forwards = false
    local b = makeCP("B", 0, -10)
    check(drivesThrough(a, b), "QUEUE-003 reversing: its driving direction is turned around, so B faces it")
end

function tests.next_lane_is_driven_through()
    setup()
    local a = makeCP("A", 0, 0)
    local b = makeCP("B", 1.6, 10)
    check(drivesThrough(a, b), "QUEUE-004 1.6 m to the side with two 3 m wide helpers: the next lane, driven through")
end

function tests.same_lane_within_half_the_width()
    setup()
    local a = makeCP("A", 0, 0)
    local b = makeCP("B", 1.4, 10)
    check(not drivesThrough(a, b), "QUEUE-004 1.4 m to the side: the same lane, A waits")
end

function tests.lane_uses_the_wider_width()
    setup()
    local a = makeCP("A", 0, 0)
    a.size = { width = 5, length = 8 }
    local b = makeCP("B", 2.4, 10)
    check(not drivesThrough(a, b), "QUEUE-004 the wider of the two widths counts: 2.4 m within 2.5 m")
end

function tests.lane_unknown_width_is_3_m()
    setup()
    local a = makeCP("A", 0, 0)
    local b = makeCP("B", 1.6, 10)
    b.size = { length = 8 }
    a.size = { length = 8 }
    check(drivesThrough(a, b), "QUEUE-004 unknown widths count as 3 m")
end

function tests.own_unknown_width_is_3_m()
    setup()
    local a = makeCP("A", 0, 0)
    a.size = { length = 8 }
    local b = makeCP("B", 1.4, 10)
    b.size = { width = 2, length = 8 }
    check(not drivesThrough(a, b), "QUEUE-004 this helper's unknown width counts as 3 m: 1.4 m to the side is its lane")
end

function tests.lane_uses_the_bounding_box_centers()
    setup()
    local a = makeCP("A", 0, 0)
    a.size = { width = 3, length = 8, widthOffset = 1 }
    local b = makeCP("B", 1.6, 10)
    check(not drivesThrough(a, b), "QUEUE-004 this helper's center is its bounding box center")
    setup()
    local c = makeCP("C", 0, 30)
    local d = makeCP("D", 1.6, 40)
    d.size = { width = 3, length = 8, widthOffset = -1 }
    check(not drivesThrough(c, d), "QUEUE-004 the other's center line goes through its bounding box center")
end

function tests.lane_of_any_unit()
    setup()
    local a = makeCP("A", 0, 0)
    local b = makeCP("B", 4, 10)
    attachUnit(b, "B's trailer", 0, 18)
    check(not drivesThrough(a, b), "QUEUE-004 a unit of the other helper in this helper's lane makes it the same lane")
end

function tests.deadlock_is_driven_through()
    setup()
    local a = makeCP("A", 0, 0)
    local b = makeCP("B", 0, 10)
    world.hits.onProbeHit = hitsFor({ [a] = { nodeOf(b) }, [b] = { nodeOf(a) } })
    local last = runCP(3000, { a, b })
    check(last[a] == 10 and pairOff(nodeOf(a), nodeOf(b)),
        "QUEUE-005 the helper ahead is blocked and finds A in its path: deadlocked, A drives through")
end

function tests.blocked_by_something_else_is_waiting()
    setup()
    local a = makeCP("A", 0, 0)
    local b = makeCP("B", 0, 10)
    local wall = makeWorldObject(0, 20)
    world.hits.onProbeHit = hitsFor({ [a] = { nodeOf(b) }, [b] = {} })
    local last = runCP(3000, { a, b })
    check(last[a] == 0, "QUEUE-005 the helper ahead is blocked but doesn't find A in its path: A waits")
    check(wall ~= nil, "test setup")
end

function tests.not_blocked_ahead_is_waiting()
    setup()
    local a = makeCP("A", 0, 0)
    local b = makeCP("B", 0, 10)
    b.controller.detected = false
    world.hits.onProbeHit = hitsFor({ [a] = { nodeOf(b) }, [b] = { nodeOf(a) } })
    local last = runCP(3000, { a, b })
    check(last[a] == 0, "QUEUE-005 the helper ahead is not blocked: A waits")
end

function tests.driving_through_ahead_counts_as_stopped()
    setup()
    local a = makeCP("A", 0, 0)
    local b = makeCP("B", 0, 10)
    world.hits.onProbeHit = hitsFor({ [a] = { nodeOf(b) } })
    -- B is driving through something (not blocked any more) and found A in its path
    local last = runCP(3000, { a }, function()
        local state = NoAICollisions:getAIState(b)
        state.lastCall, state.isPushing, state.blockedSince = g_time, true, nil
        state.vehicles[a] = g_time
    end)
    check(last[a] == 10, "QUEUE-005 a helper ahead that drives through and finds A in its path: A drives through")
end

function tests.stale_helper_ahead_is_waiting()
    setup()
    local a = makeCP("A", 0, 0)
    local b = makeCP("B", 0, 10)
    world.hits.onProbeHit = hitsFor({ [a] = { nodeOf(b) } })
    local last = runCP(3000, { a }, function()
        local state = NoAICollisions:getAIState(b)
        state.lastCall, state.blockedSince = g_time - 1050, g_time - 1050
        state.vehicles[a] = g_time
    end)
    check(last[a] == 0, "QUEUE-005 a helper ahead not checked for more than 1000 ms is waiting")
end

function tests.stale_sighting_is_waiting()
    setup()
    local a = makeCP("A", 0, 0)
    local b = makeCP("B", 0, 10)
    world.hits.onProbeHit = hitsFor({ [a] = { nodeOf(b) } })
    local last = runCP(3000, { a }, function()
        local state = NoAICollisions:getAIState(b)
        state.lastCall, state.blockedSince = g_time, g_time - 100
        state.vehicles[a] = g_time - 1050
    end)
    check(last[a] == 0, "QUEUE-005 the helper ahead found A more than 1000 ms ago: A waits")
end

function tests.unknown_direction_is_waiting()
    setup()
    local a = makeCP("A", 0, 0)
    local b = makeCP("B", 0, 10)
    world.yaw[nodeOf(b)] = math.pi / 2            -- crossing: would be driven through
    b.getReverserDirection = function() return 0 end
    check(not drivesThrough(a, b), "QUEUE-006 the other's direction can't be read: it counts as waiting")
    setup()
    local c = makeCP("C", 0, 30)
    c.getReverserDirection = function() return 0 end
    local d = makeCP("D", 0, 40)
    world.yaw[nodeOf(d)] = math.pi / 2
    check(not drivesThrough(c, d), "QUEUE-006 this helper's direction can't be read: the other counts as waiting")
end

-- Two AutoDrive helpers on routes to map pin 7
local function sameDestination()
    setup()
    local a = makeADHelper("A", 0, 0)
    local b = makeADHelper("B", 0, 10)
    world.yaw[nodeOf(b)] = math.pi / 2             -- crossing A's path: no queue by the rules above
    setRoute(a, 7, { { 0, 5 }, { 0, 50 } }, 1)       -- 5 + 45 = 50 m to go
    setRoute(b, 7, { { 0, 12 }, { 0, 50 } }, 1)      -- 2 + 38 = 40 m to go
    world.hits.onProbeHit = hitsFor({ [a] = { nodeOf(b) } })
    return a, b
end

function tests.same_pin_further_one_waits()
    local a, b = sameDestination()
    world.hits.onContactHit = hitsFor({ [a] = { nodeOf(b) } })    -- touching, too
    check(runAD(5000, { a })[a] == true, "QUEUE-010 the helper further from the same pin waits, crossing and touching")
    check(#world.pairCalls == 0, "QUEUE-010 nothing passed through")
    check(NoAICollisions:isBehindOnSameDestination(b, a) == false, "QUEUE-010 the one ahead doesn't wait for it")
end

function tests.different_pin_no_queue()
    local a, b = sameDestination()
    setRoute(b, 8, { { 0, 12 }, { 0, 50 } }, 1)
    check(runAD(3000, { a })[a] == false, "QUEUE-010 another pin: the usual rules, crossing B is driven through")
end

function tests.distance_along_the_route()
    local a, b = sameDestination()
    world.positions[nodeOf(a)] = { 0, 0, 45 }
    setRoute(a, 7, { { 50, 45 }, { 50, 50 }, { 0, 50 } }, 1)   -- 5 m straight to the pin, 105 m along the route
    world.positions[nodeOf(b)] = { 0, 0, 40 }
    setRoute(b, 7, { { 0, 45 }, { 0, 50 } }, 1)                -- 10 m along the route
    check(NoAICollisions:isBehindOnSameDestination(a, b) == true, "QUEUE-011 the distance is measured along the route")
    check(runAD(3000, { a })[a] == true, "QUEUE-011 so A waits")
end

function tests.distance_from_the_current_waypoint()
    local a, b = sameDestination()
    setRoute(a, 7, { { 0, -100 }, { 0, 5 }, { 0, 50 } }, 2)    -- waypoint 1 is behind it: 5 + 45 = 50 m
    setRoute(b, 7, { { 0, 12 }, { 0, 49 }, { 0, 50 } }, 1)     -- 2 + 37 + 1 = 40 m
    check(NoAICollisions:isBehindOnSameDestination(a, b) == true, "QUEUE-011 counted from the current waypoint on")
    setRoute(b, 7, { { 0, 12 }, { 0, 70 }, { 0, 50 } }, 1)     -- 2 + 58 + 20 = 80 m along every later waypoint
    check(NoAICollisions:isBehindOnSameDestination(a, b) == false and NoAICollisions:isBehindOnSameDestination(b, a) == true,
        "QUEUE-011 through every later waypoint to the last one")
end

function tests.distance_counts_every_leg()
    local a, b = sameDestination()
    setRoute(a, 7, { { 0, 10 }, { 0, 20 }, { 0, 30 } }, 1)    -- 10 + 10 + 10 = 30 m along the route
    world.positions[nodeOf(b)] = { 0, 0, 1 }
    setRoute(b, 7, { { 0, 30 } }, nil)                        -- 29 m straight
    check(NoAICollisions:isBehindOnSameDestination(a, b) == true, "QUEUE-011 every leg counts: 30 m is behind 29 m")
    world.positions[nodeOf(b)] = { 0, 0, -1 }                 -- 31 m straight
    check(NoAICollisions:isBehindOnSameDestination(a, b) == false and NoAICollisions:isBehindOnSameDestination(b, a) == true,
        "QUEUE-011 every leg counts: 30 m is ahead of 31 m")
end

function tests.straight_without_a_current_waypoint()
    local a, b = sameDestination()
    world.positions[nodeOf(a)] = { 0, 0, 45 }
    setRoute(a, 7, { { 50, 45 }, { 50, 50 }, { 0, 50 } }, nil) -- no current waypoint: 5 m straight
    world.positions[nodeOf(b)] = { 0, 0, 40 }
    setRoute(b, 7, { { 0, 45 }, { 0, 50 } }, nil)               -- 10 m straight
    check(NoAICollisions:isBehindOnSameDestination(a, b) == false and NoAICollisions:isBehindOnSameDestination(b, a) == true,
        "QUEUE-011 without a current waypoint: straight to the last one")
end

function tests.level_distances_exactly_one_waits()
    local a, b = sameDestination()
    setRoute(a, 7, { { 0, 50 } }, 1)                  -- 50 m
    world.positions[nodeOf(b)] = { 0, 0, 0.4 }
    setRoute(b, 7, { { 0, 50 } }, 1)                  -- 49.6 m: level
    local ab = NoAICollisions:isBehindOnSameDestination(a, b)
    local ba = NoAICollisions:isBehindOnSameDestination(b, a)
    check(ab ~= ba, "QUEUE-012 level: exactly one of them waits")
    check(ab == (tostring(a) > tostring(b)), "QUEUE-012 a fixed order of the two vehicles decides")
    -- whichever the order says, the closer one waits when they are level: try both ways
    world.positions[nodeOf(b)] = { 0, 0, -0.4 }      -- 50.4 m
    check(NoAICollisions:isBehindOnSameDestination(a, b) == ab, "QUEUE-012 within 0.5 m the distance doesn't decide")
    world.positions[nodeOf(b)] = { 0, 0, 0.6 }       -- 49.4 m: B is ahead
    check(NoAICollisions:isBehindOnSameDestination(a, b) == true and NoAICollisions:isBehindOnSameDestination(b, a) == false,
        "QUEUE-012 more than 0.5 m apart: the further one waits")
    world.positions[nodeOf(b)] = { 0, 0, -0.6 }      -- 50.6 m: A is ahead
    check(NoAICollisions:isBehindOnSameDestination(a, b) == false and NoAICollisions:isBehindOnSameDestination(b, a) == true,
        "QUEUE-012 more than 0.5 m apart the other way")
end

function tests.inside_a_helper_ahead_stops()
    local a, b = sameDestination()
    b.adActive = false                               -- parked at first
    check(runAD(2100, { a })[a] == false, "test setup: A drives through the parked B")
    b.adActive = true                                -- B sets off to the same pin, ahead of A
    check(runAD(100, { a })[a] == true, "QUEUE-013 already passing through a helper ahead on the way to the same pin: stops")
    check(stateOf(a).isPushing == false, "QUEUE-013 and lets it go first")
end

function tests.no_route_no_destination()
    local a, b = sameDestination()
    a.ad.drivePathModule = nil
    check(NoAICollisions:isBehindOnSameDestination(a, b) == false, "QUEUE-016 no route module: no destination")
    setRoute(a, nil, { { 0, 5 }, { 0, 50 } }, 1)
    check(NoAICollisions:isBehindOnSameDestination(a, b) == false, "QUEUE-016 a last waypoint without id: no destination")
    setRoute(a, 7, { { 0, 5 }, { 0, 50 } }, 1)
    a.ad.drivePathModule.getWayPoints()[2].x = nil
    check(NoAICollisions:isBehindOnSameDestination(a, b) == false, "QUEUE-016 a last waypoint without position: no destination")
    setRoute(a, 7, { { 0, 5 }, { 0, 50 } }, 1)
    a.adActive = false
    check(NoAICollisions:isBehindOnSameDestination(a, b) == false, "QUEUE-016 AutoDrive not active: no destination")
    a.adActive = true
    b.ad.drivePathModule = nil
    check(NoAICollisions:isBehindOnSameDestination(a, b) == false, "QUEUE-016 the other has no route: no queue by destination")
    check(runAD(3000, { a })[a] == false, "QUEUE-016 so the usual rules decide: crossing B is driven through")
end

function tests.arrived_helper_keeps_its_place()
    local a, b = sameDestination()
    setArrived(b, 7)
    world.hits.onContactHit = hitsFor({ [a] = { nodeOf(b) } })    -- touching, too
    check(runAD(5000, { a })[a] == true, "QUEUE-015 B loads at the pin, its route gone: A waits, crossing and touching")
    check(#world.pairCalls == 0, "QUEUE-015 nothing passed through")
    check(NoAICollisions:isBehindOnSameDestination(b, a) == false, "QUEUE-015 the one that arrived doesn't wait for it")
    setRoute(b, 8, { { 0, 12 }, { 0, 50 } }, 1)
    check(NoAICollisions:isBehindOnSameDestination(a, b) == false, "QUEUE-015 B has a new route: A no longer queues for it")
end

function tests.arrived_helper_is_ahead_however_close()
    local a, b = sameDestination()
    for _, pair in ipairs({ { a, b }, { b, a } }) do       -- both ways round, so the fixed order can't hide it
        local onTheWay, arrived = pair[1], pair[2]
        local x, _, z = getWorldTranslation(nodeOf(onTheWay))
        setRoute(onTheWay, 7, { { x, z + 0.2 } }, 1)          -- 0.2 m to go: level by distance
        setArrived(arrived, 7)
        check(NoAICollisions:isBehindOnSameDestination(onTheWay, arrived) == true, "QUEUE-015 0.2 m to go still waits")
        check(NoAICollisions:isBehindOnSameDestination(arrived, onTheWay) == false, "QUEUE-015 the arrived one is ahead")
    end
    setArrived(a, 7)
    setArrived(b, 7)
    check(NoAICollisions:isBehindOnSameDestination(a, b) ~= NoAICollisions:isBehindOnSameDestination(b, a),
        "QUEUE-015 both arrived: level, one of them waits")
end

function tests.no_route_and_not_arrived()
    local a, b = sameDestination()
    setArrived(b, 7, false)
    check(NoAICollisions:isBehindOnSameDestination(a, b) == false, "QUEUE-016 no route and not arrived: no destination")
    setArrived(b, nil)
    check(NoAICollisions:isBehindOnSameDestination(a, b) == false, "QUEUE-016 arrived somewhere that is no map pin: no destination")
    setArrived(b, 9)
    check(NoAICollisions:isBehindOnSameDestination(a, b) == false, "QUEUE-015 arrived at another pin: no queue")
    setArrived(b, 7)
    b.adActive = false
    check(runAD(3000, { a })[a] == false, "QUEUE-016 AutoDrive switched off on arrival: parked, driven through")
end

return tests

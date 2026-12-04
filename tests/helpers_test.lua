-- Stopped helpers: docs/specs/helpers.md (HELP). Every test runs in a fresh Lua runtime.

-- An AutoDrive helper at the origin with a parked machine 10 m ahead that every path check finds
local function blockedByParked()
    setup()
    local helper = makeADHelper("Helper", 0, 0)
    local parked = makeVehicle("Parked", 0, 10)
    world.hits.onProbeHit = { nodeOf(parked) }
    return helper, parked
end

-- Only answers for boxes sent for `state`
local function hitsFor(state, nodes)
    return function(call)
        if call.target == state then
            return nodes
        end
        return {}
    end
end

local tests = {}

function tests.drives_on_after_2000_ms()
    local helper, parked = blockedByParked()
    check(runAD(2000, { helper })[helper] == true, "HELP-001 MOD-013 still stops after 1950 ms blocked")
    check(#world.pairCalls == 0, "HELP-001 nothing switched off while it waits")
    check(runAD(50, { helper })[helper] == false, "HELP-001 MOD-013 drives on once blocked for 2000 ms")
    check(pairOff(nodeOf(helper), nodeOf(parked)), "HELP-001 collision with what is in its path is switched off")
    check(NoAICollisions.BLOCK_TIME == 2000, "MOD-013 BLOCK_TIME is 2000 ms")
end

function tests.nothing_in_path_keeps_waiting()
    setup()
    local helper = makeADHelper("Helper", 0, 0)
    check(runAD(10000, { helper })[helper] == true, "HELP-002 nothing physical in its path: waits however long")
    check(#world.pairCalls == 0, "HELP-002 nothing switched off")
end

function tests.clear_restarts_the_wait()
    local helper = blockedByParked()
    runAD(1500, { helper })
    world.detected = false
    runAD(50, { helper })
    world.detected = true
    check(runAD(2000, { helper })[helper] == true, "HELP-003 a clear answer starts the 2000 ms again")
    check(runAD(50, { helper })[helper] == false, "HELP-003 then it drives on")
end

function tests.blocked_in_the_same_frame_still_stands()
    local helper = blockedByParked()
    for _ = 1, 40 do
        g_time = g_time + DT
        NoAICollisions:shouldDriveOn(helper, true, true)
        -- a second check in the same frame says clear: the block stands
        NoAICollisions:shouldDriveOn(helper, false, true)
    end
    g_time = g_time + DT
    check(NoAICollisions:shouldDriveOn(helper, true, true) == true,
        "HELP-003 a clear answer in the same frame as a blocked one doesn't restart the wait")
end

function tests.gap_in_checks_restarts_the_wait()
    local helper = blockedByParked()
    runAD(1500, { helper })
    advance(1050)                                  -- not checked for 1100 ms
    check(runAD(2000, { helper })[helper] == true, "HELP-003 a gap of more than 1000 ms starts the wait again")
    check(runAD(50, { helper })[helper] == false, "HELP-003 then it drives on")
end

function tests.short_gap_keeps_the_wait()
    local helper = blockedByParked()
    runAD(1500, { helper })
    advance(950)                                   -- not checked for 1000 ms
    check(runAD(50, { helper })[helper] == false, "HELP-003 a gap of 1000 ms keeps the time blocked")
end

function tests.keeps_driving_and_passes_new_obstacles()
    local helper, parked = blockedByParked()
    runAD(2050, { helper })
    local second = makeVehicle("Second", 2, 14)
    world.hits.onProbeHit = { nodeOf(parked), nodeOf(second) }
    local last = runAD(300, { helper })
    check(last[helper] == false, "HELP-004 keeps driving on while blocked")
    check(pairOff(nodeOf(helper), nodeOf(second)), "HELP-004 a new obstacle in its path is passed through without a wait")
    check(runAD(3000, { helper })[helper] == false, "HELP-004 still driving on")
end

function tests.stops_for_a_waiting_helper_while_driving_through()
    local helper, parked = blockedByParked()
    runAD(2050, { helper })
    -- a helper waiting in line ahead, facing the same way, not stopped by this one
    local queued = makeVehicle("Queued", 0, 16)
    queued.aiActive = true
    world.hits.onProbeHit = { nodeOf(parked), nodeOf(queued) }
    local last = runAD(250, { helper })
    check(last[helper] == true, "HELP-005 stops when a waiting helper shows up in its path")
    local state = stateOf(helper)
    check(state.isPushing == false and state.blockedSince ~= nil and g_time - state.blockedSince < 2000,
        "HELP-005 the 2000 ms start again")
    check(not pairOff(nodeOf(helper), nodeOf(queued)), "HELP-005 the waiting helper is not passed through")
end

function tests.already_inside_drives_on_at_once()
    local helper, parked = blockedByParked()
    runAD(2050, { helper })
    world.detected = false
    runAD(50, { helper })                           -- clear for a moment: no longer driving through
    check(stateOf(helper).isPushing == false, "test setup: no longer driving through")
    world.detected = true
    check(runAD(50, { helper })[helper] == false, "HELP-006 only things it already passes through: drives on at once")
    check(pairOff(nodeOf(helper), nodeOf(parked)), "HELP-006 still passing through")
end

function tests.traffic_without_vehicle_flag_counts_as_passed_through()
    setup()
    local helper = makeADHelper("Helper", 0, 0)
    local car = makeTraffic(0, 10)
    world.masks[car] = CollisionFlag.DEFAULT + CollisionFlag.TRAFFIC_VEHICLE   -- vehicles already pass through it
    world.hits.onProbeHit = { car }
    check(runAD(50, { helper })[helper] == false, "HELP-009 only a car without VEHICLE in its mask: drives on at once")
    check(stateOf(helper).traffic[car] ~= nil, "test setup: the car is in the path")
    world.detected = false
    runAD(50, { helper })                           -- clear for a moment
    world.detected = true
    check(runAD(50, { helper })[helper] == false, "HELP-009 blocked again: drives on at once again, no 2000 ms wait")
    check(world.masks[car] == CollisionFlag.DEFAULT + CollisionFlag.TRAFFIC_VEHICLE and NoAICollisions.ghosted[car] == nil,
        "HELP-009 TRAF-012 its mask is left as it is")
    -- next to a car that does collide with vehicles, the usual wait stands
    local solid = makeTraffic(1, 12)
    world.hits.onProbeHit = { car, solid }
    world.detected = false
    runAD(50, { helper })
    world.detected = true
    check(runAD(1500, { helper })[helper] == true, "HELP-009 HELP-001 with a solid car in the path too it waits")
end

function tests.clear_answer_is_never_changed()
    setup()
    local helper = makeADHelper("Helper", 0, 0)
    helper.speed = 10
    local parked = makeVehicle("Parked", 0, 10)
    world.hits.onProbeHit = { nodeOf(parked) }
    world.detected = false
    local answers = {}
    advance(5000, function()
        answers[ADCollisionDetectionModule.hasDetectedObstable(helper.ad.collisionDetectionModule, DT)] = true
    end)
    check(answers[false] and not answers[true], "HELP-007 the sensors' clear answer is passed on")
    check(#overlapsWith("onProbeHit") == 0, "HELP-007 HELP-010 no path checks while not blocked")
end

function tests.deleted_or_missing_vehicle_never_driven_on()
    local helper = blockedByParked()
    helper.isDeleted = true
    check(runAD(5000, { helper })[helper] == true, "HELP-008 a deleted vehicle: the sensors' answer, never driven on")
    check(stateOf(helper) == nil and #world.pairCalls == 0, "HELP-008 no state kept for it, nothing switched off")
    local cdm = { vehicle = nil }
    local answers = {}
    advance(3000, function()
        answers[ADCollisionDetectionModule.hasDetectedObstable(cdm, DT)] = true
        answers[ADCollisionDetectionModule.checkReverseCollision(cdm)] = true
    end)
    check(answers[true] and not answers[false], "HELP-008 a check without a vehicle: the sensors' answer")
    check(countKeys(NoAICollisions.aiStates) == 0, "HELP-008 no state kept for a missing vehicle")
end

function tests.path_box_forwards()
    local helper = blockedByParked()
    helper.size = { width = 3, length = 8, widthOffset = 0.5, lengthOffset = 1 }
    runAD(50, { helper })
    local boxes = overlapsWith("onProbeHit", stateOf(helper))
    check(#boxes == 1, "HELP-010 one box per unit")
    local b = boxes[1]
    check(near(b.x, 0.5) and near(b.y, 1.5) and near(b.z, 8.5), "HELP-010 centered over the unit and 7.5 m forward")
    check(near(b.ex, 1.8) and near(b.ey, 1.5) and near(b.ez, 11.5),
        "HELP-010 0.3 m wider on each side, 3 m high, the unit's length plus 15 m")
    check(b.mask == CollisionFlag.TRAFFIC_VEHICLE + CollisionFlag.VEHICLE, "HELP-010 looks for traffic cars and vehicles")
end

function tests.path_box_reversing_and_turned()
    local helper = blockedByParked()
    world.yaw[nodeOf(helper)] = math.pi / 2         -- facing +x
    for _ = 1, 1 do
        g_time = g_time + DT
        ADCollisionDetectionModule.checkReverseCollision(helper.ad.collisionDetectionModule)
    end
    local b = overlapsWith("onProbeHit", stateOf(helper))[1]
    check(near(b.x, -7.5) and near(b.z, 0), "HELP-010 reversing: the box reaches 15 m behind the unit, turned with it")
    check(near(b.ry, math.pi / 2), "HELP-010 the box is turned with the unit")
end

function tests.path_box_per_unit_and_unknown_size()
    local helper = blockedByParked()
    local trailer = attachUnit(helper, "Trailer", 0, -9)
    trailer.size = {}
    local noSize = attachUnit(helper, "No size", 0, -20)
    noSize.size = nil
    runAD(50, { helper })
    local boxes = overlapsWith("onProbeHit", stateOf(helper))
    check(#boxes == 2, "HELP-010 a box for the helper and its trailer; a unit without a size gets none")
    check(near(boxes[2].ex, 1.8) and near(boxes[2].ez, 9.5) and near(boxes[2].z, -1.5),
        "HELP-010 unknown size: 3 m wide, 4 m long")
end

function tests.path_checked_every_250_ms()
    local helper = blockedByParked()
    runAD(1000, { helper })
    check(#overlapsWith("onProbeHit", stateOf(helper)) == 4, "HELP-010 at most one path check every 250 ms")
end

function tests.what_counts_in_the_path()
    setup()
    local helper = makeADHelper("Helper", 0, 0)
    local other = makeVehicle("Other", 0, 12)
    local otherTrailer = attachUnit(other, "Other's trailer", 0, 20)
    local deleted = makeVehicle("Deleted", 3, 10)
    deleted.isDeleted = true
    local car = makeTraffic(-2, 10)
    local rock = makeWorldObject(1, 9, 255)
    world.groups[rock] = CollisionFlag.DEFAULT
    world.hits.onProbeHit = { nodeOf(helper), nodeOf(otherTrailer), nodeOf(deleted), car, rock, 9999 }
    runAD(50, { helper })
    local state = stateOf(helper)
    check(state.vehicles[other] ~= nil and state.vehicles[otherTrailer] == nil,
        "HELP-011 a part of a game vehicle puts its root vehicle in the path")
    check(state.vehicles[helper] == nil, "HELP-011 never the helper itself")
    check(state.vehicles[deleted] == nil, "HELP-011 never a deleted vehicle")
    check(state.traffic[car] ~= nil, "HELP-011 a TRAFFIC_VEHICLE shape without a node object is a traffic car")
    check(state.traffic[rock] == nil and state.traffic[9999] == nil, "HELP-011 anything else is ignored")
end

function tests.traffic_shape_with_an_object_without_root_vehicle()
    setup()
    local helper = makeADHelper("Helper", 0, 0)
    local car = makeTraffic(0, 10)
    world.objects[car] = {}                          -- a node object, but no root vehicle
    local bale = makeWorldObject(1, 9, 255)
    world.objects[bale] = {}
    world.groups[bale] = CollisionFlag.DYNAMIC_OBJECT
    world.hits.onProbeHit = { car, bale }
    runAD(50, { helper })
    local state = stateOf(helper)
    check(state.traffic[car] ~= nil, "HELP-011 a TRAFFIC_VEHICLE shape whose node object has no root vehicle is a traffic car")
    check(state.traffic[bale] == nil, "HELP-011 without the TRAFFIC_VEHICLE group it is ignored")
end

function tests.without_collision_groups_every_shape_is_traffic()
    getCollisionFilterGroup = nil
    setup()
    local helper = makeADHelper("Helper", 0, 0)
    local rock = makeWorldObject(1, 9, 255)
    local parked = makeVehicle("Parked", 0, 12)
    world.hits.onProbeHit = { rock, nodeOf(parked) }
    runAD(50, { helper })
    local state = stateOf(helper)
    check(state.traffic[rock] ~= nil,
        "HELP-011 without getCollisionFilterGroup a shape that is not part of a game vehicle is a traffic car")
    check(state.traffic[nodeOf(parked)] == nil and state.vehicles[parked] ~= nil,
        "HELP-011 a part of a game vehicle still puts that vehicle in the path")
end

function tests.world_objects_in_the_path()
    setup()
    local helper = makeADHelper("Helper", 0, 0)
    helper.size = { width = 3, length = 8, widthOffset = 0, lengthOffset = 0 }
    local tree = makeWorldObject(0, 8)
    local trigger = makeWorldObject(0, 6)
    world.triggers[trigger] = true
    world.hits.onWorldHit = { trigger }
    runAD(50, { helper })
    local state = stateOf(helper)
    local b = overlapsWith("onWorldHit", state)[1]
    check(b ~= nil and near(b.y, 1.75) and near(b.ey, 1.25) and near(b.ez, 11.5) and near(b.ex, 1.8),
        "HELP-012 the same box, starting 0.5 m above the root")
    check(b.mask == 31, "HELP-012 looks for DEFAULT, STATIC_OBJECT, DYNAMIC_OBJECT, TREE and BUILDING")
    check(state.world == nil, "HELP-012 a trigger is not a world object")
    local parked = makeVehicle("Parked", 0, 10)
    world.hits.onWorldHit = { tree, nodeOf(parked) }
    runAD(250, { helper })
    check(state.world == g_time - 50 or state.world == g_time, "HELP-012 a shape without a node object is a world object in the path")
    check(state.vehicles[parked] ~= nil, "HELP-012 a game vehicle part found by it puts the vehicle in the path")
end

function tests.contact_box()
    setup()
    local helper = makeVehicle("Courseplay", 0, 0)
    helper.aiActive = true
    helper.size = { width = 3, length = 8, widthOffset = 0.2, lengthOffset = -1 }
    local other = makeVehicle("Other", 3, 0)
    local controller = { vehicle = helper }
    world.hits.onContactHit = { nodeOf(other), nodeOf(helper) }
    g_time = g_time + DT
    ProximityController.getDriveData(controller, 10, true)
    local state = stateOf(helper)
    local b = overlapsWith("onContactHit", state)[1]
    check(b ~= nil and near(b.x, 0.2) and near(b.y, 1.5) and near(b.z, -1), "HELP-013 a box around the unit")
    check(near(b.ex, 1.8) and near(b.ey, 1.5) and near(b.ez, 4.3), "HELP-013 0.3 m out on every side, 3 m high")
    check(b.mask == CollisionFlag.VEHICLE, "HELP-013 looks for vehicles")
    check(state.contacts[other] ~= nil and state.contacts[helper] == nil, "HELP-013 a vehicle in it touches the helper")
end

function tests.found_things_stay_for_1000_ms()
    local helper, parked = blockedByParked()
    runAD(1100, { helper })                          -- last path check at 1050 ms finds it
    world.hits.onProbeHit = {}
    check(runAD(950, { helper })[helper] == false, "HELP-014 found 1000 ms ago: still in the path, drives on")
    check(pairOff(nodeOf(helper), nodeOf(parked)), "HELP-014 and passes through it")
end

function tests.found_things_expire_after_1000_ms()
    local helper = blockedByParked()
    runAD(500, { helper })                           -- last path check that finds it at 300 ms
    world.hits.onProbeHit = {}
    check(runAD(1550, { helper })[helper] == true, "HELP-014 found more than 1000 ms ago: no longer in the path")
    check(#world.pairCalls == 0, "HELP-014 nothing passed through")
end

function tests.own_load_is_never_in_the_path()
    setup()
    local helper = makeADHelper("Truck", 0, 0)
    local pallet = makeVehicle("Pallet", 0, 2)
    pallet.size = { width = 1, length = 1 }
    local log = newNode(0, 1, -2)                     -- a strapped log without an object
    helper.spec_tensionBelts = { objectsToJoint = { [nodeOf(pallet)] = { object = pallet }, [log] = true } }
    world.hits.onProbeHit = { nodeOf(pallet), log }
    world.hits.onWorldHit = { log }
    world.hits.onContactHit = { nodeOf(pallet) }
    check(runAD(5000, { helper })[helper] == true, "HELP-015 its own load is never an obstacle: it keeps waiting")
    local state = stateOf(helper)
    check(state.vehicles[pallet] == nil and state.world == nil and state.contacts[pallet] == nil and state.traffic[log] == nil,
        "HELP-015 the load is not in its path or touching it")
end

function tests.part_of_a_load_vehicle_is_load()
    setup()
    local helper = makeADHelper("Flatbed", 0, 0)
    local tractor = makeVehicle("Carried tractor", 0, 1)
    tractor.getDynamicMountObject = function() return helper end   -- parked, mounted on the flatbed: its load
    local implement = attachUnit(tractor, "Its implement", 0, -2)
    world.hits.onProbeHit = { nodeOf(implement) }
    world.hits.onContactHit = { nodeOf(implement) }
    check(runAD(5000, { helper })[helper] == true,
        "HELP-015 a part of a vehicle whose root vehicle is its load is no obstacle: it keeps waiting")
    local state = stateOf(helper)
    check(state.vehicles[tractor] == nil and state.contacts[tractor] == nil and #world.pairCalls == 0,
        "HELP-015 not in its path or touching it")
end

function tests.stuck_counts_as_blocked()
    local helper, parked = blockedByParked()
    world.detected = false
    helper.speed = 0.5
    local answers = {}
    advance(4000, function()
        answers[ADCollisionDetectionModule.hasDetectedObstable(helper.ad.collisionDetectionModule, DT)] = true
    end)
    check(not pairOff(nodeOf(helper), nodeOf(parked)), "HELP-020 standing still for 2000 ms, then 2000 ms blocked: not yet")
    advance(200, function()
        answers[ADCollisionDetectionModule.hasDetectedObstable(helper.ad.collisionDetectionModule, DT)] = true
    end)
    check(pairOff(nodeOf(helper), nodeOf(parked)), "HELP-020 HELP-001 stuck counts as blocked: it drives through what it is pressed against")
    check(answers[false] and not answers[true], "HOOK-010 the answer stays the sensors' (clear)")
    check(NoAICollisions.STUCK_TIME == 2000, "MOD-013 STUCK_TIME is 2000 ms")
end

function tests.stuck_time_is_2000_ms()
    local helper = blockedByParked()
    world.detected = false
    -- the first check only starts the clock (it follows a gap)
    for _ = 1, 41 do
        g_time = g_time + DT
        check(NoAICollisions:isStuck(helper) == false, "HELP-020 not stuck before 2000 ms")
    end
    g_time = g_time + DT
    check(NoAICollisions:isStuck(helper) == true, "HELP-020 stuck after standing 2000 ms")
end

function tests.not_stuck_when_holding_moving_or_after_a_gap()
    local helper = blockedByParked()
    world.detected = false
    local function stuckAfter(ms)
        local result
        for _ = 1, ms / DT do
            g_time = g_time + DT
            result = NoAICollisions:isStuck(helper)
        end
        return result
    end
    helper.adHolding = true
    check(stuckAfter(5000) == false, "HELP-020 holding on purpose is not stuck")
    helper.adHolding = false
    helper.speed = 0.51
    check(stuckAfter(5000) == false, "HELP-020 moving faster than 0.5 km/h is not stuck")
    helper.speed = 0
    stuckAfter(1500)
    g_time = g_time + 1050                            -- no check for more than 1000 ms
    check(stuckAfter(1900) == false, "HELP-020 a gap of more than 1000 ms starts the time again")
    check(stuckAfter(200) == true, "HELP-020 then stuck after 2000 ms")
end

function tests.helper_state_is_forgotten()
    local helper, parked = blockedByParked()
    runAD(2100, { helper })
    world.hits.onProbeHit = {}
    world.positions[nodeOf(parked)] = { 0, 0, 100 }
    helper.adActive = false                            -- AutoDrive done: no more checks or contact scans
    advance(9000)
    check(stateOf(helper) ~= nil, "HELP-030 kept for 10 s after its last check")
    advance(1500)
    check(stateOf(helper) == nil, "HELP-030 forgotten 10 s after its last check")
end

function tests.contact_scanned_helper_is_kept()
    setup()
    local helper = makeADHelper("Helper", 0, 0)
    helper.speed = 10
    world.detected = false
    advance(500)                                       -- the first scan (at 50 ms) contact-scans it
    local state = stateOf(helper)
    check(state ~= nil, "test setup: contact-scanned")
    advance(15000)                                     -- never checked by its hook, contact-scanned every scan
    check(stateOf(helper) == state, "HELP-030 kept while it is contact-scanned, even without any check")
    helper.adActive = false                            -- last contact scan at 15050 ms
    advance(9500)
    check(stateOf(helper) == state, "HELP-030 kept for 10 s after its last contact scan")
    advance(1000)
    check(stateOf(helper) == nil, "HELP-030 forgotten 10 s after its last contact scan")
end

function tests.helper_state_kept_while_something_is_switched_off()
    local helper, parked = blockedByParked()
    world.positions[nodeOf(parked)] = { 0, 0, 9 }      -- partly inside it
    runAD(2100, { helper })
    world.hits.onProbeHit = {}
    helper.adActive = false
    advance(15000)                                     -- the machine is still inside it
    check(stateOf(helper) ~= nil and stateOf(helper).ghostedVehicles[parked] ~= nil,
        "HELP-030 kept while collision is still switched off for it")
    helper.isDeleted = true
    advance(500)
    check(stateOf(helper) == nil, "HELP-030 a deleted helper is forgotten once everything is back")
end

return tests

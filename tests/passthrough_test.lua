-- Passing through: docs/specs/passthrough.md (PASS). Every test runs in a fresh Lua runtime.

local VEHICLE = CollisionFlag.VEHICLE
local WORLD = CollisionFlag.DEFAULT + CollisionFlag.STATIC_OBJECT + CollisionFlag.DYNAMIC_OBJECT + CollisionFlag.TREE
    + CollisionFlag.BUILDING

-- An AutoDrive helper at the origin that drives through `nodes` (found in its path) after 2 s
local function driveThrough(helper, nodes, callback)
    world.hits[callback or "onProbeHit"] = nodes
    local last = runAD(2100, { helper })
    check(last[helper] == false, "test setup: the helper drives through")
end

-- Sensors clear, nothing in the path any more
local function clearPath()
    world.detected = false
    world.hits.onProbeHit = {}
    world.hits.onWorldHit = {}
end

local function pairSet(enabled)
    local set = {}
    for _, call in ipairs(world.pairCalls) do
        if call[3] == enabled then
            local a, b = math.min(call[1], call[2]), math.max(call[1], call[2])
            set[a .. "_" .. b] = (set[a .. "_" .. b] or 0) + 1
        end
    end
    return set
end

local tests = {}

function tests.traffic_in_path_becomes_pass_through()
    setup()
    local helper = makeADHelper("Helper", 0, 0)
    local car = makeTraffic(0, 10)
    local original = world.masks[car]
    driveThrough(helper, { car })
    check(world.masks[car] == original - VEHICLE, "PASS-001 a traffic car in the path becomes pass-through at once")
    local entry = NoAICollisions.tracked[car]
    check(entry ~= nil and entry.stoppedTime >= NoAICollisions.STOP_TIME, "PASS-001 tracked as already standing")
    clearPath()
    world.positions[car] = { 0, 0, 40 }
    advance(1600)
    check(world.masks[car] == original, "PASS-001 TRAF-020 the traffic logic turns it solid again")
end

function tests.traffic_already_tracked_keeps_its_entry()
    setup()
    local helper = makeADHelper("Helper", 0, 0)
    local car = makeTraffic(0, 10)
    local original = world.masks[car]
    world.hits.onTrafficOverlap = { car }           -- the traffic logic finds it around the helper
    world.hits.onProbeHit = { car }
    runAD(100, { helper })
    local entry = NoAICollisions.tracked[car]
    check(entry ~= nil and entry.stoppedTime == 0, "test setup: tracked by the traffic logic")
    check(runAD(1950, { helper })[helper] == false, "test setup: the helper drives through")
    check(NoAICollisions.tracked[car] == entry, "PASS-001 a car the traffic logic already tracks keeps its entry")
    check(world.masks[car] == original - VEHICLE, "PASS-001 and becomes pass-through")
end

function tests.pair_collision_with_every_body()
    setup()
    local helper = makeADHelper("Helper", 0, 0)
    local helperTrailer = attachUnit(helper, "Helper's trailer", 0, -9)
    local pallet = { components = { { node = newNode(0, 1, 0) } } }
    local log = newNode(0, 1, -9)                   -- strapped on both (a long log)
    helper.spec_tensionBelts = { objectsToJoint = { [1] = { object = pallet }, [log] = true } }
    local other = makeVehicle("Other", 0, 10)
    local otherTrailer = attachUnit(other, "Other's trailer", 0, 19)
    table.insert(other.components, { node = 4711 })  -- a component whose node doesn't exist
    other.spec_tensionBelts = { objectsToJoint = { [log] = true } }
    local otherMask = world.masks[nodeOf(other)]
    driveThrough(helper, { nodeOf(other) })
    local helperNodes = { nodeOf(helper), nodeOf(helperTrailer), pallet.components[1].node, log }
    local otherNodes = { nodeOf(other), nodeOf(otherTrailer), log }
    local expected = 0
    for _, n1 in ipairs(helperNodes) do
        for _, n2 in ipairs(otherNodes) do
            if n1 ~= n2 then
                expected = expected + 1
                check(pairOff(n1, n2), "PASS-010 PASS-041 collision off between every body of both, the loads included: "
                    .. n1 .. "/" .. n2)
            end
        end
    end
    check(countKeys(pairSet(false)) == expected and pairCalls(false) == expected,
        "PASS-010 exactly these pairs, each switched off once")
    check(pairCalls(false, log, log) == 0, "PASS-010 never a node with itself")
    check(pairCalls(false, nodeOf(helper), 4711) == 0, "PASS-010 nodes that don't exist are skipped")
    check(world.masks[nodeOf(other)] == otherMask, "PASS-010 the vehicle stays solid for everything else")
end

function tests.pair_switches_are_counted()
    setup()
    local a = makeVehicle("A", 0, 0)
    local b = makeVehicle("B", 0, 10)
    local first = NoAICollisions:disablePairCollision(a, b)
    local second = NoAICollisions:disablePairCollision(a, b)
    check(pairCalls(false) == 1, "PASS-011 switched off only by the first that needs it")
    NoAICollisions:restorePairCollision(first)
    check(pairCalls(true) == 0, "PASS-011 not on again while another still needs it")
    NoAICollisions:restorePairCollision(second)
    check(pairCalls(true) == 1, "PASS-011 on again when the last one releases it")
end

function tests.jam_group_pairs()
    setup()
    local helper = makeADHelper("Helper", 0, 0)
    local first = makeVehicle("First", 0, 10)
    driveThrough(helper, { nodeOf(first) })
    local second = makeVehicle("Second", 2, 14)
    world.hits.onProbeHit = { nodeOf(first), nodeOf(second) }
    runAD(300, { helper })
    check(pairOff(nodeOf(first), nodeOf(second)), "PASS-012 a vehicle added to the jam stops colliding with the one already in it")
    clearPath()
    world.positions[nodeOf(first)] = { 0, 0, 40 }
    world.positions[nodeOf(second)] = { 0, 0, 45 }  -- clear of the helper, still inside each other
    advance(3000)
    check(not pairOff(nodeOf(helper), nodeOf(first)) and not pairOff(nodeOf(helper), nodeOf(second)),
        "test setup: both collide with the helper again")
    check(pairOff(nodeOf(first), nodeOf(second)), "PASS-012 the two stay pass-through while they are not clear of each other")
    world.positions[nodeOf(second)] = { 0, 0, 50.1 } -- 10.1 m apart: 4 + 4 + 2 m clear
    advance(500)
    check(not pairOff(nodeOf(first), nodeOf(second)), "PASS-012 they collide again once clear of each other")
end

function tests.jam_group_pair_released_when_deleted()
    setup()
    local helper = makeADHelper("Helper", 0, 0)
    local first = makeVehicle("First", 0, 10)
    driveThrough(helper, { nodeOf(first) })
    local second = makeVehicle("Second", 2, 14)
    world.hits.onProbeHit = { nodeOf(first), nodeOf(second) }
    runAD(300, { helper })
    first.isDeleted = true
    advance(500)
    check(not pairOff(nodeOf(first), nodeOf(second)), "PASS-012 at once when one of them is deleted")
    check(pairOff(nodeOf(helper), nodeOf(second)), "PASS-012 the helper still passes through the other")
end

function tests.jam_group_pair_waits_while_helper_passes_through()
    setup()
    local helper = makeADHelper("Helper", 0, 0)
    local first = makeVehicle("First", 0, 9)
    driveThrough(helper, { nodeOf(first) })
    local second = makeVehicle("Second", 0, 30)
    world.hits.onProbeHit = { nodeOf(first), nodeOf(second) }
    runAD(300, { helper })
    clearPath()
    advance(3000)                                   -- second is clear of both; first still inside the helper
    check(pairOff(nodeOf(helper), nodeOf(first)), "test setup: still passing through the first")
    check(pairOff(nodeOf(first), nodeOf(second)), "PASS-012 not while the helper still passes through one of them")
end

function tests.collision_back_once_clear()
    setup()
    local helper = makeADHelper("Helper", 0, 0)
    local other = makeVehicle("Other", 0, 9.9)
    driveThrough(helper, { nodeOf(other) })
    clearPath()
    advance(3000)
    check(pairOff(nodeOf(helper), nodeOf(other)), "PASS-013 9.9 m apart (radii 4 + 4 m, plus 2 m): still pass-through")
    world.positions[nodeOf(other)] = { 0, 50, 9.9 }  -- high above: measured flat
    advance(500)
    check(pairOff(nodeOf(helper), nodeOf(other)), "PASS-013 measured flat")
    world.positions[nodeOf(other)] = { 0, 0, 10.1 }
    advance(500)
    check(not pairOff(nodeOf(helper), nodeOf(other)), "PASS-013 MOD-013 more than 2 m clear: collision is back")
    check(NoAICollisions.PAIR_CLEAR_GAP == 2, "MOD-013 PAIR_CLEAR_GAP is 2 m")
end

function tests.collision_waits_while_in_path()
    setup()
    local helper = makeADHelper("Helper", 0, 0)
    local other = makeVehicle("Other", 0, 10)
    world.hits.onProbeHit = { nodeOf(other) }
    runAD(2100, { helper })
    world.positions[nodeOf(other)] = { 0, 0, 30 }    -- clear, but just found in the path
    world.hits.onProbeHit = {}
    world.detected = false
    advance(550)
    check(pairOff(nodeOf(helper), nodeOf(other)), "PASS-013 found in the path within 1000 ms: still pass-through")
    advance(1000)
    check(not pairOff(nodeOf(helper), nodeOf(other)), "PASS-013 back once not in the path for 1000 ms")
end

function tests.clear_check_uses_bounding_box_centers_and_every_unit()
    setup()
    local helper = makeADHelper("Helper", 0, 0)
    local other = makeVehicle("Other", 0, 10.3)
    other.size = { width = 3, length = 8, lengthOffset = -0.5 }   -- its center is 9.8 m away
    driveThrough(helper, { nodeOf(other) })
    clearPath()
    advance(3000)
    check(pairOff(nodeOf(helper), nodeOf(other)), "PASS-013 measured from the center of the bounding box")
    other.size.lengthOffset = 0
    local trailer = attachUnit(other, "Other's trailer", 0, 1)  -- this unit is inside the helper
    trailer.size = nil                                           -- 5 m radius
    advance(500)
    check(pairOff(nodeOf(helper), nodeOf(other)), "PASS-013 every unit of the two counts")
    world.positions[nodeOf(trailer)] = { 0, 0, 11.1 }            -- 4 + 5 + 2 = 11 m
    advance(500)
    check(not pairOff(nodeOf(helper), nodeOf(other)), "PASS-013 a unit of unknown size counts as 5 m")
end

function tests.collision_back_when_deleted()
    setup()
    local helper = makeADHelper("Helper", 0, 0)
    local other = makeVehicle("Other", 0, 9)
    driveThrough(helper, { nodeOf(other) })
    world.hits.onProbeHit = {}
    other.isDeleted = true
    advance(500)
    check(not pairOff(nodeOf(helper), nodeOf(other)), "PASS-013 at once when the other is deleted")
end

function tests.collision_back_when_helper_deleted()
    setup()
    local helper = makeADHelper("Helper", 0, 0)
    local other = makeVehicle("Other", 0, 9)
    driveThrough(helper, { nodeOf(other) })
    helper.isDeleted = true
    advance(500)
    check(not pairOff(nodeOf(helper), nodeOf(other)), "PASS-013 at once when the helper is deleted")
end

function tests.wheels_leave_vehicle_out()
    setup()
    local helper = makeADHelper("Helper", 0, 0)
    local helperWheel = addWheel(helper, 255)
    local other = makeVehicle("Other", 0, 9)
    local otherWheel = addWheel(other, 255)
    driveThrough(helper, { nodeOf(other) })
    check(helperWheel.noAICollisionsVehicleCount == 1 and otherWheel.noAICollisionsVehicleCount == 1,
        "PASS-020 the wheels of the helper and of the vehicle are counted")
    check(helperWheel.isPositionDirty == true and otherWheel.isPositionDirty == true, "PASS-020 the wheels are rebuilt")
    world.wheelMasks = {}
    WheelPhysics.updateBase(helperWheel)
    WheelPhysics.updateBase(otherWheel)
    check(world.wheelMasks[1] == 255 - VEHICLE and world.wheelMasks[2] == 255 - VEHICLE,
        "PASS-020 PASS-021 VEHICLE is left out while the game updates the wheel")
    check(helperWheel.collisionMask == 255, "PASS-021 the wheel's own value is put back afterward")
    clearPath()
    helperWheel.isPositionDirty = false
    world.positions[nodeOf(other)] = { 0, 0, 30 }
    advance(2000)
    check(helperWheel.noAICollisionsVehicleCount == 0 and otherWheel.noAICollisionsVehicleCount == 0,
        "PASS-020 the wheels turn back once out of the jam")
    check(helperWheel.isPositionDirty == true, "PASS-020 and are rebuilt again")
    world.wheelMasks = {}
    WheelPhysics.updateBase(helperWheel)
    check(world.wheelMasks[1] == 255, "PASS-021 wheels with no count run unchanged")
end

function tests.helper_wheels_wait_for_the_last_vehicle()
    setup()
    local helper = makeADHelper("Helper", 0, 0)
    local helperWheel = addWheel(helper, 255)
    local first = makeVehicle("First", 0, 30)
    local firstWheel = addWheel(first, 255)
    driveThrough(helper, { nodeOf(first) })
    local second = makeVehicle("Second", 0, 9)
    world.hits.onProbeHit = { nodeOf(first), nodeOf(second) }
    runAD(300, { helper })
    clearPath()
    world.positions[nodeOf(first)] = { 0, 0, 60 }
    advance(2000)
    check(not pairOff(nodeOf(helper), nodeOf(first)), "test setup: the first is out")
    check(firstWheel.noAICollisionsVehicleCount == 1, "PASS-020 a vehicle still paired with one in the jam keeps its wheels out")
    check(helperWheel.noAICollisionsVehicleCount == 1, "PASS-020 the helper's wheels stay out while it passes through a vehicle")
    world.positions[nodeOf(second)] = { 0, 0, -30 }
    advance(1000)
    check(firstWheel.noAICollisionsVehicleCount == 0 and helperWheel.noAICollisionsVehicleCount == 0,
        "PASS-020 all wheels back once the jam is over")
end

function tests.wheel_mask_sources()
    setup()
    local vehicle = makeVehicle("Vehicle", 0, 0)
    local fromConfig = addWheel(vehicle, nil)
    fromConfig.configCollisionMask = 127
    local fromDefault = addWheel(vehicle, nil)
    NoAICollisions:disableWheelCollision(vehicle, "noAICollisionsVehicleCount")
    WheelPhysics.updateBase(fromConfig)
    WheelPhysics.updateBase(fromDefault)
    WheelPhysics.updateBase(fromConfig)
    check(world.wheelMasks[1] == 127 - VEHICLE, "PASS-021 without collisionMask: configCollisionMask")
    check(world.wheelMasks[2] == 255 - VEHICLE, "PASS-021 without either: WheelPhysics.COLLISION_MASK")
    check(fromConfig.collisionMask == nil and fromDefault.collisionMask == nil, "PASS-021 the wheel's own value (none) is put back")
    check(logsMatching("Helper wheel mask 127 (vehicles included), left out while driving through.") == 1
        and logsMatching("Helper wheel mask") == 1, "PASS-021 the first changed mask is logged once")
end

function tests.wheel_hook_installed_once()
    setup()
    local hooked = WheelPhysics.updateBase
    NoAICollisions:deleteMap()
    setup()
    check(WheelPhysics.updateBase == hooked, "PASS-022 the wheel hook is installed once")
end

-- A helper with shapes under its component, and a strapped pallet
local function helperWithShapes()
    setup()
    local helper = makeADHelper("Helper", 0, 0)
    local root = nodeOf(helper)
    world.masks[root] = VEHICLE + CollisionFlag.DEFAULT + CollisionFlag.TREE
    local shape = newNode(0, 1, 1)
    world.masks[shape] = VEHICLE + CollisionFlag.STATIC_OBJECT
    local trigger = newNode(0, 1, 2)
    world.masks[trigger] = 255
    world.triggers[trigger] = true
    local group = newNode(0, 1, 3)
    world.masks[group] = 255
    world.notShapes[group] = true
    local deep = newNode(0, 1, 3)
    world.masks[deep] = VEHICLE + 16 + CollisionFlag.DYNAMIC_OBJECT     -- BUILDING, DYNAMIC_OBJECT
    local plain = newNode(0, 1, 4)
    world.masks[plain] = VEHICLE
    world.children[root] = { shape, trigger, group, plain }
    world.children[group] = { deep }
    local pallet = { components = { { node = newNode(0, 1, 0) } } }
    world.masks[pallet.components[1].node] = VEHICLE + CollisionFlag.DEFAULT
    helper.spec_tensionBelts = { objectsToJoint = { [1] = { object = pallet } } }
    local wheel = addWheel(helper, 255)
    local wall = makeWorldObject(0, 9)
    return helper, { root = root, shape = shape, trigger = trigger, group = group, deep = deep, plain = plain,
        pallet = pallet.components[1].node, wheel = wheel, wall = wall }
end

function tests.world_objects_passed_through()
    local helper, n = helperWithShapes()
    local sets = {}
    local original = setCollisionFilterMask
    setCollisionFilterMask = function(node, mask)
        sets[node] = (sets[node] or 0) + 1
        return original(node, mask)
    end
    driveThrough(helper, { n.wall }, "onWorldHit")
    check(world.masks[n.root] == VEHICLE and world.masks[n.shape] == VEHICLE and world.masks[n.deep] == VEHICLE,
        "PASS-030 the world flags are taken out of every collision shape, child nodes included")
    check(world.masks[n.pallet] == VEHICLE, "PASS-030 PASS-041 the load's shapes too")
    check(world.masks[n.trigger] == 255 and sets[n.trigger] == nil, "PASS-030 triggers are left alone")
    check(world.masks[n.group] == 255 and sets[n.group] == nil, "PASS-030 nodes that aren't shapes are left alone")
    check(sets[n.plain] == nil, "PASS-030 shapes without world flags are left alone")
    check(n.wheel.noAICollisionsWorldCount == 1, "PASS-030 the wheels are counted")
    world.wheelMasks = {}
    WheelPhysics.updateBase(n.wheel)
    check(world.wheelMasks[1] == 255 - (WORLD - CollisionFlag.DEFAULT), "PASS-030 the wheels keep DEFAULT")
end

function tests.world_flags_the_game_has()
    CollisionFlag.BUILDING = nil
    local helper, n = helperWithShapes()
    driveThrough(helper, { n.wall }, "onWorldHit")
    check(world.masks[n.deep] == VEHICLE + 16, "PASS-030 only the flags the game has are taken out")
end

function tests.world_collision_back_once_clear()
    local helper, n = helperWithShapes()
    driveThrough(helper, { n.wall }, "onWorldHit")
    world.detected = false
    world.hits.onWorldHit = {}
    world.hits.onWorldContact = { n.wall }
    advance(5000)
    check(world.masks[n.root] == VEHICLE, "PASS-031 still pass-through while a world object is inside it")
    local boxes = overlapsWith("onWorldContact", stateOf(helper))
    local b = boxes[1]
    check(b ~= nil and near(b.y, 1.75) and near(b.ey, 1.25) and near(b.ex, 1.8) and near(b.ez, 4.3) and b.mask == WORLD,
        "PASS-031 the box is 0.3 m around the unit, from 0.5 m above its root")
    check(#boxes >= 9, "PASS-031 checked every scan while passing through")
    world.hits.onWorldContact = {}
    world.positions[n.shape] = nil                   -- a shape that is gone
    local sets = {}
    local original = setCollisionFilterMask
    setCollisionFilterMask = function(node, mask)
        sets[node] = true
        return original(node, mask)
    end
    advance(1500)
    check(world.masks[n.root] == VEHICLE + CollisionFlag.DEFAULT + CollisionFlag.TREE
        and world.masks[n.deep] == VEHICLE + 16 + CollisionFlag.DYNAMIC_OBJECT
        and world.masks[n.pallet] == VEHICLE + CollisionFlag.DEFAULT, "PASS-031 the original masks go back")
    check(sets[n.shape] == nil, "PASS-031 only on the shapes that still exist")
    check(n.wheel.noAICollisionsWorldCount == 0, "PASS-031 the wheels turn back")
end

function tests.world_collision_needs_two_checks()
    local helper, n = helperWithShapes()
    driveThrough(helper, { n.wall }, "onWorldHit")
    world.detected = false
    world.hits.onWorldHit = {}
    local state = stateOf(helper)
    state.world = g_time - 5000                      -- long out of the path
    -- no check goes out before it passes through, so every box counted here went out since it started
    check(#overlapsWith("onWorldContact", state) == 1, "test setup: one check went out in the scan it started")
    advance(500)
    check(world.masks[n.root] == VEHICLE, "PASS-031 not after only one check")
    check(#overlapsWith("onWorldContact", state) == 2, "PASS-031 a second check went out")
    advance(500)
    check(world.masks[n.root] ~= VEHICLE, "PASS-031 back once two checks went out and found nothing")
end

function tests.world_collision_waits_while_in_path()
    local helper, n = helperWithShapes()
    driveThrough(helper, { n.wall }, "onWorldHit")
    world.detected = false
    world.hits.onWorldHit = {}
    local state = stateOf(helper)
    advance(500)
    advance(500)
    state.world = g_time                            -- found in the path just now
    advance(500)
    check(world.masks[n.root] == VEHICLE, "PASS-031 not while a world object was in the path within 1000 ms")
end

function tests.world_collision_back_when_helper_deleted()
    local helper, n = helperWithShapes()
    driveThrough(helper, { n.wall }, "onWorldHit")
    world.hits.onWorldContact = { n.wall }
    helper.isDeleted = true
    advance(500)
    check(world.masks[n.root] == VEHICLE + CollisionFlag.DEFAULT + CollisionFlag.TREE,
        "PASS-031 at once when the helper is deleted")
end

function tests.what_counts_as_load()
    setup()
    local helper = makeADHelper("Truck", 0, 0)
    local trailer = attachUnit(helper, "Trailer", 0, -10)
    trailer.size = { width = 3, length = 8 }
    local strapped = { components = { { node = newNode() }, { node = newNode() } } }
    local log = newNode()
    local emptyBelt = newNode()
    trailer.spec_tensionBelts = { objectsToJoint = { [1] = { object = strapped }, [log] = true, [emptyBelt] = {} } }
    local autoloaded = { nodeId = newNode() }
    local noNode = { nodeId = 0 }
    helper.spec_universalAutoload = { loadedObjects = { [autoloaded] = true, [noNode] = true } }
    local mounted = { components = { { node = newNode() } } }
    local deletedObject = { components = { { node = newNode() } }, isDeleted = true }
    trailer.spec_dynamicMountAttacher = { dynamicMountedObjects = { [mounted] = true, [deletedObject] = true } }
    local mountedVehicle = makeVehicle("Mounted", 50, 50)
    mountedVehicle.getDynamicMountObject = function() return trailer end
    local activeMounted = makeVehicle("Active mounted", 60, 60)
    activeMounted.controlled = true
    activeMounted.getDynamicMountObject = function() return trailer end
    local function pallet(name, x, y, z)
        local p = makeVehicle(name, x, z)
        world.positions[nodeOf(p)] = { x, y, z }
        p.size = { width = 1, length = 1 }
        p.spec_pallet = {}
        return p
    end
    local standing = pallet("Standing", 1.4, 1, -13.9)        -- over the trailer (1.5 m half width, 4 m half length)
    local beside = pallet("Beside", 1.6, 1, -10)              -- outside its width
    local behind = pallet("Behind", 0, 1, -14.1)              -- outside its length
    local above = pallet("Above", 0, 5.1, -10)                -- more than 5 m above
    local below = pallet("Below", 0, -1.1, -10)               -- more than 1 m below
    local justBelow = pallet("Just below", 0, -0.9, -10)
    local onOther = pallet("On another", 0, 1, -10)
    onOther.rootVehicle = makeVehicle("Its root", 90, 90)
    local objects, nodes = NoAICollisions:getCargo(helper)
    check(objects[strapped] and nodes[strapped.components[1].node] and nodes[strapped.components[2].node],
        "PASS-040 strapped objects, every component")
    check(nodes[log] and nodes[emptyBelt], "PASS-040 strapped logs without an object")
    check(objects[autoloaded] and nodes[autoloaded.nodeId], "PASS-040 objects loaded by Universal Autoload")
    check(objects[noNode] and countKeys(nodes) == 9, "PASS-040 an object without components or node adds no node")
    check(objects[mounted] and nodes[mounted.components[1].node], "PASS-040 objects mounted by a dynamic mount attacher")
    check(not objects[deletedObject], "PASS-040 deleted objects don't count")
    check(objects[mountedVehicle] and nodes[nodeOf(mountedVehicle)], "PASS-040 parked vehicles mounted on a unit")
    check(not objects[activeMounted], "PASS-040 only parked ones")
    check(objects[standing] and objects[justBelow], "PASS-040 pallets standing over a unit")
    check(not objects[beside] and not objects[behind], "PASS-040 inside the unit's width and length only")
    check(not objects[above] and not objects[below], "PASS-040 from 1 m below to 5 m above the unit's root")
    check(not objects[onOther], "PASS-040 a pallet attached to another vehicle doesn't count")
    check(not objects[helper] and not objects[trailer], "PASS-040 the helper's own units are not its load")
end

return tests

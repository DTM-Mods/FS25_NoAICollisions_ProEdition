-- Contact and tree check: docs/specs/contact.md (CONT). Every test runs in a fresh Lua runtime.

-- An AutoDrive helper driving along (its sensors see nothing)
local function drivingAD(name)
    setup()
    local helper = makeADHelper(name or "Helper", 0, 0)
    helper.speed = 10
    world.detected = false
    return helper
end

local function scan(n)
    advance(500 * (n or 1))
end

local tests = {}

function tests.contact_box_every_scan()
    local helper = drivingAD()
    local trailer = attachUnit(helper, "Trailer", 0, -9)
    trailer.size = { width = 2.5, length = 6, widthOffset = 0.1, lengthOffset = -0.5 }
    scan(4)
    local boxes = overlapsWith("onContactHit", stateOf(helper))
    check(#boxes == 8, "CONT-001 one box per unit on every scan")
    local b = boxes[2]
    check(near(b.x, 0.1) and near(b.y, 1.5) and near(b.z, -9.5), "CONT-001 around the unit")
    check(near(b.ex, 1.55) and near(b.ey, 1.5) and near(b.ez, 3.3), "CONT-001 0.3 m out on every side, 3 m high")
    check(b.mask == CollisionFlag.VEHICLE, "CONT-001 looks for vehicles")
end

function tests.contact_only_for_autodrive_roots()
    setup()
    local parked = makeADHelper("Parked", 0, 0)
    parked.adActive = false
    local deleted = makeADHelper("Deleted", 20, 0)
    deleted.isDeleted = true
    local root = makeADHelper("Root", 40, 0)
    local unit = attachUnit(root, "Unit", 40, -9)
    unit.ad = root.ad                                  -- an implement that shows AutoDrive's table
    world.detected = false
    scan(2)
    check(stateOf(parked) == nil, "CONT-001 not while AutoDrive doesn't drive it")
    check(stateOf(deleted) == nil, "CONT-001 not for a deleted vehicle")
    check(#overlapsWith("onContactHit", stateOf(root)) == 4, "CONT-001 per root vehicle only: 2 units, 2 scans")
end

function tests.touching_vehicle_passed_through_next_scan()
    local helper = drivingAD()
    local wheel = addWheel(helper, 255)
    local harvester = makeVehicle("Harvester", 3, 0)
    local harvesterWheel = addWheel(harvester, 255)
    world.hits.onContactHit = { nodeOf(harvester) }
    scan()
    check(#world.pairCalls == 0, "CONT-002 nothing at the scan that finds it")
    scan()
    check(pairOff(nodeOf(helper), nodeOf(harvester)), "CONT-002 collision switched off at the next scan, while moving")
    check(wheel.noAICollisionsVehicleCount == 1 and harvesterWheel.noAICollisionsVehicleCount == 1,
        "CONT-002 wheels included")
    scan(4)
    check(logsMatching("info: [FS25_NoAICollisions_ProEdition] Helper touching Harvester, passing through until 2 m apart.") == 1,
        "CONT-002 logged once")
end

function tests.touching_while_stopped()
    local helper = drivingAD()
    helper.speed = 0
    helper.adHolding = true
    local harvester = makeVehicle("Harvester", 3, 0)
    world.hits.onContactHit = { nodeOf(harvester) }
    scan(2)
    check(pairOff(nodeOf(helper), nodeOf(harvester)), "CONT-002 also while stopped")
end

function tests.logged_each_time()
    local helper = drivingAD()
    local harvester = makeVehicle("Harvester", 3, 0)
    world.hits.onContactHit = { nodeOf(harvester) }
    scan(2)
    world.hits.onContactHit = {}
    world.positions[nodeOf(harvester)] = { 30, 0, 0 }
    scan(4)
    check(not pairOff(nodeOf(helper), nodeOf(harvester)), "test setup: collision back")
    local before = logsMatching("Helper touching Harvester")
    world.positions[nodeOf(harvester)] = { 3, 0, 0 }
    world.hits.onContactHit = { nodeOf(harvester) }
    scan(2)
    check(logsMatching("Helper touching Harvester") == before + 1, "CONT-002 logged again each time it starts passing through")
end

function tests.not_itself_deleted_or_load()
    local helper = drivingAD()
    local deleted = makeVehicle("Deleted", 3, 0)
    deleted.isDeleted = true
    local pallet = makeVehicle("Pallet", 0, 1)
    helper.spec_tensionBelts = { objectsToJoint = { [nodeOf(pallet)] = { object = pallet } } }
    world.hits.onContactHit = { nodeOf(helper), nodeOf(deleted), nodeOf(pallet), 31337 }
    scan(4)
    check(#world.pairCalls == 0, "CONT-002 not the helper itself, a deleted vehicle or its load")
end

function tests.queue_on_same_pin_not_passed_on_contact()
    setup()
    local a = makeADHelper("A", 0, 0)
    local b = makeADHelper("B", 0, 8.5)
    setRoute(a, 7, { { 0, 50 } }, 1)
    setRoute(b, 7, { { 0, 50 } }, 1)
    world.detected = false
    world.hits.onContactHit = function(call)
        if call.target == stateOf(a) then
            return { nodeOf(b) }
        end
        return {}
    end
    scan(4)
    check(#world.pairCalls == 0, "CONT-003 waiting behind B on the way to the same pin: no pass-through on contact")
    setRoute(b, 8, { { 0, 50 } }, 1)
    scan(2)
    check(pairOff(nodeOf(a), nodeOf(b)), "CONT-003 another pin: passed through on contact")
end

function tests.contact_dropped_after_1000_ms()
    local helper = drivingAD()
    local harvester = makeVehicle("Harvester", 3, 0)
    world.hits.onContactHit = { nodeOf(harvester) }
    scan(2)
    world.hits.onContactHit = {}
    scan(2)
    check(stateOf(helper).contacts[harvester] ~= nil, "CONT-004 found 1000 ms ago: kept")
    scan()
    check(stateOf(helper).contacts[harvester] == nil, "CONT-004 not found for more than 1000 ms: dropped")
    check(pairOff(nodeOf(helper), nodeOf(harvester)), "CONT-004 still inside each other: still pass-through")
    world.positions[nodeOf(harvester)] = { 10.1, 0, 0 }
    scan()
    check(not pairOff(nodeOf(helper), nodeOf(harvester)), "CONT-004 PASS-013 collision back once 2 m clear")
end

-- The helper pulls away at once: far apart, but the contact is kept for 1000 ms
function tests.pulling_away_switches_once()
    local helper = drivingAD()
    local harvester = makeVehicle("Harvester", 3, 0)
    world.hits.onContactHit = { nodeOf(harvester) }
    scan(2)
    check(pairOff(nodeOf(helper), nodeOf(harvester)), "test setup: passing through")
    world.hits.onContactHit = {}
    world.positions[nodeOf(harvester)] = { 30, 0, 0 }
    scan()
    check(pairOff(nodeOf(helper), nodeOf(harvester)) and pairCalls(true) == 0,
        "CONT-006 touching within the last 1000 ms: still pass-through, although far apart")
    scan()
    check(pairCalls(true) == 0, "CONT-006 PASS-013 kept while the contact is (1000 ms old)")
    scan(3)
    check(not pairOff(nodeOf(helper), nodeOf(harvester)), "CONT-006 PASS-013 collision back once the contact is dropped")
    check(pairCalls(false, nodeOf(helper), nodeOf(harvester)) == 1 and pairCalls(true, nodeOf(helper), nodeOf(harvester)) == 1,
        "CONT-006 switched off and on only once")
    check(logsMatching("Helper touching Harvester") == 1, "CONT-006 CONT-002 logged once")
end

function tests.courseplay_has_no_contact_check()
    setup()
    local helper = makeVehicle("Courseplay", 0, 0)
    helper.aiActive = true
    local harvester = makeVehicle("Harvester", 3, 0)
    world.hits.onContactHit = { nodeOf(harvester) }
    scan(4)
    check(#overlapsWith("onContactHit") == 0 and #world.pairCalls == 0, "CONT-005 no contact check for Courseplay helpers")
    check(#overlapsWith("onTreeContact", stateOf(helper)) == 4, "CONT-005 CONT-010 only the tree check")
end

function tests.tree_box()
    setup()
    local helper = makeVehicle("Courseplay", 0, 0)
    helper.aiActive = true
    helper.size = { width = 3, length = 8, widthOffset = 0.2, lengthOffset = 1 }
    local implement = attachUnit(helper, "Implement", 0, -7)
    implement.aiActive = true                         -- the game reports the root's helper on implements too
    local ad = makeADHelper("AutoDrive", 50, 0)
    makeVehicle("Parked", 100, 0)
    scan(2)
    local boxes = overlapsWith("onTreeContact", stateOf(helper))
    check(#boxes == 4, "CONT-010 every scan, one box per unit, for the root vehicle only")
    local b = boxes[1]
    check(near(b.x, 0.2) and near(b.y, 1.75) and near(b.z, 1), "CONT-010 around the unit, from 0.5 m above its root")
    check(near(b.ex, 2.0) and near(b.ey, 1.25) and near(b.ez, 4.5), "CONT-010 0.5 m out on every side")
    check(b.mask == CollisionFlag.TREE, "CONT-010 looks for trees")
    check(#overlapsWith("onTreeContact", stateOf(ad)) == 2, "CONT-010 AutoDrive helpers too")
    check(#overlapsWith("onTreeContact") == 6, "CONT-010 not for parked vehicles")
end

function tests.tree_check_needs_the_tree_flag()
    local helper = makeVehicle("Courseplay", 0, 0)
    helper.aiActive = true
    CollisionFlag.TREE = nil
    setup()
    scan(2)
    check(#overlapsWith("onTreeContact") == 0, "CONT-010 no TREE flag: no tree check")
end

function tests.tree_check_needs_world_pass_through()
    getHasClassId = nil
    setup()
    local helper = makeVehicle("Courseplay", 0, 0)
    helper.aiActive = true
    scan(2)
    check(#overlapsWith("onTreeContact") == 0, "CONT-010 MOD-026 no world pass-through: no tree check")
end

function tests.tree_passed_through_next_scan()
    setup()
    local helper = makeVehicle("Courseplay", 0, 0)
    helper.aiActive = true
    local wheel = addWheel(helper, 255)
    local tree = makeWorldObject(0, 4.4)
    world.hits.onTreeContact = { tree }
    scan()
    check(world.masks[nodeOf(helper)] == CollisionFlag.VEHICLE + CollisionFlag.DEFAULT + CollisionFlag.TREE,
        "CONT-011 nothing at the scan that finds it")
    scan()
    check(world.masks[nodeOf(helper)] == CollisionFlag.VEHICLE, "CONT-011 passes through world objects at the next scan")
    check(wheel.noAICollisionsWorldCount == 1, "CONT-011 PASS-030 wheels included")
    check(logsMatching("info: [FS25_NoAICollisions_ProEdition] Courseplay driving into a tree, passing through it.") == 1,
        "CONT-011 logged")
    world.hits.onTreeContact = {}
    scan(4)
    check(world.masks[nodeOf(helper)] == CollisionFlag.VEHICLE + CollisionFlag.DEFAULT + CollisionFlag.TREE,
        "CONT-011 PASS-031 world collision comes back once clear")
end

function tests.tree_logged_once_while_passing_through()
    setup()
    local helper = makeVehicle("Courseplay", 0, 0)
    helper.aiActive = true
    local tree = makeWorldObject(0, 4.4)
    world.hits.onTreeContact = { tree }
    world.hits.onWorldContact = { tree }              -- still inside it: keeps passing through
    scan(6)
    check(stateOf(helper).ghostedWorld ~= nil, "test setup: passing through")
    check(logsMatching("Courseplay driving into a tree, passing through it.") == 1,
        "CONT-011 logged once, not again while it keeps passing through")
end

-- A tree 0.3 to 0.5 m away: in the tree box, not in the 0.3 m box that keeps world collision off
function tests.tree_just_outside_contact_box()
    setup()
    local helper = makeVehicle("Courseplay", 0, 0)
    helper.aiActive = true
    local solid = CollisionFlag.VEHICLE + CollisionFlag.DEFAULT + CollisionFlag.TREE
    local sets = 0                                    -- mask changes on the helper, also back and forth in one frame
    local setMask = setCollisionFilterMask
    setCollisionFilterMask = function(node, mask)
        if node == nodeOf(helper) then
            sets = sets + 1
        end
        setMask(node, mask)
    end
    world.hits.onTreeContact = { makeWorldObject(0, 4.4) }
    world.hits.onWorldContact = {}
    advance(6000)
    check(world.masks[nodeOf(helper)] == CollisionFlag.VEHICLE and sets == 1,
        "CONT-012 passes through world objects once and stays so while the tree is found")
    check(logsMatching("Courseplay driving into a tree, passing through it.") == 1, "CONT-012 CONT-011 logged once")
    world.hits.onTreeContact = {}
    scan(2)
    check(world.masks[nodeOf(helper)] == CollisionFlag.VEHICLE, "CONT-012 PASS-031 not while a tree was found within 1000 ms")
    scan()
    check(world.masks[nodeOf(helper)] == solid, "CONT-012 PASS-031 back once no tree was found for 1000 ms")
end

function tests.no_tree_log_when_already_passing_through()
    setup()
    local helper = makeADHelper("Helper", 0, 0)
    local wall = makeWorldObject(0, 9)
    world.hits.onWorldHit = { wall }
    world.hits.onWorldContact = { wall }
    check(runAD(2100, { helper })[helper] == false and stateOf(helper).ghostedWorld ~= nil,
        "test setup: passing through world objects in its path")
    local ghosted = stateOf(helper).ghostedWorld
    world.hits.onTreeContact = { makeWorldObject(0, 4.4) }
    runAD(1500, { helper })
    check(logsMatching("driving into a tree") == 0 and stateOf(helper).ghostedWorld == ghosted,
        "CONT-011 a helper already passing through world objects: nothing new, no tree log")
end

function tests.not_a_tree()
    setup()
    local helper = makeVehicle("Courseplay", 0, 0)
    helper.aiActive = true
    local trigger = makeWorldObject(0, 4)
    world.triggers[trigger] = true
    local other = makeVehicle("Other", 0, 9)
    local pallet = { components = { { node = newNode(0, 1, 0) } } }
    helper.spec_tensionBelts = { objectsToJoint = { [1] = { object = pallet } } }
    world.hits.onTreeContact = { trigger, nodeOf(other), pallet.components[1].node, 0, 4242 }
    scan(4)
    check(stateOf(helper).ghostedWorld == nil, "CONT-011 a trigger, a vehicle part or its load is no tree")
end

function tests.stale_tree_contact()
    setup()
    local helper = makeVehicle("Courseplay", 0, 0)
    helper.aiActive = true
    scan()                                           -- scans run 50 ms into every 500 ms here
    stateOf(helper).treeContact = g_time + 50 - 1100 -- 1100 ms old at the next scan
    scan()
    check(stateOf(helper).ghostedWorld == nil, "CONT-011 a tree found more than 1000 ms ago doesn't count")
    stateOf(helper).treeContact = g_time + 50 - 1000 -- 1000 ms old at the next scan
    scan()
    check(stateOf(helper).ghostedWorld ~= nil, "CONT-011 found within the last 1000 ms counts")
end

return tests

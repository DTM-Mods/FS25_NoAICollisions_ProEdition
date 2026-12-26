-- Engine stubs for the offline tests: just enough of FS25 for scripts/NoAICollisions.lua.
-- Positions turn with a yaw per node (world.yaw[node], radians, 0 = facing +z). Overlap checks record their
-- arguments and call back at once with the nodes the test puts in world.hits[<callback name>]: a list, or a
-- function(call) returning a list, so a test can answer per box or per helper.

world = {
    hits = {},         -- callback name -> list of nodes (or function(call) -> list) every overlap with that callback finds
    positions = {},    -- node -> { x, y, z }
    yaw = {},          -- node -> rotation around y (radians)
    objects = {},      -- node -> node object (vehicle)
    masks = {},        -- node -> collision filter mask
    groups = {},       -- node -> collision filter group
    triggers = {},     -- node -> true for trigger shapes
    notShapes = {},    -- node -> true for nodes that are not collision shapes (transform groups)
    children = {},     -- node -> list of child nodes
    pairCalls = {},    -- { n1, n2, enabled } for every setPairCollision call
    overlaps = {},     -- { callback, target, x, y, z, rx, ry, rz, ex, ey, ez, mask, radius, kind } for every overlap check
    logs = {},
    wheelMasks = {},   -- collision mask each WheelPhysics.updateBase call ran with
}

g_currentModName = "FS25_NoAICollisions_ProEdition"
g_time = 0
g_updateLoopIndex = 0
g_server = {}
g_modIsLoaded = { FS25_NoAICollisions_ProEdition = true }

CollisionFlag = { DEFAULT = 1, STATIC_OBJECT = 2, DYNAMIC_OBJECT = 4, TREE = 8, BUILDING = 16, VEHICLE = 32,
    TRAFFIC_VEHICLE = 64 }
ClassIds = { SHAPE = 1 }

local function log(level, fmt, ...)
    table.insert(world.logs, level .. ": " .. string.format(fmt, ...))
end
Logging = {
    info = function(...) log("info", ...) end,
    warning = function(...) log("warning", ...) end,
    error = function(...) log("error", ...) end,
}

modEventListeners = {}
function addModEventListener(listener) table.insert(modEventListeners, listener) end

MathUtil = {
    vector2Length = function(x, z) return math.sqrt(x * x + z * z) end,
    vector3Length = function(x, y, z) return math.sqrt(x * x + y * y + z * z) end,
}

-- GIANTS' Lua has bit32; the mod only checks that it is there
bit32 = {}

function entityExists(node) return node ~= nil and world.positions[node] ~= nil end
function getWorldTranslation(node)
    local p = world.positions[node]
    return p[1], p[2], p[3]
end
local function yawOf(node) return world.yaw[node] or 0 end
function localDirectionToWorld(node, x, y, z)
    local c, s = math.cos(yawOf(node)), math.sin(yawOf(node))
    return c * x + s * z, y, -s * x + c * z
end
function localToWorld(node, x, y, z)
    local p = world.positions[node]
    local wx, wy, wz = localDirectionToWorld(node, x, y, z)
    return p[1] + wx, p[2] + wy, p[3] + wz
end
function worldToLocal(node, x, y, z)
    local p = world.positions[node]
    local dx, dy, dz = x - p[1], y - p[2], z - p[3]
    local c, s = math.cos(yawOf(node)), math.sin(yawOf(node))
    return c * dx - s * dz, dy, s * dx + c * dz
end
function getWorldRotation(node) return 0, yawOf(node), 0 end

function getCollisionFilterMask(node) return world.masks[node] end
function setCollisionFilterMask(node, mask) world.masks[node] = mask end
function getCollisionFilterGroup(node) return world.groups[node] end
function setPairCollision(n1, n2, enabled) table.insert(world.pairCalls, { n1, n2, enabled }) end
function getHasClassId(node, classId) return classId == ClassIds.SHAPE and not world.notShapes[node] end
function getHasTrigger(node) return world.triggers[node] == true end
function getNumOfChildren(node) return #(world.children[node] or {}) end
function getChildAt(node, i) return world.children[node][i + 1] end

local function overlap(call)
    table.insert(world.overlaps, call)
    local hits = world.hits[call.callback] or {}
    if type(hits) == "function" then
        hits = hits(call) or {}
    end
    for _, node in ipairs(hits) do
        call.target[call.callback](call.target, node)
    end
end
function overlapBox(x, y, z, rx, ry, rz, ex, ey, ez, callback, target, mask)
    overlap({ kind = "box", x = x, y = y, z = z, rx = rx, ry = ry, rz = rz, ex = ex, ey = ey, ez = ez,
        callback = callback, target = target, mask = mask })
end
function overlapSphere(x, y, z, radius, callback, target, mask)
    overlap({ kind = "sphere", x = x, y = y, z = z, radius = radius, callback = callback, target = target, mask = mask })
end

g_currentMission = {
    vehicleSystem = { vehicles = {} },
    getNodeObject = function(self, node) return world.objects[node] end,
}

-- A one-unit vehicle with its root component at (x, 0, z), 3 m wide and 8 m long
local nextNode = 100
function newNode(x, y, z)
    nextNode = nextNode + 1
    world.positions[nextNode] = { x or 0, y or 0, z or 0 }
    return nextNode
end
function makeVehicle(name, x, z)
    local node = newNode(x, 0, z)
    local vehicle = { name = name, components = { { node = node } }, size = { width = 3, length = 8 } }
    vehicle.rootVehicle = vehicle
    world.objects[node] = vehicle
    world.masks[node] = CollisionFlag.VEHICLE + CollisionFlag.DEFAULT + CollisionFlag.TREE
    world.groups[node] = CollisionFlag.VEHICLE
    function vehicle:getChildVehicles()
        local list = { self }
        for _, child in ipairs(self.children or {}) do
            table.insert(list, child)
        end
        return list
    end
    function vehicle:getFullName() return self.name end
    function vehicle:getIsAIActive() return self.aiActive == true end
    function vehicle:getIsControlled() return self.controlled == true end
    function vehicle:getLastSpeed() return self.speed or 0 end
    table.insert(g_currentMission.vehicleSystem.vehicles, vehicle)
    return vehicle
end

-- A trailer or implement attached to `root`
function attachUnit(root, name, x, z)
    local unit = makeVehicle(name, x, z)
    unit.rootVehicle = root
    unit.getChildVehicles = nil
    root.children = root.children or {}
    table.insert(root.children, unit)
    return unit
end

-- A wheel with physics, on `vehicle`
function addWheel(vehicle, collisionMask)
    vehicle.spec_wheels = vehicle.spec_wheels or { wheels = {} }
    local wheel = { physics = { collisionMask = collisionMask } }
    table.insert(vehicle.spec_wheels.wheels, wheel)
    return wheel.physics
end

-- AutoDrive driving it; allowDriveThrough as Overdrive publishes it (nil = the official AutoDrive)
function makeADHelper(name, x, z, allowDriveThrough)
    local vehicle = makeVehicle(name, x, z)
    vehicle.adActive = true
    vehicle.ad = {
        allowDriveThrough = allowDriveThrough,
        stateModule = { isActive = function() return vehicle.adActive end },
        specialDrivingModule = { isStoppingVehicle = function() return vehicle.adHolding == true end },
    }
    vehicle.ad.collisionDetectionModule = { vehicle = vehicle }
    return vehicle
end

-- An AutoDrive route to map pin `pinId`: waypoints given as { x, z } pairs, `index` the current one
function setRoute(vehicle, pinId, points, index)
    local wayPoints = {}
    for i, p in ipairs(points) do
        wayPoints[i] = { x = p[1], z = p[2], id = (i == #points) and pinId or (1000 + i) }
    end
    vehicle.ad.drivePathModule = { getWayPoints = function() return wayPoints, index end }
end

-- Arrived at map pin `pinId`: AutoDrive has dropped the route and keeps the map marker as the current destination
function setArrived(vehicle, pinId, reached)
    vehicle.ad.drivePathModule = {
        getWayPoints = function() return nil, 0 end,
        isTargetReached = function() return reached ~= false end,
    }
    vehicle.ad.stateModule.getCurrentDestination = function() return pinId ~= nil and { id = pinId } or nil end
end

-- AutoDrive's and Courseplay's classes, which the mod hooks. Their sensors report world.detected.
world.detected = true
ADCollisionDetectionModule = {
    hasDetectedObstable = function(module, dt)
        module.detectedObstable = world.detected
        return world.detected
    end,
    checkReverseCollision = function(module)
        return world.detected
    end,
}
ADSpecialDrivingModule = {
    driveToPoint = function(module, dt, point, maxFollowSpeed, checkDynamicCollision)
        world.lastDriveToPoint = { checkDynamicCollision = checkDynamicCollision }
        return "driveToPoint result"
    end,
}
ProximityController = {
    -- stopped (speed 0) while world.detected, or controller.detected when the test sets it
    getDriveData = function(controller, maxSpeed, moveForwards)
        local detected = controller.detected
        if detected == nil then
            detected = world.detected
        end
        return 1, 2, true, detected and 0 or maxSpeed
    end,
}

-- The base game helper's collision trigger handler
AICollisionTriggerHandler = {}
function AICollisionTriggerHandler.setIsBlockedCallback(handler, callback)
    handler.isBlockedCallback = callback
end
function AICollisionTriggerHandler.setCollisionDistanceCallback(handler, callback)
    handler.distanceCallback = callback
end
function AICollisionTriggerHandler.update(handler, dt, movingDirection)
    handler.updates = (handler.updates or 0) + 1
end

-- The game's wheels: updateBase applies physics.collisionMask (recorded)
WheelPhysics = { COLLISION_MASK = 255 }
function WheelPhysics.updateBase(physics)
    table.insert(world.wheelMasks, physics.collisionMask)
end

function nodeOf(vehicle) return vehicle.components[1].node end

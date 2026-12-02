-- Shared helpers for the *_test.lua files (loaded after the stubs and the mod's script).

DT = 50

function check(condition, message)
    if not condition then
        error(message, 2)
    end
end

function near(a, b, eps)
    return a ~= nil and b ~= nil and math.abs(a - b) <= (eps or 1e-6)
end

function setup()
    NoAICollisions:loadMap("")
end

-- Advances the game clock by `ms` in frames of DT; each frame calls `perFrame()` (if given) and then the mod's update
function advance(ms, perFrame)
    for _ = 1, ms / DT do
        g_time = g_time + DT
        g_updateLoopIndex = g_updateLoopIndex + 1
        if perFrame ~= nil then
            perFrame()
        end
        NoAICollisions:update(DT)
    end
end

-- Every frame each AutoDrive helper in `helpers` asks its (hooked) collision check. Returns, per helper, what its
-- check said on the last frame (true = stops for the obstacle).
function runAD(ms, helpers)
    local last = {}
    advance(ms, function()
        for _, helper in ipairs(helpers) do
            last[helper] = ADCollisionDetectionModule.hasDetectedObstable(helper.ad.collisionDetectionModule, DT)
        end
    end)
    return last
end

function pairCalls(enabled, n1, n2)
    local n = 0
    for _, call in ipairs(world.pairCalls) do
        if call[3] == enabled and (n1 == nil or (call[1] == n1 and call[2] == n2) or (call[1] == n2 and call[2] == n1)) then
            n = n + 1
        end
    end
    return n
end

-- Pair collision between two nodes is off when it was switched off more often than on again
function pairOff(n1, n2)
    return pairCalls(false, n1, n2) > pairCalls(true, n1, n2)
end

function overlapsWith(callback, target)
    local list = {}
    for _, o in ipairs(world.overlaps) do
        if o.callback == callback and (target == nil or o.target == target) then
            table.insert(list, o)
        end
    end
    return list
end

function logsMatching(text)
    local n = 0
    for _, line in ipairs(world.logs) do
        if string.find(line, text, 1, true) then
            n = n + 1
        end
    end
    return n
end

function stateOf(vehicle)
    return NoAICollisions.aiStates[vehicle]
end

function countKeys(t)
    local n = 0
    for _ in pairs(t or {}) do
        n = n + 1
    end
    return n
end

-- A traffic car shape at (x, z): no node object, TRAFFIC_VEHICLE group, collides with vehicles
function makeTraffic(x, z)
    local node = newNode(x, 0, z)
    world.groups[node] = CollisionFlag.TRAFFIC_VEHICLE
    world.masks[node] = CollisionFlag.VEHICLE + CollisionFlag.DEFAULT + CollisionFlag.TRAFFIC_VEHICLE
    return node
end

-- A world object (tree, wall...) at (x, z): no node object
function makeWorldObject(x, z, mask)
    local node = newNode(x, 0, z)
    world.masks[node] = mask or 255
    return node
end

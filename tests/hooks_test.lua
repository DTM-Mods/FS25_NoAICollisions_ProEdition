-- Hooks into the helpers: docs/specs/hooks.md (HOOK). Every test runs in a fresh Lua runtime.

-- Counts the mod's decisions
local function countDecisions()
    local counter = { n = 0 }
    local original = NoAICollisions.shouldDriveOn
    NoAICollisions.shouldDriveOn = function(...)
        counter.n = counter.n + 1
        return original(...)
    end
    return counter
end

local tests = {}

function tests.class_in_a_mod_environment()
    local adClass = ADCollisionDetectionModule
    local originalCheck = adClass.hasDetectedObstable
    ADCollisionDetectionModule = nil
    FS25_AutoDrive = { ADCollisionDetectionModule = adClass }
    g_modIsLoaded.FS25_AutoDrive = true
    setup()
    check(adClass.hasDetectedObstable ~= originalCheck, "HOOK-001 a class inside a loaded mod's environment is hooked")
end

function tests.class_in_a_mod_that_is_not_loaded()
    local adClass = ADCollisionDetectionModule
    local originalCheck = adClass.hasDetectedObstable
    ADCollisionDetectionModule = nil
    FS25_AutoDrive = { ADCollisionDetectionModule = adClass }
    g_modIsLoaded.FS25_AutoDrive = false
    setup()
    check(adClass.hasDetectedObstable == originalCheck, "HOOK-001 a mod that isn't loaded is not searched")
    check(logsMatching("AutoDrive helpers will drive through") == 0, "HOOK-001 nothing logged for it")
end

function tests.hooked_at_load_map()
    local originalCheck = ADCollisionDetectionModule.hasDetectedObstable
    local originalDrive = ProximityController.getDriveData
    local originalUpdate = AICollisionTriggerHandler.update
    check(ADCollisionDetectionModule.hasDetectedObstable == originalCheck, "test setup")
    setup()
    check(ADCollisionDetectionModule.hasDetectedObstable ~= originalCheck and ProximityController.getDriveData ~= originalDrive
        and AICollisionTriggerHandler.update ~= originalUpdate, "HOOK-001 the hooks are installed at loadMap")
end

function tests.hooked_once_and_logged()
    setup()
    check(logsMatching("could be hooked") == 0, "HOOK-003 no warning when something was hooked")
    local hooks = { ADCollisionDetectionModule.hasDetectedObstable, ADCollisionDetectionModule.checkReverseCollision,
        ADSpecialDrivingModule.driveToPoint, ProximityController.getDriveData, AICollisionTriggerHandler.update,
        AICollisionTriggerHandler.setIsBlockedCallback, AICollisionTriggerHandler.setCollisionDistanceCallback }
    NoAICollisions:deleteMap()
    setup()
    local again = { ADCollisionDetectionModule.hasDetectedObstable, ADCollisionDetectionModule.checkReverseCollision,
        ADSpecialDrivingModule.driveToPoint, ProximityController.getDriveData, AICollisionTriggerHandler.update,
        AICollisionTriggerHandler.setIsBlockedCallback, AICollisionTriggerHandler.setCollisionDistanceCallback }
    for i = 1, #hooks do
        check(hooks[i] == again[i], "HOOK-002 each class is hooked only once (" .. i .. ")")
    end
    check(logsMatching("info: [FS25_NoAICollisions_ProEdition] AutoDrive helpers will drive through obstructions after 2 seconds (unless \"Drive through obstructions\" is off in AutoDrive Overdrive's vehicle settings).") == 1,
        "HOOK-002 AutoDrive logged once")
    check(logsMatching("info: [FS25_NoAICollisions_ProEdition] Courseplay helpers will drive through obstructions after 2 seconds.") == 1,
        "HOOK-002 Courseplay logged once")
    check(logsMatching("info: [FS25_NoAICollisions_ProEdition] Base game helpers will drive through obstructions after 2 seconds.") == 1,
        "HOOK-002 base game logged once")
    check(logsMatching("could be hooked") == 0, "HOOK-003 a second load hooks nothing new and logs no warning")
end

function tests.nothing_to_hook_warns()
    ADCollisionDetectionModule = nil
    ProximityController = nil
    AICollisionTriggerHandler = nil
    setup()
    check(logsMatching("warning: [FS25_NoAICollisions_ProEdition] No helper (base game, AutoDrive, Courseplay) could be hooked, helpers will not drive through obstructions.") == 1,
        "HOOK-003 a warning when no helper can be hooked")
    NoAICollisions:deleteMap()
    setup()
    check(logsMatching("could be hooked") == 2, "HOOK-003 still none hooked on the next load: it warns again")
end

function tests.autodrive_obstacle_check()
    setup()
    local helper = makeADHelper("Helper", 0, 0)
    local parked = makeVehicle("Parked", 0, 10)
    world.hits.onProbeHit = { nodeOf(parked) }
    local cdm = helper.ad.collisionDetectionModule
    check(runAD(1000, { helper })[helper] == true and cdm.detectedObstable == true,
        "HOOK-010 while waiting: the sensors' answer")
    check(runAD(1100, { helper })[helper] == false, "HOOK-010 while the mod drives on: false")
    check(cdm.detectedObstable == false, "HOOK-010 and detectedObstable is cleared")
end

function tests.autodrive_stuck_counts_as_blocked()
    setup()
    local helper = makeADHelper("Helper", 0, 0)
    local parked = makeVehicle("Parked", 0, 10)
    world.hits.onProbeHit = { nodeOf(parked) }
    world.detected = false
    local counter = countDecisions()
    local blockedAsked = 0
    local original = NoAICollisions.shouldDriveOn
    NoAICollisions.shouldDriveOn = function(self, vehicle, isBlocked, ...)
        if isBlocked then
            blockedAsked = blockedAsked + 1
        end
        return original(self, vehicle, isBlocked, ...)
    end
    runAD(2000, { helper })
    check(blockedAsked == 0, "test setup: not stuck yet")
    runAD(200, { helper })
    check(blockedAsked > 0 and counter.n > 0, "HOOK-010 stuck: the mod is asked as blocked")
end

function tests.autodrive_reverse_check()
    setup()
    local helper = makeADHelper("Helper", 0, 0)
    local parked = makeVehicle("Parked", 0, -10)
    world.hits.onProbeHit = { nodeOf(parked) }
    local answer
    advance(2000, function()
        answer = ADCollisionDetectionModule.checkReverseCollision(helper.ad.collisionDetectionModule)
    end)
    check(answer == true, "HOOK-011 while waiting: the check's answer")
    check(stateOf(helper).moveForwards == false, "HOOK-011 asked as a helper that reverses")
    local box = overlapsWith("onProbeHit", stateOf(helper))[1]
    check(box.z < 0, "HOOK-011 so its path is behind it")
    advance(100, function()
        answer = ADCollisionDetectionModule.checkReverseCollision(helper.ad.collisionDetectionModule)
    end)
    check(answer == false, "HOOK-011 while the mod drives on: false")
    world.detected = false
    advance(100, function()
        answer = ADCollisionDetectionModule.checkReverseCollision(helper.ad.collisionDetectionModule)
    end)
    check(answer == false, "HOOK-011 clear: the check's answer")
end

-- AutoDrive following a combine: driveToPoint every frame, then the obstacle check in the same frame
local function follow(helper, ms, checkDynamicCollision)
    local module = { vehicle = helper }
    local results = {}
    advance(ms, function()
        results.drive = ADSpecialDrivingModule.driveToPoint(module, DT, {}, 10, checkDynamicCollision)
        results.passed = world.lastDriveToPoint.checkDynamicCollision
        results.check = ADCollisionDetectionModule.hasDetectedObstable(helper.ad.collisionDetectionModule, DT)
    end)
    return results
end

function tests.autodrive_drive_to_point()
    setup()
    local helper = makeADHelper("Helper", 0, 0)
    local parked = makeVehicle("Parked", 0, 10)
    world.hits.onProbeHit = { nodeOf(parked) }
    local counter = countDecisions()
    local r = follow(helper, 1000, true)
    check(r.passed == true and r.drive == "driveToPoint result", "HOOK-012 while waiting it runs as asked")
    check(r.check == true, "HOOK-012 the obstacle check in the same frame gives the same answer")
    check(counter.n == 20, "HOOK-012 without asking the mod again (one decision per frame)")
    r = follow(helper, 1100, true)
    check(r.passed == false, "HOOK-012 while the mod drives on: collision checks off")
    check(helper.ad.collisionDetectionModule.detectedObstable == false, "HOOK-012 detectedObstable cleared")
end

function tests.autodrive_front_sensor()
    setup()
    local helper = makeADHelper("Helper", 0, 0)
    local parked = makeVehicle("Parked", 0, 10)
    world.hits.onProbeHit = { nodeOf(parked) }
    world.detected = false
    helper.ad.sensors = { frontSensor = { pollInfo = function() return true end } }
    local r = follow(helper, 1000, true)
    check(r.passed == true and r.check == true, "HOOK-012 the front sensor seeing something counts as blocked")
    r = follow(helper, 1100, true)
    check(r.passed == false, "HOOK-012 so it drives on after 2 s")
end

function tests.autodrive_drive_to_point_ignores_stuck()
    setup()
    local helper = makeADHelper("Helper", 0, 0)       -- speed 0: standing still while AutoDrive drives
    local parked = makeVehicle("Parked", 0, 10)
    world.hits.onProbeHit = { nodeOf(parked) }
    world.detected = false
    local r = follow(helper, 6000, true)
    check(r.passed == true and r.check == false and #world.pairCalls == 0,
        "HOOK-012 standing still doesn't count as blocked in driveToPoint: never driven on")
end

function tests.autodrive_drive_to_point_without_checks()
    setup()
    local helper = makeADHelper("Helper", 0, 0)
    local counter = countDecisions()
    local module = { vehicle = helper }
    g_time = g_time + DT
    local result = ADSpecialDrivingModule.driveToPoint(module, DT, {}, 10, false)
    check(counter.n == 0 and world.lastDriveToPoint.checkDynamicCollision == false and result == "driveToPoint result",
        "HOOK-012 collision checks off: runs as asked, the mod isn't asked")
end

local function courseplay()
    setup()
    local helper = makeVehicle("Courseplay", 0, 0)
    helper.aiActive = true
    local parked = makeVehicle("Parked", 0, 10)
    world.hits.onProbeHit = { nodeOf(parked) }
    local controller = { vehicle = helper, states = { NO_OBSTACLE = "no obstacle" }, stateCalls = {} }
    function controller:setState(state, reason) table.insert(self.stateCalls, { state, reason }) end
    local timers = {}
    for _, name in ipairs({ "blockingVehicle", "blockingObject", "showBlockedByObjectMessageTimer" }) do
        controller[name] = { resets = 0, reset = function(self) self.resets = self.resets + 1 end }
        timers[name] = controller[name]
    end
    InfoTextManager = { BLOCKED_BY_OBJECT = "blocked by object" }
    helper.resetInfoTexts = {}
    function helper:resetCpActiveInfoText(text) table.insert(self.resetInfoTexts, text) end
    return helper, controller, timers
end

function tests.courseplay_proximity_controller()
    local helper, controller, timers = courseplay()
    local r = {}
    advance(1000, function()
        r = { ProximityController.getDriveData(controller, 10, true) }
    end)
    check(r[4] == 0 and r[1] == 1 and r[2] == 2 and r[3] == true, "HOOK-020 while waiting: its answer unchanged")
    check(#controller.stateCalls == 0 and timers.blockingVehicle.resets == 0, "HOOK-020 nothing reset while waiting")
    advance(1100, function()
        r = { ProximityController.getDriveData(controller, 10, true) }
    end)
    check(r[4] == 10 and r[1] == 1 and r[2] == 2 and r[3] == true, "HOOK-020 while the mod drives on: the maximum speed")
    local last = controller.stateCalls[#controller.stateCalls]
    check(last ~= nil and last[1] == "no obstacle" and last[2] == "NoAICollisions: driving through obstruction",
        "HOOK-020 the state is set to NO_OBSTACLE")
    check(timers.blockingVehicle.resets > 0 and timers.blockingObject.resets > 0
        and timers.showBlockedByObjectMessageTimer.resets > 0, "HOOK-020 its blocking timers are reset")
    check(helper.resetInfoTexts[1] == "blocked by object", "HOOK-020 the blocked by object info text is cleared")
end

function tests.courseplay_not_blocked_at_zero_max_speed()
    local helper, controller = courseplay()
    local r = {}
    advance(3000, function()
        r = { ProximityController.getDriveData(controller, 0, true) }
    end)
    check(r[4] == 0 and #world.pairCalls == 0, "HOOK-020 a maximum speed of 0 is not blocked")
    controller.detected = false
    advance(3000, function()
        r = { ProximityController.getDriveData(controller, 10, true) }
    end)
    check(r[4] == 10 and #world.pairCalls == 0, "HOOK-020 driving: its answer unchanged")
    check(helper ~= nil, "test setup")
end

local function baseGame()
    setup()
    local helper = makeVehicle("Helper", 0, 0)
    helper.aiActive = true
    local parked = makeVehicle("Parked", 0, 10)
    world.hits.onProbeHit = { nodeOf(parked) }
    local handler = { vehicle = helper, isBlocked = true }
    local blocked, distances = {}, {}
    AICollisionTriggerHandler.setIsBlockedCallback(handler, function(isBlocked) table.insert(blocked, isBlocked) end)
    AICollisionTriggerHandler.setCollisionDistanceCallback(handler, function(distance) table.insert(distances, distance) end)
    return helper, handler, blocked, distances
end

function tests.base_game_helper()
    local helper, handler, blocked, distances = baseGame()
    advance(1000, function() AICollisionTriggerHandler.update(handler, DT, 1) end)
    check(handler.updates == 20, "HOOK-030 the handler's own update still runs")
    handler.isBlockedCallback(true)
    handler.distanceCallback(5)
    check(blocked[#blocked] == true and distances[#distances] == 5, "HOOK-030 while waiting: its answers unchanged")
    advance(1100, function() AICollisionTriggerHandler.update(handler, DT, 1) end)
    handler.isBlockedCallback(true)
    handler.distanceCallback(5)
    check(blocked[#blocked] == false, "HOOK-030 while the mod drives on: not blocked")
    check(distances[#distances] == math.huge, "HOOK-030 and an infinite distance")
end

function tests.base_game_handler_without_vehicle()
    setup()
    local counter = countDecisions()
    local handler = { isBlocked = true }
    local blocked = {}
    AICollisionTriggerHandler.setIsBlockedCallback(handler, function(isBlocked) table.insert(blocked, isBlocked) end)
    advance(3000, function() AICollisionTriggerHandler.update(handler, DT, 1) end)
    check(handler.updates == 60 and counter.n == 0,
        "HOOK-030 a handler without a vehicle is updated as usual, without asking the mod")
    handler.isBlockedCallback(true)
    check(#blocked == 1 and blocked[1] == true, "HOOK-030 its blocked callback is unchanged")
end

function tests.base_game_direction()
    local helper, handler = baseGame()
    g_time = g_time + DT
    AICollisionTriggerHandler.update(handler, DT, -1)
    check(stateOf(helper).moveForwards == false, "HOOK-030 a moving direction below 0 is reversing")
    g_time = g_time + DT
    AICollisionTriggerHandler.update(handler, DT, 0)
    check(stateOf(helper).moveForwards == true, "HOOK-030 a moving direction of 0 is forward")
    g_time = g_time + DT
    AICollisionTriggerHandler.update(handler, DT, nil)
    check(stateOf(helper).moveForwards == true, "HOOK-030 no moving direction is forward")
end

function tests.base_game_blocked_reported_on_change()
    local helper, handler, blocked = baseGame()
    advance(50, function() AICollisionTriggerHandler.update(handler, DT, 1) end)
    check(#blocked == 1 and blocked[1] == true, "HOOK-031 the first update reports its current answer (blocked)")
    advance(1950, function() AICollisionTriggerHandler.update(handler, DT, 1) end)
    check(#blocked == 1, "HOOK-031 nothing reported while nothing changes")
    advance(100, function() AICollisionTriggerHandler.update(handler, DT, 1) end)
    check(#blocked == 2 and blocked[2] == false, "HOOK-031 driving on starts: reported as not blocked at once")
    -- a helper waiting its turn shows up in the path: driving on ends while it is still blocked
    local queued = makeVehicle("Queued", 0, 16)
    queued.aiActive = true
    world.hits.onProbeHit = { nodeOf(queued) }
    advance(300, function() AICollisionTriggerHandler.update(handler, DT, 1) end)
    check(#blocked == 3 and blocked[3] == true, "HOOK-031 driving on ends: its current answer (blocked) at once")
    check(helper ~= nil, "test setup")
end

return tests

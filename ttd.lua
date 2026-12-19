-- Toilet Tower Defense: Macro Recorder/Player + Auto Skip + Auto Replay + Auto Vote + Auto Speed
-- Saved for Madium Executor (Workspace/TTD_Macro/main.lua & Scripts/TTD_Macro.lua)

repeat task.wait(0.1) until game:IsLoaded()

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")

local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
    task.wait(0.1)
    LocalPlayer = Players.LocalPlayer
end

-- Clean up previous instance on re-execute
if type(getgenv) == "function" then
    local env = getgenv()
    if type(env.__TTD_Macro_Cleanup) == "function" then
        pcall(env.__TTD_Macro_Cleanup)
    end
end

-- Wait for MultiboxFramework
local mf = require(ReplicatedStorage:WaitForChild("MultiboxFramework"))
while not mf.Loaded do
    task.wait(0.1)
end

local TroopBuilder = mf:WaitForModule("TroopBuilder")
local TroopDatas = mf.SharedSettings and mf.SharedSettings.TroopDatas or {}

-- ==========================================
-- FILESYSTEM & PERSISTENCE
-- ==========================================
local BASE_DIR = "TTD_Macro"
local MACRO_DIR = BASE_DIR .. "/macros"
local STATE_FILE = BASE_DIR .. "/state.json"
local MAIN_FILE = BASE_DIR .. "/main.lua"

local function ensureFolders()
    if type(isfolder) == "function" and type(makefolder) == "function" then
        if not isfolder(BASE_DIR) then makefolder(BASE_DIR) end
        if not isfolder(MACRO_DIR) then makefolder(MACRO_DIR) end
    end
end
ensureFolders()

local function safeReadJson(path)
    if type(isfile) ~= "function" or type(readfile) ~= "function" then return nil end
    if not isfile(path) then return nil end
    local ok, raw = pcall(readfile, path)
    if not ok or not raw or raw == "" then return nil end
    local ok2, data = pcall(function() return HttpService:JSONDecode(raw) end)
    return ok2 and data or nil
end

local function safeWriteJson(path, tbl)
    if type(writefile) ~= "function" then return false end
    ensureFolders()
    local ok, json = pcall(function() return HttpService:JSONEncode(tbl) end)
    if not ok then return false end
    return pcall(writefile, path, json)
end

local function sanitizeName(name)
    local s = tostring(name or ""):gsub("[^%w_%-%s]", ""):gsub("^%s+", ""):gsub("%s+$", "")
    if s == "" then s = "default_macro" end
    return s
end

local function getMacroPath(name)
    return MACRO_DIR .. "/" .. sanitizeName(name) .. ".json"
end

local function listSavedMacros()
    ensureFolders()
    local names = {}
    if type(listfiles) ~= "function" then return names end
    local ok, files = pcall(listfiles, MACRO_DIR)
    if not ok or type(files) ~= "table" then return names end
    for _, f in ipairs(files) do
        local fname = tostring(f):match("([^/\\]+)%.json$")
        if fname then
            table.insert(names, fname)
        end
    end
    table.sort(names)
    return names
end

-- ==========================================
-- STATE & CONFIG
-- ==========================================
local DifficultyChoices = {
    "Macro",
    "Easy",
    "Medium",
    "Hard",
    "Nightmare",
    "Abysmal",
    "AstroMode",
    "Endless",
}
local SpeedChoices = { 1.5, 2, 3 }

local State = {
    keepAlive = true,
    selectedMacro = "",
    autoPlay = false,
    autoSkip = true,
    autoReplay = true,
    autoVote = false,
    voteDifficulty = "Macro",
    autoSpeed = false,
    targetSpeed = 2,
}

do
    local saved = safeReadJson(STATE_FILE)
    if type(saved) == "table" then
        for k, v in pairs(saved) do
            if State[k] ~= nil then
                State[k] = v
            end
        end
    end
    State.keepAlive = true
end

local function saveState()
    safeWriteJson(STATE_FILE, State)
end
saveState()

-- ==========================================
-- GAME HELPERS
-- ==========================================
local function isInLobby()
    local il = ReplicatedStorage:FindFirstChild("IsLobby")
    return il ~= nil and il.Value == true
end

local function getMatchData()
    return ReplicatedStorage:FindFirstChild("MatchData")
end

local function getCurrentMapId()
    local md = getMatchData()
    local m = md and md:FindFirstChild("MapId")
    return (m and tostring(m.Value) ~= "" and tostring(m.Value)) or "UnknownMap"
end

local function getCurrentWave()
    local md = getMatchData()
    local w = md and md:FindFirstChild("CurrentWave")
    return (w and tonumber(w.Value)) or 0
end

local function getMoney()
    local ls = LocalPlayer:FindFirstChild("leaderstats")
    local m = ls and ls:FindFirstChild("Money")
    return (m and tonumber(m.Value)) or 0
end

local function getMaxSlots()
    return tonumber(LocalPlayer:GetAttribute("MAX_PLACEMENT_SLOTS")) or 15
end

local function getOwnedTroops()
    local troopsFolder = workspace:FindFirstChild("Troops")
    local list = {}
    if not troopsFolder then return list end
    for _, model in ipairs(troopsFolder:GetChildren()) do
        if model:IsA("Model") then
            local owner = model:FindFirstChild("TroopOwner")
            if owner and owner.Value == LocalPlayer then
                table.insert(list, model)
            end
        end
    end
    return list
end

local function getTroopLevel(model)
    local lvl = model and model:FindFirstChild("TroopLevel")
    return (lvl and tonumber(lvl.Value)) or 1
end

local function getTroopTarget(model)
    local tgt = model and model:FindFirstChild("TroopTarget")
    return tgt and tostring(tgt.Value) or "First"
end

local function getTroopPos(model)
    local ok, cf = pcall(function() return model:GetPivot() end)
    if ok and cf then return cf.Position end
    return nil
end

local function getPlacePrice(troopId)
    local td = TroopDatas[troopId]
    if td and tonumber(td.Price) then
        return tonumber(td.Price)
    end
    return nil
end

local function getUpgradePrice(model, curLevel)
    if not model then return nil end
    local td = TroopDatas[model.Name]
    if not td then return nil end
    local lvl = curLevel or getTroopLevel(model)
    local ok, price = pcall(function()
        if TroopBuilder and TroopBuilder.GetUpgradePrice then
            return TroopBuilder.GetUpgradePrice(model, td, lvl)
        elseif td.GetNextLevelPrice then
            return td.GetNextLevelPrice(lvl)
        end
        return nil
    end)
    if ok and type(price) == "number" then
        return price
    end
    return nil
end

-- ==========================================
-- RUNTIME FLAGS & HOOKS
-- ==========================================
local alive = true
local isRecording = false
local isPlaying = false
local isInternalFire = false

local activeMacro = {
    name = (State.selectedMacro ~= "" and State.selectedMacro) or getCurrentMapId(),
    mapId = getCurrentMapId(),
    difficulty = "",
    actions = {},
}

local recordedModelToIndex = {}
local nextRecordedIndex = 0
local abilityDebounce = {}
local statusText = "San sang"
local replayedThisMatch = false
local speedLocked = {}
local speedAttemptedThisMatch = false

local function setStatus(msg)
    statusText = tostring(msg)
end

-- Extract inner fireServer function from mf.Network.Fire so executor calls bypass IsVaild() stack check,
-- while NEVER hooking or modifying mf.Network.Fire itself!
local function findFireServerFn(fn, depth)
    if type(fn) ~= "function" or depth > 4 then return nil end
    local okC, consts = pcall(debug.getconstants, fn)
    if okC and type(consts) == "table" then
        local hasCreate, hasArgs = false, false
        for _, c in pairs(consts) do
            if c == "CreateEvent" then hasCreate = true end
            if c == "args" then hasArgs = true end
        end
        if hasCreate and hasArgs then
            return fn
        end
    end
    local okU, uvs = pcall(debug.getupvalues, fn)
    if okU and type(uvs) == "table" then
        for _, u in pairs(uvs) do
            if type(u) == "function" then
                local found = findFireServerFn(u, depth + 1)
                if found then return found end
            end
        end
    end
    return nil
end

local rawFireServer = findFireServerFn(mf.Network.Fire, 0) or mf.Network.Fire

local function internalFire(eventName, ...)
    isInternalFire = true
    local ok, err = pcall(rawFireServer, eventName, ...)
    isInternalFire = false
    if not ok then
        warn("[TTD_Macro] Network.Fire error:", eventName, err)
    end
    return ok
end

local ROTATION_ANGLES = { 0, -45, -90, -135, 180, 135, 90, 45 }

local function getRotationIndex(model)
    local ok, cf = pcall(function() return model:GetPivot() end)
    if not ok or not cf then return 1 end
    local _, ry, _ = cf:ToEulerAnglesYXZ()
    local deg = math.deg(ry)
    local bestIdx, bestDiff = 1, math.huge
    for i, ang in ipairs(ROTATION_ANGLES) do
        local diff = math.abs(((deg - ang + 180) % 360) - 180)
        if diff < bestDiff then
            bestDiff = diff
            bestIdx = i
        end
    end
    return bestIdx
end

local function roundPosVec(v)
    return Vector3.new(
        math.round(v.X * 10) / 10,
        math.round(v.Y * 10) / 10,
        math.round(v.Z * 10) / 10
    )
end

local function raycastGroundAt(posVec)
    local groundFolder = workspace:FindFirstChild("Ground")
    if not groundFolder then return nil end
    local rp = RaycastParams.new()
    rp.FilterType = Enum.RaycastFilterType.Include
    rp.FilterDescendantsInstances = { groundFolder }
    local res = workspace:Raycast(Vector3.new(posVec.X, posVec.Y + 12, posVec.Z), Vector3.new(0, -40, 0), rp)
    if res and res.Position then
        return roundPosVec(res.Position)
    end
    return nil
end

local function getGroundPosFromModel(model)
    local pos = getTroopPos(model)
    if not pos then return nil end
    local gPos = raycastGroundAt(pos)
    if gPos then
        return gPos
    end
    local hitbox = model:FindFirstChild("Hitbox")
    if hitbox and hitbox:IsA("BasePart") then
        return roundPosVec(Vector3.new(hitbox.Position.X, hitbox.Position.Y - hitbox.Size.Y / 2, hitbox.Position.Z))
    end
    return roundPosVec(pos)
end

local function findNearestModelToPos(posVec, troopId, excludedSet)
    local best, bestDist = nil, math.huge
    for _, m in ipairs(getOwnedTroops()) do
        if (not excludedSet or not excludedSet[m]) and (not troopId or m.Name == troopId) then
            local p = getTroopPos(m)
            if p then
                local dist = (Vector2.new(p.X, p.Z) - Vector2.new(posVec.X, posVec.Z)).Magnitude
                if dist <= 4.5 and dist < bestDist then
                    best = m
                    bestDist = dist
                end
            end
        end
    end
    return best
end

local function registerPreExistingUnit(model)
    if not model or recordedModelToIndex[model] then return recordedModelToIndex[model] end
    local pos = getGroundPosFromModel(model)
    if not pos then return nil end
    nextRecordedIndex += 1
    local idx = nextRecordedIndex
    recordedModelToIndex[model] = idx
    table.insert(activeMacro.actions, {
        type = "Place",
        unitIndex = idx,
        troopId = model.Name,
        pos = { pos.X, pos.Y, pos.Z },
        rot = getRotationIndex(model),
        cost = getPlacePrice(model.Name) or 0,
        wave = math.max(1, getCurrentWave()),
    })
    return idx
end

-- Built-in auto reload on teleport / Play Again (no AutoExecute folder required!)
local function armTeleportQueue(force)
    local env = (type(getgenv) == "function" and getgenv()) or _G
    if env.__TTD_Macro_TeleportArmed and not force then return end
    local qot = queue_on_teleport or queueonteleport
        or (syn and syn.queue_on_teleport)
        or (fluxus and fluxus.queue_on_teleport)
    if type(qot) == "function" then
        env.__TTD_Macro_TeleportArmed = true
        pcall(qot, [[
            repeat task.wait(0.2) until game:IsLoaded()
            local env = (type(getgenv) == "function" and getgenv()) or _G
            if env.__TTD_Macro_AutoReloadRan then return end
            if type(isfile) == "function" and isfile("TTD_Macro/main.lua") then
                if isfile("TTD_Macro/state.json") then
                    local ok, st = pcall(function()
                        return game:GetService("HttpService"):JSONDecode(readfile("TTD_Macro/state.json"))
                    end)
                    if ok and type(st) == "table" and st.keepAlive == false then
                        return
                    end
                end
                env.__TTD_Macro_AutoReloadRan = true
                local fn, err = loadstring(readfile("TTD_Macro/main.lua"))
                if fn then
                    fn()
                else
                    warn("[TTD_Macro] Auto reload failed:", err)
                end
            end
        ]])
    end
end
armTeleportQueue(false)

-- ==========================================
-- PURE INSTANCE/SIGNAL OBSERVER RECORDING (ZERO HOOKS)
-- ==========================================
local recordConns = {}

local function clearRecordConns()
    for _, c in ipairs(recordConns) do
        pcall(function() c:Disconnect() end)
    end
    recordConns = {}
end

local function watchTroopSignals(model, idx)
    local lvlObj = model:FindFirstChild("TroopLevel") or model:WaitForChild("TroopLevel", 3)
    if lvlObj then
        local lastLvl = tonumber(lvlObj.Value) or 1
        table.insert(recordConns, lvlObj:GetPropertyChangedSignal("Value"):Connect(function()
            if not alive or not isRecording or isPlaying then return end
            local newLvl = tonumber(lvlObj.Value) or 1
            if newLvl > lastLvl then
                local cost = getUpgradePrice(model, lastLvl) or 0
                for stepLvl = lastLvl + 1, newLvl do
                    local stepCost = getUpgradePrice(model, stepLvl - 1) or cost
                    table.insert(activeMacro.actions, {
                        type = "Upgrade",
                        unitIndex = idx,
                        targetLevel = stepLvl,
                        cost = stepCost,
                        wave = math.max(1, getCurrentWave()),
                    })
                    setStatus(string.format("Ghi #%d: Nang #%d -> Lv%d ($%d)", #activeMacro.actions, idx, stepLvl, stepCost))
                end
                lastLvl = newLvl
            end
        end))
    end

    local tgtObj = model:FindFirstChild("TroopTarget") or model:WaitForChild("TroopTarget", 3)
    if tgtObj then
        local lastTgt = tostring(tgtObj.Value)
        table.insert(recordConns, tgtObj:GetPropertyChangedSignal("Value"):Connect(function()
            if not alive or not isRecording or isPlaying then return end
            local newTgt = tostring(tgtObj.Value)
            if newTgt ~= lastTgt then
                lastTgt = newTgt
                table.insert(activeMacro.actions, {
                    type = "Target",
                    unitIndex = idx,
                    target = newTgt,
                    wave = math.max(1, getCurrentWave()),
                })
                setStatus(string.format("Ghi #%d: Target #%d -> %s", #activeMacro.actions, idx, newTgt))
            end
        end))
    end
end

local function startRecordingObservers()
    clearRecordConns()

    -- Watch existing troops if user started recording mid-match
    for _, model in ipairs(getOwnedTroops()) do
        if not recordedModelToIndex[model] then
            local idx = registerPreExistingUnit(model)
            if idx then
                watchTroopSignals(model, idx)
            end
        end
    end

    local troopsFolder = workspace:FindFirstChild("Troops") or workspace:WaitForChild("Troops", 10)
    if troopsFolder then
        table.insert(recordConns, troopsFolder.ChildAdded:Connect(function(child)
            if not alive or not isRecording or isPlaying or not child:IsA("Model") then return end
            task.spawn(function()
                local owner = child:FindFirstChild("TroopOwner") or child:WaitForChild("TroopOwner", 3)
                if not owner or owner.Value ~= LocalPlayer or not isRecording then return end
                if recordedModelToIndex[child] then return end

                local pos = getGroundPosFromModel(child)
                if not pos then return end
                nextRecordedIndex += 1
                local idx = nextRecordedIndex
                recordedModelToIndex[child] = idx

                local cost = getPlacePrice(child.Name) or 0
                local rot = getRotationIndex(child)
                table.insert(activeMacro.actions, {
                    type = "Place",
                    unitIndex = idx,
                    troopId = child.Name,
                    pos = { pos.X, pos.Y, pos.Z },
                    rot = rot,
                    cost = cost,
                    wave = math.max(1, getCurrentWave()),
                })
                setStatus(string.format("Ghi #%d: Dat %s ($%d)", #activeMacro.actions, child.Name, cost))
                watchTroopSignals(child, idx)
            end)
        end))

        table.insert(recordConns, troopsFolder.ChildRemoved:Connect(function(child)
            if not alive or not isRecording or isPlaying then return end
            local idx = recordedModelToIndex[child]
            if not idx then return end
            recordedModelToIndex[child] = nil
            local pg = LocalPlayer:FindFirstChild("PlayerGui")
            local finishVis = pg and pg:FindFirstChild("FinishUI") and pg.FinishUI:FindFirstChild("MatchFinish") and pg.FinishUI.MatchFinish.Visible
            if not isInLobby() and not finishVis then
                local w = math.max(1, getCurrentWave())
                table.insert(activeMacro.actions, {
                    type = "Sell",
                    unitIndex = idx,
                    wave = w,
                })
                setStatus(string.format("Ghi #%d: Ban #%d (Wave %d)", #activeMacro.actions, idx, w))
            end
        end))
    end

    -- Watch Difficulty Vote
    local function attachVoteFolder(vf)
        if not vf then return end
        local plrs = vf:FindFirstChild("Players") or vf:WaitForChild("Players", 5)
        if not plrs then return end
        local keyName = "Player_" .. tostring(LocalPlayer.UserId)
        local existing = plrs:FindFirstChild(keyName)
        if existing and existing:IsA("StringValue") and existing.Value ~= "" then
            activeMacro.difficulty = existing.Value
        end
        table.insert(recordConns, plrs.ChildAdded:Connect(function(c)
            if isRecording and c.Name == keyName and c:IsA("StringValue") then
                activeMacro.difficulty = c.Value
                setStatus("Da luu do kho: " .. c.Value)
            end
        end))
    end
    attachVoteFolder(ReplicatedStorage:FindFirstChild("VotingFolder"))
    table.insert(recordConns, ReplicatedStorage.ChildAdded:Connect(function(c)
        if isRecording and c.Name == "VotingFolder" then
            attachVoteFolder(c)
        end
    end))

    -- Watch Global Abilities in BottomBar
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    local abilitiesContainer = pg and pg:FindFirstChild("MainFrames") and pg.MainFrames:FindFirstChild("BottomBar") and pg.MainFrames.BottomBar:FindFirstChild("Abilities")
    if abilitiesContainer then
        local function hookAbilityFrame(frame)
            if not frame:IsA("Frame") or frame.Name == "AbilityTemplate" then return end
            task.spawn(function()
                local btn = frame:FindFirstChild("InteractiveButton") or frame:WaitForChild("InteractiveButton", 3)
                if btn and btn:IsA("GuiButton") and isRecording then
                    table.insert(recordConns, btn.Activated:Connect(function()
                        if not isRecording or isPlaying then return end
                        local cd = frame:FindFirstChild("Cooldown")
                        if cd and cd.Visible then return end
                        local now = os.clock()
                        if abilityDebounce[frame.Name] and now - abilityDebounce[frame.Name] < 0.6 then return end
                        abilityDebounce[frame.Name] = now
                        local w = math.max(1, getCurrentWave())
                        table.insert(activeMacro.actions, {
                            type = "Ability",
                            abilityId = frame.Name,
                            unitIndex = nil,
                            wave = w,
                        })
                        setStatus(string.format("Ghi #%d: Skill %s (Wave %d)", #activeMacro.actions, frame.Name, w))
                    end))
                end
            end)
        end
        for _, c in ipairs(abilitiesContainer:GetChildren()) do
            hookAbilityFrame(c)
        end
        table.insert(recordConns, abilitiesContainer.ChildAdded:Connect(hookAbilityFrame))
    end
end

-- ==========================================
-- MACRO PLAYBACK ENGINE (MONEY-DRIVEN QUEUE)
-- ==========================================
local playThread = nil

local function stopPlayback()
    isPlaying = false
    if playThread then
        pcall(task.cancel, playThread)
        playThread = nil
    end
end

local function startPlayback()
    if isPlaying then return end
    if isRecording then
        isRecording = false
    end

    if not activeMacro or type(activeMacro.actions) ~= "table" or #activeMacro.actions == 0 then
        setStatus("Macro trong! Hay ghi hoac chon macro")
        State.autoPlay = false
        saveState()
        return
    end

    isPlaying = true
    State.autoPlay = true
    saveState()

    playThread = task.spawn(function()
        -- Wait until out of lobby and voting ends
        while alive and isPlaying and (isInLobby() or (getMatchData() and getMatchData().Voting.Value > 0)) do
            setStatus("Dang cho vao tran / het Vote...")
            task.wait(0.4)
        end

        local actions = activeMacro.actions
        local spawnedUnits = {}
        local usedModels = {}
        local step = 1

        while alive and isPlaying and step <= #actions do
            if isInLobby() then break end
            local act = actions[step]
            local prefix = string.format("[%d/%d] ", step, #actions)

            if act.type == "Place" then
                local pos = Vector3.new(act.pos[1], act.pos[2], act.pos[3])
                local rot = act.rot or 1
                local cost = getPlacePrice(act.troopId) or act.cost or 0

                -- Check if unit already exists at target spot (e.g. resumed mid-match)
                local existing = findNearestModelToPos(pos, act.troopId, usedModels)
                if existing then
                    spawnedUnits[act.unitIndex] = existing
                    usedModels[existing] = true
                    step += 1
                else
                    while alive and isPlaying do
                        if getMoney() < cost then
                            setStatus(prefix .. string.format("Cho tien dat %s ($%d/$%d)", act.troopId, getMoney(), cost))
                            task.wait(0.25)
                        elseif #getOwnedTroops() >= getMaxSlots() then
                            setStatus(prefix .. string.format("Day slot (%d/%d), cho trong...", #getOwnedTroops(), getMaxSlots()))
                            task.wait(0.4)
                        else
                            break
                        end
                    end

                    if not alive or not isPlaying then break end

                    setStatus(prefix .. "Dang dat " .. act.troopId .. "...")
                    local snapshot = {}
                    for _, m in ipairs(getOwnedTroops()) do snapshot[m] = true end

                    local placePos = raycastGroundAt(pos) or pos
                    internalFire("TryPlaceTroop", act.troopId, placePos, rot)

                    local deadline = os.clock() + 1.6
                    local placedModel = nil
                    while os.clock() < deadline and alive and isPlaying do
                        placedModel = findNearestModelToPos(pos, act.troopId, snapshot)
                        if placedModel then break end
                        task.wait(0.08)
                    end

                    if placedModel then
                        spawnedUnits[act.unitIndex] = placedModel
                        usedModels[placedModel] = true
                        step += 1
                    else
                        -- Retry cleanly after short delay
                        task.wait(0.3)
                    end
                end

            elseif act.type == "Upgrade" then
                local model = spawnedUnits[act.unitIndex]
                if not model or not model.Parent then
                    task.wait(0.4)
                    model = spawnedUnits[act.unitIndex]
                end

                if not model or not model.Parent then
                    setStatus(prefix .. "Bo qua Upgrade (unit khong ton tai)")
                    step += 1
                else
                    local curLvl = getTroopLevel(model)
                    if act.targetLevel and curLvl >= act.targetLevel then
                        step += 1
                    else
                        local price = getUpgradePrice(model, curLvl)
                        if not price then
                            -- Already max level
                            step += 1
                        else
                            while alive and isPlaying and model.Parent do
                                if getMoney() >= price then break end
                                setStatus(prefix .. string.format("Cho tien nang #%d ($%d/$%d)", act.unitIndex, getMoney(), price))
                                task.wait(0.25)
                                price = getUpgradePrice(model, getTroopLevel(model)) or price
                            end

                            if not alive or not isPlaying then break end
                            if not model.Parent then
                                step += 1
                            else
                                local beforeLvl = getTroopLevel(model)
                                setStatus(prefix .. string.format("Dang nang #%d -> Lv%d...", act.unitIndex, beforeLvl + 1))
                                internalFire("UpgradeTroop", model)

                                local deadline = os.clock() + 1.8
                                local leveled = false
                                while os.clock() < deadline and alive and isPlaying do
                                    if not model.Parent or getTroopLevel(model) > beforeLvl then
                                        leveled = true
                                        break
                                    end
                                    task.wait(0.08)
                                end

                                if leveled then
                                    step += 1
                                else
                                    task.wait(0.3)
                                end
                            end
                        end
                    end
                end

            elseif act.type == "Target" then
                local model = spawnedUnits[act.unitIndex]
                if not model or not model.Parent then
                    step += 1
                else
                    local desired = tostring(act.target or "First")
                    local tries = 0
                    while alive and isPlaying and model.Parent and getTroopTarget(model) ~= desired and tries < 6 do
                        tries += 1
                        local prev = getTroopTarget(model)
                        setStatus(prefix .. string.format("Doi Target #%d -> %s", act.unitIndex, desired))
                        internalFire("ChangeTargetting", model)
                        local deadline = os.clock() + 1.2
                        while os.clock() < deadline and model.Parent and getTroopTarget(model) == prev do
                            task.wait(0.08)
                        end
                    end
                    step += 1
                end

            elseif act.type == "Sell" then
                local model = spawnedUnits[act.unitIndex]
                if not model or not model.Parent then
                    step += 1
                else
                    local waitWave = tonumber(act.wave) or 1
                    while alive and isPlaying and model.Parent and getCurrentWave() < waitWave do
                        setStatus(prefix .. string.format("Cho Wave %d de ban #%d (W%d)", waitWave, act.unitIndex, getCurrentWave()))
                        task.wait(0.4)
                    end
                    if not alive or not isPlaying then break end
                    if model.Parent then
                        setStatus(prefix .. "Dang ban #" .. tostring(act.unitIndex))
                        internalFire("SellTroop", model)
                        local deadline = os.clock() + 1.8
                        while os.clock() < deadline and model.Parent do
                            task.wait(0.08)
                        end
                    end
                    spawnedUnits[act.unitIndex] = nil
                    step += 1
                end

            elseif act.type == "Ability" then
                local waitWave = tonumber(act.wave) or 1
                while alive and isPlaying and getCurrentWave() < waitWave do
                    setStatus(prefix .. string.format("Cho Wave %d dung skill %s", waitWave, tostring(act.abilityId)))
                    task.wait(0.4)
                end
                if not alive or not isPlaying then break end

                if act.unitIndex then
                    local model = spawnedUnits[act.unitIndex]
                    if model and model.Parent then
                        internalFire("MatchAbilities_UseAbility", act.abilityId, model)
                    end
                else
                    internalFire("MatchAbilities_UseAbility", act.abilityId)
                end
                setStatus(prefix .. "Da dung skill " .. tostring(act.abilityId))
                task.wait(0.35)
                step += 1

            else
                step += 1
            end
        end

        if isPlaying then
            setStatus(string.format("Xong Macro (%d/%d) - Cho het tran", #actions, #actions))
            isPlaying = false
        end
    end)
end

-- ==========================================
-- BACKGROUND AUTOMATION LOOPS
-- ==========================================
local speedEventConn = nil
do
    local msc = ReplicatedStorage:FindFirstChild("MatchSpeedControl")
    if msc and msc:IsA("RemoteEvent") then
        speedEventConn = msc.OnClientEvent:Connect(function(code, _, arg3)
            if code == "Locked" or code == "NotLeader" then
                speedLocked[State.targetSpeed] = true
                setStatus("Toc do " .. tostring(State.targetSpeed) .. "x bi khoa: " .. tostring(arg3 or code))
            end
        end)
    end
end

local autoLoopThread = task.spawn(function()
    while alive do
        if not isInLobby() then
            local md = getMatchData()
            local pg = LocalPlayer:FindFirstChild("PlayerGui")

            -- 1. Auto Vote Difficulty
            if State.autoVote and md and md:FindFirstChild("Voting") and md.Voting.Value > 0 then
                local vf = ReplicatedStorage:FindFirstChild("VotingFolder")
                local playersFolder = vf and vf:FindFirstChild("Players")
                if playersFolder and not playersFolder:FindFirstChild("Player_" .. tostring(LocalPlayer.UserId)) then
                    local chosen = State.voteDifficulty
                    if chosen == "Macro" then
                        chosen = (activeMacro and activeMacro.difficulty ~= "" and activeMacro.difficulty) or "Easy"
                    end
                    -- Verify button exists & visible if VotingUI is loaded
                    local votingMain = pg and pg:FindFirstChild("VotingUI") and pg.VotingUI:FindFirstChild("VoteFrame")
                        and pg.VotingUI.VoteFrame:FindFirstChild("VoteMainFrame")
                        and pg.VotingUI.VoteFrame.VoteMainFrame:FindFirstChild("MainFrame")
                    local cardFrame = votingMain and votingMain:FindFirstChild(chosen)
                    if not votingMain or (cardFrame and cardFrame.Visible) then
                        internalFire("VoteMap", chosen)
                        setStatus("Auto Vote: " .. chosen)
                    end
                end
            end

            -- 2. Auto Skip Wave
            if State.autoSkip and md and md:FindFirstChild("Skip") then
                local canSkip = md.Skip:FindFirstChild("CanSkip")
                local votedPlayers = md.Skip:FindFirstChild("VotedPlayers")
                if canSkip and canSkip.Value == true then
                    if not votedPlayers or not votedPlayers:FindFirstChild(tostring(LocalPlayer.UserId)) then
                        internalFire("VoteSkipWave")
                    end
                end
            end

            -- 3. Auto Speed
            if State.autoSpeed and not speedAttemptedThisMatch and not speedLocked[State.targetSpeed] then
                local sm = ReplicatedStorage:FindFirstChild("SpeedMultiplier")
                local curSpeed = sm and sm.Value or 1
                if math.abs(curSpeed - State.targetSpeed) > 0.05 then
                    local msc = ReplicatedStorage:FindFirstChild("MatchSpeedControl")
                    if msc then
                        speedAttemptedThisMatch = true
                        msc:FireServer("SetSpeed", State.targetSpeed)
                    end
                else
                    speedAttemptedThisMatch = true
                end
            end

            -- 4. Auto Replay (Play Again)
            if State.autoReplay and not replayedThisMatch and pg then
                local finishUI = pg:FindFirstChild("FinishUI")
                local matchFinish = finishUI and finishUI:FindFirstChild("MatchFinish")
                if finishUI and finishUI.Enabled and matchFinish and matchFinish.Visible then
                    local finishFrame = matchFinish:FindFirstChild("MatchFinishFrame")
                    local endOpts = finishFrame and finishFrame:FindFirstChild("EndOptions")
                    local afterStatus = finishFrame and finishFrame:FindFirstChild("AfterMatchStatus")
                    local playAgainFrame = endOpts and endOpts:FindFirstChild("PlayAgain")
                    local playAgainBtn = playAgainFrame and playAgainFrame:FindFirstChild("ButtonFrame") and playAgainFrame.ButtonFrame:FindFirstChild("PlayAgainButton")
                    if playAgainFrame and playAgainFrame.Visible and playAgainBtn then
                        replayedThisMatch = true
                        State.keepAlive = true
                        saveState()
                        armTeleportQueue(true)
                        setStatus("Het tran -> Auto Play Again + Reload...")
                        task.wait(1.0)
                        if alive and State.autoReplay then
                            -- Use rawFireServer directly so IsVaild() never blocks PlayMatchAgain!
                            internalFire("PlayMatchAgain")

                            local waitDeadline = os.clock() + 8.0
                            local queueStarted = false
                            while os.clock() < waitDeadline and alive do
                                if afterStatus and afterStatus.Visible then
                                    queueStarted = true
                                    break
                                end
                                task.wait(0.25)
                            end

                            if queueStarted and alive then
                                setStatus("Dang vao tran moi (Tu dong load lai)...")
                            elseif not queueStarted and alive then
                                setStatus("Play Again khong phan hoi -> Thu ve Lobby hoac cho...")
                                if playAgainBtn.Parent and playAgainBtn.Text == "Cancel Play Again" and type(firesignal) == "function" then
                                    pcall(firesignal, playAgainBtn.Activated)
                                end
                            end
                        end
                    end
                end
            end
        end
        task.wait(0.45)
    end
end)

-- ==========================================
-- UI BUILDER
-- ==========================================
local guiParent = (type(gethui) == "function" and gethui()) or LocalPlayer:WaitForChild("PlayerGui")
local oldGui = guiParent:FindFirstChild("TTD_Macro_UI")
if oldGui then oldGui:Destroy() end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "TTD_Macro_UI"
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = guiParent

local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainFrame"
MainFrame.Size = UDim2.new(0, 290, 0, 390)
MainFrame.Position = UDim2.new(0, 20, 0.5, -195)
MainFrame.BackgroundColor3 = Color3.fromRGB(22, 25, 32)
MainFrame.BorderSizePixel = 0
MainFrame.Active = true
MainFrame.Parent = ScreenGui

local mc = Instance.new("UICorner")
mc.CornerRadius = UDim.new(0, 8)
mc.Parent = MainFrame

local ms = Instance.new("UIStroke")
ms.Color = Color3.fromRGB(60, 68, 86)
ms.Thickness = 1
ms.Parent = MainFrame

local TopBar = Instance.new("Frame")
TopBar.Size = UDim2.new(1, 0, 0, 30)
TopBar.BackgroundColor3 = Color3.fromRGB(31, 35, 45)
TopBar.BorderSizePixel = 0
TopBar.Parent = MainFrame

local tc = Instance.new("UICorner")
tc.CornerRadius = UDim.new(0, 8)
tc.Parent = TopBar

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -64, 1, 0)
Title.Position = UDim2.new(0, 10, 0, 0)
Title.BackgroundTransparency = 1
Title.Text = "TTD Macro & Auto"
Title.TextColor3 = Color3.fromRGB(238, 242, 250)
Title.Font = Enum.Font.GothamBold
Title.TextSize = 13
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Parent = TopBar

local MinBtn = Instance.new("TextButton")
MinBtn.Size = UDim2.new(0, 26, 0, 26)
MinBtn.Position = UDim2.new(1, -56, 0, 2)
MinBtn.BackgroundTransparency = 1
MinBtn.Text = "-"
MinBtn.TextColor3 = Color3.fromRGB(200, 210, 225)
MinBtn.Font = Enum.Font.GothamBold
MinBtn.TextSize = 16
MinBtn.Parent = TopBar

local CloseBtn = Instance.new("TextButton")
CloseBtn.Size = UDim2.new(0, 26, 0, 26)
CloseBtn.Position = UDim2.new(1, -28, 0, 2)
CloseBtn.BackgroundTransparency = 1
CloseBtn.Text = "X"
CloseBtn.TextColor3 = Color3.fromRGB(230, 95, 95)
CloseBtn.Font = Enum.Font.GothamBold
CloseBtn.TextSize = 13
CloseBtn.Parent = TopBar

-- Dragging
do
    local dragging, dragStart, startPos
    TopBar.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = MainFrame.Position
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - dragStart
            MainFrame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end)
    UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)
end

local Body = Instance.new("Frame")
Body.Size = UDim2.new(1, 0, 1, -30)
Body.Position = UDim2.new(0, 0, 0, 30)
Body.BackgroundTransparency = 1
Body.Parent = MainFrame

local minimized = false
MinBtn.MouseButton1Click:Connect(function()
    minimized = not minimized
    Body.Visible = not minimized
    MainFrame.Size = minimized and UDim2.new(0, 290, 0, 30) or UDim2.new(0, 290, 0, 390)
    MinBtn.Text = minimized and "+" or "-"
end)

local function addCorner(obj, r)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, r or 5)
    c.Parent = obj
end

local function makeBtn(parent, pos, size, text, bg)
    local b = Instance.new("TextButton")
    b.Position = pos
    b.Size = size
    b.BackgroundColor3 = bg or Color3.fromRGB(45, 50, 62)
    b.Text = text
    b.TextColor3 = Color3.fromRGB(238, 242, 250)
    b.Font = Enum.Font.GothamSemibold
    b.TextSize = 12
    b.AutoButtonColor = true
    b.Parent = parent
    addCorner(b, 5)
    return b
end

-- Info + Status Bar
local InfoLabel = Instance.new("TextLabel")
InfoLabel.Position = UDim2.new(0, 10, 0, 6)
InfoLabel.Size = UDim2.new(1, -20, 0, 20)
InfoLabel.BackgroundColor3 = Color3.fromRGB(30, 34, 43)
InfoLabel.Text = "Wave: 0 | $0 | 1x"
InfoLabel.TextColor3 = Color3.fromRGB(160, 210, 255)
InfoLabel.Font = Enum.Font.GothamSemibold
InfoLabel.TextSize = 11
InfoLabel.Parent = Body
addCorner(InfoLabel, 5)

local StatusLabel = Instance.new("TextLabel")
StatusLabel.Position = UDim2.new(0, 10, 0, 30)
StatusLabel.Size = UDim2.new(1, -20, 0, 22)
StatusLabel.BackgroundColor3 = Color3.fromRGB(28, 31, 39)
StatusLabel.Text = "Trang thai: San sang"
StatusLabel.TextColor3 = Color3.fromRGB(215, 225, 240)
StatusLabel.Font = Enum.Font.Gotham
StatusLabel.TextSize = 11
StatusLabel.TextTruncate = Enum.TextTruncate.AtEnd
StatusLabel.Parent = Body
addCorner(StatusLabel, 5)

-- Macro Name Box + Save + Delete
local NameBox = Instance.new("TextBox")
NameBox.Position = UDim2.new(0, 10, 0, 58)
NameBox.Size = UDim2.new(1, -118, 0, 28)
NameBox.BackgroundColor3 = Color3.fromRGB(34, 38, 48)
NameBox.PlaceholderText = "Ten macro..."
NameBox.Text = activeMacro.name
NameBox.TextColor3 = Color3.fromRGB(240, 245, 255)
NameBox.Font = Enum.Font.Gotham
NameBox.TextSize = 12
NameBox.ClearTextOnFocus = false
NameBox.Parent = Body
addCorner(NameBox, 5)

local SaveBtn = makeBtn(Body, UDim2.new(1, -104, 0, 58), UDim2.new(0, 48, 0, 28), "Luu", Color3.fromRGB(52, 102, 175))
local DelBtn = makeBtn(Body, UDim2.new(1, -52, 0, 58), UDim2.new(0, 42, 0, 28), "Xoa", Color3.fromRGB(150, 58, 58))

-- Macro Selector Dropdown
local DropBtn = makeBtn(Body, UDim2.new(0, 10, 0, 92), UDim2.new(1, -52, 0, 28), "Chon Macro...", Color3.fromRGB(38, 43, 54))
local RefreshBtn = makeBtn(Body, UDim2.new(1, -38, 0, 92), UDim2.new(0, 28, 0, 28), "↻", Color3.fromRGB(45, 52, 68))

local DropList = Instance.new("ScrollingFrame")
DropList.Position = UDim2.new(0, 10, 0, 122)
DropList.Size = UDim2.new(1, -20, 0, 120)
DropList.BackgroundColor3 = Color3.fromRGB(26, 29, 37)
DropList.BorderSizePixel = 0
DropList.ScrollBarThickness = 4
DropList.Visible = false
DropList.ZIndex = 30
DropList.Parent = Body
addCorner(DropList, 5)

local DropLayout = Instance.new("UIListLayout")
DropLayout.Padding = UDim.new(0, 2)
DropLayout.Parent = DropList

local MacroInfoLabel = Instance.new("TextLabel")
MacroInfoLabel.Position = UDim2.new(0, 10, 0, 124)
MacroInfoLabel.Size = UDim2.new(1, -20, 0, 18)
MacroInfoLabel.BackgroundTransparency = 1
MacroInfoLabel.Text = "Macro: 0 buoc | Map: -"
MacroInfoLabel.TextColor3 = Color3.fromRGB(170, 180, 195)
MacroInfoLabel.Font = Enum.Font.Gotham
MacroInfoLabel.TextSize = 11
MacroInfoLabel.TextXAlignment = Enum.TextXAlignment.Left
MacroInfoLabel.Parent = Body

local function updateMacroLabel()
    local diffStr = (activeMacro.difficulty and activeMacro.difficulty ~= "") and (" | " .. activeMacro.difficulty) or ""
    MacroInfoLabel.Text = string.format("Macro: %d buoc | %s%s", #activeMacro.actions, tostring(activeMacro.mapId or "-"), diffStr)
end

local function loadMacroByName(name)
    local loaded = safeReadJson(getMacroPath(name))
    if type(loaded) == "table" and type(loaded.actions) == "table" then
        activeMacro = loaded
        activeMacro.name = name
        NameBox.Text = name
        DropBtn.Text = name .. " ▼"
        State.selectedMacro = name
        saveState()
        updateMacroLabel()
        setStatus("Da tai macro: " .. name .. " (" .. #activeMacro.actions .. " buoc)")
        return true
    end
    return false
end

local function refreshMacroList()
    for _, c in ipairs(DropList:GetChildren()) do
        if c:IsA("TextButton") then c:Destroy() end
    end
    local items = listSavedMacros()
    if #items == 0 then
        local empty = makeBtn(DropList, UDim2.new(0, 0, 0, 0), UDim2.new(1, -6, 0, 24), "(Chua co macro)", Color3.fromRGB(35, 38, 46))
        empty.ZIndex = 31
    else
        for _, name in ipairs(items) do
            local item = makeBtn(DropList, UDim2.new(0, 0, 0, 0), UDim2.new(1, -6, 0, 24), name, Color3.fromRGB(40, 45, 56))
            item.ZIndex = 31
            item.MouseButton1Click:Connect(function()
                DropList.Visible = false
                loadMacroByName(name)
            end)
        end
    end
    DropList.CanvasSize = UDim2.new(0, 0, 0, DropLayout.AbsoluteContentSize.Y + 4)
end

DropBtn.MouseButton1Click:Connect(function()
    if not DropList.Visible then refreshMacroList() end
    DropList.Visible = not DropList.Visible
end)
RefreshBtn.MouseButton1Click:Connect(refreshMacroList)

SaveBtn.MouseButton1Click:Connect(function()
    local name = sanitizeName(NameBox.Text)
    NameBox.Text = name
    activeMacro.name = name
    if safeWriteJson(getMacroPath(name), activeMacro) then
        State.selectedMacro = name
        DropBtn.Text = name .. " ▼"
        saveState()
        refreshMacroList()
        setStatus("Da luu macro: " .. name)
    else
        setStatus("Loi khi luu macro!")
    end
end)

DelBtn.MouseButton1Click:Connect(function()
    local name = sanitizeName(NameBox.Text)
    local path = getMacroPath(name)
    if type(isfile) == "function" and type(delfile) == "function" and isfile(path) then
        pcall(delfile, path)
        if State.selectedMacro == name then
            State.selectedMacro = ""
            saveState()
        end
        DropBtn.Text = "Chon Macro..."
        refreshMacroList()
        setStatus("Da xoa macro: " .. name)
    else
        setStatus("Khong tim thay file de xoa")
    end
end)

-- Record & Play Controls
local RecBtn = makeBtn(Body, UDim2.new(0, 10, 0, 146), UDim2.new(0.5, -14, 0, 34), "● Ghi Macro", Color3.fromRGB(165, 58, 58))
local PlayBtn = makeBtn(Body, UDim2.new(0.5, 4, 0, 146), UDim2.new(0.5, -14, 0, 34), "▶ Chay Macro", Color3.fromRGB(46, 140, 88))

local function refreshButtonsUI()
    if isRecording then
        RecBtn.Text = string.format("■ Dung Ghi (%d)", #activeMacro.actions)
        RecBtn.BackgroundColor3 = Color3.fromRGB(205, 75, 40)
    else
        RecBtn.Text = "● Ghi Macro"
        RecBtn.BackgroundColor3 = Color3.fromRGB(165, 58, 58)
    end

    if isPlaying then
        PlayBtn.Text = "■ Dung Chay"
        PlayBtn.BackgroundColor3 = Color3.fromRGB(190, 120, 40)
    else
        PlayBtn.Text = "▶ Chay Macro"
        PlayBtn.BackgroundColor3 = Color3.fromRGB(46, 140, 88)
    end
end

RecBtn.MouseButton1Click:Connect(function()
    if isPlaying then
        stopPlayback()
        State.autoPlay = false
    end

    if not isRecording then
        local name = sanitizeName(NameBox.Text)
        NameBox.Text = name
        activeMacro = {
            name = name,
            mapId = getCurrentMapId(),
            difficulty = "",
            createdAt = os.time(),
            actions = {},
        }
        recordedModelToIndex = {}
        nextRecordedIndex = 0
        isRecording = true
        State.autoPlay = false
        saveState()
        startRecordingObservers()
        updateMacroLabel()
        setStatus("Dang ghi hanh dong... (Dat/Nang/Ban/Skill)")
    else
        isRecording = false
        clearRecordConns()
        local name = sanitizeName(NameBox.Text)
        activeMacro.name = name
        safeWriteJson(getMacroPath(name), activeMacro)
        State.selectedMacro = name
        DropBtn.Text = name .. " ▼"
        saveState()
        refreshMacroList()
        updateMacroLabel()
        setStatus(string.format("Da dung ghi & luu %d buoc!", #activeMacro.actions))
    end
    refreshButtonsUI()
end)

PlayBtn.MouseButton1Click:Connect(function()
    if isPlaying then
        stopPlayback()
        State.autoPlay = false
        saveState()
        setStatus("Da dung chay Macro")
    else
        startPlayback()
    end
    refreshButtonsUI()
end)

-- Automation Toggles
local AutoSkipBtn = makeBtn(Body, UDim2.new(0, 10, 0, 190), UDim2.new(1, -20, 0, 30), "", nil)
local AutoReplayBtn = makeBtn(Body, UDim2.new(0, 10, 0, 226), UDim2.new(1, -20, 0, 30), "", nil)

local AutoSpeedBtn = makeBtn(Body, UDim2.new(0, 10, 0, 262), UDim2.new(0.62, -12, 0, 30), "", nil)
local SpeedValBtn = makeBtn(Body, UDim2.new(0.62, 2, 0, 262), UDim2.new(0.38, -12, 0, 30), "", Color3.fromRGB(58, 95, 160))

local AutoVoteBtn = makeBtn(Body, UDim2.new(0, 10, 0, 298), UDim2.new(0.56, -12, 0, 30), "", nil)
local VoteDiffBtn = makeBtn(Body, UDim2.new(0.56, 2, 0, 298), UDim2.new(0.44, -12, 0, 30), "", Color3.fromRGB(90, 75, 155))

local ClearMacroBtn = makeBtn(Body, UDim2.new(0, 10, 0, 334), UDim2.new(1, -20, 0, 20), "Xoa buoc tam (Reset danh sach)", Color3.fromRGB(52, 56, 68))
ClearMacroBtn.TextSize = 11

local function refreshTogglesUI()
    local onColor = Color3.fromRGB(46, 135, 92)
    local offColor = Color3.fromRGB(50, 55, 68)

    AutoSkipBtn.Text = "Auto Skip Wave: " .. (State.autoSkip and "ON" or "OFF")
    AutoSkipBtn.BackgroundColor3 = State.autoSkip and onColor or offColor

    AutoReplayBtn.Text = "Auto Replay + Reload: " .. (State.autoReplay and "ON" or "OFF")
    AutoReplayBtn.BackgroundColor3 = State.autoReplay and onColor or offColor

    AutoSpeedBtn.Text = "Auto Speed: " .. (State.autoSpeed and "ON" or "OFF")
    AutoSpeedBtn.BackgroundColor3 = State.autoSpeed and onColor or offColor
    SpeedValBtn.Text = "Toc do: " .. tostring(State.targetSpeed) .. "x"

    AutoVoteBtn.Text = "Auto Vote: " .. (State.autoVote and "ON" or "OFF")
    AutoVoteBtn.BackgroundColor3 = State.autoVote and onColor or offColor
    VoteDiffBtn.Text = State.voteDifficulty == "Macro" and "Mode: Macro" or tostring(State.voteDifficulty)
end

AutoSkipBtn.MouseButton1Click:Connect(function()
    State.autoSkip = not State.autoSkip
    saveState()
    refreshTogglesUI()
end)

AutoReplayBtn.MouseButton1Click:Connect(function()
    State.autoReplay = not State.autoReplay
    saveState()
    refreshTogglesUI()
end)

AutoSpeedBtn.MouseButton1Click:Connect(function()
    State.autoSpeed = not State.autoSpeed
    speedAttemptedThisMatch = false
    saveState()
    refreshTogglesUI()
end)

SpeedValBtn.MouseButton1Click:Connect(function()
    local idx = table.find(SpeedChoices, State.targetSpeed) or 1
    idx = (idx % #SpeedChoices) + 1
    State.targetSpeed = SpeedChoices[idx]
    speedAttemptedThisMatch = false
    speedLocked[State.targetSpeed] = nil
    saveState()
    refreshTogglesUI()
end)

AutoVoteBtn.MouseButton1Click:Connect(function()
    State.autoVote = not State.autoVote
    saveState()
    refreshTogglesUI()
end)

VoteDiffBtn.MouseButton1Click:Connect(function()
    local idx = table.find(DifficultyChoices, State.voteDifficulty) or 1
    idx = (idx % #DifficultyChoices) + 1
    State.voteDifficulty = DifficultyChoices[idx]
    saveState()
    refreshTogglesUI()
end)

ClearMacroBtn.MouseButton1Click:Connect(function()
    if not isRecording and not isPlaying then
        activeMacro.actions = {}
        recordedModelToIndex = {}
        nextRecordedIndex = 0
        updateMacroLabel()
        setStatus("Da xoa danh sach buoc tam thoi")
    end
end)

-- ==========================================
-- CLEANUP & STARTUP RESTORE
-- ==========================================
local function cleanupAll()
    alive = false
    isRecording = false
    clearRecordConns()
    stopPlayback()
    if speedEventConn then
        pcall(function() speedEventConn:Disconnect() end)
        speedEventConn = nil
    end
    if autoLoopThread then
        pcall(task.cancel, autoLoopThread)
        autoLoopThread = nil
    end
    if ScreenGui and ScreenGui.Parent then
        ScreenGui:Destroy()
    end
end

if type(getgenv) == "function" then
    getgenv().__TTD_Macro_Cleanup = cleanupAll
end

CloseBtn.MouseButton1Click:Connect(function()
    State.keepAlive = false
    State.autoPlay = false
    saveState()
    cleanupAll()
end)

-- UI Updater loop
task.spawn(function()
    while alive do
        local sm = ReplicatedStorage:FindFirstChild("SpeedMultiplier")
        local curSpeed = sm and sm.Value or 1
        local waveStr = isInLobby() and "Lobby" or ("Wave " .. tostring(getCurrentWave()))
        InfoLabel.Text = string.format("%s | $%d | %sx | Troops %d/%d", waveStr, getMoney(), tostring(curSpeed), #getOwnedTroops(), getMaxSlots())
        StatusLabel.Text = statusText
        updateMacroLabel()
        refreshButtonsUI()
        task.wait(0.2)
    end
end)

-- Restore saved macro and auto-play after teleport
refreshMacroList()
refreshTogglesUI()

if State.selectedMacro ~= "" then
    loadMacroByName(State.selectedMacro)
end
updateMacroLabel()

if State.autoPlay and not isInLobby() and #activeMacro.actions > 0 then
    task.delay(1.0, function()
        if alive and State.autoPlay and not isPlaying then
            startPlayback()
        end
    end)
end

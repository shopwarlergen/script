--[[
    Kaitun Blox Fruits - Bản Đóng Gói All-in-One
    Ngày tạo: 2026-12-13 12:13:24
    An toàn nạp lại (Hot-Reload): Tự động chạy __KaitunCleanup() dọn phiên cũ trước khi khởi động.
    Cấu hình tùy chọn qua getgenv().Configs hoặc getgenv().KaitunConfig trước khi chạy script:
      - AutoHop = false (mặc định an toàn; hoặc bật Hop Fruits / Hop Near trong getgenv().Configs)
      - FPS Limit = 60 (có thể đặt 5..60; bay vẫn giữ đủ tốc độ ở FPS thấp)
      - HideNotifications = true (mặc định ẩn thông báo EXP/Thăng cấp giữa màn hình, tự khôi phục khi tắt)
      - AutoEatFruit = false (chỉ nhặt và cất trái vào rương, không tự ăn)
--]]

local Kaitun = {}
Kaitun.Version = '1.0.0-alpha'

-- ============================================================================
-- MODULE: 01_config_and_core.lua
-- ============================================================================
do
-- 01_config_and_core.lua
-- Quản lý Config hợp nhất, Hot-Reload Cleanup, FPS/SFX, Anti-AFK, WaterWalk và tiện ích chung

if not game:IsLoaded() then
	pcall(function()
		game.Loaded:Wait()
	end)
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local VirtualUser = game:GetService("VirtualUser")

local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
	task.wait(0.05)
	LocalPlayer = Players.LocalPlayer
end
LocalPlayer:WaitForChild("PlayerGui", 15)

local globalEnv = (type(getgenv) == "function" and getgenv()) or _G

-- ============================================================================
-- 1. HỆ THỐNG DỌN DẸP PHIÊN CŨ (HOT-RELOAD SAFE)
-- ============================================================================
if type(globalEnv.__KaitunCleanup) == "function" then
	pcall(globalEnv.__KaitunCleanup)
end

-- Dọn thêm dư âm từ script cũ nếu từng chạy
pcall(function()
	if type(globalEnv.EyeSpyhubCleanup) == "function" then
		pcall(globalEnv.EyeSpyhubCleanup)
	end
	if type(globalEnv.__KsHubCleanup) == "function" then
		pcall(globalEnv.__KsHubCleanup)
	end
end)

local SESSION_ID = HttpService:GenerateGUID(false)
globalEnv.KaitunSessionId = SESSION_ID

local Core = {
	SessionId = SESSION_ID,
	StartClock = os.clock(),
	StartUnix = os.time(),
	Connections = {},
	Threads = {},
	Instances = {},
	Tweens = {},
	CleanCallbacks = {},
	Logs = {},
	Status = {
		MainTask = "Đang khởi tạo hệ thống...",
		AuxTask = "Chờ kiểm tra dữ liệu",
		EngineState = "Khởi động",
		CurrentSea = 1,
		Running = true,
	},
}

function Core.IsValid()
	return globalEnv.KaitunSessionId == SESSION_ID
end

function Core.TrackConn(conn)
	if conn then
		table.insert(Core.Connections, conn)
	end
	return conn
end

function Core.TrackInstance(inst)
	if inst then
		table.insert(Core.Instances, inst)
	end
	return inst
end

function Core.TrackTween(tw)
	if tw then
		table.insert(Core.Tweens, tw)
	end
	return tw
end

function Core.OnCleanup(fn)
	if type(fn) == "function" then
		table.insert(Core.CleanCallbacks, fn)
	end
end

function Core.Log(level, tag, msg)
	local line = string.format("[%s][%s] %s", tostring(level), tostring(tag), tostring(msg))
	table.insert(Core.Logs, {
		Time = os.clock() - Core.StartClock,
		Level = level,
		Tag = tag,
		Text = msg,
	})
	if #Core.Logs > 80 then
		table.remove(Core.Logs, 1)
	end
	if level == "ERROR" or level == "WARN" then
		warn("[Kaitun] " .. line)
	else
		print("[Kaitun] " .. line)
	end
end

function Core.SpawnLoop(intervalSec, loopName, callback)
	local th = task.spawn(function()
		while Core.IsValid() do
			local ok, err = pcall(callback)
			if not ok then
				Core.Log("ERROR", loopName, err)
				task.wait(math.max(intervalSec, 1))
			else
				task.wait(intervalSec)
			end
		end
	end)
	table.insert(Core.Threads, th)
	return th
end

function Core.SetStatus(mainTask, auxTask, engineState)
	if mainTask ~= nil then
		Core.Status.MainTask = tostring(mainTask)
	end
	if auxTask ~= nil then
		Core.Status.AuxTask = tostring(auxTask)
	end
	if engineState ~= nil then
		Core.Status.EngineState = tostring(engineState)
	end
end

local function fullCleanup()
	if globalEnv.KaitunSessionId == SESSION_ID then
		globalEnv.KaitunSessionId = nil
	end

	for _, th in ipairs(Core.Threads) do
		pcall(function()
			task.cancel(th)
		end)
	end
	table.clear(Core.Threads)

	for _, conn in ipairs(Core.Connections) do
		pcall(function()
			conn:Disconnect()
		end)
	end
	table.clear(Core.Connections)

	for _, cb in ipairs(Core.CleanCallbacks) do
		pcall(cb)
	end
	table.clear(Core.CleanCallbacks)

	for _, tw in ipairs(Core.Tweens) do
		pcall(function()
			tw:Cancel()
		end)
	end
	table.clear(Core.Tweens)

	for _, inst in ipairs(Core.Instances) do
		pcall(function()
			if inst and inst.Parent then
				inst:Destroy()
			end
		end)
	end
	table.clear(Core.Instances)

	pcall(function()
		RunService:Set3dRenderingEnabled(true)
	end)
end

globalEnv.__KaitunCleanup = fullCleanup
Core.Cleanup = fullCleanup

-- ============================================================================
-- 2. CẤU HÌNH MẶC ĐỊNH & HỢP NHẤT CONFIG NGƯỜI DÙNG
-- ============================================================================
local DefaultConfig = {
	UI = true,
	AutoFarm = true,
	Team = "Pirates", -- "Pirates" hoặc "Marines"
	FastTween = true,
	TweenSpeed = 200,
	HeightOffset = 32,
	BossHeightOffset = 42,
	BringMob = true,
	BringRadius = 320,
	MaxBringCount = 6,
	AttackDelay = 0.025, -- Tốc độ Fast Attack (giây giữa mỗi nhịp đánh, ~40 hit/s)

	-- Tách riêng công tắc Hop & tự nạp lại khi đổi server
	AutoLoad = true,
	AutoHop = false,
	HopWhenIdle = false,
	HopFruits = false,
	HopNear = { Enabled = false, Distance = 500 },
	HopCooldownSec = 25,

	-- Tối ưu hiệu năng, Race V4 & Tự triệu hồi Boss sự kiện
	AutoRaceV4 = true,
	AutoSummonEventBosses = true,
	FpsBoost = true,
	FpsCap = 60,
	RemoveSFX = true,
	BlackScreen = false,
	HideNotifications = true, -- Ẩn thông báo EXP/Beli/Thông thạo giữa màn hình (PlayerGui.Notifications)

	-- Báo cáo tiến độ qua Discord Webhook (để trống URL để tắt)
	Webhook = { URL = "", Interval = 300 },

	-- Quản lý Beli & Trái ác quỷ theo đúng yêu cầu
	KeepBeliReserve = true,   -- Ưu tiên Haki & Võ trước, dư Beli mới vét kiếm/súng shop
	AutoRandomFruit = true,   -- Random trái khi dư Beli
	AutoStoreFruit = true,    -- Chỉ nhặt/cất vào túi, KHÔNG bao giờ tự ăn trái
	AutoEatFruit = false,     -- Tuyệt đối tắt theo yêu cầu người dùng
	AutoRaidFragments = true, -- Dùng trái rác đi Raid lấy Fragments khi thiếu
	AutoStats = true,         -- Thứ tự: Melee -> Defense -> Sword
	AutoRedeemCodes = true,   -- Tự nhập code x2 EXP

	["Buy Haki"] = {
		Skyjump = true,
		Buso = true,
		Soru = true,
		Observation = true,
	},

	-- Mục tiêu Nhiệm vụ & Tiến độ (hỗ trợ cả key ngắn và key đầy đủ)
	["Quest"] = {
		["Evo Race V1"] = true, -- Nâng từ V1 -> V2 (Alchemist 3 hoa)
		["Evo Race V2"] = true, -- Nâng từ V2 -> V3 (Arowe theo tộc)
		["RGB Haki"] = true,    -- Haki cầu vồng (5 Boss Sea 3)
		["Pull Lerver"] = true, -- Đảo Bí Ẩn + Kéo cần gạt Blue Gear
		["Saber"] = false,
		["Bartilo"] = true,
		["UnlockSea2"] = true,
		["UnlockSea3"] = true,
		["Godhuman"] = true,
		["Yama"] = true,
		["Tushita"] = true,
		["CDK"] = true,
		["SkullGuitar"] = true,
	},

	-- Tập trung hoàn thiện mục tiêu chính: Godhuman + CDK + Skull Guitar (các món phụ để tự cày sau)
	Sword = {
		"Yama",
		"Tushita",
		"Cursed Dual Katana",
	},

	Gun = {
		"Skull Guitar",
	},

	-- Các boss có đồ rớt ngoài danh sách nếu đang spawn sẵn vẫn tự đánh "may thì ra"
	FarmOpportunisticBosses = true,
	AutoFactory = true,
}

local function deepCopy(tbl)
	if type(tbl) ~= "table" then
		return tbl
	end
	local out = {}
	for k, v in pairs(tbl) do
		out[k] = deepCopy(v)
	end
	return out
end

local function mergeTable(dst, src)
	if type(src) ~= "table" then
		return dst
	end
	for k, v in pairs(src) do
		if v ~= nil then
			if type(dst[k]) == "table" and type(v) == "table" then
				-- Với mảng list (Sword/Gun) thì thay thế hoàn toàn nếu user cung cấp mảng
				if #v > 0 then
					dst[k] = deepCopy(v)
				else
					mergeTable(dst[k], v)
				end
			else
				dst[k] = deepCopy(v)
			end
		end
	end
	return dst
end

local function normalizeExternalAliases(dst, raw)
	if type(raw) ~= "table" then return end
	local map = {
		["FPS Limit"] = "FpsCap",
		["Boost FPS"] = "FpsBoost",
		["Auto Load"] = "AutoLoad",
		["Auto Active Race V4"] = "AutoRaceV4",
		["Hop Fruits"] = "HopFruits",
		["Hop Near"] = "HopNear",
		["Webhook"] = "Webhook",
		["RawUrl"] = "RawUrl",
	}
	for extKey, innerKey in pairs(map) do
		if raw[extKey] ~= nil then
			if type(dst[innerKey]) == "table" and type(raw[extKey]) == "table" then
				mergeTable(dst[innerKey], raw[extKey])
			else
				dst[innerKey] = deepCopy(raw[extKey])
			end
		end
	end
	if type(dst.HopNear) == "table" then
		if dst.HopNear.Enabled == nil and dst.HopNear.enabled ~= nil then
			dst.HopNear.Enabled = (dst.HopNear.enabled == true)
		end
		if dst.HopNear.Distance == nil and dst.HopNear.distance ~= nil then
			dst.HopNear.Distance = tonumber(dst.HopNear.distance) or 500
		end
	end
end

local prevRef = globalEnv.__KaitunConfigRef
local extConfig = nil
local configCandidates = {
	[1] = globalEnv.KaitunConfig,
	[2] = globalEnv.Configs,
	[3] = _G.Configs,
	[4] = globalEnv.Config,
	[5] = _G.Config,
	[6] = Config,
}
for idx = 1, 6 do
	local cand = configCandidates[idx]
	if type(cand) == "table" and cand ~= prevRef then
		extConfig = cand
		break
	end
end

local MergedConfig = deepCopy(DefaultConfig)
if type(extConfig) == "table" then
	mergeTable(MergedConfig, extConfig)
	normalizeExternalAliases(MergedConfig, extConfig)
end

-- Chốt cứng không tự ăn trái theo cam kết thiết kế
MergedConfig.AutoEatFruit = false

globalEnv.Config = MergedConfig
globalEnv.__KaitunConfigRef = MergedConfig
_G.Config = MergedConfig
Config = MergedConfig

Core.Config = MergedConfig
Core.RawScriptUrl = "https://raw.githubusercontent.com/shopwarlergen/script/main/KaitunBloxFruits_AllInOne.lua"
Core.UserConfigSnapshot = (type(extConfig) == "table") and deepCopy(extConfig) or nil

-- ============================================================================
-- 3. TIỆN ÍCH REMOTES AN TOÀN & BẢO VỆ RUNTIME
-- ============================================================================
function Core.GetCommF()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	local commF = remotes and remotes:FindFirstChild("CommF_")
	if commF and commF:IsA("RemoteFunction") then
		return commF
	end
	return nil
end

function Core.InvokeCommF(...)
	local commF = Core.GetCommF()
	if not commF then
		return false, "Missing CommF_"
	end
	local args = { ... }
	return pcall(function()
		return commF:InvokeServer(table.unpack(args))
	end)
end

function Core.GetSeaIndex()
	local mapAttr = workspace:GetAttribute("MAP")
	if mapAttr == "Sea2" then
		return 2
	elseif mapAttr == "Sea3" then
		return 3
	elseif mapAttr == "Sea1" then
		return 1
	end

	local pid = game.PlaceId
	if pid == 4442272183 or pid == 79091703265657 then
		return 2
	elseif pid == 7449423635 or pid == 100117331123089 then
		return 3
	end
	return 1
end

Core.Status.CurrentSea = Core.GetSeaIndex()

-- Vá lỗi Death effect khi Humanoid của quái bị xóa trước lúc hiệu ứng tới
local function installDeathEffectGuard()
	if type(hookfunction) ~= "function" then
		return
	end
	local effects = ReplicatedStorage:FindFirstChild("EffectContainer")
	local deathMod = effects and effects:FindFirstChild("Death")
	if not deathMod or not deathMod:IsA("ModuleScript") then
		return
	end
	if type(globalEnv.__KaitunDeathGuard) == "table" and globalEnv.__KaitunDeathGuard.Module == deathMod then
		return
	end
	local ok, handler = pcall(require, deathMod)
	if not ok or type(handler) ~= "function" then
		return
	end
	local orig
	orig = hookfunction(handler, function(payload, ...)
		local ch = type(payload) == "table" and payload.Character
		if typeof(ch) ~= "Instance"
			or not ch:IsA("Model")
			or not ch:FindFirstChild("Humanoid")
			or not ch:FindFirstChild("HumanoidRootPart")
			or not ch:FindFirstChild("Head") then
			return
		end
		return orig(payload, ...)
	end)
	globalEnv.__KaitunDeathGuard = { Module = deathMod }
end
pcall(installDeathEffectGuard)

-- Đảm bảo chọn phe nếu đang ở màn hình chọn Team
function Core.EnsureTeam()
	if LocalPlayer.Team ~= nil then
		return true
	end
	local targetTeam = (MergedConfig.Team == "Marines") and "Marines" or "Pirates"
	Core.InvokeCommF("SetTeam", targetTeam)
	if LocalPlayer.Team ~= nil then
		return true
	end
	local pg = LocalPlayer:FindFirstChild("PlayerGui")
	local ts = pg and pg:FindFirstChild("TeamSelection")
	if ts and ts.Enabled and type(firesignal) == "function" then
		local btnName = (targetTeam == "Marines") and "marine" or "pirate"
		local btn = ts:FindFirstChild(btnName, true)
		if btn and btn:IsA("GuiButton") then
			pcall(firesignal, btn.MouseButton1Click)
			pcall(firesignal, btn.Activated)
		end
	end
	return LocalPlayer.Team ~= nil
end

-- Tối ưu FPS, tắt tiếng ồn, màn hình đen, Anti-AFK và WaterWalk
function Core.ApplyEnvironmentSettings()
	if type(setfpscap) == "function" and tonumber(MergedConfig.FpsCap) then
		pcall(setfpscap, tonumber(MergedConfig.FpsCap))
	end

	pcall(function()
		RunService:Set3dRenderingEnabled(not (MergedConfig.BlackScreen == true))
	end)

	if MergedConfig.FpsBoost then
		pcall(function()
			local terrain = workspace:FindFirstChildOfClass("Terrain")
			if terrain then
				terrain.WaterWaveSize = 0
				terrain.WaterWaveSpeed = 0
				terrain.WaterReflectance = 0
				terrain.WaterTransparency = 0
			end
			Lighting.GlobalShadows = false
			Lighting.FogEnd = 9e9
			pcall(function() settings().Rendering.QualityLevel = Enum.QualityLevel.Level01 end)
		end)
		Core.TrackConn(workspace.DescendantAdded:Connect(function(inst)
			if inst:IsA("ParticleEmitter") or inst:IsA("Trail") then
				inst.Enabled = false
			end
		end))
	end

	if MergedConfig.RemoveSFX then
		local function muteSound(inst)
			if inst:IsA("Sound") then
				inst.Volume = 0
			end
		end
		Core.TrackConn(workspace.DescendantAdded:Connect(muteSound))
		-- Chỉ duyệt nhẹ SoundService/Characters thay vì quét toàn bộ 180k instance ngay frame đầu
		local soundSvc = game:GetService("SoundService")
		for _, d in ipairs(soundSvc:GetDescendants()) do
			if d:IsA("Sound") then
				d.Volume = 0
			end
		end
	end
end

local function installAntiAfk()
	Core.TrackConn(LocalPlayer.Idled:Connect(function()
		if not Core.IsValid() then
			return
		end
		pcall(function()
			VirtualUser:CaptureController()
			VirtualUser:ClickButton2(Vector2.new(0, 0))
		end)
	end))
end

local function startWaterWalk()
	local old = workspace:FindFirstChild("KaitunWaterWalk")
	if old then
		old:Destroy()
	end
	local pad = Core.TrackInstance(Instance.new("Part"))
	pad.Name = "KaitunWaterWalk"
	pad.Size = Vector3.new(2048, 1, 2048)
	pad.Transparency = 1
	pad.Anchored = true
	pad.CanCollide = false
	pad.Parent = workspace

	Core.TrackConn(RunService.Stepped:Connect(function()
		if not Core.IsValid() then
			return
		end
		local char = LocalPlayer.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hrp and hum and not hum.Sit and hrp.Position.Y <= 1.5 and hrp.Position.Y >= -45 then
			pad.CanCollide = true
			pad.Position = Vector3.new(hrp.Position.X, -4.5, hrp.Position.Z)
		else
			pad.CanCollide = false
		end
	end))
end

local function applyHideNotifications(enabled)
	local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
	if not pg then return end
	local sg = pg:FindFirstChild("Notifications")
	if sg and sg:IsA("ScreenGui") then
		sg.Enabled = not enabled
	end
end

local function installNotificationHider()
	local pg = LocalPlayer:WaitForChild("PlayerGui", 10)
	if not pg then return end

	local function bindGui(sg)
		if not sg or sg.Name ~= "Notifications" or not sg:IsA("ScreenGui") then return end
		if Config.HideNotifications then
			sg.Enabled = false
		end
		Core.TrackConn(sg:GetPropertyChangedSignal("Enabled"):Connect(function()
			if Core.IsValid() and Config.HideNotifications and sg.Enabled then
				sg.Enabled = false
			end
		end))
	end

	bindGui(pg:FindFirstChild("Notifications"))
	Core.TrackConn(pg.ChildAdded:Connect(bindGui))
	Core.OnCleanup(function()
		applyHideNotifications(false)
	end)
end

local function getHttpRequestFn()
	return (type(http_request) == "function" and http_request)
		or (type(request) == "function" and request)
		or (syn and type(syn.request) == "function" and syn.request)
		or (http and type(http.request) == "function" and http.request)
		or nil
end

local function startWebhookReporter()
	local wh = Config.Webhook
	local url = type(wh) == "table" and tostring(wh.URL or "") or ""
	if not string.match(url, "^https://discord%.com/api/webhooks/") and not string.match(url, "^https://discordapp%.com/api/webhooks/") then
		return
	end
	local reqFn = getHttpRequestFn()
	if not reqFn then return end

	local interval = math.max(tonumber(wh.Interval) or 300, 30)
	local lastSent = 0
	Core.SpawnLoop(5, "WebhookReporter", function()
		local now = os.clock()
		if now - lastSent < interval then return end
		local st = Kaitun.State
		if not st or not st.PlayerData or (st.PlayerData.Level or 0) <= 0 then return end
		lastSent = now

		local pd = st.PlayerData
		local sum = st.Checklist and st.Checklist.Summary
		local progStr = sum and string.format("Kiếm %d/%d • Súng %d/%d • Nhiệm vụ %d/%d",
			sum.SwordDone or 0, sum.SwordTotal or 0,
			sum.GunDone or 0, sum.GunTotal or 0,
			sum.QuestDone or 0, sum.QuestTotal or 0
		) or "Đang đồng bộ kho..."

		local payload = HttpService:JSONEncode({
			username = "Kaitun Blox Fruits",
			embeds = { {
				title = string.format("Báo cáo tiến độ • %s (Sea %d)", LocalPlayer.Name, pd.Sea or 1),
				color = 4894398,
				fields = {
					{ name = "Nhân vật", value = string.format("Lv.%d • Beli: %d • Frags: %d", pd.Level or 1, pd.Beli or 0, pd.Fragments or 0), inline = false },
					{ name = "Tộc & Trái", value = string.format("%s (V%d) • Trái: %s", tostring(pd.Race or "?"), pd.RaceGrade or 1, (pd.DevilFruit ~= "" and pd.DevilFruit) or "Không"), inline = true },
					{ name = "Trạng thái", value = tostring(Core.Status.MainTask), inline = false },
					{ name = "Bộ sưu tập", value = progStr, inline = false },
				},
			} },
		})
		pcall(reqFn, {
			Url = url,
			Method = "POST",
			Headers = { ["Content-Type"] = "application/json" },
			Body = payload,
		})
	end)
end

Core.ApplyEnvironmentSettings()
installNotificationHider()
installAntiAfk()
startWaterWalk()
startWebhookReporter()
task.spawn(Core.EnsureTeam)

Kaitun.Core = Core

end

-- ============================================================================
-- MODULE: 02_inventory_state.lua
-- ============================================================================
do
-- 02_inventory_state.lua
-- Đọc PlayerData, MaxLevel, Kho đồ (ItemReplicationService + CommF_), Mastery Võ, Stats, Haki, Codes

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

local Core = Kaitun.Core
local Config = Core.Config
local LocalPlayer = Players.LocalPlayer

local State = {
	MaxLevel = 2800,
	PlayerData = {
		Level = 1,
		Beli = 0,
		Fragments = 0,
		Points = 0,
		Race = "Human",
		RaceGrade = 1,
		DevilFruit = "",
		Sea = Core.GetSeaIndex(),
	},
	Inventory = {},      -- [normalizedKey] = { Name, Count, Type, Mastery, Price }
	Melees = {},         -- [meleeName] = mastery
	OwnedFruits = {},    -- list { Name, Count, Price }
	Checklist = {
		Quest = {},
		Sword = {},
		Gun = {},
		Summary = {
			QuestDone = 0, QuestTotal = 0,
			SwordDone = 0, SwordTotal = 0,
			GunDone = 0, GunTotal = 0,
		},
	},
	Haki = {
		Skyjump = false,
		Buso = false,
		Soru = false,
		Observation = false,
	},
	LastCodeRun = 0,
	LastHakiTry = {},
}

-- ============================================================================
-- 1. CHUẨN HÓA TÊN & ALIAS MAP (ĐỐI CHIẾU LIVE GAME V4634)
-- ============================================================================
local ItemAliases = {
	["smoke admiral"] = { "Flail", "Jitte", "Smoke Admiral" },
	["flail"] = { "Flail", "Jitte" },
	["jitte"] = { "Flail", "Jitte" },
	["skull guitar"] = { "Skull Guitar", "Soul Guitar" },
	["soul guitar"] = { "Skull Guitar", "Soul Guitar" },
	["venom bow"] = { "Venom Bow", "Serpent Bow" },
	["serpent bow"] = { "Venom Bow", "Serpent Bow" },
	["gravity blade"] = { "Gravity Blade", "Gravity Cane" },
	["gravity cane"] = { "Gravity Blade", "Gravity Cane" },
	["wardens sword"] = { "Wardens Sword", "Warden's Sword" },
	["warden's sword"] = { "Wardens Sword", "Warden's Sword" },
	["sanguine art"] = { "Sanguine Art", "SanguineArt" },
	["mink"] = { "Mink", "Rabbit" },
	["skypiea"] = { "Skypiea", "Angel" },
}

local MeleeOrder = {
	"Combat",
	"Black Leg",
	"Electro",
	"Fishman Karate",
	"Dragon Claw",
	"Superhuman",
	"Death Step",
	"Sharkman Karate",
	"Electric Claw",
	"Dragon Talon",
	"Godhuman",
	"Sanguine Art",
}

local function normalizeKey(name)
	return string.lower((tostring(name or ""):gsub("^%s*(.-)%s*$", "%1")))
end

-- Lấy MaxLevel động từ ReplicatedStorage.Util.LevelCap
do
	local ok, mod = pcall(function()
		local util = ReplicatedStorage:FindFirstChild("Util")
		local lc = util and util:FindFirstChild("LevelCap")
		return lc and require(lc) or nil
	end)
	if ok and type(mod) == "table" then
		local capOk, capVal = pcall(function()
			if type(mod.getMaxLevelCap) == "function" then
				return mod.getMaxLevelCap()
			elseif type(mod.getLevelCap) == "function" then
				return mod.getLevelCap()
			end
			return nil
		end)
		if capOk and tonumber(capVal) and tonumber(capVal) >= 2550 then
			State.MaxLevel = tonumber(capVal)
		end
	end
end

-- ============================================================================
-- 2. ĐỌC CHỈ SỐ NHÂN VẬT & RACE GRADE
-- ============================================================================
function State.RefreshPlayerData()
	local data = LocalPlayer:FindFirstChild("Data")
	local pd = State.PlayerData
	pd.Sea = Core.GetSeaIndex()
	Core.Status.CurrentSea = pd.Sea

	if data then
		for _, child in ipairs(data:GetChildren()) do
			if child:IsA("ValueBase") then
				pd[child.Name] = child.Value
			end
		end
	end

	pd.Level = tonumber(pd.Level) or 1
	pd.Beli = tonumber(pd.Beli) or 0
	pd.Fragments = tonumber(pd.Fragments) or 0
	pd.Points = tonumber(pd.Points) or 0
	pd.Race = tostring(pd.Race or "Human")

	-- Xác định Race Grade (V1 / V2 / V3 / V4)
	local grade = 1
	local raceObj = data and data:FindFirstChild("Race")
	local char = LocalPlayer.Character
	local bp = LocalPlayer:FindFirstChild("Backpack")

	if char and (char:FindFirstChild("RaceTransformed") or char:FindFirstChild("Awakened")) then
		grade = 4
	else
		local v3Skills = { "LastResort", "Agility", "Water Body", "Heavenly Blood", "Energy Core", "Berserk" }
		local hasV3Skill = false
		for _, skillName in ipairs(v3Skills) do
			if (bp and bp:FindFirstChild(skillName)) or (char and char:FindFirstChild(skillName)) then
				hasV3Skill = true
				break
			end
		end
		if hasV3Skill then
			grade = 3
		elseif raceObj and (raceObj:FindFirstChild("Evolved") or raceObj:GetAttribute("Evolved")) then
			grade = 2
		elseif State.RaceVerifiedGrade and State.RaceVerifiedGrade > 1 then
			grade = State.RaceVerifiedGrade
		end
	end
	pd.RaceGrade = grade
	return pd
end

-- ============================================================================
-- 3. ĐỌC KHO ĐỒ ĐA NGUỒN (ITEMREPLICATIONSERVICE + COMMF_ + BACKPACK)
-- ============================================================================
local irsModule, itemIdModule
do
	pcall(function()
		local m = ReplicatedStorage:FindFirstChild("ItemReplicationService")
		if m then irsModule = require(m) end
	end)
	pcall(function()
		local econ = ReplicatedStorage:FindFirstChild("Economy")
		local m = econ and econ:FindFirstChild("ItemId")
		if m then itemIdModule = require(m) end
	end)
end

local function upsertInvItem(inv, name, count, itemType, mastery, price)
	if not name or name == "" then
		return
	end
	local norm = normalizeKey(name)
	local existing = inv[norm]
	if not existing then
		inv[norm] = {
			Name = name,
			Count = tonumber(count) or 1,
			Type = tostring(itemType or "Item"),
			Mastery = tonumber(mastery) or 0,
			Price = tonumber(price) or 0,
		}
	else
		existing.Count = math.max(existing.Count, tonumber(count) or 1)
		existing.Mastery = math.max(existing.Mastery, tonumber(mastery) or 0)
		if price and price > existing.Price then
			existing.Price = price
		end
		if itemType and itemType ~= "" and existing.Type == "Item" then
			existing.Type = itemType
		end
	end
end

local function loadCachedMelees()
	if type(isfile) ~= "function" or type(readfile) ~= "function" then
		return
	end
	local path = "KaitunBloxFruits_" .. tostring(LocalPlayer.UserId) .. "_melees.json"
	if isfile(path) then
		local ok, decoded = pcall(function()
			return HttpService:JSONDecode(readfile(path))
		end)
		if ok and type(decoded) == "table" then
			for k, v in pairs(decoded) do
				State.Melees[k] = math.max(tonumber(State.Melees[k]) or 0, tonumber(v) or 0)
			end
		end
	end
end

local function saveCachedMelees()
	if type(writefile) ~= "function" then
		return
	end
	local path = "KaitunBloxFruits_" .. tostring(LocalPlayer.UserId) .. "_melees.json"
	pcall(function()
		writefile(path, HttpService:JSONEncode(State.Melees))
	end)
end

pcall(loadCachedMelees)

local fruitPriceCache = nil
local function getFruitPrice(fruitKey)
	if not fruitPriceCache then
		fruitPriceCache = {}
		pcall(function()
			local shopMod = ReplicatedStorage:FindFirstChild("Shop")
			local shopTbl = shopMod and require(shopMod)
			if type(shopTbl) == "table" and type(shopTbl.LEGACY_BELI_ITEMS) == "table" then
				for k, v in pairs(shopTbl.LEGACY_BELI_ITEMS) do
					if type(v) == "table" and tonumber(v.Price) then
						fruitPriceCache[normalizeKey(k)] = tonumber(v.Price)
					end
				end
			end
		end)
		if not next(fruitPriceCache) then
			local ok, list = Core.InvokeCommF("GetFruits", false)
			if ok and type(list) == "table" then
				for _, entry in ipairs(list) do
					if type(entry) == "table" and entry.Name and tonumber(entry.Price) then
						fruitPriceCache[normalizeKey(entry.Name)] = tonumber(entry.Price)
					end
				end
			end
		end
	end
	local norm = normalizeKey(fruitKey)
	if fruitPriceCache[norm] then
		return fruitPriceCache[norm]
	end
	local short = norm:gsub("%-.*", "")
	if short ~= "" and fruitPriceCache[short .. "-" .. short] then
		return fruitPriceCache[short .. "-" .. short]
	end
	return 0
end

local ProtectedTrevorFruits = {
	["buddha-buddha"] = true,
	["buddha fruit"] = true,
	["portal-portal"] = true,
	["portal fruit"] = true,
}

function State.RefreshInventory()
	local inv = {}
	local ownedFruits = {}
	local seenFruits = {}

	local function addOwnedFruit(fName, count, price)
		local norm = normalizeKey(fName)
		if norm == "" or seenFruits[norm] then return end
		seenFruits[norm] = true
		local short = tostring(fName):gsub("%-.*", "")
		table.insert(ownedFruits, {
			Name = tostring(fName),
			Short = short,
			Count = tonumber(count) or 1,
			Price = tonumber(price) or 0,
		})
	end

	-- Nguồn 1: ItemReplicationService + Economy.ItemId
	if irsModule and itemIdModule and itemIdModule._IDS then
		pcall(function()
			local unwrapped = itemIdModule._IDS:unwrap()
			if type(unwrapped) ~= "table" then
				return
			end
			for _, entry in ipairs(unwrapped) do
				local id = entry and entry.Id
				if type(id) == "table" and id.ItemId then
					local isOwned = irsModule:ReadItem(irsModule.KEYS.IS_OWNED, id.ItemId)
					local qty = tonumber(irsModule:ReadItem(irsModule.KEYS.QUANTITY, id.ItemId)) or 0
					local mas = tonumber(irsModule:ReadItem(irsModule.KEYS.MASTERY, id.ItemId)) or 0
					if isOwned == true or qty > 0 then
						local key = id.StorageKey or entry.Name or tostring(id.ItemId)
						local itemPrice = 0
						if id.Type == "PhysicalMoveset" then
							itemPrice = getFruitPrice(key)
						end
						upsertInvItem(inv, key, math.max(qty, 1), id.Type or "Item", mas, itemPrice)
						-- Hỗ trợ map tên ngắn cho Trái ác quỷ (vd "Rocket-Rocket" -> "Rocket Fruit") và nạp State.OwnedFruits
						if id.Type == "PhysicalMoveset" then
							local short = tostring(key):gsub("%-.*", "")
							if short ~= "" then
								upsertInvItem(inv, short .. " Fruit", math.max(qty, 1), "Blox Fruit", mas, itemPrice)
							end
							addOwnedFruit(key, math.max(qty, 1), itemPrice)
						end
					end
				end
			end
		end)
	end

	-- Nguồn 2: CommF_ getInventoryWeapons & getInventory
	for _, remoteCmd in ipairs({ "getInventoryWeapons", "getInventory" }) do
		local ok, resp = Core.InvokeCommF(remoteCmd)
		if ok and type(resp) == "table" then
			for _, item in pairs(resp) do
				if type(item) == "table" and item.Name then
					upsertInvItem(inv, item.Name, item.Count or 1, item.Type or "Item", item.Mastery or 0, item.Value or item.Price or 0)
				end
			end
		end
	end

	-- Nguồn 3: CommF_ getInventoryFruits
	local okF, fruitsResp = Core.InvokeCommF("getInventoryFruits")
	if okF and type(fruitsResp) == "table" then
		for _, f in pairs(fruitsResp) do
			if type(f) == "table" and f.Name then
				local fName = tostring(f.Name)
				local price = tonumber(f.Price) or getFruitPrice(fName)
				local count = tonumber(f.Count) or 1
				upsertInvItem(inv, fName, count, "Blox Fruit", 0, price)
				local short = fName:gsub("%-.*", "")
				upsertInvItem(inv, short .. " Fruit", count, "Blox Fruit", 0, price)
				addOwnedFruit(fName, count, price)
			end
		end
	end

	-- Nguồn 4: Công cụ trực tiếp trên Character & Backpack (lọc bỏ ConsoleTool giả)
	for _, container in ipairs({ LocalPlayer:FindFirstChild("Backpack"), LocalPlayer.Character }) do
		if container then
			for _, tool in ipairs(container:GetChildren()) do
				if tool:IsA("Tool") and not tool:GetAttribute("ConsoleTool") and not (tool.Name == "Tool" and tool.ToolTip == "") then
					local lvObj = tool:FindFirstChild("Level")
					local mas = (lvObj and tonumber(lvObj.Value)) or 0
					local tType = (tool.ToolTip ~= "" and tool.ToolTip) or "Tool"
					upsertInvItem(inv, tool.Name, 1, tType, mas, 0)
				end
			end
		end
	end

	State.Inventory = inv
	State.OwnedFruits = ownedFruits

	-- Cập nhật Mastery Võ & Kiểm tra Haki
	local meleesChanged = false
	for _, mName in ipairs(MeleeOrder) do
		local item = inv[normalizeKey(mName)]
		if item then
			local prev = State.Melees[mName] or -1
			if item.Mastery > prev then
				State.Melees[mName] = item.Mastery
				meleesChanged = true
			elseif prev < 0 then
				State.Melees[mName] = item.Mastery
				meleesChanged = true
			end
		end
	end
	if meleesChanged then
		saveCachedMelees()
	end

	local bp = LocalPlayer:FindFirstChild("Backpack")
	local char = LocalPlayer.Character
	State.Haki.Skyjump = ((bp and bp:FindFirstChild("Skyjump")) or (char and char:FindFirstChild("Skyjump")) or inv["geppo"] or inv["skyjump"]) ~= nil
	State.Haki.Soru = ((bp and bp:FindFirstChild("Soru")) or (char and char:FindFirstChild("Soru")) or inv["soru"]) ~= nil
	State.Haki.Buso = ((char and char:FindFirstChild("HasBuso")) or (bp and bp:FindFirstChild("HasBuso")) or inv["buso"]) ~= nil
	State.Haki.Observation = ((bp and bp:FindFirstChild("Ken")) or (char and char:FindFirstChild("Ken")) or LocalPlayer:GetAttribute("HasKen") or inv["ken"] or inv["observation"]) ~= nil

	return inv
end

function State.GetItem(name)
	local norm = normalizeKey(name)
	if State.Inventory[norm] then
		return State.Inventory[norm]
	end
	local aliases = ItemAliases[norm]
	if aliases then
		for _, alias in ipairs(aliases) do
			local hit = State.Inventory[normalizeKey(alias)]
			if hit then
				return hit
			end
		end
	end
	return nil
end

function State.HasItem(name)
	return State.GetItem(name) ~= nil
end

function State.GetItemCount(name)
	local item = State.GetItem(name)
	return item and item.Count or 0
end

function State.GetMastery(name)
	local item = State.GetItem(name)
	if item and item.Mastery and item.Mastery > 0 then
		return item.Mastery
	end
	return tonumber(State.Melees[name]) or 0
end

function State.PickTrevorFruit()
	local best = nil
	for _, f in ipairs(State.OwnedFruits or {}) do
		local price = tonumber(f.Price) or 0
		local norm = normalizeKey(f.Name)
		if price >= 1000000 and price < 2000000 and not ProtectedTrevorFruits[norm] then
			if not best or price < best.Price then
				best = f
			end
		end
	end
	return best
end

-- ============================================================================
-- 4. BẢNG CHECKLIST TIẾN ĐỘ (QUEST / SWORD / GUN)
-- ============================================================================
function State.RefreshChecklist()
	local qCfg = Config.Quest or {}
	local qList = {}
	local qDone, qTotal = 0, 0

	local function addQ(key, label, done)
		if qCfg[key] ~= false then
			qTotal += 1
			if done then qDone += 1 end
			table.insert(qList, { Key = key, Label = label, Done = done })
		end
	end

	local pd = State.PlayerData
	addQ("Saber", "Saber Puzzle", State.HasItem("Saber"))
	addQ("UnlockSea2", "Mở khóa Sea 2", pd.Sea >= 2 or pd.Level >= 700 and State.Sea2Unlocked == true)
	addQ("Bartilo", "Bartilo & Don Swan", State.BartiloDone == true or State.HasItem("Warrior Helmet"))
	addQ("Evo Race V1", "Nâng Race V2", pd.RaceGrade >= 2)
	addQ("Evo Race V2", "Nâng Race V3", pd.RaceGrade >= 3)
	addQ("UnlockSea3", "Mở khóa Sea 3", pd.Sea >= 3)
	addQ("Godhuman", "Võ Godhuman", State.HasItem("Godhuman"))
	addQ("Yama", "Kiếm Yama", State.HasItem("Yama") or State.HasItem("Cursed Dual Katana"))
	addQ("Tushita", "Kiếm Tushita", State.HasItem("Tushita") or State.HasItem("Cursed Dual Katana"))
	addQ("CDK", "Cursed Dual Katana", State.HasItem("Cursed Dual Katana"))
	addQ("SkullGuitar", "Skull Guitar", State.HasItem("Skull Guitar"))
	addQ("RGB Haki", "RGB Haki (Cầu vồng)", State.HasRGBHaki == true)
	addQ("Pull Lerver", "Pull Lever (Blue Gear)", State.HasBlueGear == true)

	local sList, gList = {}, {}
	local sDone, sTotal, gDone, gTotal = 0, 0, 0, 0

	for _, swordName in ipairs(Config.Sword or {}) do
		sTotal += 1
		local done = State.HasItem(swordName)
		if done then sDone += 1 end
		table.insert(sList, { Name = swordName, Done = done })
	end

	for _, gunName in ipairs(Config.Gun or {}) do
		gTotal += 1
		local done = State.HasItem(gunName)
		if done then gDone += 1 end
		table.insert(gList, { Name = gunName, Done = done })
	end

	State.Checklist = {
		Quest = qList,
		Sword = sList,
		Gun = gList,
		Summary = {
			QuestDone = qDone, QuestTotal = qTotal,
			SwordDone = sDone, SwordTotal = sTotal,
			GunDone = gDone, GunTotal = gTotal,
		},
	}
	return State.Checklist
end

-- ============================================================================
-- 5. AUTO STATS (MELEE -> DEFENSE -> SWORD), MUA HAKI & NHẬP CODE
-- ============================================================================
function State.AutoStatsStep()
	if not Config.AutoStats then
		return
	end
	local data = LocalPlayer:FindFirstChild("Data")
	local pointsObj = data and data:FindFirstChild("Points")
	local statsFolder = data and data:FindFirstChild("Stats")
	if not pointsObj or not statsFolder then
		return
	end

	local pts = tonumber(pointsObj.Value) or 0
	if pts <= 0 then
		return
	end

	local statMap = { Melee = 0, Defense = 0, Sword = 0 }
	for _, folder in ipairs(statsFolder:GetChildren()) do
		local lv = folder:FindFirstChild("Level")
		if lv and statMap[folder.Name] ~= nil then
			statMap[folder.Name] = tonumber(lv.Value) or 0
		end
	end

	local maxCap = State.MaxLevel
	local curLv = State.PlayerData.Level
	local safeDefTarget = math.min(maxCap, math.max(50, math.floor(curLv * 0.4)))

	-- Thứ tự yêu cầu: Melee -> Defense -> Sword (giữ Defense nền để khỏi chết nhanh khi farm đảo cao)
	local targetStat
	if statMap.Defense < safeDefTarget and statMap.Melee >= math.floor(safeDefTarget * 0.8) then
		targetStat = "Defense"
	elseif statMap.Melee < maxCap then
		targetStat = "Melee"
	elseif statMap.Defense < maxCap then
		targetStat = "Defense"
	elseif statMap.Sword < maxCap then
		targetStat = "Sword"
	end

	if targetStat then
		local ok = Core.InvokeCommF("AddPoint", targetStat, pts)
		if ok then
			Core.Log("INFO", "Stats", string.format("Đã cộng +%d điểm vào %s", pts, targetStat))
		end
	end
end

function State.BuyHakiStep()
	local hCfg = Config["Buy Haki"]
	if type(hCfg) ~= "table" then
		return false
	end

	local now = os.clock()
	local beli = State.PlayerData.Beli
	local candidates = {
		{ Key = "Skyjump",     RemoteName = "BuyHaki", RemoteArg = "Geppo", Price = 10000,  MinSea = 1, Cooldown = 30 },
		{ Key = "Buso",        RemoteName = "BuyHaki", RemoteArg = "Buso",  Price = 25000,  MinSea = 1, Cooldown = 30 },
		{ Key = "Soru",        RemoteName = "BuyHaki", RemoteArg = "Soru",  Price = 100000, MinSea = 1, Cooldown = 30 },
		{ Key = "Observation", RemoteName = "KenTalk", RemoteArg = "Buy",   Price = 750000, MinSea = 1, Cooldown = 60, MinLv = 300 },
	}

	for _, h in ipairs(candidates) do
		if hCfg[h.Key] and not State.Haki[h.Key] and beli >= h.Price then
			if not h.MinLv or State.PlayerData.Level >= h.MinLv then
				local last = State.LastHakiTry[h.Key] or 0
				if now - last >= h.Cooldown then
					State.LastHakiTry[h.Key] = now
					local ok, res = Core.InvokeCommF(h.RemoteName, h.RemoteArg)
					if ok and (res == 1 or res == 2 or res == true) then
						State.Haki[h.Key] = true
						if h.Key == "Buso" and LocalPlayer.Character and not LocalPlayer.Character:FindFirstChild("HasBuso") then
							Core.InvokeCommF("Buso")
						end
						Core.Log("INFO", "Haki", "Haki " .. h.Key .. " đã mở (mã: " .. tostring(res) .. ")")
						return true
					end
				end
			end
		end
	end
	return false
end

local DefaultExpCodes = {
	"Sub2Fer999", "Enyu_is_Pro", "Magicbus", "JCWK", "Starcodeheo",
	"Bluxxy", "THEGREATACE", "SUB2GAMERROBOT_EXP1", "Sub2OfficialNoobie",
	"StrawHatMaine", "SUB2NOOBMASTER123", "Sub2Daigrock", "Axiore",
	"TantaiGaming", "kittgaming", "Sub2CaptainMaui", "KITT_RESET",
	"ADMINHACKED", "CHANDLER", "EARN_FRUITS",
}

function State.RedeemCodesStep()
	if not Config.AutoRedeemCodes then
		return
	end
	if State.PlayerData.Level >= State.MaxLevel then
		return
	end
	local now = os.clock()
	if State.LastCodeRun > 0 and (now - State.LastCodeRun) < 900 then
		return
	end
	State.LastCodeRun = now

	task.spawn(function()
		local remotes = ReplicatedStorage:FindFirstChild("Remotes")
		local redeem = remotes and remotes:FindFirstChild("Redeem")
		if not redeem then
			return
		end
		for _, code in ipairs(DefaultExpCodes) do
			if not Core.IsValid() then return end
			pcall(function()
				redeem:InvokeServer(code)
			end)
			task.wait(0.25)
		end
	end)
end

-- Khởi tạo lần đầu & gắn listener theo dõi thay đổi Data
State.RefreshPlayerData()
State.RefreshInventory()
State.RefreshChecklist()

local dataFolder = LocalPlayer:FindFirstChild("Data")
if dataFolder then
	for _, child in ipairs(dataFolder:GetChildren()) do
		if child:IsA("ValueBase") then
			Core.TrackConn(child.Changed:Connect(function()
				if Core.IsValid() then
					State.RefreshPlayerData()
				end
			end))
		end
	end
end

Kaitun.State = State

end

-- ============================================================================
-- MODULE: 03_glass_ui.lua
-- ============================================================================
do
-- 03_glass_ui.lua
-- Giao diện Kính Mờ (Frosted Glass Dashboard) kèm hoạt ảnh mở/đóng, staggered cards & Checklist Drawer

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")

local Core = Kaitun.Core
local Config = Core.Config
local State = Kaitun.State
local LocalPlayer = Players.LocalPlayer

local UI = {
	IsOpen = true,
	DrawerOpen = false,
	ScreenGui = nil,
}

if not Config.UI then
	Kaitun.UI = UI
	return
end

local Theme = {
	BgDeep = Color3.fromRGB(14, 18, 28),
	CardBg = Color3.fromRGB(22, 28, 44),
	AccentGold = Color3.fromRGB(245, 200, 105),
	AccentCyan = Color3.fromRGB(80, 215, 245),
	AccentMint = Color3.fromRGB(72, 224, 155),
	AccentPurple = Color3.fromRGB(168, 130, 255),
	AccentRed = Color3.fromRGB(240, 88, 98),
	TextPure = Color3.fromRGB(245, 248, 255),
	TextSub = Color3.fromRGB(172, 184, 210),
	BorderGlass = Color3.fromRGB(150, 185, 255),
	SpringOpen = TweenInfo.new(0.42, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
	SpringClose = TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.In),
	CardSlide = TweenInfo.new(0.32, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out),
	Quick = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
}

local function utf8Trunc(str, maxChars)
	local s = tostring(str or "")
	if utf8 and utf8.len then
		local len = utf8.len(s)
		if len and len > maxChars then
			local bytePos = utf8.offset(s, maxChars + 1)
			if bytePos then
				return string.sub(s, 1, bytePos - 1) .. "..."
			end
		end
		return s
	end
	return (#s > maxChars) and (string.sub(s, 1, maxChars) .. "...") or s
end
local function formatNumber(n)
	local s = tostring(math.floor(tonumber(n) or 0))
	while true do
		local nextS, k = string.gsub(s, "^(-?%d+)(%d%d%d)", "%1,%2")
		s = nextS
		if k == 0 then break end
	end
	return s
end

local function create(className, props)
	local inst = Instance.new(className)
	for k, v in pairs(props or {}) do
		if k ~= "Parent" and type(k) ~= "number" then
			inst[k] = v
		elseif type(k) == "number" and typeof(v) == "Instance" then
			v.Parent = inst
		end
	end
	if props and props.Parent then
		inst.Parent = props.Parent
	end
	return inst
end

local function playTween(obj, props, info)
	if not obj or not obj.Parent then return nil end
	local tw = TweenService:Create(obj, info or Theme.Quick, props)
	Core.TrackTween(tw)
	tw:Play()
	return tw
end

local function addGlassStroke(parent, color, thickness, transStart)
	local stroke = create("UIStroke", {
		Parent = parent,
		Color = color or Theme.BorderGlass,
		Thickness = thickness or 1.15,
		Transparency = transStart or 0.45,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
	create("UIGradient", {
		Parent = stroke,
		Rotation = 35,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
			ColorSequenceKeypoint.new(0.5, color or Theme.AccentCyan),
			ColorSequenceKeypoint.new(1, Color3.new(1, 1, 1)),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.1),
			NumberSequenceKeypoint.new(0.5, 0.65),
			NumberSequenceKeypoint.new(1, 0.2),
		}),
	})
	return stroke
end

-- Xóa UI / Blur cũ nếu có
local okCg, coreGui = pcall(function()
	return game:GetService("CoreGui")
end)
local guiParent = (type(gethui) == "function" and gethui())
	or (okCg and coreGui)
	or LocalPlayer:WaitForChild("PlayerGui")

for _, root in ipairs({ guiParent, LocalPlayer:FindFirstChild("PlayerGui") }) do
	if root then
		local old = root:FindFirstChild("KaitunBloxFruits_HUD")
		if old then old:Destroy() end
	end
end
local oldBlur = Lighting:FindFirstChild("KaitunGlassBlur")
if oldBlur then oldBlur:Destroy() end

local Blur = Core.TrackInstance(create("BlurEffect", {
	Name = "KaitunGlassBlur",
	Size = 0,
	Enabled = true,
	Parent = Lighting,
}))

Core.OnCleanup(function()
	pcall(function()
		Blur.Size = 0
		Blur.Enabled = false
	end)
end)

local ScreenGui = Core.TrackInstance(create("ScreenGui", {
	Name = "KaitunBloxFruits_HUD",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 100,
	Parent = guiParent,
}))
UI.ScreenGui = ScreenGui

-- ============================================================================
-- 1. PILL BAR NỔI TRÊN MÀN HÌNH (KHI THU GỌN HOẶC ĐỂ BẬT/TẮT NHANH)
-- ============================================================================
local PillBtn = create("TextButton", {
	Parent = ScreenGui,
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, -50), -- Bắt đầu ngoài màn hình để trượt xuống mượt
	Size = UDim2.fromOffset(250, 36),
	BackgroundColor3 = Theme.BgDeep,
	BackgroundTransparency = 0.2,
	Text = "",
	AutoButtonColor = false,
	ZIndex = 90,
})
create("UICorner", { Parent = PillBtn, CornerRadius = UDim.new(1, 0) })
local pillStroke = addGlassStroke(PillBtn, Theme.AccentCyan, 1.3, 0.25)

local StatusDot = create("Frame", {
	Parent = PillBtn,
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 12, 0.5, 0),
	Size = UDim2.fromOffset(10, 10),
	BackgroundColor3 = Theme.AccentMint,
	BorderSizePixel = 0,
	ZIndex = 92,
})
create("UICorner", { Parent = StatusDot, CornerRadius = UDim.new(1, 0) })

local PillText = create("TextLabel", {
	Parent = PillBtn,
	Position = UDim2.new(0, 30, 0, 0),
	Size = UDim2.new(1, -60, 1, 0),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	Text = "Kaitun Hub • Đang chạy",
	TextColor3 = Theme.TextPure,
	TextSize = 12,
	TextTruncate = Enum.TextTruncate.AtEnd,
	TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 92,
})

local PillChevron = create("TextLabel", {
	Parent = PillBtn,
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -12, 0.5, 0),
	Size = UDim2.fromOffset(20, 20),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	Text = "▲",
	TextColor3 = Theme.AccentCyan,
	TextSize = 11,
	ZIndex = 92,
})

-- ============================================================================
-- 2. KHUNG CHÍNH GLASS DASHBOARD + HIỆU ỨNG BÓNG & VIỀN ÁNH SÁNG
-- ============================================================================
local FullSize = UDim2.fromOffset(680, 478)
local FullPos = UDim2.new(0.5, 0, 0.5, 10)

local MainContainer = create("Frame", {
	Parent = ScreenGui,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = FullPos,
	Size = UDim2.fromOffset(220, 40), -- Sẽ nở bung mượt khi khởi chạy
	BackgroundColor3 = Theme.BgDeep,
	BackgroundTransparency = 1,
	ClipsDescendants = true,
	ZIndex = 50,
})
local mainCorner = create("UICorner", { Parent = MainContainer, CornerRadius = UDim.new(1, 0) })
local mainStroke = addGlassStroke(MainContainer, Theme.AccentCyan, 1.4, 0.8)

create("UIGradient", {
	Parent = MainContainer,
	Rotation = 135,
	Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(28, 36, 58)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(16, 20, 34)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(22, 26, 46)),
	}),
})

-- Đường sáng đỉnh (Specular Top Rim)
create("Frame", {
	Parent = MainContainer,
	Position = UDim2.new(0.08, 0, 0, 0),
	Size = UDim2.new(0.84, 0, 0, 1),
	BackgroundColor3 = Color3.new(1, 1, 1),
	BackgroundTransparency = 0.65,
	BorderSizePixel = 0,
	ZIndex = 60,
})

local AnimatedCards = {} -- Danh sách card để stagger animation mỗi lần mở
local function makeCard(pos, size, strokeColor)
	local card = create("Frame", {
		Parent = MainContainer,
		Position = pos,
		Size = size,
		BackgroundColor3 = Theme.CardBg,
		BackgroundTransparency = 1, -- Sẽ fade in khi animate
		ClipsDescendants = true,
		ZIndex = 52,
	})
	create("UICorner", { Parent = card, CornerRadius = UDim.new(0, 14) })
	local st = addGlassStroke(card, strokeColor or Theme.BorderGlass, 1.1, 0.9)
	create("UIGradient", {
		Parent = card,
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(48, 60, 92)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(20, 26, 42)),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.15),
			NumberSequenceKeypoint.new(1, 0.55),
		}),
	})

	Core.TrackConn(card.MouseEnter:Connect(function()
		playTween(card, { BackgroundTransparency = 0.22 }, Theme.Quick)
		playTween(st, { Transparency = 0.2 }, Theme.Quick)
	end))
	Core.TrackConn(card.MouseLeave:Connect(function()
		playTween(card, { BackgroundTransparency = 0.38 }, Theme.Quick)
		playTween(st, { Transparency = 0.55 }, Theme.Quick)
	end))

	table.insert(AnimatedCards, {
		Frame = card,
		Stroke = st,
		TargetPos = pos,
	})
	return card
end

-- Header Drag Bar
local TopBar = create("Frame", {
	Parent = MainContainer,
	Size = UDim2.new(1, 0, 0, 48),
	BackgroundTransparency = 1,
	ZIndex = 55,
})

create("TextLabel", {
	Parent = TopBar,
	Position = UDim2.new(0, 18, 0, 8),
	Size = UDim2.fromOffset(220, 20),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBlack,
	Text = "KAITUN ALL-IN-ONE",
	TextColor3 = Theme.TextPure,
	TextSize = 15,
	TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 56,
})

local SubHeaderLbl = create("TextLabel", {
	Parent = TopBar,
	Position = UDim2.new(0, 18, 0, 27),
	Size = UDim2.fromOffset(260, 14),
	BackgroundTransparency = 1,
	Font = Enum.Font.Gotham,
	Text = "Sea 1 • Hot-Reload Sẵn Sàng • RightCtrl ẩn/hiện",
	TextColor3 = Theme.AccentCyan,
	TextSize = 10.5,
	TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 56,
})

-- Các nút điều khiển Header
local function makeHeaderBtn(rightOffset, width, text, bgColor)
	local btn = create("TextButton", {
		Parent = TopBar,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, rightOffset, 0.5, 0),
		Size = UDim2.fromOffset(width, 28),
		BackgroundColor3 = bgColor,
		BackgroundTransparency = 0.2,
		Font = Enum.Font.GothamBold,
		Text = text,
		TextColor3 = Theme.TextPure,
		TextSize = 11,
		AutoButtonColor = false,
		ZIndex = 58,
	})
	create("UICorner", { Parent = btn, CornerRadius = UDim.new(0, 8) })
	addGlassStroke(btn, bgColor, 1, 0.35)
	return btn
end

local CloseScriptBtn = makeHeaderBtn(-14, 28, "✕", Theme.AccentRed)
local MinimizeBtn    = makeHeaderBtn(-48, 28, "—", Theme.BorderGlass)
local BlackScrBtn    = makeHeaderBtn(-82, 72, "3D: BẬT", Theme.AccentPurple)
local ChecklistBtn   = makeHeaderBtn(-160, 86, "Đồ: 0/0", Theme.AccentGold)
local ToggleFarmBtn  = makeHeaderBtn(-252, 92, "AUTO: BẬT", Theme.AccentMint)

-- Kéo thả khung chính
do
	local dragging, dragStart, startPos
	Core.TrackConn(TopBar.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = MainContainer.Position
		end
	end))
	Core.TrackConn(UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local delta = input.Position - dragStart
			MainContainer.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
		end
	end))
	Core.TrackConn(UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end))
end

-- ============================================================================
-- 3. NỘI DUNG DASHBOARD (CÁC THẺ KÍNH CÓ ANIMATION)
-- ============================================================================
-- Thẻ 1: Hồ sơ người chơi & Tộc & Thời gian
local ProfileCard = makeCard(UDim2.new(0, 14, 0, 54), UDim2.new(1, -28, 0, 44), Theme.BorderGlass)
local AvatarImg = create("ImageLabel", {
	Parent = ProfileCard,
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 8, 0.5, 0),
	Size = UDim2.fromOffset(30, 30),
	BackgroundTransparency = 1,
	Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(LocalPlayer.UserId) .. "&w=150&h=150",
	ZIndex = 53,
})
create("UICorner", { Parent = AvatarImg, CornerRadius = UDim.new(1, 0) })
create("UIStroke", { Parent = AvatarImg, Color = Theme.AccentGold, Thickness = 1.2 })

local PlayerInfoLbl = create("TextLabel", {
	Parent = ProfileCard,
	Position = UDim2.new(0, 46, 0, 0),
	Size = UDim2.new(0.55, -46, 1, 0),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	Text = string.format("%s • Race: %s V%d", LocalPlayer.DisplayName, State.PlayerData.Race, State.PlayerData.RaceGrade),
	TextColor3 = Theme.TextPure,
	TextSize = 12,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextTruncate = Enum.TextTruncate.AtEnd,
	ZIndex = 53,
})

local TimerLbl = create("TextLabel", {
	Parent = ProfileCard,
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -12, 0.5, 0),
	Size = UDim2.new(0.42, 0, 1, 0),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamSemibold,
	Text = "Thời gian chạy: 00:00",
	TextColor3 = Theme.AccentGold,
	TextSize = 11.5,
	TextXAlignment = Enum.TextXAlignment.Right,
	ZIndex = 53,
})

-- Thẻ 2: Mission Control (Nhiệm vụ chính)
local MissionCard = makeCard(UDim2.new(0, 14, 0, 106), UDim2.new(0, 396, 0, 144), Theme.AccentGold)
create("TextLabel", {
	Parent = MissionCard,
	Position = UDim2.new(0, 14, 0, 10),
	Size = UDim2.new(1, -28, 0, 16),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	Text = "NHIỆM VỤ CHÍNH (MISSION CONTROL)",
	TextColor3 = Theme.AccentGold,
	TextSize = 10.5,
	TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 53,
})
local MainTaskLbl = create("TextLabel", {
	Parent = MissionCard,
	Position = UDim2.new(0, 14, 0, 34),
	Size = UDim2.new(1, -28, 0, 98),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamSemibold,
	Text = "Đang khởi tạo...",
	TextColor3 = Theme.TextPure,
	TextSize = 13.5,
	TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Top,
	ZIndex = 53,
})

-- Thẻ 3: Auxiliary Task (Nhiệm vụ phụ)
local AuxCard = makeCard(UDim2.new(0, 418, 0, 106), UDim2.new(0, 248, 0, 68), Theme.AccentCyan)
create("TextLabel", {
	Parent = AuxCard,
	Position = UDim2.new(0, 12, 0, 8),
	Size = UDim2.new(1, -24, 0, 14),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	Text = "TÁC VỤ PHỤ (HAKI / CODE / TRÁI)",
	TextColor3 = Theme.AccentCyan,
	TextSize = 10,
	TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 53,
})
local AuxTaskLbl = create("TextLabel", {
	Parent = AuxCard,
	Position = UDim2.new(0, 12, 0, 26),
	Size = UDim2.new(1, -24, 0, 36),
	BackgroundTransparency = 1,
	Font = Enum.Font.Gotham,
	Text = "Đang kiểm tra...",
	TextColor3 = Theme.TextSub,
	TextSize = 11.5,
	TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Top,
	ZIndex = 53,
})

-- Thẻ 4: Engine / Checklist tóm tắt
local EngineCard = makeCard(UDim2.new(0, 418, 0, 182), UDim2.new(0, 248, 0, 68), Theme.AccentMint)
create("TextLabel", {
	Parent = EngineCard,
	Position = UDim2.new(0, 12, 0, 8),
	Size = UDim2.new(1, -24, 0, 14),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	Text = "TRẠNG THÁI & HAKI",
	TextColor3 = Theme.AccentMint,
	TextSize = 10,
	TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 53,
})
local EngineStateLbl = create("TextLabel", {
	Parent = EngineCard,
	Position = UDim2.new(0, 12, 0, 26),
	Size = UDim2.new(1, -24, 0, 36),
	BackgroundTransparency = 1,
	Font = Enum.Font.Gotham,
	Text = "Sẵn sàng",
	TextColor3 = Theme.TextSub,
	TextSize = 11.5,
	TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Top,
	ZIndex = 53,
})

-- Thẻ 5-7: Chỉ số Level / Beli / Fragments
local function makeStatCard(xOffset, title, color)
	local c = makeCard(UDim2.new(0, xOffset, 0, 258), UDim2.new(0, 212, 0, 74), color)
	create("TextLabel", {
		Parent = c,
		Position = UDim2.new(0, 14, 0, 10),
		Size = UDim2.new(1, -28, 0, 14),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		Text = title,
		TextColor3 = color,
		TextSize = 10,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 53,
	})
	local val = create("TextLabel", {
		Parent = c,
		Position = UDim2.new(0, 14, 0, 30),
		Size = UDim2.new(1, -28, 0, 34),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBlack,
		Text = "0",
		TextColor3 = Theme.TextPure,
		TextSize = 21,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 53,
	})
	return val
end

local LevelValLbl = makeStatCard(14, "CẤP ĐỘ (LEVEL)", Theme.AccentMint)
local BeliValLbl  = makeStatCard(234, "TIỀN (BELI)", Theme.AccentGold)
local FragValLbl  = makeStatCard(454, "MẢNH (FRAGMENTS)", Theme.AccentPurple)

-- Thẻ 8: Mastery Võ & Tiến độ Đồ Checklist
local MasteryCard = makeCard(UDim2.new(0, 14, 0, 340), UDim2.new(1, -28, 0, 124), Theme.AccentPurple)
create("TextLabel", {
	Parent = MasteryCard,
	Position = UDim2.new(0, 14, 0, 10),
	Size = UDim2.new(1, -28, 0, 14),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	Text = "TIẾN ĐỘ VÕ (GODHUMAN) & CHECKLIST MỤC TIÊU",
	TextColor3 = Theme.AccentPurple,
	TextSize = 10.5,
	TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 53,
})
local MasteryTextLbl = create("TextLabel", {
	Parent = MasteryCard,
	Position = UDim2.new(0, 14, 0, 30),
	Size = UDim2.new(1, -28, 0, 86),
	BackgroundTransparency = 1,
	Font = Enum.Font.Gotham,
	RichText = true,
	Text = "Đang quét dữ liệu võ và vật phẩm...",
	TextColor3 = Theme.TextPure,
	TextSize = 12,
	LineHeight = 1.32,
	TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Top,
	ZIndex = 53,
})

-- ============================================================================
-- 4. BẢNG CHECKLIST CHI TIẾT (MỞ RỘNG BÊN PHẢI KHI BẤM "ĐỒ: X/Y")
-- ============================================================================
local DrawerFrame = create("Frame", {
	Parent = ScreenGui,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.5, 10),
	Size = UDim2.fromOffset(420, 440),
	BackgroundColor3 = Theme.BgDeep,
	BackgroundTransparency = 0.08,
	Visible = false,
	ZIndex = 120,
})
create("UICorner", { Parent = DrawerFrame, CornerRadius = UDim.new(0, 18) })
addGlassStroke(DrawerFrame, Theme.AccentGold, 1.4, 0.25)

create("TextLabel", {
	Parent = DrawerFrame,
	Position = UDim2.new(0, 16, 0, 12),
	Size = UDim2.new(1, -64, 0, 22),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBlack,
	Text = "CHI TIẾT CHECKLIST QUEST • SWORD • GUN",
	TextColor3 = Theme.AccentGold,
	TextSize = 13,
	TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 122,
})

local DrawerCloseBtn = create("TextButton", {
	Parent = DrawerFrame,
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -12, 0, 10),
	Size = UDim2.fromOffset(26, 26),
	BackgroundColor3 = Theme.AccentRed,
	BackgroundTransparency = 0.2,
	Font = Enum.Font.GothamBold,
	Text = "✕",
	TextColor3 = Theme.TextPure,
	TextSize = 12,
	ZIndex = 122,
})
create("UICorner", { Parent = DrawerCloseBtn, CornerRadius = UDim.new(0, 8) })

local DrawerScroll = create("ScrollingFrame", {
	Parent = DrawerFrame,
	Position = UDim2.new(0, 14, 0, 44),
	Size = UDim2.new(1, -28, 1, -58),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 4,
	CanvasSize = UDim2.new(0, 0, 0, 0),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ZIndex = 121,
})

local DrawerBodyLbl = create("TextLabel", {
	Parent = DrawerScroll,
	Size = UDim2.new(1, -8, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundTransparency = 1,
	Font = Enum.Font.Gotham,
	RichText = true,
	Text = "",
	TextColor3 = Theme.TextPure,
	TextSize = 12,
	LineHeight = 1.35,
	TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Top,
	ZIndex = 122,
})

-- ============================================================================
-- 5. HOẠT ẢNH MỞ / ĐÓNG & CẬP NHẬT DỮ LIỆU THỜI GIAN THỰC
-- ============================================================================
local function setOpenState(open)
	UI.IsOpen = open == true
	if UI.IsOpen then
		MainContainer.Visible = true
		MainContainer.Size = UDim2.fromOffset(240, 44)
		MainContainer.BackgroundTransparency = 0.85
		mainCorner.CornerRadius = UDim.new(1, 0)
		PillChevron.Text = "▲"

		playTween(Blur, { Size = 12 }, Theme.Quick)
		playTween(MainContainer, { Size = FullSize, BackgroundTransparency = 0.16 }, Theme.SpringOpen)
		playTween(mainCorner, { CornerRadius = UDim.new(0, 22) }, Theme.SpringOpen)
		playTween(mainStroke, { Transparency = 0.35 }, Theme.SpringOpen)

		-- Staggered card animation: mỗi thẻ trượt lên nhẹ + hiện dần
		for idx, item in ipairs(AnimatedCards) do
			local card = item.Frame
			local st = item.Stroke
			local tp = item.TargetPos
			card.Position = UDim2.new(tp.X.Scale, tp.X.Offset, tp.Y.Scale, tp.Y.Offset + 16)
			card.BackgroundTransparency = 0.96
			st.Transparency = 0.95

			task.delay(0.05 + idx * 0.035, function()
				if not Core.IsValid() or not UI.IsOpen then return end
				playTween(card, { Position = tp, BackgroundTransparency = 0.38 }, Theme.CardSlide)
				playTween(st, { Transparency = 0.55 }, Theme.CardSlide)
			end)
		end
	else
		PillChevron.Text = "▼"
		playTween(Blur, { Size = 0 }, Theme.Quick)
		playTween(mainCorner, { CornerRadius = UDim.new(1, 0) }, Theme.SpringClose)
		playTween(mainStroke, { Transparency = 0.9 }, Theme.SpringClose)
		local tw = playTween(MainContainer, { Size = UDim2.fromOffset(240, 36), BackgroundTransparency = 1 }, Theme.SpringClose)
		if tw then
			tw.Completed:Once(function()
				if not UI.IsOpen and MainContainer.Parent then
					MainContainer.Visible = false
				end
			end)
		end
	end
end

local function toggleChecklistDrawer(forceState)
	if forceState ~= nil then
		UI.DrawerOpen = forceState
	else
		UI.DrawerOpen = not UI.DrawerOpen
	end
	if UI.DrawerOpen then
		DrawerFrame.Visible = true
		DrawerFrame.Size = UDim2.fromOffset(380, 390)
		DrawerFrame.BackgroundTransparency = 0.85
		playTween(DrawerFrame, { Size = UDim2.fromOffset(420, 440), BackgroundTransparency = 0.08 }, Theme.SpringOpen)
	else
		local tw = playTween(DrawerFrame, { Size = UDim2.fromOffset(380, 390), BackgroundTransparency = 1 }, Theme.Quick)
		if tw then
			tw.Completed:Once(function()
				if not UI.DrawerOpen and DrawerFrame.Parent then
					DrawerFrame.Visible = false
				end
			end)
		end
	end
end

Core.TrackConn(PillBtn.MouseButton1Click:Connect(function()
	setOpenState(not UI.IsOpen)
end))
Core.TrackConn(MinimizeBtn.MouseButton1Click:Connect(function()
	setOpenState(false)
end))
Core.TrackConn(ChecklistBtn.MouseButton1Click:Connect(function()
	toggleChecklistDrawer()
end))
Core.TrackConn(DrawerCloseBtn.MouseButton1Click:Connect(function()
	toggleChecklistDrawer(false)
end))
Core.TrackConn(ToggleFarmBtn.MouseButton1Click:Connect(function()
	Config.AutoFarm = not Config.AutoFarm
	Core.Status.Running = Config.AutoFarm
	UI.Sync()
end))
Core.TrackConn(BlackScrBtn.MouseButton1Click:Connect(function()
	Config.BlackScreen = not Config.BlackScreen
	pcall(function()
		RunService:Set3dRenderingEnabled(not Config.BlackScreen)
	end)
	UI.Sync()
end))
Core.TrackConn(CloseScriptBtn.MouseButton1Click:Connect(function()
	Core.Cleanup()
end))

Core.TrackConn(UserInputService.InputBegan:Connect(function(input, gp)
	if gp or not Core.IsValid() then return end
	if input.KeyCode == Enum.KeyCode.RightControl or input.KeyCode == Enum.KeyCode.Insert then
		setOpenState(not UI.IsOpen)
	end
end))

function UI.Sync()
	if not Core.IsValid() or not ScreenGui.Parent then return end
	local pd = State.PlayerData
	local sum = State.Checklist.Summary

	local elapsed = math.floor(os.clock() - Core.StartClock)
	local mins = math.floor(elapsed / 60)
	local secs = elapsed % 60
	TimerLbl.Text = string.format("Thời gian chạy: %02d:%02d", mins, secs)

	SubHeaderLbl.Text = string.format("Sea %d • Team %s • Hop: %s • RightCtrl ẩn/hiện",
		pd.Sea, tostring(LocalPlayer.Team and LocalPlayer.Team.Name or Config.Team),
		Config.AutoHop and "BẬT" or "TẮT (Debug)")

	PlayerInfoLbl.Text = string.format("%s (@%s) • Tộc %s V%d",
		LocalPlayer.DisplayName, LocalPlayer.Name, pd.Race, pd.RaceGrade)

	MainTaskLbl.Text = Core.Status.MainTask
	AuxTaskLbl.Text = Core.Status.AuxTask

	local h = State.Haki
	local hn = Config.HopNear
	local hnExt = Config["Hop Near"]
	local hnOn = (type(hn) == "table" and (hn.Enabled == true or hn.enabled == true))
		or (type(hnExt) == "table" and (hnExt.Enabled == true or hnExt.enabled == true))
	local hnDist = tonumber((type(hnExt) == "table" and (hnExt.Distance or hnExt.distance)) or (type(hn) == "table" and (hn.Distance or hn.distance))) or 500
	local hnTag = hnOn and string.format("Né:%dm", hnDist) or "Né:TẮT"
	EngineStateLbl.Text = string.format("%s • %s\nHaki: Sky[%s] Buso[%s] Soru[%s] Ken[%s]",
		Core.Status.EngineState,
		hnTag,
		h.Skyjump and "✓" or "○",
		h.Buso and "✓" or "○",
		h.Soru and "✓" or "○",
		h.Observation and "✓" or "○")

	LevelValLbl.Text = string.format("%d / %d", pd.Level, State.MaxLevel)
	BeliValLbl.Text = "$ " .. formatNumber(pd.Beli)
	FragValLbl.Text = "ƒ " .. formatNumber(pd.Fragments)

	local totalDone = sum.QuestDone + sum.SwordDone + sum.GunDone
	local totalAll = sum.QuestTotal + sum.SwordTotal + sum.GunTotal
	ChecklistBtn.Text = string.format("Đồ: %d/%d", totalDone, totalAll)

	if Config.AutoFarm then
		ToggleFarmBtn.Text = "AUTO: BẬT"
		ToggleFarmBtn.BackgroundColor3 = Theme.AccentMint
		StatusDot.BackgroundColor3 = Theme.AccentMint
		PillText.Text = string.format("Kaitun Lv.%d • %s", pd.Level, utf8Trunc(Core.Status.MainTask, 22))
	else
		ToggleFarmBtn.Text = "AUTO: TẮT"
		ToggleFarmBtn.BackgroundColor3 = Theme.AccentRed
		StatusDot.BackgroundColor3 = Theme.AccentRed
		PillText.Text = string.format("Kaitun Lv.%d • Đã tạm dừng", pd.Level)
	end

	BlackScrBtn.Text = Config.BlackScreen and "3D: TẮT" or "3D: BẬT"

	-- Render dòng Mastery Võ + Checklist tóm tắt
	local meleeOrder = {
		{ Short = "BlackLeg", Full = "Black Leg" },
		{ Short = "Electro", Full = "Electro" },
		{ Short = "Fishman", Full = "Fishman Karate" },
		{ Short = "DragonClaw", Full = "Dragon Claw" },
		{ Short = "Superhuman", Full = "Superhuman" },
		{ Short = "DeathStep", Full = "Death Step" },
		{ Short = "Sharkman", Full = "Sharkman Karate" },
		{ Short = "E.Claw", Full = "Electric Claw" },
		{ Short = "D.Talon", Full = "Dragon Talon" },
		{ Short = "Godhuman", Full = "Godhuman" },
	}
	local parts = {}
	for _, m in ipairs(meleeOrder) do
		local mas = State.GetMastery(m.Full)
		local owned = State.HasItem(m.Full) or mas > 0
		local colorHex = (mas >= 400 and "#48E09B") or (owned and "#F5C869") or "#6C7894"
		table.insert(parts, string.format("<font color='%s'>%s:%d</font>", colorHex, m.Short, mas))
	end
	MasteryTextLbl.Text = table.concat(parts, "  •  ")
		.. string.format("\n<font color='#50D7F5'>Checklist:</font> Quest <b>%d/%d</b>  |  Sword <b>%d/%d</b>  |  Gun <b>%d/%d</b>  |  Trái kho: <b>%d</b>",
			sum.QuestDone, sum.QuestTotal, sum.SwordDone, sum.SwordTotal, sum.GunDone, sum.GunTotal, #State.OwnedFruits)

	if UI.DrawerOpen then
		local lines = { "<font color='#F5C869'><b>[ QUEST MỤC TIÊU ]</b></font>" }
		for _, q in ipairs(State.Checklist.Quest) do
			local mark = q.Done and "<font color='#48E09B'>✓</font>" or "<font color='#8896B5'>○</font>"
			table.insert(lines, string.format("%s %s", mark, q.Label))
		end
		table.insert(lines, "\n<font color='#F5C869'><b>[ SWORD MỤC TIÊU ]</b></font>")
		for _, s in ipairs(State.Checklist.Sword) do
			local mark = s.Done and "<font color='#48E09B'>✓</font>" or "<font color='#8896B5'>○</font>"
			table.insert(lines, string.format("%s %s", mark, s.Name))
		end
		table.insert(lines, "\n<font color='#F5C869'><b>[ GUN MỤC TIÊU ]</b></font>")
		for _, g in ipairs(State.Checklist.Gun) do
			local mark = g.Done and "<font color='#48E09B'>✓</font>" or "<font color='#8896B5'>○</font>"
			table.insert(lines, string.format("%s %s", mark, g.Name))
		end
		DrawerBodyLbl.Text = table.concat(lines, "   ")
	end
end

-- Chạy hoạt ảnh xuất hiện lần đầu
playTween(PillBtn, { Position = UDim2.new(0.5, 0, 0, 12) }, Theme.SpringOpen)
setOpenState(true)
UI.Sync()

Kaitun.UI = UI

end

-- ============================================================================
-- MODULE: 04_movement_combat.lua
-- ============================================================================
do
-- 04_movement_combat.lua
-- Hệ thống Di chuyển mượt 60Hz (Heartbeat CFrame Step + Tự chống kéo ngược + Stepped Hover Pin + Bypass Portals)
-- Hệ thống Chiến đấu (Bring Mob, Chống quái ảo, Fast Attack SendHitsToServer, Auto Buso/Ken/Equip)

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Core = Kaitun.Core
local Config = Core.Config
local State = Kaitun.State
local LocalPlayer = Players.LocalPlayer

local Move = {
	Playing = false,
	Hovering = false,
	GoalCFrame = nil,
	HoverCFrame = nil,
	LookAtPos = nil,
	StopDist = 6,
	BodyHold = nil,
	ThrottleUntil = 0,
	LastThrottleLog = 0,
	PrevStepPos = nil,
	PrevStepDir = nil,
	LastPortalTry = 0,
	LastStreamPos = nil,
	LastStreamTime = 0,
	CollisionCharacter = nil,
	CollisionConn = nil,
	CollisionParts = {},
}

local Combat = {
	LastAttackTime = 0,
	LastEngageTick = 0,
	PrimaryTarget = nil,
	PrimaryTargetName = nil,
	LastWeaponType = "Melee",
	LastExactWeapon = nil,
	LastEquipTry = 0,
	LastBusoTime = 0,
	LastKenTime = 0,
	LastBlackLegVTime = 0,
	LockedBringCFrame = nil,
	LastTarget = nil,
	UnscathedSec = 0,
	LastHealth = nil,
	LastHealthTick = 0,
	BlacklistedModels = setmetatable({}, { __mode = "k" }), -- model -> os.clock() hết hạn bỏ qua
}

-- ============================================================================
-- 1. TIỆN ÍCH NHÂN VẬT, CACHE NOCLIP & GIỮ VỊ TRÍ 60HZ (STEAMPED/HEARTBEAT)
-- ============================================================================
local function uprightCFrame(pos, lookPos, baseCF)
	if lookPos then
		local flat = Vector3.new(lookPos.X, pos.Y, lookPos.Z)
		if (flat - pos).Magnitude > 0.1 then
			return CFrame.lookAt(pos, flat)
		end
	end
	if typeof(baseCF) == "CFrame" then
		local lv = baseCF.LookVector
		local flatLv = Vector3.new(lv.X, 0, lv.Z)
		if flatLv.Magnitude > 0.1 then
			return CFrame.lookAt(pos, pos + flatLv)
		end
	end
	return CFrame.new(pos)
end

function Move.GetCharParts()
	local char = LocalPlayer.Character
	if not char then return nil, nil, nil end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	local hum = char:FindFirstChildOfClass("Humanoid")
	return char, hrp, hum
end

local function refreshCollisionCache(char)
	if Move.CollisionCharacter == char then return end
	if Move.CollisionConn then
		pcall(function() Move.CollisionConn:Disconnect() end)
		Move.CollisionConn = nil
	end
	Move.CollisionCharacter = char
	table.clear(Move.CollisionParts)
	if not char then return end

	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("BasePart") then
			table.insert(Move.CollisionParts, d)
		end
	end
	Move.CollisionConn = Core.TrackConn(char.DescendantAdded:Connect(function(d)
		if d:IsA("BasePart") then
			table.insert(Move.CollisionParts, d)
		end
	end))
end

local function restoreCollision(char)
	if not char then return end
	for _, d in ipairs(char:GetChildren()) do
		if d:IsA("BasePart") and (d.Name == "HumanoidRootPart" or string.find(d.Name, "Torso")) then
			d.CanCollide = true
		end
	end
end

function Move.EnsureBodyHold(enable, isFlying)
	local _, hrp = Move.GetCharParts()
	if not enable or not hrp then
		if Move.BodyHold and Move.BodyHold.Parent then
			Move.BodyHold:Destroy()
		end
		Move.BodyHold = nil
		return
	end
	local targetForce = isFlying and Vector3.new(0, math.huge, 0) or Vector3.new(9e9, 9e9, 9e9)
	if not Move.BodyHold or Move.BodyHold.Parent ~= hrp then
		if Move.BodyHold then pcall(function() Move.BodyHold:Destroy() end) end
		local bv = Core.TrackInstance(Instance.new("BodyVelocity"))
		bv.Name = "KaitunAirHold"
		bv.MaxForce = targetForce
		bv.Velocity = Vector3.zero
		bv.Parent = hrp
		Move.BodyHold = bv
	elseif Move.BodyHold.MaxForce ~= targetForce then
		Move.BodyHold.MaxForce = targetForce
	end
end

function Move.CancelTween()
	Move.Playing = false
	Move.Hovering = false
	Move.GoalCFrame = nil
	Move.HoverCFrame = nil
	Move.LookAtPos = nil
	Move.PrevStepPos = nil
	Move.PrevStepDir = nil
	Move.EnsureBodyHold(false)
	local _, _, hum = Move.GetCharParts()
	if hum then
		hum.AutoRotate = true
	end
end

local wasFarmingActive = false
-- Physics Stepped (60Hz): khóa vận tốc = 0, tắt va chạm từ cache và ghim HoverCFrame không giật
Core.TrackConn(RunService.Stepped:Connect(function()
	if not Core.IsValid() then return end
	if not Config.AutoFarm then
		if wasFarmingActive or Move.Playing or Move.Hovering or Move.BodyHold or Combat.LockedBringCFrame then
			wasFarmingActive = false
			Move.CancelTween()
			Combat.ReleaseAllMobs()
			restoreCollision(LocalPlayer.Character)
		end
		return
	end

	wasFarmingActive = true
	local char, hrp, hum = Move.GetCharParts()
	if not char or not hrp or not hum or hum.Health <= 0 then return end
	if not (Move.Playing or Move.Hovering) then return end

	refreshCollisionCache(char)
	for i = #Move.CollisionParts, 1, -1 do
		local part = Move.CollisionParts[i]
		if part and part.Parent then
			if part.CanCollide then
				part.CanCollide = false
			end
		else
			table.remove(Move.CollisionParts, i)
		end
	end

	if hum.Sit then hum.Sit = false end
	hum.PlatformStand = false
	hum.AutoRotate = false
	Move.EnsureBodyHold(true, Move.Playing)
	hrp.AssemblyLinearVelocity = Vector3.zero
	hrp.AssemblyAngularVelocity = Vector3.zero

	if Move.Hovering and Move.HoverCFrame and not Move.Playing then
		hrp.CFrame = Move.HoverCFrame
	end
end))

-- Heartbeat (60Hz): bước dịch chuyển mượt theo deltaTime, giữ thẳng đứng UpVector=(0,1,0) & ghim sau physics step
Core.TrackConn(RunService.Heartbeat:Connect(function(dt)
	if not Core.IsValid() or not Config.AutoFarm then return end

	local char, hrp, hum = Move.GetCharParts()
	if not char or not hrp or not hum or hum.Health <= 0 then
		Move.Playing = false
		return
	end

	if not Move.Playing then
		if Move.Hovering and Move.HoverCFrame then
			hrp.AssemblyLinearVelocity = Vector3.zero
			hrp.AssemblyAngularVelocity = Vector3.zero
			hrp.CFrame = Move.HoverCFrame
		end
		return
	end

	if not Move.GoalCFrame then return end

	local curPos = hrp.Position
	local goalPos = Move.GoalCFrame.Position
	local delta = goalPos - curPos
	local dist = delta.Magnitude

	-- Phát hiện bị server kéo ngược thật sự (bỏ qua nếu vừa đổi mục tiêu khác > 100 studs) -> giữ 190 studs/s trong 60s để bay liền mạch
	local now = os.clock()
	if Move.PrevStepPos and Move.PrevStepDir then
		local jumpVec = Move.PrevStepPos - curPos
		if jumpVec.Magnitude < 1500 and jumpVec:Dot(Move.PrevStepDir) > 12 then
			Move.ThrottleUntil = now + 60.0
			Move.PrevStepPos = nil
			Move.PrevStepDir = nil
			if (now - Move.LastThrottleLog) >= 20.0 then
				Move.LastThrottleLog = now
				Core.Log("INFO", "Move", "Phát hiện bị kéo ngược -> giữ tốc an toàn 190 studs/s (60s)")
			end
		end
	end

	local snapDist = math.min(Move.StopDist or 6, 1.25)
	local configuredSpeed = math.clamp(tonumber(Config.TweenSpeed) or 200, 80, 250)
	local baseSpeed = (now < Move.ThrottleUntil) and math.min(configuredSpeed, 190) or configuredSpeed
	local speed = (dist < 22) and math.clamp(dist * 6, 40, baseSpeed) or baseSpeed
	-- Ở FPS thấp chủ đích (vd FPS Limit = 5) giữ dt tối đa 0.25s để vẫn giữ đúng tốc độ bay 200 studs/s
	local effectiveDt = (dt > 0.06) and math.min(dt, 0.25) or math.clamp(dt, 0.001, 0.038)
	local stepDist = speed * effectiveDt

	if dist <= math.max(snapDist, stepDist) then
		hrp.AssemblyLinearVelocity = Vector3.zero
		hrp.AssemblyAngularVelocity = Vector3.zero
		hrp.CFrame = Move.GoalCFrame
		Move.HoverCFrame = Move.GoalCFrame
		Move.Hovering = true
		Move.Playing = false
		Move.PrevStepPos = nil
		Move.PrevStepDir = nil
		Move.EnsureBodyHold(true, false)
		return
	end

	local dir = delta.Unit
	local nextPos = curPos + dir * stepDist
	Move.PrevStepPos = nextPos
	Move.PrevStepDir = dir

	hrp.AssemblyLinearVelocity = Vector3.zero
	hrp.AssemblyAngularVelocity = Vector3.zero
	hrp.CFrame = uprightCFrame(nextPos, Move.LookAtPos or goalPos, Move.GoalCFrame)
end))

Core.OnCleanup(function()
	Move.CancelTween()
	restoreCollision(LocalPlayer.Character)
end)

-- ============================================================================
-- 2. CỔNG DỊCH CHUYỂN & KHU VỰC ĐẶC BIỆT (SEA 1 / SEA 2 / SEA 3)
-- ============================================================================
local SeaPortals = {
	[1] = {
		Vector3.new(-7894.620117, 5545.491699, -380.246338), -- Upper Skylands Top
		Vector3.new(-4607.822754, 872.542297, -1667.556885), -- Skylands Gate
		Vector3.new(61163.851563, 11.759522, 1819.784180),  -- Underwater City
		Vector3.new(3864.679932, 6.740000, -1926.209961),   -- Whirlpool Outside
	},
	[2] = {
		Vector3.new(-390.000000, 332.000000, 673.000000),   -- Swan Mansion
		Vector3.new(2284.912109, 15.152046, 905.482910),    -- Swan Room Inside
		Vector3.new(923.212524, 126.976006, 32852.832031),  -- Cursed Ship Inside
		Vector3.new(-6508.558105, 89.034996, -132.839539),  -- Cursed Ship Outside
	},
	[3] = {
		Vector3.new(-12463.874023, 374.914459, -7523.773926), -- Mansion
		Vector3.new(-5058.774902, 314.515503, -3155.883301),  -- Castle on the Sea
		Vector3.new(5747.878906, 610.449829, -276.000000),    -- Hydra Island
		Vector3.new(3000.000000, 2295.000000, -7325.000000),  -- Great Tree
		Vector3.new(-16800.000000, 60.000000, 290.000000),    -- Tiki Outpost
	},
}

local function fireTouchPart(hrp, part)
	if not hrp or not part or not part.Parent then return end
	if type(firetouchinterest) == "function" then
		pcall(function()
			firetouchinterest(hrp, part, 0)
			firetouchinterest(hrp, part, 1)
		end)
	end
end

local function invokePortalAsync(targetPos, hrpPosAtCall)
	Move.LastPortalTry = os.clock()
	task.spawn(function()
		local ok = Core.InvokeCommF("requestEntrance", targetPos)
		local _, curHrp = Move.GetCharParts()
		if ok == true and curHrp and (curHrp.Position - hrpPosAtCall).Magnitude > 300 then
			Move.PrevStepPos = nil
			Move.PrevStepDir = nil
		end
	end)
end

-- Điều hướng qua cổng chuẩn xác mà KHÔNG ngắt CancelTween() giữa không trung (loại bỏ khựng 2.2s/lần)
local function resolvePortalRoute(hrp, destPos)
	local myPos = hrp.Position
	local sea = State.PlayerData.Sea
	local now = os.clock()
	local map = workspace:FindFirstChild("Map")

	if sea == 1 then
		local destInUnder = destPos.X > 50000 and destPos.X < 70000
		local meInUnder = myPos.X > 50000 and myPos.X < 70000
		if destInUnder and not meInUnder then
			local ts = map and map:FindFirstChild("TeleportSpawn")
			local ent = ts and ts:FindFirstChild("Entrance")
			local entPos = (ent and ent:IsA("BasePart") and ent.Position) or Vector3.new(4050.31, 5, -1814.12)
			if (myPos - entPos).Magnitude <= 28 then
				fireTouchPart(hrp, ent)
				if now - Move.LastPortalTry >= 2.0 then
					invokePortalAsync(Vector3.new(61163.8515625, 11.75, 1819.780029296875), myPos)
				end
				return entPos + Vector3.new(0, 4, 0), true
			end
			return entPos + Vector3.new(0, 6, 0), true
		elseif not destInUnder and meInUnder then
			if myPos.X > 61500 and myPos.Y > 300 then
				local fm = map and map:FindFirstChild("Fishmen")
				local cav = fm and fm:FindFirstChild("FishmanCavern")
				local cavEnt = cav and cav:FindFirstChild("Entrance")
				local cavPos = (cavEnt and cavEnt:IsA("BasePart") and cavEnt.Position) or Vector3.new(61726.28, 528, -1559.27)
				if (myPos - cavPos).Magnitude <= 28 then
					fireTouchPart(hrp, cavEnt)
				end
				return cavPos + Vector3.new(0, 4, 0), true
			end
			local ts = map and map:FindFirstChild("TeleportSpawn")
			local exitPart = ts and ts:FindFirstChild("Exit")
			local exitPos = (exitPart and exitPart:IsA("BasePart") and exitPart.Position) or Vector3.new(61170.05, 5, 1952.83)
			if (myPos - exitPos).Magnitude <= 28 then
				fireTouchPart(hrp, exitPart)
				if now - Move.LastPortalTry >= 2.0 then
					invokePortalAsync(Vector3.new(3864.679932, 6.740000, -1926.209961), myPos)
				end
				return exitPos + Vector3.new(0, 4, 0), true
			end
			return exitPos + Vector3.new(0, 6, 0), true
		end
		-- Đảo bình thường Sea 1: bay liền mạch, không spam requestEntrance giữa biển
		return destPos, false
	elseif sea == 2 then
		local destInShip = destPos.Z > 25000
		local meInShip = myPos.Z > 25000
		if destInShip ~= meInShip and (now - Move.LastPortalTry >= 3.5) then
			local targetPortal = destInShip and Vector3.new(923.212524, 126.976006, 32852.832031) or Vector3.new(-6508.558105, 89.034996, -132.839539)
			invokePortalAsync(targetPortal, myPos)
		elseif not destInShip and not meInShip and (now - Move.LastPortalTry >= 3.5) then
			local swanRoomPos = Vector3.new(2284.912109, 15.152046, 905.482910)
			local destInSwanRoom = math.abs(destPos.Y - 15) < 90 and (destPos - swanRoomPos).Magnitude < 320
			local meInSwanRoom = math.abs(myPos.Y - 15) < 90 and (myPos - swanRoomPos).Magnitude < 320
			if destInSwanRoom and not meInSwanRoom then
				invokePortalAsync(swanRoomPos, myPos)
			elseif meInSwanRoom and not destInSwanRoom then
				invokePortalAsync(Vector3.new(-288.462463, 306.130615, 597.998840), myPos)
			end
		end
	elseif sea == 3 and (destPos - myPos).Magnitude >= 2200 and (now - Move.LastPortalTry >= 5.0) then
		local bestPortal, bestDist = nil, (destPos - myPos).Magnitude - 1000
		for _, pPos in ipairs(SeaPortals[3] or {}) do
			local d = (destPos - pPos).Magnitude
			if (pPos - myPos).Magnitude > 350 and d < bestDist then
				bestDist = d
				bestPortal = pPos
			end
		end
		if bestPortal then
			invokePortalAsync(bestPortal, myPos)
		end
	end

	return destPos, false
end

function Move.RequestStream(pos)
	if not workspace.StreamingEnabled then return end
	local now = os.clock()
	if now - Move.LastStreamTime < 4.0 and Move.LastStreamPos and (Move.LastStreamPos - pos).Magnitude < 120 then
		return
	end
	Move.LastStreamTime = now
	Move.LastStreamPos = pos
	task.spawn(function()
		pcall(function()
			LocalPlayer:RequestStreamAroundAsync(pos)
		end)
	end)
end

-- Bước di chuyển non-blocking cho vòng lặp chính; trả về true chỉ khi đã tới gần đích thật (không trả true ở cổng trung gian)
function Move.StepTo(targetCF, stopDist, lookAtPos)
	local _, hrp, hum = Move.GetCharParts()
	if not hrp or not hum or hum.Health <= 0 then
		Move.CancelTween()
		return false
	end

	local rawGoalPos = (typeof(targetCF) == "CFrame") and targetCF.Position or targetCF
	local routePos, isPortalHop = resolvePortalRoute(hrp, rawGoalPos)
	local goalPos = routePos
	local finalCF = isPortalHop and uprightCFrame(goalPos, goalPos) or uprightCFrame(goalPos, lookAtPos, targetCF)

	local dist = (hrp.Position - goalPos).Magnitude
	local threshold = isPortalHop and 10 or (stopDist or 6)
	local snapDist = math.min(threshold, 1.25)

	if Move.GoalCFrame and (Move.GoalCFrame.Position - goalPos).Magnitude > 100 then
		Move.PrevStepPos = nil
		Move.PrevStepDir = nil
	end

	Move.StopDist = threshold
	Move.GoalCFrame = finalCF
	Move.LookAtPos = isPortalHop and goalPos or lookAtPos

	if dist <= snapDist then
		Move.Playing = false
		Move.Hovering = true
		Move.HoverCFrame = finalCF
		Move.PrevStepPos = nil
		Move.PrevStepDir = nil
		return not isPortalHop
	end

	if dist > 450 then
		Move.RequestStream(goalPos)
	end

	Move.Hovering = false
	Move.Playing = true
	return (not isPortalHop) and (dist <= threshold)
end

-- Di chuyển blocking theo quãng đường thực & phát hiện kẹt thay vì timeout cứng 20s giữa đường
function Move.GoToSync(targetCF, stopDist, timeoutSec)
	local _, initHrp = Move.GetCharParts()
	local rawGoal = (typeof(targetCF) == "CFrame") and targetCF.Position or targetCF
	local initDist = initHrp and (initHrp.Position - rawGoal).Magnitude or 1000
	local travelBudget = math.clamp(initDist / 110 + 30, 35, 300)
	local maxSec = math.max(timeoutSec or 45, travelBudget)

	local t0 = os.clock()
	local bestDist = initDist
	local lastProgressTick = t0

	while Core.IsValid() and Config.AutoFarm and (os.clock() - t0) < maxSec do
		if Move.StepTo(targetCF, stopDist or 5) then
			return true
		end
		local _, curHrp = Move.GetCharParts()
		if curHrp then
			local curDist = (curHrp.Position - rawGoal).Magnitude
			if curDist < bestDist - 15 or Move.GoalCFrame ~= nil then
				if curDist < bestDist - 15 then
					bestDist = curDist
					lastProgressTick = os.clock()
				elseif (os.clock() - lastProgressTick) > 15 then
					break
				end
			end
		end
		task.wait(0.05)
	end
	Move.CancelTween()
	return false
end

-- ============================================================================
-- 3. CHỌN & TRANG BỊ VŨ KHÍ + AUTO BUSO / KEN
-- ============================================================================
function Combat.EnsureHakiActive()
	local now = os.clock()
	local char = LocalPlayer.Character
	if not char then return end

	if Config["Buy Haki"].Buso and State.Haki.Buso and not char:FindFirstChild("HasBuso") then
		if now - Combat.LastBusoTime >= 2.5 then
			Combat.LastBusoTime = now
			task.spawn(function() Core.InvokeCommF("Buso") end)
		end
	end

	if Config["Buy Haki"].Observation and State.Haki.Observation then
		if now - Combat.LastKenTime >= 8 then
			Combat.LastKenTime = now
			pcall(function()
				local remotes = ReplicatedStorage:FindFirstChild("Remotes")
				local commE = remotes and remotes:FindFirstChild("CommE")
				if commE then commE:FireServer("Ken", true) end
			end)
		end
	end
end

local BlackLegMinLv = {
	["Black Leg"] = 150,
	["Death Step"] = 400,
}

function Combat.EnsureBlackLegBuff(tool)
	if Config.AutoBlackLegV == false then return false end
	local char, _, hum = Move.GetCharParts()
	if not char or not hum or hum.Health <= 0 then return false end

	local curTool = tool or char:FindFirstChildOfClass("Tool")
	if not curTool or curTool.Parent ~= char then return false end
	local reqLv = BlackLegMinLv[curTool.Name]
	if not reqLv then return false end

	local now = os.clock()
	if (now - Combat.LastBlackLegVTime) < 4.0 then return false end

	local stun = char:FindFirstChild("Stun")
	local busy = char:FindFirstChild("Busy")
	if (stun and stun:IsA("ValueBase") and (tonumber(stun.Value) or 0) > 0)
		or (busy and busy:IsA("BoolValue") and busy.Value == true) then
		return false
	end

	local lvObj = curTool:FindFirstChild("Level")
	local lv = (lvObj and tonumber(lvObj.Value)) or tonumber(curTool:GetAttribute("Level")) or 0
	if lv < reqLv then return false end

	for _, c in ipairs(char:GetChildren()) do
		if string.find(c.Name, "Diablo", 1, true) or string.find(c.Name, "Overheat", 1, true) then
			return false
		end
	end

	local pg = LocalPlayer:FindFirstChild("PlayerGui")
	local skills = pg and pg:FindFirstChild("Main") and pg.Main:FindFirstChild("Skills")
	local tFrame = skills and skills:FindFirstChild(curTool.Name)
	local vBtn = tFrame and tFrame:FindFirstChild("V")
	if not vBtn or not vBtn.Visible then return false end

	local cd = vBtn:FindFirstChild("Cooldown")
	if cd and cd:IsA("GuiObject") and cd.Size.X.Scale > 0.02 then
		return false
	end

	Combat.LastBlackLegVTime = now
	task.spawn(function()
		pcall(function()
			local vim = game:GetService("VirtualInputManager")
			vim:SendKeyEvent(true, Enum.KeyCode.V, false, game)
			task.wait(0.06)
			vim:SendKeyEvent(false, Enum.KeyCode.V, false, game)
		end)
	end)
	return true
end

local function isRealTool(tool)
	return tool ~= nil
		and tool:IsA("Tool")
		and tool:GetAttribute("ConsoleTool") ~= true
		and tool:GetAttribute("OriginalName") == nil
		and not (tool.Name == "Tool" and tool.ToolTip == "")
end

function Combat.EquipWeapon(preferType, exactName)
	local char, _, hum = Move.GetCharParts()
	local bp = LocalPlayer:FindFirstChild("Backpack")
	if not char or not hum or hum.Health <= 0 or not bp then return nil end

	local equipped = char:FindFirstChildOfClass("Tool")
	if exactName then
		if isRealTool(equipped) and string.lower(equipped.Name) == string.lower(exactName) then
			return equipped
		end
		for _, tool in ipairs(bp:GetChildren()) do
			if isRealTool(tool) and string.lower(tool.Name) == string.lower(exactName) then
				pcall(function() hum:EquipTool(tool) end)
				return tool
			end
		end
	end

	local targetTip = preferType or "Melee"
	if isRealTool(equipped) and equipped.ToolTip == targetTip then
		return equipped
	end

	for _, tool in ipairs(bp:GetChildren()) do
		if isRealTool(tool) and tool.ToolTip == targetTip then
			pcall(function() hum:EquipTool(tool) end)
			return tool
		end
	end

	-- Dự phòng: chọn bất kỳ vũ khí đánh gần nào (Melee / Sword)
	for _, tip in ipairs({ "Melee", "Sword" }) do
		if isRealTool(equipped) and equipped.ToolTip == tip then return equipped end
		for _, tool in ipairs(bp:GetChildren()) do
			if isRealTool(tool) and tool.ToolTip == tip then
				pcall(function() hum:EquipTool(tool) end)
				return tool
			end
		end
	end
	return isRealTool(equipped) and equipped or nil
end

-- ============================================================================
-- 4. QUÉT QUÁI, GOM QUÁI (BRING MOB) & FAST ATTACK (SENDHITSTOSERVER)
-- ============================================================================
function Combat.NormalizeName(rawName)
	if not rawName then return "" end
	local s = tostring(rawName)
	s = string.gsub(s, "%s*%[Lv%.%s*%d+%]", "")
	s = string.gsub(s, "%s*%[Raid Boss%]", "")
	s = string.gsub(s, "%s*%[Boss%]", "")
	s = string.gsub(s, "%s*Respawn Marker", "")
	s = string.match(s, "^%s*(.-)%s*$") or s
	return string.lower(s)
end

local function getModelRoot(model)
	if not model or not model:IsA("Model") then return nil end
	return model:FindFirstChild("HumanoidRootPart")
		or model:FindFirstChild("ModelHitbox")
		or model.PrimaryPart
		or model:FindFirstChildWhichIsA("BasePart")
end

local function isRawAlive(model)
	if not model or not model:IsA("Model") or not model:IsDescendantOf(workspace) then
		return false
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	local hrp = getModelRoot(model)
	return hum ~= nil and hum.Health > 0 and hrp ~= nil
end

function Combat.IsAlive(model)
	if not isRawAlive(model) then
		return false
	end
	local blacklistUntil = Combat.BlacklistedModels[model]
	if blacklistUntil and os.clock() < blacklistUntil then
		return false
	end
	return true
end

function Combat.GetEnemyPool()
	local pool = {}
	for _, folderName in ipairs({ "Enemies", "SeaBeasts" }) do
		local folder = workspace:FindFirstChild(folderName)
		if folder then
			for _, m in ipairs(folder:GetChildren()) do
				if m:IsA("Model") then table.insert(pool, m) end
			end
		end
	end
	return pool
end

function Combat.FindNearestEnemy(targetNames)
	local _, myHrp = Move.GetCharParts()
	if not myHrp then return nil end

	local nameSet = {}
	if type(targetNames) == "table" then
		for _, n in ipairs(targetNames) do nameSet[Combat.NormalizeName(n)] = true end
	elseif type(targetNames) == "string" then
		nameSet[Combat.NormalizeName(targetNames)] = true
	end

	local best, bestDist = nil, math.huge
	local fallback, fallbackDist = nil, math.huge
	for _, model in ipairs(Combat.GetEnemyPool()) do
		if nameSet[Combat.NormalizeName(model.Name)] and isRawAlive(model) then
			local hrp = getModelRoot(model)
			local d = (hrp.Position - myHrp.Position).Magnitude
			if Combat.IsAlive(model) then
				if d < bestDist then
					bestDist = d
					best = model
				end
			elseif d < fallbackDist then
				fallbackDist = d
				fallback = model
			end
		end
	end
	-- Nếu toàn bộ quái quanh đây bị tạm blacklist đồng thời -> xả khóa ngay để tránh đứng trơ không đánh
	if not best and fallback then
		Combat.BlacklistedModels[fallback] = nil
		return fallback
	end
	return best
end

function Combat.IsBossAlive(bossName)
	if Combat.FindNearestEnemy(bossName) then return true end
	local norm = Combat.NormalizeName(bossName)
	for _, m in ipairs(ReplicatedStorage:GetChildren()) do
		if m:IsA("Model") and Combat.NormalizeName(m.Name) == norm then
			local hum = m:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 then return true end
		end
	end
	return false
end

local lastSimRadiusTick = 0
local function maintainSimRadius()
	local now = os.clock()
	if (now - lastSimRadiusTick) < 2.0 then return end
	lastSimRadiusTick = now
	pcall(function()
		if type(setscriptable) == "function" then
			setscriptable(LocalPlayer, "SimulationRadius", true)
		end
		if type(sethiddenproperty) == "function" then
			sethiddenproperty(LocalPlayer, "SimulationRadius", math.huge)
		elseif type(setsimulationradius) == "function" then
			setsimulationradius(math.huge, math.huge)
		end
	end)
end

function Combat.ReleaseMob(model)
	if not model or not model.Parent then return end
	local hrp = model:FindFirstChild("HumanoidRootPart")
	local hum = model:FindFirstChildOfClass("Humanoid")
	if hrp then
		for _, bName in ipairs({ "KaitunBringBP", "KaitunBringBV" }) do
			local b = hrp:FindFirstChild(bName)
			if b then b:Destroy() end
		end
	end
	if hum and hum.WalkSpeed == 0 then
		hum.WalkSpeed = 16
		hum.AutoRotate = true
	end
end

function Combat.ReleaseAllMobs()
	Combat.LockedBringCFrame = nil
	for _, m in ipairs(Combat.GetEnemyPool()) do
		Combat.ReleaseMob(m)
	end
end

Core.OnCleanup(Combat.ReleaseAllMobs)

function Combat.BringSameType(anchorTarget)
	if not Config.BringMob or not anchorTarget or not Combat.IsAlive(anchorTarget) then
		return
	end
	local sbFolder = workspace:FindFirstChild("SeaBeasts")
	if anchorTarget:GetAttribute("IsBoss")
		or string.find(anchorTarget.Name, "Boss")
		or anchorTarget.Name == "Core"
		or (sbFolder and anchorTarget.Parent == sbFolder) then
		return
	end

	local _, myHrp = Move.GetCharParts()
	local anchorHrp = anchorTarget:FindFirstChild("HumanoidRootPart")
	if not myHrp or not anchorHrp then return end

	maintainSimRadius()
	if not Combat.LockedBringCFrame or (Combat.LockedBringCFrame.Position - anchorHrp.Position).Magnitude > 28 then
		Combat.LockedBringCFrame = anchorHrp.CFrame
	end

	local normType = Combat.NormalizeName(anchorTarget.Name)
	local targetPos = Combat.LockedBringCFrame.Position
	local maxDist = Config.BringRadius or 320
	local candidates = {}

	for _, model in ipairs(Combat.GetEnemyPool()) do
		if Combat.NormalizeName(model.Name) == normType and Combat.IsAlive(model) then
			local hrp = model:FindFirstChild("HumanoidRootPart")
			if hrp then
				local dist = (hrp.Position - targetPos).Magnitude
				if dist <= maxDist then
					local ownedByMe = true
					if type(isnetworkowner) == "function" then
						local okNet, resNet = pcall(isnetworkowner, hrp)
						if okNet and resNet == false then
							for _, plr in ipairs(Players:GetPlayers()) do
								local pHrp = plr ~= LocalPlayer and plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
								if pHrp and (pHrp.Position - hrp.Position).Magnitude <= 42 then
									ownedByMe = false
									break
								end
							end
						end
					end
					if ownedByMe then
						table.insert(candidates, { Model = model, Hrp = hrp, Hum = model:FindFirstChildOfClass("Humanoid"), Dist = dist })
					end
				end
			end
		end
	end

	table.sort(candidates, function(a, b) return a.Dist < b.Dist end)
	local limit = math.min(#candidates, Config.MaxBringCount or 6)
	for i = 1, limit do
		local c = candidates[i]
		pcall(function()
			if not c.Model:GetAttribute("KaitunNoCol") then
				c.Model:SetAttribute("KaitunNoCol", true)
				for _, p in ipairs(c.Model:GetDescendants()) do
					if p:IsA("BasePart") then p.CanCollide = false end
				end
			end
			if c.Hum then
				c.Hum.WalkSpeed = 0
				c.Hum.JumpPower = 0
				c.Hum.AutoRotate = false
			end
			local bp = c.Hrp:FindFirstChild("KaitunBringBP")
			if not bp then
				bp = Instance.new("BodyPosition")
				bp.Name = "KaitunBringBP"
				bp.MaxForce = Vector3.new(1e6, 1e6, 1e6)
				bp.P = 50000
				bp.D = 1000
				bp.Parent = c.Hrp
			end
			bp.Position = targetPos
			c.Hrp.AssemblyLinearVelocity = Vector3.zero
			if (c.Hrp.Position - targetPos).Magnitude > 6 then
				c.Hrp.CFrame = Combat.LockedBringCFrame
			end
		end)
	end
end

-- Lấy hệ thống Fast Attack của game hiện tại (SendHitsToServer + RegisterAttack + fallback Id mã hóa)
local RegisterAttackRE, RegisterHitRE, CombatFlags, CombatGlobal
local function resolveCombatNet()
	if RegisterAttackRE and RegisterAttackRE.Parent then return true end
	RegisterAttackRE, RegisterHitRE = nil, nil
	local ok = pcall(function()
		local netFolder = ReplicatedStorage.Modules.Net
		local netMod = require(netFolder)
		RegisterAttackRE = netMod:RemoteEvent("RegisterAttack", true) or netFolder:FindFirstChild("RE/RegisterAttack")
		RegisterHitRE = netMod:RemoteEvent("RegisterHit", true) or netFolder:FindFirstChild("RE/RegisterHit")
		if not RegisterAttackRE or not RegisterHitRE then
			for _, child in ipairs(netFolder:GetChildren()) do
				if child:IsA("RemoteEvent") then
					local idAttr = child:GetAttribute("Id")
					if idAttr or string.find(child.Name, "RegisterAttack", 1, true) then
						if string.find(child.Name, "Attack", 1, true) and not RegisterAttackRE then
							RegisterAttackRE = child
						elseif string.find(child.Name, "Hit", 1, true) and not RegisterHitRE then
							RegisterHitRE = child
						end
					end
				end
			end
		end
		CombatFlags = require(ReplicatedStorage.Modules.Flags)
		CombatGlobal = require(ReplicatedStorage.Global)
	end)
	return ok and RegisterAttackRE ~= nil
end

local getIdentity = getthreadidentity or getidentity
local setIdentity = setthreadidentity or setidentity

local HitboxLimbs = { "ModelHitbox", "Head", "UpperTorso", "RightUpperArm", "LeftUpperArm", "HumanoidRootPart" }
local function pickBestHitPart(model, fromPos, maxDist)
	local bestPart, bestDist = nil, math.huge
	for _, partName in ipairs(HitboxLimbs) do
		local part = model:FindFirstChild(partName)
		if part and part:IsA("BasePart") then
			local d = (part.Position - fromPos).Magnitude
			if d <= maxDist and d < bestDist then
				bestDist = d
				bestPart = part
			end
		end
	end
	if not bestPart then
		local root = getModelRoot(model)
		if root and (root.Position - fromPos).Magnitude <= maxDist then
			bestPart = root
		end
	end
	return bestPart
end

Combat.ComboIndex = Combat.ComboIndex or 0

function Combat.AttackNearby(primaryTarget)
	local now = os.clock()
	local delaySec = math.clamp(tonumber(Config.AttackDelay) or 0.025, 0.015, 0.2)
	if now - Combat.LastAttackTime < delaySec then return end

	local char, myHrp, myHum = Move.GetCharParts()
	if not char or not myHrp or not myHum or myHum.Health <= 0 then return end
	if myHum.Sit then
		myHum.Sit = false
	end

	local tool = char:FindFirstChildOfClass("Tool")
	if not isRealTool(tool) and (now - Combat.LastEquipTry) >= 0.25 then
		Combat.LastEquipTry = now
		Combat.EquipWeapon(Combat.LastWeaponType or "Melee", Combat.LastExactWeapon)
		tool = char:FindFirstChildOfClass("Tool")
	end
	if not isRealTool(tool) then return end

	if not resolveCombatNet() then return end

	local attackRange = 72
	local hits = {}
	if primaryTarget and Combat.IsAlive(primaryTarget) then
		local pPart = pickBestHitPart(primaryTarget, myHrp.Position, attackRange + 8)
		if pPart then
			table.insert(hits, { primaryTarget, pPart })
		end
	end

	for _, folderName in ipairs({ "Enemies", "SeaBeasts" }) do
		local folder = workspace:FindFirstChild(folderName)
		if folder then
			for _, m in ipairs(folder:GetChildren()) do
				if m ~= char and m ~= primaryTarget and m:IsA("Model") and Combat.IsAlive(m) then
					local part = pickBestHitPart(m, myHrp.Position, attackRange)
					if part then
						table.insert(hits, { m, part })
					end
				end
			end
		end
	end

	local primaryEntry = table.remove(hits, 1)
	if not primaryEntry then return end
	Combat.LastAttackTime = now
	Combat.ComboIndex = (Combat.ComboIndex % 4) + 1

	local primaryPart = primaryEntry[2]
	if tool.ToolTip == "Blox Fruit" then
		local lcr = tool:FindFirstChild("LeftClickRemote")
		if lcr and lcr:IsA("RemoteEvent") then
			pcall(function()
				local dir = (primaryPart.Position - myHrp.Position)
				local unitDir = dir.Magnitude > 0.01 and dir.Unit or Vector3.new(0, 0, -1)
				lcr:FireServer(unitDir, Combat.ComboIndex)
			end)
			return
		end
	end

	if CombatFlags and CombatFlags.COMBAT_REMOTE_THREAD and CombatGlobal and type(CombatGlobal.SendHitsToServer) == "function" then
		local prevId
		if getIdentity and setIdentity then
			prevId = getIdentity()
			setIdentity(2)
		end
		local ok, err = pcall(function()
			RegisterAttackRE:FireServer(0)
			CombatGlobal.SendHitsToServer(primaryPart, hits)
		end)
		if prevId then
			setIdentity(prevId)
		end
		if not ok then
			Core.Log("WARN", "Combat", "SendHitsToServer lỗi: " .. tostring(err))
		end
	elseif RegisterHitRE then
		pcall(function()
			RegisterAttackRE:FireServer(0)
			RegisterHitRE:FireServer(primaryPart, hits, nil, nil, Combat.ComboIndex)
		end)
	end
end

-- Worker Fast Attack độc lập bám Heartbeat (~40 nhịp/s), tự chuyển sang quái kế cận khi mục tiêu chính vừa chết
Core.TrackConn(RunService.Heartbeat:Connect(function()
	if not Core.IsValid() or not Config.AutoFarm then return end
	local now = os.clock()
	if (now - Combat.LastEngageTick) < 1.25 then
		local target = Combat.PrimaryTarget
		if not target or not Combat.IsAlive(target) then
			target = Combat.PrimaryTargetName and Combat.FindNearestEnemy(Combat.PrimaryTargetName) or nil
			if target then
				Combat.PrimaryTarget = target
			end
		end
		Combat.AttackNearby(target)
	end
end))

-- Hàm đánh 1 mục tiêu trọn gói trong một nhịp Heartbeat/loop (hover cao né chiêu, gom quái, đánh, chống kẹt)
function Combat.EngageModel(targetModel, weaponType, exactWeaponName, isBoss)
	if not targetModel or not Combat.IsAlive(targetModel) then
		Combat.LastTarget = nil
		Combat.LockedBringCFrame = nil
		return false
	end

	Combat.LastWeaponType = weaponType or "Melee"
	Combat.LastExactWeapon = exactWeaponName
	Combat.PrimaryTargetName = targetModel.Name

	local tHum = targetModel:FindFirstChildOfClass("Humanoid")
	local tHrp = getModelRoot(targetModel)
	if not tHum or not tHrp then return false end
	local treatAsBoss = isBoss or targetModel:GetAttribute("IsBoss") or (string.find(targetModel.Name, "Boss") ~= nil) or (targetModel.Name == "Core")
	local hoverOffset = (targetModel.Name == "Core")
		and 18
		or (treatAsBoss
			and math.clamp(tonumber(Config.BossHeightOffset) or 42, 15, 58)
			or math.clamp(tonumber(Config.HeightOffset) or 32, 15, 52))

	-- Chống quái ảo: nếu đứng trên đầu quái đánh mà máu không tụt tý nào thì tạm bỏ qua
	local now = os.clock()
	if Combat.LastTarget ~= targetModel then
		Combat.LastTarget = targetModel
		Combat.LastHealth = tHum.Health
		Combat.LastHealthTick = now
		Combat.UnscathedSec = 0
		Combat.LockedBringCFrame = tHrp.CFrame
	elseif tHum.Health < (Combat.LastHealth or math.huge) then
		Combat.LastHealth = tHum.Health
		Combat.LastHealthTick = now
		Combat.UnscathedSec = 0
	elseif (now - Combat.LastHealthTick) >= 0.5 then
		local _, myHrp = Move.GetCharParts()
		local hoverRange = hoverOffset + 26
		if myHrp and (myHrp.Position - tHrp.Position).Magnitude <= hoverRange then
			Combat.UnscathedSec += (now - Combat.LastHealthTick)
			local timeoutSec = treatAsBoss and 20.0 or 7.0
			if Combat.UnscathedSec >= timeoutSec then
				Core.Log("WARN", "Combat", "Bỏ qua mục tiêu kẹt đồng bộ: " .. targetModel.Name)
				Combat.BlacklistedModels[targetModel] = os.clock() + 12
				Combat.ReleaseMob(targetModel)
				Combat.LastTarget = nil
				return false
			end
		end
		Combat.LastHealthTick = now
	end

	local equippedTool = Combat.EquipWeapon(Combat.LastWeaponType, exactWeaponName)
	Combat.EnsureHakiActive()
	Combat.EnsureBlackLegBuff(equippedTool)
	if not treatAsBoss then
		Combat.BringSameType(targetModel)
	end

	local basePos = (Config.BringMob and not treatAsBoss and Combat.LockedBringCFrame and Combat.LockedBringCFrame.Position)
		or tHrp.Position
	-- Boss đứng chéo + cao (8, 42, 8) để vừa trong tầm hit vừa né chiêu bắn thẳng lên trên
	local hoverPos = treatAsBoss
		and (basePos + Vector3.new(6, hoverOffset, 6))
		or (basePos + Vector3.new(0, hoverOffset, 0))

	local arrived = Move.StepTo(hoverPos, 8, basePos)
	local _, curHrp = Move.GetCharParts()
	if arrived or (curHrp and (curHrp.Position - tHrp.Position).Magnitude <= 68) then
		Combat.PrimaryTarget = targetModel
		Combat.LastEngageTick = os.clock()
		Combat.AttackNearby(targetModel)
	end
	return true
end

Kaitun.Move = Move
Kaitun.Combat = Combat

end

-- ============================================================================
-- MODULE: 05_level_quests.lua
-- ============================================================================
do
-- 05_level_quests.lua
-- Chọn nhiệm vụ chuẩn theo Sea & Level, đọc QuestData độc lập ngôn ngữ, nhận Quest và cày quái

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Core = Kaitun.Core
local State = Kaitun.State
local Move = Kaitun.Move
local Combat = Kaitun.Combat

local QuestsMod = {
	EnemySpawnsCache = {},
	LastQuestAttempt = 0,
	SpawnScanIndex = {},
}

local BlacklistedQuests = {
	BartiloQuest = true,
	CitizenQuest = true,
	ImpelQuest = true,
	Trainees = true,
	MarineQuest = true,
}

-- Tọa độ dự phòng khi EnemySpawns chưa load hết vùng xa
local FallbackLocations = {
	-- Sea 1
	["bandit"] = Vector3.new(1059, 16, 1549),
	["monkey"] = Vector3.new(-1619, 21, 142),
	["gorilla"] = Vector3.new(-1237, 7, -486),
	["pirate"] = Vector3.new(-1140, 5, 3828),
	["brute"] = Vector3.new(-1145, 15, 4350),
	["desert bandit"] = Vector3.new(932, 7, 4484),
	["desert officer"] = Vector3.new(1572, 11, 4373),
	["snow bandit"] = Vector3.new(1289, 106, -1442),
	["snowman"] = Vector3.new(1289, 106, -1442),
	["chief petty officer"] = Vector3.new(-4855, 23, 4308),
	["sky bandit"] = Vector3.new(-4981, 278, -2830),
	["dark master"] = Vector3.new(-5250, 388, -2272),
	["prisoner"] = Vector3.new(5411, 96, 690),
	["dangerous prisoner"] = Vector3.new(5411, 96, 690),
	["toga warrior"] = Vector3.new(-1770, 8, -2775),
	["gladiator"] = Vector3.new(-1274, 8, -3250),
	["military soldier"] = Vector3.new(-5363, 42, 8548),
	["military spy"] = Vector3.new(-5787, 75, 8651),
	["fishman warrior"] = Vector3.new(60859, 19, 1501),
	["fishman commando"] = Vector3.new(61891, 19, 1470),
	["god's guard"] = Vector3.new(-4698, 845, -1912),
	["shanda"] = Vector3.new(-7685, 5566, -502),
	["royal squad"] = Vector3.new(-7685, 5606, -1442),
	["royal soldier"] = Vector3.new(-7828, 5606, -1744),
	["galley pirate"] = Vector3.new(5589, 45, 3996),
	["galley captain"] = Vector3.new(5649, 39, 4936),
	-- Sea 2
	["raider"] = Vector3.new(-607, 40, 2202),
	["mercenary"] = Vector3.new(-924, 73, 1788),
	["swan pirate"] = Vector3.new(967, 73, 1180),
	["factory staff"] = Vector3.new(936, 73, -71),
	["marine lieutenant"] = Vector3.new(-2766, 71, -3144),
	["marine captain"] = Vector3.new(-1805, 73, -3313),
	["zombie"] = Vector3.new(-5766, 48, -824),
	["vampire"] = Vector3.new(-6277, 9, -1269),
	["snow trooper"] = Vector3.new(392, 401, -5207),
	["winter warrior"] = Vector3.new(1205, 429, -5397),
	["lab subordinate"] = Vector3.new(-5693, 82, -4628),
	["horned warrior"] = Vector3.new(-6182, 29, -5914),
	["magma ninja"] = Vector3.new(-5846, 50, -5671),
	["lava pirate"] = Vector3.new(-5218, 30, -4999),
	["ship deckhand"] = Vector3.new(1176, 126, 33119),
	["ship engineer"] = Vector3.new(1025, 44, 32740),
	["ship steward"] = Vector3.new(815, 126, 33376),
	["ship officer"] = Vector3.new(694, 180, 33112),
	["arctic warrior"] = Vector3.new(6271, 28, -6151),
	["snow lurker"] = Vector3.new(5484, 28, -6733),
	["sea soldier"] = Vector3.new(-2840, 28, -9814),
	["water fighter"] = Vector3.new(-3512, 239, -10346),
	-- Sea 3
	["pirate millionaire"] = Vector3.new(-712, 98, 5711),
	["pistol billionaire"] = Vector3.new(-723, 147, 5931),
	["dragon crew warrior"] = Vector3.new(7021, 55, -730),
	["dragon crew archer"] = Vector3.new(6625, 378, 244),
	["hydra enforcer"] = Vector3.new(4547, 1001, 334),
	["venomous assailant"] = Vector3.new(4674, 1134, 847),
	["marine commodore"] = Vector3.new(2401, 123, -7589),
	["marine rear admiral"] = Vector3.new(3588, 229, -7085),
	["fishman raider"] = Vector3.new(-10941, 332, -8760),
	["fishman captain"] = Vector3.new(-11035, 332, -9087),
	["forest pirate"] = Vector3.new(-13446, 413, -7760),
	["mythological pirate"] = Vector3.new(-13510, 584, -6987),
	["jungle pirate"] = Vector3.new(-11778, 426, -10592),
	["musketeer pirate"] = Vector3.new(-13282, 496, -9565),
	["reborn skeleton"] = Vector3.new(-8764, 142, 5963),
	["living zombie"] = Vector3.new(-10103, 138, 5955),
	["demonic soul"] = Vector3.new(-9579, 6, 6194),
	["posessed mummy"] = Vector3.new(-9579, 6, 6194),
	["peanut scout"] = Vector3.new(-1993, 187, -10103),
	["peanut president"] = Vector3.new(-2215, 159, -10474),
	["ice cream chef"] = Vector3.new(-877, 118, -11032),
	["ice cream commander"] = Vector3.new(-877, 118, -11032),
	["cookie crafter"] = Vector3.new(-2021, 38, -12028),
	["cake guard"] = Vector3.new(-1418, 38, -12255),
	["baking staff"] = Vector3.new(-1932, 38, -12848),
	["head baker"] = Vector3.new(-2123, 110, -12897),
	["cocoa warrior"] = Vector3.new(110, 81, -12245),
	["chocolate bar battler"] = Vector3.new(579, 81, -12298),
	["sweet thief"] = Vector3.new(450, 81, -12581),
	["candy rebel"] = Vector3.new(47, 81, -12889),
	["candy pirate"] = Vector3.new(-1437, 17, -14385),
	["snow demon"] = Vector3.new(-916, 17, -14638),
	["isle outlaw"] = Vector3.new(-16162, 11, -96),
	["island boy"] = Vector3.new(-16357, 20, 1005),
	["sun-kissed warrior"] = Vector3.new(-16357, 20, 1005),
	["isle champion"] = Vector3.new(-16848, 21, 1041),
	["serpent hunter"] = Vector3.new(-16621, 121, 1290),
	["skull slayer"] = Vector3.new(-16811, 84, 1542),
}

function QuestsMod.GetEnemySpawns(enemyName)
	local norm = Combat.NormalizeName(enemyName)
	if next(QuestsMod.EnemySpawnsCache) == nil then
		local wo = workspace:FindFirstChild("_WorldOrigin")
		local spawns = wo and wo:FindFirstChild("EnemySpawns")
		if spawns then
			local children = spawns:GetChildren()
			if #children > 0 then
				for _, sp in ipairs(children) do
					local spNorm = Combat.NormalizeName(sp.Name)
					local bucket = QuestsMod.EnemySpawnsCache[spNorm]
					if not bucket then
						bucket = {}
						QuestsMod.EnemySpawnsCache[spNorm] = bucket
					end
					local pos = sp:IsA("BasePart") and sp.Position or sp:GetPivot().Position
					table.insert(bucket, pos)
				end
			end
		end
	end

	local list = QuestsMod.EnemySpawnsCache[norm]
	if list and #list > 0 then
		return list
	end
	if FallbackLocations[norm] then
		return { FallbackLocations[norm] }
	end
	return {}
end

function QuestsMod.GetActiveQuest()
	local ok, gd = pcall(function()
		return require(ReplicatedStorage.GuideModule.GuideData)
	end)
	if not ok or type(gd) ~= "table" or type(gd.Data) ~= "table" then
		return nil
	end
	local qd = gd.Data.QuestData
	if type(qd) ~= "table" or not qd.InternalQuestName then
		return nil
	end
	local enemyName, reqCount = nil, 0
	if qd.Info and type(qd.Info.Task) == "table" then
		for k, v in pairs(qd.Info.Task) do
			enemyName = tostring(k)
			reqCount = tonumber(v) or (type(v) == "table" and tonumber(v.Amount)) or 1
			break
		end
	end
	local curProg = (qd.Progress and enemyName and tonumber(qd.Progress[enemyName])) or 0
	return {
		QuestName = tostring(qd.InternalQuestName),
		DisplayName = qd.Info and qd.Info.Name or tostring(qd.InternalQuestName),
		EnemyName = enemyName,
		RequiredCount = reqCount,
		CurrentProgress = curProg,
		LevelReq = qd.Info and tonumber(qd.Info.LevelReq) or 0,
	}
end

function QuestsMod.AbandonQuest()
	pcall(function()
		local gd = require(ReplicatedStorage.GuideModule.GuideData)
		if type(gd.abandonQuest) == "function" then
			gd.abandonQuest()
		end
	end)
	Core.InvokeCommF("AbandonQuest")
end

-- Tạo danh sách Quest hợp lệ cho Sea hiện tại từ GuideModule.Data.NPCList + ReplicatedStorage.Quests (có cache)
function QuestsMod.BuildSeaQuestCatalog()
	local curSea = State.PlayerData.Sea or Core.GetSeaIndex()
	if QuestsMod._CatalogCache and QuestsMod._CatalogSea == curSea and #QuestsMod._CatalogCache > 0 then
		return QuestsMod._CatalogCache
	end

	local entries = {}
	local questsTbl, npcList
	pcall(function() questsTbl = require(ReplicatedStorage.Quests) end)
	pcall(function() npcList = require(ReplicatedStorage.GuideModule).Data.NPCList end)
	if type(questsTbl) ~= "table" then return entries end

	local npcByQuestId = {}
	if type(npcList) == "table" then
		for _, npcInfo in pairs(npcList) do
			if type(npcInfo) == "table" and npcInfo.InternalQuestName then
				npcByQuestId[tostring(npcInfo.InternalQuestName)] = {
					NPCName = npcInfo.NPCName,
					NPCPos = npcInfo.Position,
				}
			end
		end
	end

	for qId, subQuests in pairs(questsTbl) do
		local qIdStr = tostring(qId)
		if not BlacklistedQuests[qIdStr] and type(subQuests) == "table" then
			-- Chỉ lấy quest thuộc Sea hiện tại (nếu có trong NPCList) hoặc Submerged (Sea 3)
			local npcInfo = npcByQuestId[qIdStr]
			local isSubmerged = (State.PlayerData.Sea == 3 and string.find(qIdStr, "Submerged"))
			if npcInfo or isSubmerged then
				for subIdx, qInfo in ipairs(subQuests) do
					if type(qInfo) == "table" and qInfo.LevelReq and type(qInfo.Task) == "table" then
						for enemyName, reqCount in pairs(qInfo.Task) do
							local countNum = tonumber(reqCount) or 0
							local eName = tostring(enemyName)
							local spawns = QuestsMod.GetEnemySpawns(eName)
							if countNum > 1 and (#spawns > 0 or isSubmerged) then
								table.insert(entries, {
									QuestName = qIdStr,
									QuestIdx = subIdx,
									LevelReq = tonumber(qInfo.LevelReq) or 1,
									EnemyName = eName,
									RequiredCount = countNum,
									NPCPos = npcInfo and npcInfo.NPCPos or nil,
									NPCName = npcInfo and npcInfo.NPCName or qIdStr,
									SpawnPos = spawns[1],
								})
							end
							break
						end
					end
				end
			end
		end
	end

	table.sort(entries, function(a, b)
		return a.LevelReq > b.LevelReq
	end)
	if #entries > 0 then
		QuestsMod._CatalogCache = entries
		QuestsMod._CatalogSea = curSea
	end
	return entries
end

function QuestsMod.SelectBestLevelQuest(level)
	local catalog = QuestsMod.BuildSeaQuestCatalog()
	for _, q in ipairs(catalog) do
		if level >= q.LevelReq then
			return q
		end
	end
	return catalog[#catalog]
end

function QuestsMod.EnsureQuest(questName, questIdx, npcPos, expectedEnemy)
	local active = QuestsMod.GetActiveQuest()
	local isSameEnemy = (not expectedEnemy) or (active and active.EnemyName and Combat.NormalizeName(active.EnemyName) == Combat.NormalizeName(expectedEnemy))
	if active and active.QuestName == questName and isSameEnemy then
		return true
	end
	-- Nếu đang nhận một quest cũ khác không khớp (hoặc khác loại quái trong cùng NPC) -> bỏ để nhận quest chuẩn hơn
	if active and (active.QuestName ~= questName or not isSameEnemy) then
		QuestsMod.AbandonQuest()
		task.wait(0.2)
	end

	local _, myHrp = Move.GetCharParts()
	if npcPos and myHrp and (myHrp.Position - npcPos).Magnitude > 28 then
		Core.SetStatus("Đang bay đến NPC nhận nhiệm vụ: " .. questName, nil, "Di chuyển NPC")
		Move.StepTo(npcPos + Vector3.new(0, 3, 0), 10)
		return false
	end

	local now = os.clock()
	if now - QuestsMod.LastQuestAttempt < 1.5 then
		return false
	end
	QuestsMod.LastQuestAttempt = now

	Core.InvokeCommF("StartQuest", questName, questIdx)
	task.wait(0.2)
	active = QuestsMod.GetActiveQuest()
	local okMatch = active and active.QuestName == questName and ((not expectedEnemy) or (active.EnemyName and Combat.NormalizeName(active.EnemyName) == Combat.NormalizeName(expectedEnemy)))
	if okMatch then
		Core.Log("INFO", "Quest", string.format("Đã nhận Quest: %s #%d (%s)", questName, questIdx, tostring(active.EnemyName)))
		return true
	end
	return QuestsMod.GetActiveQuest() ~= nil
end

function QuestsMod.FarmTarget(enemyName, preferredPos, weaponType, exactWeaponName)
	local target = Combat.FindNearestEnemy(enemyName)
	if target then
		Combat.EngageModel(target, weaponType or "Melee", exactWeaponName)
		return true
	end

	-- Quái chưa thấy trong workspace.Enemies -> bay lướt qua các điểm spawn để stream & tìm
	local spawns = QuestsMod.GetEnemySpawns(enemyName)
	if #spawns == 0 and preferredPos then
		spawns = { preferredPos }
	end
	if #spawns == 0 then
		return false
	end

	local key = Combat.NormalizeName(enemyName)
	local idx = QuestsMod.SpawnScanIndex[key] or 1
	if idx > #spawns then idx = 1 end
	local scanPos = spawns[idx]
	local hoverOffset = tonumber(Core.Config.HeightOffset) or 32
	local hoverPos = scanPos + Vector3.new(0, hoverOffset, 0)

	local arrived = Move.StepTo(hoverPos, 12, scanPos)
	if arrived then
		QuestsMod.SpawnScanIndex[key] = (idx % #spawns) + 1
	end
	return false
end

function QuestsMod.StepLevelFarm(weaponType, exactWeaponName)
	local lv = State.PlayerData.Level
	local quest = QuestsMod.SelectBestLevelQuest(lv)
	if not quest then
		Core.SetStatus("Không tìm thấy nhiệm vụ hợp lệ ở Sea " .. tostring(State.PlayerData.Sea), nil, "Chờ nhiệm vụ")
		return
	end

	local hasQ = QuestsMod.EnsureQuest(quest.QuestName, quest.QuestIdx, quest.NPCPos, quest.EnemyName)
	local active = QuestsMod.GetActiveQuest()
	local targetEnemy = (active and active.EnemyName) or quest.EnemyName
	local progText = active and string.format(" (%d/%d)", active.CurrentProgress, active.RequiredCount) or ""

	if not hasQ and not active then
		return
	end

	Core.SetStatus(
		string.format("Cày Level %d • Nhiệm vụ: %s%s", lv, targetEnemy, progText),
		string.format("Vũ khí: %s (%s)", exactWeaponName or weaponType or "Melee", quest.QuestName),
		"Đang cày Level"
	)

	QuestsMod.FarmTarget(targetEnemy, quest.SpawnPos or quest.NPCPos, weaponType, exactWeaponName)
end

Kaitun.Quests = QuestsMod

end

-- ============================================================================
-- MODULE: 06_melee_shop_fruit.lua
-- ============================================================================
do
-- 06_melee_shop_fruit.lua
-- Tiến độ Võ (Godhuman), Mua Kiếm/Súng Shop (ưu tiên Beli cho Haki/Võ trước), Trái Ác Quỷ (tự nhặt/random/cất - KHÔNG ĂN) & Auto Raid kiếm Fragments

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Core = Kaitun.Core
local Config = Core.Config
local State = Kaitun.State
local Move = Kaitun.Move
local Combat = Kaitun.Combat
local Quests = Kaitun.Quests

local LocalPlayer = Players.LocalPlayer

local Progress = {
	MeleeOwned = {},
	LastMeleeScan = 0,
	LastShopAttempt = 0,
	LastBoneRoll = 0,
	LastElectroTry = 0,
	LastEclawTry = 0,
	ElectricQuestDone = false,
	FireEssenceGave = false,
	EctoSlotBizarre = nil,
}

local Fruits = {
	IgnoreStoreUntil = {},
	IgnoreWorldUntil = setmetatable({}, { __mode = "k" }),
	CollectStartTarget = nil,
	CollectStartTime = 0,
	LastGachaCheck = 0,
	LastStoreRun = 0,
}

local Raid = {
	LastChipBuy = 0,
	LastBeliChip = 0,
	CooldownUntil = 0,
	ActiveChip = "Ice",
}

-- ============================================================================
-- 1. CẤU HÌNH CHUỖI VÕ (GODHUMAN) & KIỂM TRA SỞ HỮU / MASTERY
-- ============================================================================
local MeleeChain = {
	{ Name = "Black Leg",       Remote = "BuyBlackLeg",       Beli = 150000,  Frags = 0,    Seas = { 1, 2, 3 }, TargetMas = 400, Tier = 1, NpcName = "Dark Step Teacher",    FallbackPos = { [1] = Vector3.new(-988, 13, 3996), [2] = Vector3.new(-4752.4, 33.9, -4848.0), [3] = Vector3.new(-5043.64, 371.35, -3183.40) } },
	{ Name = "Electro",         Remote = "BuyElectro",        Beli = 500000,  Frags = 0,    Seas = { 1, 2, 3 }, TargetMas = 400, Tier = 1, NpcName = "Mad Scientist",        FallbackPos = { [1] = Vector3.new(-5382.27, 14.15, -2150.34), [2] = Vector3.new(-4866.2, 33.9, -4767.1), [3] = Vector3.new(-4993.20, 314.56, -3198.06) } },
	{ Name = "Fishman Karate",  Remote = "BuyFishmanKarate",  Beli = 750000,  Frags = 0,    Seas = { 1, 2, 3 }, TargetMas = 400, Tier = 1, NpcName = "Water Kung-fu Teacher", FallbackPos = { [1] = Vector3.new(61583, 19, 989), [2] = Vector3.new(-4957.7, 35.9, -4665.6), [3] = Vector3.new(-5017.39, 371.35, -3187.53) } },
	{ Name = "Dragon Claw",     Remote = nil,                 Beli = 0,       Frags = 1500, Seas = { 2, 3 },    TargetMas = 400, Tier = 1, NpcName = "Sabi",                 FallbackPos = { [2] = Vector3.new(699.0, 185.7, 654.9), [3] = Vector3.new(-4980, 297, -3200) } },
	{ Name = "Superhuman",      Remote = "BuySuperhuman",     Beli = 3000000, Frags = 0,    Seas = { 2, 3 },    TargetMas = 400, Tier = 2, NpcName = "Martial Arts Master",  FallbackPos = { [2] = Vector3.new(1377.1, 246.5, -5190.0), [3] = Vector3.new(-4997.53, 371.35, -3197.46) }, Req = { ["Black Leg"] = 300, ["Electro"] = 300, ["Fishman Karate"] = 300, ["Dragon Claw"] = 300 } },
	{ Name = "Death Step",      Remote = "BuyDeathStep",      Beli = 2500000, Frags = 5000, Seas = { 2, 3 },    TargetMas = 400, Tier = 2, NpcName = "Phoeyu, the Reformed", FallbackPos = { [2] = Vector3.new(6356.5, 296.1, -6762.8), [3] = Vector3.new(-4997.64, 314.56, -3220.37) }, Req = { ["Black Leg"] = 400 } },
	{ Name = "Sharkman Karate", Remote = "BuySharkmanKarate", Beli = 2500000, Frags = 5000, Seas = { 2, 3 },    TargetMas = 400, Tier = 2, NpcName = "Sharkman Teacher",     FallbackPos = { [2] = Vector3.new(-2599.6, 238.2, -10316.0), [3] = Vector3.new(-4970.48, 314.56, -3225.04) }, Req = { ["Fishman Karate"] = 400 } },
	{ Name = "Electric Claw",   Remote = "BuyElectricClaw",   Beli = 2500000, Frags = 5000, Seas = { 3 },       TargetMas = 400, Tier = 2, NpcName = "Previous Hero",      FallbackPos = Vector3.new(-10371, 331, -10131), Req = { ["Electro"] = 400 } },
	{ Name = "Dragon Talon",    Remote = "BuyDragonTalon",    Beli = 3000000, Frags = 5000, Seas = { 3 },       TargetMas = 400, Tier = 2, NpcName = "Uzoth",              FallbackPos = Vector3.new(5661, 1210, 863), Req = { ["Dragon Claw"] = 400 } },
	{ Name = "Godhuman",        Remote = "BuyGodhuman",       Beli = 5000000, Frags = 5000, Seas = { 3 },       TargetMas = 350, Tier = 3, NpcName = "Ancient Monk",       FallbackPos = Vector3.new(-13776, 334, -9884), Req = { ["Superhuman"] = 400, ["Death Step"] = 400, ["Sharkman Karate"] = 400, ["Electric Claw"] = 400, ["Dragon Talon"] = 400 } },
}

local GodhumanMats = {
	{ Name = "Fish Tail",      Count = 20, Sea = 3, Enemies = { "Fishman Raider", "Fishman Captain" } },
	{ Name = "Dragon Scale",   Count = 10, Sea = 3, Enemies = { "Dragon Crew Warrior", "Dragon Crew Archer" } },
	{ Name = "Magma Ore",      Count = 20, Sea = 2, Enemies = { "Magma Ninja", "Lava Pirate" } },
	{ Name = "Mystic Droplet", Count = 10, Sea = 2, Enemies = { "Water Fighter", "Sea Soldier" } },
}

local function inSeaList(seas, sea)
	for _, s in ipairs(seas) do
		if s == sea then return true end
	end
	return false
end

local function findNpcPosition(npcName, fallbackPos)
	for _, container in ipairs({ workspace:FindFirstChild("NPCs"), ReplicatedStorage:FindFirstChild("NPCs") }) do
		if container then
			local npc = container:FindFirstChild(npcName)
			if npc then
				return npc:GetPivot().Position
			end
		end
	end
	if type(fallbackPos) == "table" then
		return fallbackPos[State.PlayerData.Sea] or fallbackPos[1] or fallbackPos[2] or fallbackPos[3]
	end
	return fallbackPos
end

local function hasMeleeTool(styleName)
	local target = string.lower(tostring(styleName or ""))
	if target == "" then return false end
	for _, cont in ipairs({ LocalPlayer:FindFirstChild("Backpack"), LocalPlayer.Character }) do
		if cont then
			for _, t in ipairs(cont:GetChildren()) do
				if t:IsA("Tool") and string.lower(t.Name) == target then
					return true
				end
			end
		end
	end
	return false
end

function Progress.RefreshMeleeOwnership(force)
	local now = os.clock()
	if not force and (now - Progress.LastMeleeScan) < 8 then
		return Progress.MeleeOwned
	end
	Progress.LastMeleeScan = now

	for _, def in ipairs(MeleeChain) do
		if State.HasItem(def.Name) or State.GetMastery(def.Name) > 0 or hasMeleeTool(def.Name) then
			Progress.MeleeOwned[def.Name] = true
		elseif not Progress.MeleeOwned[def.Name] then
			local ok, res
			if def.Remote then
				ok, res = Core.InvokeCommF(def.Remote, true)
				if ok and res == 1 then
					Progress.MeleeOwned[def.Name] = true
				end
			else
				ok, res = Core.InvokeCommF("BlackbeardReward", "DragonClaw", "1")
				if ok and (res == 1 or res == true) then
					Progress.MeleeOwned[def.Name] = true
				end
			end
		end
	end
	return Progress.MeleeOwned
end

local function hasPrereqsMet(def)
	if not def.Req then return true end
	for reqName, reqMas in pairs(def.Req) do
		if State.GetMastery(reqName) < reqMas then
			return false
		end
	end
	return true
end

-- Trả về vũ khí Melee nên trang bị để tối ưu mastery lên Godhuman
function Progress.GetDesiredWeapon()
	Progress.RefreshMeleeOwnership(false)

	-- Ưu tiên võ ĐÃ SỞ HỮU nhưng chưa đủ mastery mục tiêu (Tier 1 -> Tier 2 -> Tier 3)
	for _, def in ipairs(MeleeChain) do
		if Progress.MeleeOwned[def.Name] and State.GetMastery(def.Name) < def.TargetMas then
			return "Melee", def.Name
		end
	end

	-- Nếu tất cả võ đang có đã đạt mốc mastery -> chọn võ mạnh nhất hiện có
	for i = #MeleeChain, 1, -1 do
		local def = MeleeChain[i]
		if Progress.MeleeOwned[def.Name] then
			return "Melee", def.Name
		end
	end
	return "Melee", nil
end

-- Đặt cọc Beli cho Haki + Võ tiếp theo trước khi cho phép tiêu tiền mua Kiếm/Súng shop
function Progress.GetReservedBeli()
	local reserved = 0
	local pd = State.PlayerData
	local sea = pd.Sea

	local hCfg = Config["Buy Haki"] or {}
	if hCfg.Skyjump and not State.Haki.Skyjump then reserved += 10000 end
	if hCfg.Buso and not State.Haki.Buso then reserved += 25000 end
	if hCfg.Soru and not State.Haki.Soru then reserved += 100000 end
	if hCfg.Observation and not State.Haki.Observation and pd.Level >= 300 then
		reserved += 750000
	end

	-- Dự trữ Beli cho 1 món Võ kế tiếp hợp Sea hiện tại (không gom trước món quá xa tầm)
	for _, def in ipairs(MeleeChain) do
		if not Progress.MeleeOwned[def.Name] and def.Beli > 0 and inSeaList(def.Seas, sea) then
			if def.Tier == 1 or hasPrereqsMet(def) then
				reserved += def.Beli
				break
			end
		end
	end

	return reserved
end

local function verifyStyleOwned(def)
	if hasMeleeTool(def.Name) or State.HasItem(def.Name) then
		return true
	end
	if def.Remote then
		local ok, res = Core.InvokeCommF(def.Remote, true)
		return ok and res == 1
	end
	local okD, resD = Core.InvokeCommF("BlackbeardReward", "DragonClaw", "1")
	return okD and (resD == 1 or resD == true)
end

local function invokeBuyStyle(def)
	if def.Name == "Dragon Claw" then
		Core.InvokeCommF("BlackbeardReward", "DragonClaw", "1")
		Core.InvokeCommF("BlackbeardReward", "DragonClaw", "2")
		return verifyStyleOwned(def)
	end
	if def.Remote then
		Core.InvokeCommF(def.Remote, true)
		Core.InvokeCommF(def.Remote)
		return verifyStyleOwned(def)
	end
	return false
end

local function hasUnfinishedTier1Melee()
	for _, def in ipairs(MeleeChain) do
		if def.Tier == 1 and def.Name ~= "Combat" and Progress.MeleeOwned[def.Name] and State.GetMastery(def.Name) < def.TargetMas then
			return true
		end
	end
	return false
end

local function hasLightningBolt()
	if State.HasItem("Lightning Bolt") then return true end
	local bp = LocalPlayer:FindFirstChild("Backpack")
	local char = LocalPlayer.Character
	if (bp and bp:FindFirstChild("Lightning Bolt")) or (char and char:FindFirstChild("Lightning Bolt")) then
		return true
	end
	local okRead, qty = pcall(function()
		local irs = require(ReplicatedStorage:WaitForChild("ItemReplicationService", 1))
		if irs and irs.KEYS then
			return irs:ReadItem(irs.KEYS.QUANTITY, 1588) or (irs:ReadItem(irs.KEYS.IS_OWNED, 1588) and 1 or 0)
		end
		return 0
	end)
	return okRead and (tonumber(qty) or 0) > 0
end

local function isElectroReadyToBuy()
	if Progress.ElectricQuestDone or hasLightningBolt() then
		return true
	end
	local okSt, st = Core.InvokeCommF("ElectroQuestState")
	return okSt and (st == 2 or st == 3 or st == 4)
end

local function equipMeleeByName(name)
	if not name then return end
	for _, def in ipairs(MeleeChain) do
		if def.Name == name then
			invokeBuyStyle(def)
			return
		end
	end
end

local function canAttemptNpcQuestOrVisit(def, hasUnfinishedV1)
	if def.Name == "Electro" and State.PlayerData.Sea == 1 then
		if State.PlayerData.Level < 150 or not isElectroReadyToBuy() then
			return false
		end
	elseif def.Name == "Death Step" then
		local map = workspace:FindFirstChild("Map")
		local iceCastle = map and map:FindFirstChild("IceCastle")
		local hall = iceCastle and iceCastle:FindFirstChild("Hall")
		local libDoor = hall and hall:FindFirstChild("LibraryDoor")
		local phoeyuDoor = libDoor and libDoor:FindFirstChild("PhoeyuDoor")
		local doorOpened = phoeyuDoor and phoeyuDoor:IsA("BasePart") and phoeyuDoor.CanCollide == false
		if not doorOpened then
			local okLib, opened = Core.InvokeCommF("OpenLibrary")
			if not (okLib and opened == true) then return false end
		end
	elseif def.Name == "Sharkman Karate" then
		local okCheck, chk = Core.InvokeCommF("BuySharkmanKarate", true)
		if not okCheck or type(chk) == "string" then return false end
	elseif def.Name == "Electric Claw" then
		return false -- Dùng handler riêng ở StepSpecialTask (Start -> Mansion -> Buy)
	elseif def.Name == "Dragon Talon" then
		local okChk, chk = Core.InvokeCommF("BuyDragonTalon", true)
		if okChk and type(chk) == "string" and not Progress.FireEssenceGave then return false end
	elseif def.Name == "Godhuman" then
		for _, mat in ipairs(GodhumanMats) do
			if State.GetItemCount(mat.Name) < mat.Count then return false end
		end
	end
	return not (def.Tier == 1 and hasUnfinishedV1 and def.Name == "Electro" and not isElectroReadyToBuy())
end

-- ============================================================================
-- 2. HỆ THỐNG MUA VÕ & LÀM ĐIỀU KIỆN PHỤ (LIGHTNING BOLT, E-CLAW, FIRE ESSENCE)
-- ============================================================================
function Progress.MeleeBuyStep()
	if Config.Quest and Config.Quest.Godhuman == false then return false end
	local now = os.clock()
	if (now - Progress.LastMeleeScan) < 2.5 then return false end
	Progress.RefreshMeleeOwnership(false)

	local pd = State.PlayerData
	local sea = pd.Sea
	local hasUnfinishedV1 = hasUnfinishedTier1Melee()

	for _, def in ipairs(MeleeChain) do
		if not Progress.MeleeOwned[def.Name] and inSeaList(def.Seas, sea) and hasPrereqsMet(def) then
			if pd.Beli >= def.Beli and pd.Fragments >= def.Frags and canAttemptNpcQuestOrVisit(def, hasUnfinishedV1) then
				-- Luôn thử mua bằng lệnh từ xa trước (cất kho dùng sau, không cần bay lại gần nếu server bán thẳng)
				local bought = invokeBuyStyle(def)
				if not bought and not hasUnfinishedV1 then
					-- Chỉ bay tới NPC khi không bận cày võ dở < 400 và mua từ xa thất bại
					local pos = findNpcPosition(def.NpcName, def.FallbackPos)
					if pos then
						local _, hrp = Move.GetCharParts()
						if hrp and (hrp.Position - pos).Magnitude > 25 then
							Move.GoToSync(CFrame.new(pos + Vector3.new(0, 3, 2)), 12, 45)
						end
						bought = invokeBuyStyle(def)
					end
				end

				if bought or State.HasItem(def.Name) or hasMeleeTool(def.Name) then
					Progress.MeleeOwned[def.Name] = true
					Core.Log("INFO", "Melee", "Đã mua từ xa / sở hữu võ: " .. def.Name)
					local _, desiredName = Progress.GetDesiredWeapon()
					if desiredName and desiredName ~= def.Name then
						task.wait(0.15)
						equipMeleeByName(desiredName)
					end
					return true
				end
			end
		end
	end
	return false
end

local function findChargedCloudPart()
	local cloudPart = nil
	pcall(function()
		local bm = ReplicatedStorage:FindFirstChild("BonusMoments")
		local mod = bm and bm:FindFirstChild("Electric Fighting Teacher")
		local req = mod and require(mod)
		if req and req.RemoteEvents and req.RemoteEvents.Charge and type(getupvalues) == "function" then
			for _, uv in pairs(getupvalues(req.RemoteEvents.Charge)) do
				if type(uv) == "table" then
					for part, active in pairs(uv) do
						if typeof(part) == "Instance" and part:IsA("BasePart") and part.Parent and active == true then
							cloudPart = part
							break
						end
					end
				end
			end
		end
	end)
	if not cloudPart then
		local cp = workspace:FindFirstChild("CloudPieces")
		if cp then
			cloudPart = cp:FindFirstChildWhichIsA("BasePart")
		end
	end
	return cloudPart
end

local function stepElectroQuest()
	local pd = State.PlayerData
	if pd.Sea ~= 1 or pd.Level < 150 or pd.Beli < 500000 or Progress.MeleeOwned["Electro"] then
		return false
	end
	-- Đợi cày xong võ Tier 1 đang dở lên 400 Mastery mới bay đi đập mây sét mở Electro
	if hasUnfinishedTier1Melee() then
		return false
	end

	if isElectroReadyToBuy() then
		Progress.ElectricQuestDone = true
		local okBuy, resBuy = Core.InvokeCommF("BuyElectro")
		if okBuy and (resBuy == 1 or resBuy == 2 or resBuy == true) then
			Progress.MeleeOwned["Electro"] = true
			Core.Log("INFO", "Melee", "Đã hoàn tất & mua Electro bằng lệnh!")
		end
		return false
	end

	local now = os.clock()
	if (now - Progress.LastElectroTry) < 20 then return false end

	local okSt, st = Core.InvokeCommF("ElectroQuestState")
	if not okSt or st == 0 then
		Core.SetStatus("Đang bay đến Mad Scientist nhận nhiệm vụ Electro", "Skylands", "Mở khóa Võ")
		local npcPos = findNpcPosition("Mad Scientist", Vector3.new(-4608, 873, -1668))
		if Move.GoToSync(CFrame.new(npcPos + Vector3.new(0, 3, 2)), 10, 60) then
			Core.InvokeCommF("AcceptElectroQuest")
			task.wait(0.3)
		end
	end

	-- Bay thẳng tới đám mây sét trên Skylands để đánh lấy Lightning Bolt
	local cloudPart = findChargedCloudPart()
	if not cloudPart then
		local map = workspace:FindFirstChild("Map")
		local sky = map and map:FindFirstChild("Sky")
		local skyWaitPos = (sky and (sky:GetPivot().Position + Vector3.new(0, 350, 0))) or Vector3.new(-4450, 1000, -500)
		local _, curHrp = Move.GetCharParts()
		if curHrp and (curHrp.Position - skyWaitPos).Magnitude > 250 then
			Core.SetStatus("Đang bay lên vùng mây Skylands mở Electro", nil, "Mở khóa Võ")
			Move.GoToSync(CFrame.new(skyWaitPos), 180, 90)
			cloudPart = findChargedCloudPart()
		end
	end

	if cloudPart and cloudPart.Parent then
		Core.SetStatus("Đang nạp sét nhiệm vụ Electro...", nil, "Mở khóa Võ")
		if Move.GoToSync(CFrame.new(cloudPart.Position + Vector3.new(0, 3, 0)), 14, 60) then
			local tAtk = os.clock()
			while Core.IsValid() and Core.Config.AutoFarm and not hasLightningBolt() and (os.clock() - tAtk) < 12 do
				if cloudPart and cloudPart.Parent then
					Move.StepTo(CFrame.new(cloudPart.Position + Vector3.new(0, 3, 0)), 10)
				end
				pcall(function()
					Combat.EquipWeapon("Melee")
					local vim = game:GetService("VirtualInputManager")
					vim:SendMouseButtonEvent(0, 0, 0, true, game, 1)
					task.wait(0.05)
					vim:SendMouseButtonEvent(0, 0, 0, false, game, 1)
				end)
				task.wait(0.1)
			end
			if isElectroReadyToBuy() then
				Progress.ElectricQuestDone = true
				Core.InvokeCommF("BuyElectro")
				return true
			end
		end
	end

	Progress.LastElectroTry = os.clock()
	return false
end

local function stepElectricClawQuest()
	local pd = State.PlayerData
	if pd.Sea ~= 3 or Progress.MeleeOwned["Electric Claw"] then return false end
	if State.GetMastery("Electro") < 400 or pd.Beli < 2500000 or pd.Fragments < 5000 then return false end
	if (os.clock() - Progress.LastEclawTry) < 35 then return false end
	Progress.LastEclawTry = os.clock()

	Core.SetStatus("Đang mở khóa võ Electric Claw (Previous Hero -> Mansion)", nil, "Mở khóa Võ")
	local heroPos = findNpcPosition("Previous Hero", Vector3.new(-10371, 331, -10131))
	if Move.GoToSync(CFrame.new(heroPos + Vector3.new(0, 3, 2)), 12, 25) then
		Core.InvokeCommF("BuyElectricClaw", "Start")
		task.wait(0.3)
		local mansionPos = Vector3.new(-12548, 337, -7487)
		if Move.GoToSync(CFrame.new(mansionPos), 25, 25) then
			task.wait(0.4)
			if Move.GoToSync(CFrame.new(heroPos + Vector3.new(0, 3, 2)), 15, 25) then
				local ok, res = Core.InvokeCommF("BuyElectricClaw")
				if ok and (res == 1 or res == 2) then
					Progress.MeleeOwned["Electric Claw"] = true
					Core.Log("INFO", "Melee", "Đã mở khóa Electric Claw!")
					return true
				end
			end
		end
	end
	return false
end

local function stepDragonTalonAndBones()
	local pd = State.PlayerData
	if pd.Sea ~= 3 then return false end

	local needDragonTalon = (not Progress.MeleeOwned["Dragon Talon"]) and (State.GetMastery("Dragon Claw") >= 400)
	local needCdkHallow = (Config.Quest and Config.Quest["CDK"] ~= false)
		and not State.HasItem("Cursed Dual Katana")
		and State.HasItem("Yama")
		and State.GetMastery("Yama") >= 350
	local needHallowEssence = (not State.HasItem("Hallow Essence")) and (needCdkHallow or not State.HasItem("Hallow Scythe"))

	if not needDragonTalon and not needHallowEssence then
		return false
	end

	if needDragonTalon and State.HasItem("Fire Essence") then
		Core.SetStatus("Đang nộp Fire Essence cho Uzoth (Dragon Talon)", nil, "Mở khóa Võ")
		local uzothPos = findNpcPosition("Uzoth", Vector3.new(5661, 1210, 863))
		if Move.GoToSync(CFrame.new(uzothPos + Vector3.new(0, 3, 2)), 15, 25) then
			Combat.EquipWeapon(nil, "Fire Essence")
			Core.InvokeCommF("BuyDragonTalon", true)
			task.wait(0.3)
			if not State.HasItem("Fire Essence") then
				Progress.FireEssenceGave = true
				if pd.Beli >= 3000000 and pd.Fragments >= 5000 then
					Core.InvokeCommF("BuyDragonTalon")
				end
				return true
			end
		end
		return false
	end

	local bones = State.GetItemCount("Bones")
	-- Giữ sẵn 500 Bones cho Skull Guitar nếu chưa chế tạo, trừ khi đang cần gấp Fire Essence / CDK Evil 3
	local keepForGuitar = (Config.Quest and Config.Quest["SkullGuitar"] ~= false and not State.HasItem("Skull Guitar")) and 500 or 0
	if bones >= (keepForGuitar + 50) and (os.clock() - Progress.LastBoneRoll) >= 5 then
		Progress.LastBoneRoll = os.clock()
		Core.InvokeCommF("Bones", "Buy", 1, 1)
	elseif needDragonTalon and pd.Level >= 2025 then
		Core.SetStatus("Đang farm Bones kiếm Fire Essence (Dragon Talon)", "Bones: " .. bones .. "/50", "Farm Nguyên liệu")
		Quests.FarmTarget("Posessed Mummy", Vector3.new(-9579, 6, 6194), select(1, Progress.GetDesiredWeapon()))
		return true
	elseif needHallowEssence and (pd.Level >= State.MaxLevel or needCdkHallow) and bones < (keepForGuitar + 50) then
		Core.SetStatus("Đang farm Bones đổi Hallow Essence (Soul Reaper)", "Bones: " .. bones .. "/" .. (keepForGuitar + 50), "Farm Nguyên liệu")
		Quests.FarmTarget("Posessed Mummy", Vector3.new(-9579, 6, 6194), select(1, Progress.GetDesiredWeapon()))
		return true
	end
	return false
end

-- ============================================================================
-- 3. MUA KIẾM / SÚNG SHOP THEO CONFIG (CHỈ MUA KHI DƯ BELI SAU ĐẶT CỌC)
-- ============================================================================
local LegacyShopWeapons = {
	-- Kiếm
	"Cutlass", "Katana", "Dual Katana", "Iron Mace", "Triple Katana",
	"Dual-Headed Blade", "Soul Cane", "Bisento",
	-- Súng
	"Musket", "Flintlock", "Refined Slingshot", "Dual Flintlock",
	{ Name = "Cannon", MinSea = 2, MinLv = 800 },
}

local ShopCache
local function getShopPrice(name)
	if not ShopCache then
		pcall(function() ShopCache = require(ReplicatedStorage.Shop).LEGACY_BELI_ITEMS end)
	end
	local entry = ShopCache and ShopCache[name]
	return type(entry) == "table" and tonumber(entry.Price) or nil
end

local function isWantedInConfig(itemName)
	local target = string.lower(itemName)
	for _, list in ipairs({ Config.Sword or {}, Config.Gun or {} }) do
		for _, v in ipairs(list) do
			if string.lower(v) == target then return true end
		end
	end
	return false
end

function Progress.ShopStep()
	local now = os.clock()
	if (now - Progress.LastShopAttempt) < 12 then return false end
	Progress.LastShopAttempt = now

	local pd = State.PlayerData
	local reserved = (Config.KeepBeliReserve ~= false) and Progress.GetReservedBeli() or 0

	-- 1. Mua Kiếm/Súng bằng Beli dư
	for _, item in ipairs(LegacyShopWeapons) do
		local name = type(item) == "table" and item.Name or item
		local minSea = type(item) == "table" and item.MinSea or 1
		local minLv = type(item) == "table" and item.MinLv or 1

		if pd.Sea >= minSea and pd.Level >= minLv and isWantedInConfig(name) and not State.HasItem(name) then
			local price = getShopPrice(name)
			if price and (pd.Beli - price) >= reserved then
				local ok, res = Core.InvokeCommF("BuyItem", name)
				if ok and (res == 1 or res == 2) then
					Core.Log("INFO", "Shop", string.format("Đã mua %s (giá $%d)", name, price))
					return true
				end
			end
		end
	end

	-- 2. Mua Kabucha (1500 Fragments) ở Sea 2/3 nếu thiếu và không giành Frags của Võ hiện tại
	if pd.Sea >= 2 and isWantedInConfig("Kabucha") and not State.HasItem("Kabucha") and pd.Fragments >= 1500 then
		Core.InvokeCommF("BlackbeardReward", "Slingshot", "1")
		local ok, res = Core.InvokeCommF("BlackbeardReward", "Slingshot", "2")
		if ok and (res == 1 or res == 2) then
			Core.Log("INFO", "Shop", "Đã mua súng Kabucha (1500 Frags)")
			return true
		end
	end

	-- 3. Mua vật phẩm Ectoplasm (Bizarre Revolver 25 Ecto / Midnight Blade 100 Ecto) ở Sea 2
	if pd.Sea == 2 then
		local okE, ecto = Core.InvokeCommF("Ectoplasm", "Check")
		local ectoNum = okE and tonumber(ecto) or State.GetItemCount("Ectoplasm")
		if isWantedInConfig("Bizarre Revolver") and not State.HasItem("Bizarre Revolver") and ectoNum >= 25 then
			-- Khi ecto trong khoảng 25..49, chỉ slot 25 Ecto mới trả true trên BuyCheck
			if not Progress.EctoSlotBizarre and ectoNum < 50 then
				for _, slot in ipairs({ 1, 3 }) do
					local okC, canBuy = Core.InvokeCommF("Ectoplasm", "BuyCheck", slot)
					if okC and canBuy then
						Progress.EctoSlotBizarre = slot
						break
					end
				end
			end
			local slotToBuy = Progress.EctoSlotBizarre or 1
			local okB = Core.InvokeCommF("Ectoplasm", "Buy", slotToBuy)
			if okB then
				Core.Log("INFO", "Shop", "Đã thử mua Bizarre Revolver bằng Ectoplasm")
				return true
			end
		end
		if isWantedInConfig("Midnight Blade") and not State.HasItem("Midnight Blade") and ectoNum >= 100 then
			local okM = Core.InvokeCommF("Ectoplasm", "Buy", 3)
			if okM then
				Core.Log("INFO", "Shop", "Đã mua Midnight Blade (100 Ectoplasm)")
				return true
			end
		end
	end

	return false
end

-- ============================================================================
-- 4. TRÁI ÁC QUỶ: TỰ NHẶT, RANDOM & CẤT KHO (TUYỆT ĐỐI KHÔNG TỰ ĂN)
-- ============================================================================
local function isFruitTool(tool)
	if not tool or not tool:IsA("Tool") then return false end
	return tool:GetAttribute("OriginalName") ~= nil or string.find(tool.Name, "Fruit") ~= nil
end

function Fruits.IgnoreForRaid(fruitKey, durationSec)
	Fruits.IgnoreStoreUntil[fruitKey] = os.clock() + (durationSec or 4)
end

function Fruits.AutoStoreStep()
	if not Config.AutoStoreFruit or Config.AutoEatFruit then return end
	local now = os.clock()
	if (now - Fruits.LastStoreRun) < 0.7 then return end
	Fruits.LastStoreRun = now

	local char = LocalPlayer.Character
	local bp = LocalPlayer:FindFirstChild("Backpack")
	for _, container in ipairs({ bp, char }) do
		if container then
			for _, item in ipairs(container:GetChildren()) do
				if isFruitTool(item) then
					local origName = item:GetAttribute("OriginalName") or item.Name
					local ignoreUntil = Fruits.IgnoreStoreUntil[origName] or Fruits.IgnoreStoreUntil[item.Name]
					if not ignoreUntil or now > ignoreUntil then
						local ok, res = Core.InvokeCommF("StoreFruit", origName, item)
						if ok and (res == true or not item.Parent or item.Parent ~= container) then
							Core.Log("INFO", "Fruit", "Đã cất trái vào kho: " .. tostring(origName))
						else
							-- Kho đã đầy loại trái này -> tạm bỏ qua 30s tránh spam remote & log
							Fruits.IgnoreStoreUntil[origName] = now + 30
						end
					end
				end
			end
		end
	end
end

function Fruits.AutoGachaStep()
	if not Config.AutoRandomFruit or State.PlayerData.Level < 50 then return end
	local now = os.clock()
	if (now - Fruits.LastGachaCheck) < 35 then return end
	Fruits.LastGachaCheck = now

	local reserved = math.min(Progress.GetReservedBeli(), 250000)
	local okChk, chk = pcall(function()
		return require(ReplicatedStorage.Controllers.GachaClient).CheckGachaAsync("ZiolesGacha", "Blox Fruit Gacha")
	end)
	if okChk and type(chk) == "table" then
		local cdOk = chk.Cooldown and chk.Cooldown.RequirementMet == true
		local priceVal = chk.Price and tonumber(chk.Price.Value) or math.huge
		if cdOk and State.PlayerData.Beli >= (priceVal + reserved) then
			local okBuy = pcall(function()
				return require(ReplicatedStorage.Controllers.GachaClient).PurchaseGachaAsync("ZiolesGacha")
			end)
			if okBuy then
				Core.Log("INFO", "Fruit", string.format("Đã random trái Zioles ($%d) -> chuẩn bị cất kho", priceVal))
				Fruits.LastStoreRun = 0
				return
			end
		end
	end
end

function Fruits.FindDroppedFruit()
	if Config.AutoCollectFruit == false then return nil end
	local _, myHrp = Move.GetCharParts()
	if not myHrp then return nil end
	local now = os.clock()

	local bestObj, bestHandle, bestDist = nil, nil, 4500
	for _, obj in ipairs(workspace:GetChildren()) do
		local ignoreUntil = Fruits.IgnoreWorldUntil[obj]
		if (not ignoreUntil or now >= ignoreUntil) and (obj:IsA("Tool") or obj:IsA("Model")) and not Players:GetPlayerFromCharacter(obj) then
			if not obj:FindFirstChild("podium") and not obj:FindFirstChild("statue") then
				local handle = obj:FindFirstChild("Handle")
				local isRealFruit = false
				if obj:IsA("Tool") and handle and (string.find(obj.Name, "Fruit", 1, true) or obj:GetAttribute("OriginalName")) then
					isRealFruit = true
				elseif obj:IsA("Model") and handle and handle:IsA("BasePart") then
					if obj.Name == "Fruit " or obj:GetAttribute("OriginalName") or handle:FindFirstChildOfClass("TouchTransmitter") or handle:FindFirstChildOfClass("ProximityPrompt") then
						isRealFruit = true
					end
				end
				if isRealFruit and handle.Position.Y > -400 then
					local d = (handle.Position - myHrp.Position).Magnitude
					if d < bestDist then
						bestDist = d
						bestHandle = handle
						bestObj = obj
					end
				end
			end
		end
	end
	return bestHandle, bestObj
end

function Fruits.CollectStep()
	local handle, obj = Fruits.FindDroppedFruit()
	if not handle or not obj then
		Fruits.CollectStartTarget = nil
		return false
	end

	local now = os.clock()
	if Fruits.CollectStartTarget ~= obj then
		Fruits.CollectStartTarget = obj
		Fruits.CollectStartTime = now
	elseif (now - Fruits.CollectStartTime) >= 18 then
		Fruits.IgnoreWorldUntil[obj] = now + 120
		Fruits.CollectStartTarget = nil
		return false
	end

	Core.SetStatus("Phát hiện Trái Ác Quỷ rơi -> Đang bay tới nhặt & cất", obj.Name, "Nhặt Trái")
	local arrived = Move.StepTo(handle.Position + Vector3.new(0, 2, 0), 8)
	if arrived then
		local _, hrp = Move.GetCharParts()
		if hrp and type(firetouchinterest) == "function" then
			pcall(function()
				firetouchinterest(hrp, handle, 0)
				task.wait()
				firetouchinterest(hrp, handle, 1)
			end)
		end
		Fruits.LastStoreRun = 0
		Fruits.AutoStoreStep()
	end
	return true
end

-- ============================================================================
-- 5. AUTO RAID KIẾM FRAGMENTS (DÙNG TRÁI RÁC < 1M TRONG KHO)
-- ============================================================================
local function findMicrochipTool()
	local char = LocalPlayer.Character
	local bp = LocalPlayer:FindFirstChild("Backpack")
	for _, cont in ipairs({ char, bp }) do
		if cont then
			for _, it in ipairs(cont:GetChildren()) do
				if it:IsA("Tool") and string.find(string.lower(it.Name), "microchip", 1, true) then
					return it
				end
			end
		end
	end
	return nil
end

function Raid.FindRaidableFruit()
	local bestKey, bestPrice = nil, math.huge
	for key, item in pairs(State.Inventory) do
		if type(item) == "table" and (item.Count or 0) >= 1 and (item.Type == "PhysicalMoveset" or item.Type == "Blox Fruit") then
			local price = getShopPrice(key) or getShopPrice(item.Name)
			-- Chỉ hiến tế trái giá rẻ < 1,000,000 Beli (giữ trái >= 1M cho Don Swan / sưu tầm)
			if price and price > 1 and price < 1000000 and price < bestPrice then
				bestPrice = price
				bestKey = key
			end
		end
	end
	return bestKey, bestPrice
end

function Raid.GetNeededFragments()
	local sea = State.PlayerData.Sea
	if sea < 2 then return 0 end
	local needed = 0
	if not Progress.MeleeOwned["Dragon Claw"] then needed = math.max(needed, 1500) end
	if isWantedInConfig("Kabucha") and not State.HasItem("Kabucha") then needed = math.max(needed, 1500) end
	if not Progress.MeleeOwned["Death Step"] or not Progress.MeleeOwned["Sharkman Karate"]
		or (sea == 3 and (not Progress.MeleeOwned["Electric Claw"] or not Progress.MeleeOwned["Dragon Talon"] or not Progress.MeleeOwned["Godhuman"]))
		or (sea == 3 and Config.Quest and Config.Quest.SkullGuitar and not State.HasItem("Skull Guitar")) then
		needed = math.max(needed, 5000)
	end
	return needed
end

local function getCurrentRaidIsland()
	local wo = workspace:FindFirstChild("_WorldOrigin")
	local locs = wo and wo:FindFirstChild("Locations")
	local _, myHrp = Move.GetCharParts()
	if not locs or not myHrp then return nil end

	local islands = {}
	for i = 1, 5 do
		local name = "Island " .. tostring(i)
		for _, child in ipairs(locs:GetChildren()) do
			if child.Name == name and child:IsA("BasePart") then
				if (child.Position - myHrp.Position).Magnitude <= 3500 then
					islands[i] = child
				end
				break
			end
		end
	end

	-- Ưu tiên theo thứ tự đảo 1 -> 5 nào đang có quái còn sống (tránh nhảy nhầm sang Island 5 từ lúc đầu)
	local pool = Combat.GetEnemyPool()
	for i = 1, 5 do
		local isl = islands[i]
		if isl then
			for _, m in ipairs(pool) do
				if Combat.IsAlive(m) then
					local mHrp = m:FindFirstChild("HumanoidRootPart")
					if mHrp and (mHrp.Position - isl.Position).Magnitude <= 550 then
						return isl, i
					end
				end
			end
		end
	end

	-- Chưa thấy quái spawn -> bám đảo gần nhất (hoặc đảo kế tiếp gần đó)
	local nearestPart, nearestIdx, nearestDist = nil, nil, math.huge
	for i = 1, 5 do
		local isl = islands[i]
		if isl then
			local d = (isl.Position - myHrp.Position).Magnitude
			if d < nearestDist then
				nearestDist = d
				nearestPart = isl
				nearestIdx = i
			end
		end
	end
	return nearestPart, nearestIdx
end

function Raid.Step()
	local pd = State.PlayerData
	if pd.Sea < 2 or pd.Level < 1100 or Config.AutoRaidFragments == false then
		return false
	end

	-- 1. Nếu đang ở trong Raid Dimension -> đánh dọn toàn bộ quái & qua đảo tiếp theo
	local islandPart, islandIdx = getCurrentRaidIsland()
	if islandPart then
		local _, myHrp = Move.GetCharParts()
		local nearestMob, nearestDist = nil, 450
		if myHrp then
			for _, m in ipairs(Combat.GetEnemyPool()) do
				if Combat.IsAlive(m) then
					local mHrp = m:FindFirstChild("HumanoidRootPart")
					local d = mHrp and (mHrp.Position - myHrp.Position).Magnitude or math.huge
					if d < nearestDist then
						nearestDist = d
						nearestMob = m
					end
				end
			end
		end

		local desiredType, desiredName = Progress.GetDesiredWeapon()
		Core.SetStatus("Auto Raid - Đảo " .. tostring(islandIdx) .. "/5", "Fragments: " .. tostring(pd.Fragments), "Đang đi Raid")
		if nearestMob then
			Combat.EngageModel(nearestMob, desiredType, desiredName)
		else
			Move.StepTo(islandPart.Position + Vector3.new(0, 55, 0), 12)
		end
		return true
	end

	-- 2. Ngoài Raid: chỉ mở Raid khi đang thiếu Fragments và có Trái rác hoặc đủ điều kiện mua chip
	local neededFrags = Raid.GetNeededFragments()
	if pd.Fragments >= neededFrags or os.clock() < Raid.CooldownUntil then
		return false
	end

	local chip = findMicrochipTool()
	if not chip then
		local fruitKey = Raid.FindRaidableFruit()
		if fruitKey and (os.clock() - Raid.LastChipBuy) >= 12 then
			Raid.LastChipBuy = os.clock()
			Fruits.IgnoreForRaid(fruitKey, 5)
			Core.InvokeCommF("LoadFruit", fruitKey)
			task.wait(0.4)
			Core.InvokeCommF("RaidsNpc", "Select", Raid.ActiveChip)
			task.wait(0.3)
			chip = findMicrochipTool()
			if not chip then
				Raid.CooldownUntil = os.clock() + 180
			end
		elseif not fruitKey then
			return false
		end
	end

	if chip then
		local labName = (pd.Sea == 2) and "CircleIsland" or "Boat Castle"
		local map = workspace:FindFirstChild("Map")
		local area = map and map:FindFirstChild(labName)
		local summon = (area and area:FindFirstChild("RaidSummon2", true)) or workspace:FindFirstChild("RaidSummon2", true)
		if summon then
			local btn = summon:FindFirstChild("Button", true) or summon:FindFirstChild("Main", true)
			local btnPart = btn and (btn:IsA("BasePart") and btn or btn:FindFirstChildWhichIsA("BasePart", true))
			local cd = btn and btn:FindFirstChildWhichIsA("ClickDetector", true)
			if btnPart then
				Core.SetStatus("Auto Raid - Đang vào phòng kích hoạt Microchip", nil, "Chuẩn bị Raid")
				if Move.StepTo(btnPart.Position + Vector3.new(0, 4, 2), 14) then
					local char, myHrp, hum = Move.GetCharParts()
					if char and hum and chip.Parent ~= char then pcall(function() hum:EquipTool(chip) end) end
					if cd and type(fireclickdetector) == "function" then pcall(fireclickdetector, cd) end
					if myHrp and type(firetouchinterest) == "function" then
						pcall(function()
							firetouchinterest(myHrp, btnPart, 0)
							task.wait()
							firetouchinterest(myHrp, btnPart, 1)
						end)
					end
				end
				return true
			end
		end
	end
	return false
end

-- ============================================================================
-- 6. BƯỚC CHUNG CHO CÁC NHIỆM VỤ VÕ / NGUYÊN LIỆU
-- ============================================================================
function Progress.StepSpecialTask()
	-- Nếu Pha 4 có việc ưu tiên cao hơn (Unlock Sea, Boss, Puzzle, Race) sẽ chạy trước ở Engine
	if Raid.Step() then return true end
	if Fruits.CollectStep() then return true end
	if stepElectroQuest() then return true end
	if stepElectricClawQuest() then return true end
	if stepDragonTalonAndBones() then return true end

	-- Farm nguyên liệu Godhuman khi ở Sea 3 và đã sẵn sàng mở khóa
	local pd = State.PlayerData
	if pd.Sea >= 2 and not Progress.MeleeOwned["Godhuman"] and Progress.MeleeOwned["Superhuman"]
		and (pd.Sea == 3 or (pd.Level >= 1450)) then
		for _, mat in ipairs(GodhumanMats) do
			if mat.Sea == pd.Sea and State.GetItemCount(mat.Name) < mat.Count then
				Core.SetStatus(string.format("Farm nguyên liệu Godhuman: %s (%d/%d)", mat.Name, State.GetItemCount(mat.Name), mat.Count), nil, "Nguyên liệu")
				Quests.FarmTarget(mat.Enemies[1], nil, select(1, Progress.GetDesiredWeapon()))
				return true
			end
		end
	end

	return false
end

Kaitun.Progress = Progress
Kaitun.Fruits = Fruits
Kaitun.Raid = Raid

end

-- ============================================================================
-- MODULE: 07_puzzles_boss_race.lua
-- ============================================================================
do
-- 07_puzzles_boss_race.lua
-- Mở khóa Sea 2/3, Nhiệm vụ ẩn (Saber, Bartilo, Trevor, Yama, Tushita, CDK, Skull Guitar),
-- Tiến hóa Tộc V2/V3, RGB Haki, Đảo Bí Ẩn (Blue Gear / Pull Lever), Săn Boss lấy đồ & Hop Server

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
local Lighting = game:GetService("Lighting")

local Core = Kaitun.Core
local Config = Core.Config
local State = Kaitun.State
local Move = Kaitun.Move
local Combat = Kaitun.Combat
local Quests = Kaitun.Quests
local Progress = Kaitun.Progress
local Fruits = Kaitun.Fruits

local LocalPlayer = Players.LocalPlayer

local Special = {
	LastFlagSync = 0,
	SyncingFlags = false,
	LastKeyAction = 0,
	LastEliteTalk = 0,
	LastHopTime = 0,
	VisitedJobs = { [game.JobId] = true },
	TrophyDegCache = nil,
	RemoteCache = {},
	BossQuestCache = nil,
	BossQuestCacheSea = nil,
	BossQuestSkipUntil = {},
	BossQuestTries = {},
	BossSkipUntil = {},
	BossDeaths = {},
	ActiveBossAttempt = nil,
}

local function cachedCommF(cacheKey, ttlSec, ...)
	local now = os.clock()
	local entry = Special.RemoteCache[cacheKey]
	if entry and (now - entry.Time) < ttlSec then
		return entry.Ok, entry.Res
	end
	local ok, res = Core.InvokeCommF(...)
	Special.RemoteCache[cacheKey] = { Time = os.clock(), Ok = ok, Res = res }
	return ok, res
end

local function invalidateCommCache(cacheKey)
	Special.RemoteCache[cacheKey] = nil
end

local function hookBossDeathTracker(char)
	if not char then return end
	local hum = char:WaitForChild("Humanoid", 5)
	if not hum then return end
	Core.TrackConn(hum.Died:Connect(function()
		if not Core.IsValid() then return end
		local att = Special.ActiveBossAttempt
		if att and (os.clock() - (att.Tick or 0)) < 10 then
			local k = att.Key
			local cnt = (Special.BossDeaths[k] or 0) + 1
			Special.BossDeaths[k] = cnt
			if cnt >= 3 then
				Special.BossSkipUntil[k] = os.clock() + 480
				Special.BossDeaths[k] = 0
				Core.Log("WARN", "Boss", string.format("Tạm bỏ qua Boss %s (8 phút) do chết 3 lần liên tiếp", tostring(k)))
			end
		end
	end))
end

if LocalPlayer.Character then
	hookBossDeathTracker(LocalPlayer.Character)
end
Core.TrackConn(LocalPlayer.CharacterAdded:Connect(hookBossDeathTracker))

local Hop = {}

-- ============================================================================
-- 1. SERVER HOP ÍT NGƯỜI NHẤT (ROBLOX PUBLIC SERVERS API + AUTO LOAD CONFIG)
-- ============================================================================
Core.TrackConn(TeleportService.TeleportInitFailed:Connect(function(player, result)
	if not Core.IsValid() or player ~= LocalPlayer then return end
	if Special.LastTeleportJobId then
		Special.VisitedJobs[Special.LastTeleportJobId] = true
	end
	local cd = tonumber(Config.HopCooldownSec) or 25
	Special.LastHopTime = os.clock() - math.max(cd - 3, 0)
	Core.Log("WARN", "Hop", "Chuyển server thất bại (" .. tostring(result) .. ") -> thử server ít người khác sau 3s")
end))

function Hop.CanHop(forceAllowed)
	local allowed = (Config.AutoHop == true) or (forceAllowed == true)
	return allowed and (os.clock() - Special.LastHopTime) >= (tonumber(Config.HopCooldownSec) or 25)
end

function Hop.BuildAutoLoadScript()
	local snap = Core.UserConfigSnapshot
	if type(snap) ~= "table" then
		snap = {
			["Hop Near"] = Config.HopNear,
			["Hop Fruits"] = Config.HopFruits,
			["AutoHop"] = Config.AutoHop,
			["Auto Load"] = Config.AutoLoad,
			["FPS Limit"] = Config.FpsCap,
			["Boost FPS"] = Config.FpsBoost,
			["Auto Active Race V4"] = Config.AutoRaceV4,
			["Webhook"] = Config.Webhook,
		}
	end
	local cfgBlock = ""
	local okJ, jsonStr = pcall(function() return HttpService:JSONEncode(snap) end)
	if okJ and type(jsonStr) == "string" then
		cfgBlock = string.format(
			"local _ok,_c=pcall(function() return game:GetService('HttpService'):JSONDecode(%q) end);if _ok and type(_c)=='table' then local _g=(type(getgenv)=='function' and getgenv()) or _G;_g.Configs=_c;_g.KaitunConfig=_c;end;",
			jsonStr
		)
	end
	local rawUrl = tostring(Config.RawUrl or Core.RawScriptUrl or "")
	if rawUrl ~= "" then
		return string.format(
			"task.wait(3);%slocal _ok,_src=pcall(function() return game:HttpGet(%q) end);if _ok and type(_src)=='string' and #_src>200 then loadstring(_src)() elseif type(isfile)=='function' and isfile('KaitunAllInOne.lua') then loadstring(readfile('KaitunAllInOne.lua'))() elseif type(isfile)=='function' and isfile('KaitunDev/boot.lua') then loadstring(readfile('KaitunDev/boot.lua'))() end",
			cfgBlock, rawUrl
		)
	end
	return string.format(
		"task.wait(3);%sif type(isfile)=='function' and isfile('KaitunAllInOne.lua') then loadstring(readfile('KaitunAllInOne.lua'))() elseif type(isfile)=='function' and isfile('KaitunDev/boot.lua') then loadstring(readfile('KaitunDev/boot.lua'))() end",
		cfgBlock
	)
end

function Hop.PickLowPopServer()
	local pool = {}
	local cursor = nil
	for page = 1, 3 do
		local url = string.format(
			"https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100&excludeFullGames=true%s",
			game.PlaceId,
			cursor and ("&cursor=" .. HttpService:UrlEncode(cursor)) or ""
		)
		local ok, raw = pcall(function() return game:HttpGet(url) end)
		if not ok or type(raw) ~= "string" then break end
		local okJson, decoded = pcall(function() return HttpService:JSONDecode(raw) end)
		if not okJson or type(decoded) ~= "table" or type(decoded.data) ~= "table" then break end

		local lowCount = 0
		for _, srv in ipairs(decoded.data) do
			local playing = tonumber(srv.playing) or 99
			local maxP = tonumber(srv.maxPlayers) or 12
			if type(srv.id) == "string" and srv.id ~= game.JobId and not Special.VisitedJobs[srv.id]
				and playing >= 1 and playing < math.max(maxP - 1, 2) then
				table.insert(pool, { id = srv.id, playing = playing, maxP = maxP })
				if playing <= 3 then
					lowCount += 1
				end
			end
		end
		if lowCount >= 5 or not decoded.nextPageCursor or decoded.nextPageCursor == "" then
			break
		end
		cursor = tostring(decoded.nextPageCursor)
	end

	if #pool == 0 then return nil end
	table.sort(pool, function(a, b) return a.playing < b.playing end)

	local minPop = pool[1].playing
	local maxTarget = math.max(minPop + 1, 3)
	local bestPool = {}
	for _, entry in ipairs(pool) do
		if entry.playing <= maxTarget then
			table.insert(bestPool, entry)
			if #bestPool >= 8 then break end
		else
			break
		end
	end
	if #bestPool == 0 then
		for i = 1, math.min(#pool, 5) do
			table.insert(bestPool, pool[i])
		end
	end
	return bestPool[math.random(1, #bestPool)]
end

function Hop.Run(reason, forceAllowed)
	if not Hop.CanHop(forceAllowed) then
		return false
	end
	Special.LastHopTime = os.clock()
	Core.Log("INFO", "Hop", "Đang tìm server ít người: " .. tostring(reason or "Săn Boss/Né người"))
	Core.SetStatus("Đang tìm server ít người...", tostring(reason), "Server Hop")

	local chosen = Hop.PickLowPopServer()
	if not chosen then
		Special.LastHopTime = os.clock() - math.max((tonumber(Config.HopCooldownSec) or 25) - 6, 0)
		return false
	end

	if Config.AutoLoad ~= false then
		pcall(function()
			local qot = queue_on_teleport or (syn and syn.queue_on_teleport) or (fluxus and fluxus.queue_on_teleport)
			if type(qot) == "function" then
				qot(Hop.BuildAutoLoadScript())
			end
		end)
	end

	Special.VisitedJobs[chosen.id] = true
	Special.LastTeleportJobId = chosen.id
	Core.Log("INFO", "Hop", string.format("Đang chuyển sang server ít người (%d/%d người)", chosen.playing, chosen.maxP))

	local sb = ReplicatedStorage:FindFirstChild("__ServerBrowser")
	if sb and sb:IsA("RemoteFunction") then
		pcall(function() sb:InvokeServer("teleport", chosen.id) end)
	end
	pcall(function()
		TeleportService:TeleportToPlaceInstance(game.PlaceId, chosen.id, LocalPlayer)
	end)
	return true
end

-- ============================================================================
-- 2. ĐỒNG BỘ CỜ TRẠNG THÁI CHO CHECKLIST UI & TIỆN ÍCH CHUNG
-- ============================================================================
local function questCfg(key)
	return not (Config.Quest and Config.Quest[key] == false)
end

local function isWantedWeapon(itemName)
	local target = string.lower(itemName)
	for _, list in ipairs({ Config.Sword or {}, Config.Gun or {} }) do
		for _, v in ipairs(list) do
			if string.lower(v) == target then return true end
		end
	end
	return false
end

local function getBossPos(bossNames, fallbackPos)
	local names = type(bossNames) == "table" and bossNames or { bossNames }
	local target = Combat.FindNearestEnemy(names)
	if target then
		local hrp = target:FindFirstChild("HumanoidRootPart")
		if hrp then return hrp.Position end
	end
	for _, n in ipairs(names) do
		local rsBoss = ReplicatedStorage:FindFirstChild(n)
		if rsBoss and rsBoss:IsA("Model") then
			return rsBoss:GetPivot().Position
		end
		local sp = Quests.GetEnemySpawns(n)
		if #sp > 0 then return sp[1] end
	end
	return fallbackPos
end

local function anyBossAlive(bossNames)
	local names = type(bossNames) == "table" and bossNames or { bossNames }
	for _, n in ipairs(names) do
		if Combat.IsBossAlive(n) then return true, n end
	end
	return false, nil
end

local function getBossQuestInfo(bossNames)
	local curSea = State.PlayerData.Sea or Core.GetSeaIndex()
	if not Special.BossQuestCache or Special.BossQuestCacheSea ~= curSea then
		local map = {}
		local questsTbl, npcList
		pcall(function() questsTbl = require(ReplicatedStorage.Quests) end)
		pcall(function() npcList = require(ReplicatedStorage.GuideModule).Data.NPCList end)
		if type(questsTbl) == "table" then
			local npcByQuestId = {}
			if type(npcList) == "table" then
				for _, npcInfo in pairs(npcList) do
					if type(npcInfo) == "table" and npcInfo.InternalQuestName then
						npcByQuestId[tostring(npcInfo.InternalQuestName)] = npcInfo.Position
					end
				end
			end
			for qId, subQuests in pairs(questsTbl) do
				local qIdStr = tostring(qId)
				if type(subQuests) == "table" and (not npcList or npcByQuestId[qIdStr]) then
					for subIdx, qInfo in ipairs(subQuests) do
						if type(qInfo) == "table" and qInfo.LevelReq and type(qInfo.Task) == "table" then
							for enemyName, reqCount in pairs(qInfo.Task) do
								if tonumber(reqCount) == 1 then
									local eName = tostring(enemyName)
									map[Combat.NormalizeName(eName)] = {
										QuestName = qIdStr,
										QuestIdx = subIdx,
										LevelReq = tonumber(qInfo.LevelReq) or 1,
										EnemyName = eName,
										NPCPos = npcByQuestId[qIdStr],
									}
								end
								break
							end
						end
					end
				end
			end
		end
		Special.BossQuestCache = map
		Special.BossQuestCacheSea = curSea
	end

	local names = type(bossNames) == "table" and bossNames or { bossNames }
	for _, n in ipairs(names) do
		local q = Special.BossQuestCache[Combat.NormalizeName(n)]
		if q then return q end
	end
	return nil
end

local function tryTakeBossQuest(matchedName, bossNames)
	local names = {}
	if matchedName then table.insert(names, matchedName) end
	if type(bossNames) == "table" then
		for _, n in ipairs(bossNames) do table.insert(names, n) end
	elseif type(bossNames) == "string" then
		table.insert(names, bossNames)
	end

	local qInfo = getBossQuestInfo(names)
	if not qInfo then return "NO_QUEST" end
	-- Chưa đủ Level nhận Quest Boss -> giữ nguyên quest quái thường đang làm (nếu có) và lao vào đánh Boss luôn
	if State.PlayerData.Level < qInfo.LevelReq then
		return "UNDER_LEVEL"
	end

	local now = os.clock()
	if (Special.BossQuestSkipUntil[qInfo.QuestName] or 0) > now then
		return "SKIP_QUEST"
	end

	local active = Quests.GetActiveQuest()
	if active and active.QuestName == qInfo.QuestName and active.EnemyName
		and Combat.NormalizeName(active.EnemyName) == Combat.NormalizeName(qInfo.EnemyName) then
		Special.BossQuestTries[qInfo.QuestName] = 0
		return "HAS_QUEST"
	end

	local ok = Quests.EnsureQuest(qInfo.QuestName, qInfo.QuestIdx, qInfo.NPCPos, qInfo.EnemyName)
	if ok then
		Special.BossQuestTries[qInfo.QuestName] = 0
		return "HAS_QUEST"
	end

	local _, myHrp = Move.GetCharParts()
	if qInfo.NPCPos and myHrp and (myHrp.Position - qInfo.NPCPos).Magnitude <= 35 then
		local tries = (Special.BossQuestTries[qInfo.QuestName] or 0) + 1
		Special.BossQuestTries[qInfo.QuestName] = tries
		if tries >= 3 then
			Special.BossQuestSkipUntil[qInfo.QuestName] = now + 25
			Special.BossQuestTries[qInfo.QuestName] = 0
			return "SKIP_QUEST"
		end
	end
	return "TAKING_QUEST"
end

local function fireTouchPartPair(partA, partB)
	if not partA or not partB or not partA.Parent or not partB.Parent then return end
	if type(firetouchinterest) == "function" then
		pcall(function()
			firetouchinterest(partA, partB, 0)
			task.wait(0.05)
			firetouchinterest(partA, partB, 1)
		end)
	end
end

local function enterCakeBigMirrorIfNeeded(bossHrpPos)
	local _, myHrp = Move.GetCharParts()
	if not myHrp then return false end
	-- Đã ở trong Mirror Dimension hoặc đang ở dưới đáy sâu -> không cần qua gương
	if myHrp.Position.Y > 3500 or myHrp.Position.Y < -50 then
		return false
	end
	if bossHrpPos and bossHrpPos.Y <= 3500 and bossHrpPos.Y >= -100 then
		return false
	end

	local map = workspace:FindFirstChild("Map")
	local loaf = map and map:FindFirstChild("CakeLoaf")
	local mirror = loaf and loaf:FindFirstChild("BigMirror")
	local fallbackPos = Vector3.new(-2151.82, 149.32, -12404.9)
	local targetPos = fallbackPos
	local touchParts = {}

	if mirror then
		if mirror:IsA("BasePart") then
			targetPos = mirror.Position
			table.insert(touchParts, mirror)
		else
			targetPos = mirror:GetPivot().Position
			local mainPart = mirror:FindFirstChild("Main")
			if mainPart and mainPart:IsA("BasePart") then
				targetPos = mainPart.Position
				table.insert(touchParts, mainPart)
			end
			for _, d in ipairs(mirror:GetDescendants()) do
				if d:IsA("BasePart") and d ~= mainPart then
					table.insert(touchParts, d)
				end
			end
		end
	end

	Core.SetStatus("Đang đi qua Gương Lớn vào Mirror Dimension...", "Cake Prince / Dough King", "Big Mirror")
	Move.RequestStream(targetPos)
	Move.StepTo(targetPos + Vector3.new(0, 3, 0), 10)
	if (myHrp.Position - targetPos).Magnitude <= 30 then
		for _, tp in ipairs(touchParts) do
			fireTouchPartPair(myHrp, tp)
		end
	end
	return true
end

local function fightBoss(bossNames, fallbackPos, statusLabel, weaponType, exactWeapon, bossKey)
	local names = type(bossNames) == "table" and bossNames or { bossNames }
	local label = statusLabel or names[1]
	local trackKey = bossKey or names[1]
	if (Special.BossSkipUntil[trackKey] or 0) > os.clock() then
		return false
	end

	local isCakeBoss = string.find(trackKey, "Cake Prince") or string.find(trackKey, "Dough King")
	local target = Combat.FindNearestEnemy(names)
	if target then
		local tHrp = target:FindFirstChild("HumanoidRootPart")
		if isCakeBoss and enterCakeBigMirrorIfNeeded(tHrp and tHrp.Position or nil) then
			return true
		end
		Special.ActiveBossAttempt = { Key = trackKey, Tick = os.clock() }
		local qStatus = tryTakeBossQuest(target.Name, names)
		if qStatus == "TAKING_QUEST" then
			Core.SetStatus("Nhận Quest Boss: " .. label, "Lấy thêm EXP & Beli", "Quest Boss")
			return true
		end
		Core.SetStatus("Đang săn Boss: " .. label, "Vũ khí: " .. tostring(exactWeapon or weaponType or "Melee"), "Săn Boss")
		Combat.EngageModel(target, weaponType or "Melee", exactWeapon, true)
		return true
	end

	if isCakeBoss and anyBossAlive(names) then
		if enterCakeBigMirrorIfNeeded(nil) then
			return true
		end
	end

	local spawnPos = getBossPos(names, fallbackPos)
	if spawnPos then
		Core.SetStatus("Đang tìm Boss: " .. label, "Bay tới vị trí spawn", "Săn Boss")
		Move.RequestStream(spawnPos)
		Move.StepTo(spawnPos + Vector3.new(6, tonumber(Config.BossHeightOffset) or 42, 6), 14, spawnPos)
		return true
	end
	return false
end

local function checkFullMoonNight()
	local sky = Lighting:FindFirstChildOfClass("Sky")
	local tex = sky and tostring(sky.MoonTextureId) or ""
	local isFullMoon = string.find(tex, "9709149431", 1, true) ~= nil
	local ct = Lighting.ClockTime
	local isNight = ct >= 18 or ct < 5.5
	return isFullMoon, isNight, ct
end

local function findNpcPos(name, fallback)
	for _, c in ipairs({ workspace:FindFirstChild("NPCs"), ReplicatedStorage:FindFirstChild("NPCs") }) do
		if c then
			local m = c:FindFirstChild(name)
			if m then return m:GetPivot().Position end
		end
	end
	return fallback
end

function Special.SyncProgressFlags()
	local now = os.clock()
	if Special.SyncingFlags or (now - Special.LastFlagSync) < 12 then return end
	Special.LastFlagSync = now
	Special.SyncingFlags = true

	task.spawn(function()
		pcall(function()
			local pd = State.PlayerData
			if pd.Sea == 1 and pd.Level >= 700 then
				local ok, d = Core.InvokeCommF("DressrosaQuestProgress")
				if ok and type(d) == "table" and d.KilledIceBoss then
					State.Sea2Unlocked = true
				end
			elseif pd.Sea >= 2 then
				State.Sea2Unlocked = true
			end

			if pd.Sea == 2 and pd.Level >= 850 and not State.BartiloDone then
				local ok, d = Core.InvokeCommF("BartiloQuestProgress")
				if ok and d == 3 then
					State.BartiloDone = true
				end
			elseif pd.Sea >= 3 then
				State.BartiloDone = true
			end

			if pd.Sea == 2 and pd.Level >= 1000 and not State.TrevorDone then
				local okT, r2 = Core.InvokeCommF("TalkTrevor", "2")
				if okT and r2 == 0 then
					State.TrevorDone = true
				end
			elseif pd.Sea >= 3 then
				State.TrevorDone = true
			end

			if pd.Sea == 3 then
				if not State.HasRGBHaki then
					local okT, titles = Core.InvokeCommF("getTitles")
					if okT and type(titles) == "table" then
						for _, t in pairs(titles) do
							if type(t) == "table" and t.Unlocked and tostring(t.Name) == "The Last Hero" then
								State.HasRGBHaki = true
								break
							end
						end
					end
				end
				if not State.HasBlueGear then
					local okR, rv4 = Core.InvokeCommF("RaceV4Progress", "Check")
					if okR and tonumber(rv4) and tonumber(rv4) >= 4 then
						State.HasBlueGear = true
					end
				end
			end
		end)
		Special.SyncingFlags = false
	end)
end

-- ============================================================================
-- 3. CÁC NHIỆM VỤ MỞ KHÓA SEA & SABER / BARTILO / TREVOR
-- ============================================================================
local function stepUnlockSea2(wType, wName)
	local pd = State.PlayerData
	if pd.Sea ~= 1 or pd.Level < 700 or not questCfg("UnlockSea2") then return false end

	local okD, data = cachedCommF("Dressrosa", 3.0, "DressrosaQuestProgress")
	if okD and type(data) == "table" then
		if data.KilledIceBoss then
			Core.SetStatus("Đang dịch chuyển sang Sea 2...", nil, "Mở khóa Sea 2")
			Core.InvokeCommF("TravelDressrosa")
			task.wait(1.5)
			return true
		end

		local map = workspace:FindFirstChild("Map")
		local ice = map and map:FindFirstChild("Ice")
		local door = ice and ice:FindFirstChild("Door")
		local doorOpen = door and door:IsA("BasePart") and (not door.CanCollide)

		if not data.UsedKey and not doorOpen then
			local char = LocalPlayer.Character
			local bp = LocalPlayer:FindFirstChild("Backpack")
			local key = (char and char:FindFirstChild("Key")) or (bp and bp:FindFirstChild("Key"))
			if not key then
				Core.SetStatus("Sea 2 Unlock: Lấy chìa khóa từ Detective", nil, "Mở khóa Sea 2")
				if Move.StepTo(Vector3.new(4852, 7, 718), 14) then
					Core.InvokeCommF("DressrosaQuestProgress", "Detective")
				end
				return true
			end
			local doorPos = (door and door:IsA("BasePart") and door.Position) or Vector3.new(1289, 36, -1361)
			Core.SetStatus("Sea 2 Unlock: Mở cửa phòng Ice Admiral", nil, "Mở khóa Sea 2")
			if Move.StepTo(doorPos + Vector3.new(0, 2, 0), 10) then
				Combat.EquipWeapon(nil, "Key")
				Core.InvokeCommF("DressrosaQuestProgress", "UseKey")
			end
			return true
		end

		fightBoss("Ice Admiral", Vector3.new(1212, 21, -1430), "Ice Admiral (Sea 2)", wType, wName)
		return true
	end
	return false
end

local function stepSaber(wType, wName)
	local pd = State.PlayerData
	if pd.Sea ~= 1 or pd.Level < 200 or not questCfg("Saber") or State.HasItem("Saber") then return false end

	local okP, data = cachedCommF("Saber", 3.0, "ProQuestProgress")
	if not okP or type(data) ~= "table" then return false end

	if data.UsedRelic then
		if anyBossAlive("Saber Expert") then
			return fightBoss("Saber Expert", Vector3.new(-1458, 30, -51), "Saber Expert", wType, wName)
		end
		return false
	end
	invalidateCommCache("Saber")

	local map = workspace:FindFirstChild("Map")
	local jungle = map and map:FindFirstChild("Jungle")
	local qPlates = jungle and jungle:FindFirstChild("QuestPlates")
	local qDoor = qPlates and qPlates:FindFirstChild("Door")
	if qDoor and qDoor:IsA("BasePart") and qDoor.Transparency == 0 then
		Core.SetStatus("Saber Puzzle: Đạp 5 nút bí mật Jungle", nil, "Saber Puzzle")
		local _, myHrp = Move.GetCharParts()
		for _, plate in ipairs(qPlates:GetChildren()) do
			local btn = plate:FindFirstChild("Button")
			if btn and btn:IsA("BasePart") and myHrp then
				Move.GoToSync(btn.CFrame + Vector3.new(0, 2, 0), 6, 10)
				if type(firetouchinterest) == "function" then
					pcall(function()
						firetouchinterest(btn, myHrp, 0)
						task.wait(0.05)
						firetouchinterest(btn, myHrp, 1)
					end)
				end
			end
		end
		return true
	end

	if not data.UsedTorch then
		Core.SetStatus("Saber Puzzle: Lấy & đốt đuốc Desert", nil, "Saber Puzzle")
		Core.InvokeCommF("ProQuestProgress", "GetTorch")
		Combat.EquipWeapon(nil, "Torch")
		Core.InvokeCommF("ProQuestProgress", "DestroyTorch")
		return true
	elseif not data.UsedCup then
		Core.SetStatus("Saber Puzzle: Lấy cốc nước cho Sick Man", nil, "Saber Puzzle")
		Core.InvokeCommF("ProQuestProgress", "GetCup")
		local cup = Combat.EquipWeapon(nil, "Cup")
		if cup then
			Core.InvokeCommF("ProQuestProgress", "FillCup", cup)
			Core.InvokeCommF("ProQuestProgress", "SickMan")
		end
		return true
	elseif not data.TalkedSon then
		Core.InvokeCommF("ProQuestProgress", "RichSon")
		return true
	elseif not data.KilledMob then
		return fightBoss("Mob Leader", Vector3.new(-2848, 7, 5342), "Mob Leader (Saber)", wType, wName)
	else
		Core.InvokeCommF("ProQuestProgress", "RichSon")
		Combat.EquipWeapon(nil, "Relic")
		Core.InvokeCommF("ProQuestProgress", "PlaceRelic")
		return true
	end
end

local function stepBartilo(wType, wName)
	local pd = State.PlayerData
	if pd.Sea ~= 2 or pd.Level < 850 or not questCfg("Bartilo") or State.BartiloDone then return false end

	local okB, prog = cachedCommF("Bartilo", 3.0, "BartiloQuestProgress", "Bartilo")
	if not okB then return false end
	if prog == 3 then
		State.BartiloDone = true
		return false
	end
	invalidateCommCache("Bartilo")

	if prog == 0 or prog == false or prog == nil then
		local okT, stateTbl = Core.InvokeCommF("BartiloQuestProgress")
		if okT and type(stateTbl) == "table" and stateTbl.KilledBandits then
			prog = 1
		else
			Core.SetStatus("Bartilo Quest: Đánh 50 Swan Pirate", nil, "Bartilo Quest")
			local active = Quests.GetActiveQuest()
			if not active or active.QuestName ~= "BartiloQuest" then
				Quests.EnsureQuest("BartiloQuest", 1, Vector3.new(-456, 73, 300), "Swan Pirate")
			else
				Quests.FarmTarget("Swan Pirate", Vector3.new(967, 73, 1181), wType, wName)
			end
			return true
		end
	end

	if prog == 1 then
		if anyBossAlive("Jeremy") then
			return fightBoss("Jeremy", Vector3.new(2338, 451, 700), "Jeremy (Bartilo)", wType, wName)
		end
		return false
	elseif prog == 2 then
		Core.SetStatus("Bartilo Quest: Giải 8 bia đá Colosseum", nil, "Bartilo Quest")
		local center = Vector3.new(-1836, 14, 1714)
		if not Move.StepTo(center, 30) then return true end
		local dressrosa = workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("Dressrosa")
		local plates = dressrosa and dressrosa:FindFirstChild("BartiloPlates")
		local fallbacks = {
			Vector3.new(-1850, 13, 1751), Vector3.new(-1859, 19, 1712),
			Vector3.new(-1804, 17, 1751), Vector3.new(-1859, 17, 1725),
			Vector3.new(-1870, 16, 1681), Vector3.new(-1800, 16, 1685),
			Vector3.new(-1819, 15, 1718), Vector3.new(-1814, 15, 1725),
		}
		local _, myHrp = Move.GetCharParts()
		Move.CancelTween()
		Move.Hovering = false
		if plates and myHrp then
			local sandTargets = {}
			for _, p in ipairs(plates:GetChildren()) do
				if p:IsA("BasePart") and p.BrickColor == BrickColor.new("Sand yellow") then
					table.insert(sandTargets, p)
				end
			end
			if #sandTargets > 0 then
				for _, pPart in ipairs(sandTargets) do
					myHrp.CFrame = CFrame.new(pPart.Position + Vector3.new(0, 2.5, 0))
					fireTouchPartPair(myHrp, pPart)
					task.wait(0.14)
				end
			else
				for i = 1, 8 do
					local pPart = plates:FindFirstChild("Plate" .. i)
					local pos = (pPart and pPart:IsA("BasePart") and pPart.Position) or fallbacks[i]
					myHrp.CFrame = CFrame.new(pos + Vector3.new(0, 2.5, 0))
					if pPart and pPart:IsA("BasePart") then
						fireTouchPartPair(myHrp, pPart)
					end
					task.wait(0.14)
				end
			end
		elseif myHrp then
			for i = 1, 8 do
				myHrp.CFrame = CFrame.new(fallbacks[i] + Vector3.new(0, 2.5, 0))
				task.wait(0.14)
			end
		end
		Core.InvokeCommF("BartiloQuestProgress", "DidPlates")
		Core.InvokeCommF("BartiloQuestProgress", "Bartilo")
		State.BartiloDone = true
		return true
	end
	return false
end

local function stepTrevorGift()
	local pd = State.PlayerData
	if pd.Sea ~= 2 or pd.Level < 1000 then return false end
	local okT, r2 = cachedCommF("Trevor", 3.5, "TalkTrevor", "2")
	if okT and r2 == 0 then
		State.TrevorDone = true
		return false
	end

	-- Chỉ nộp trái nhóm 1M–1.99M (giữ trái hiếm như Buddha/Portal/Mythical >= 2M)
	local picked = State.PickTrevorFruit and State.PickTrevorFruit() or nil
	if not picked then
		if pd.Level >= 1500 and Config.HopFruits == true and (os.clock() - Core.StartClock) > 18 and not Fruits.FindDroppedFruit() then
			Hop.Run("Hop tìm trái >= 1M Beli mở khóa Don Swan (Sea 3)", true)
		end
		return false
	end

	local trevorPos = findNpcPos("Trevor", Vector3.new(-339.8, 331.86, 643.84))
	Core.SetStatus("Trevor: Nộp trái " .. tostring(picked.Name) .. " mở khóa Don Swan", tostring(picked.Price) .. " Beli", "Mở Don Swan")
	if not Move.StepTo(trevorPos + Vector3.new(0, 3, 2), 16) then
		return true
	end

	Fruits.IgnoreForRaid(picked.Name, 8)
	Core.InvokeCommF("LoadFruit", picked.Name)
	task.wait(0.35)
	local shortFruit = picked.Short and (picked.Short .. " Fruit") or (string.match(picked.Name, "^([^%-]+)") .. " Fruit")
	Combat.EquipWeapon(nil, shortFruit)
	Core.InvokeCommF("TalkTrevor", "1")
	Core.InvokeCommF("TalkTrevor", "2")
	Core.InvokeCommF("TalkTrevor", "3")
	invalidateCommCache("Trevor")
	return true
end

local function stepSea2EctoplasmPrep(wType, wName)
	local pd = State.PlayerData
	if pd.Sea ~= 2 or pd.Level < 1450 then return false end
	local needEcto = 0
	if questCfg("SkullGuitar") and not State.HasItem("Skull Guitar") then needEcto += 250 end
	if isWantedWeapon("Midnight Blade") and not State.HasItem("Midnight Blade") then needEcto += 100 end
	if isWantedWeapon("Bizarre Revolver") and not State.HasItem("Bizarre Revolver") then needEcto += 25 end
	if needEcto == 0 then return false end

	local cur = State.GetItemCount("Ectoplasm")
	if cur < needEcto then
		Core.SetStatus(string.format("Chuẩn bị Ectoplasm tại Cursed Ship (%d/%d)", cur, needEcto), nil, "Farm Ectoplasm")
		local shipMobs = { "Ship Deckhand", "Ship Engineer", "Ship Steward", "Ship Officer" }
		local target = Combat.FindNearestEnemy(shipMobs)
		if target then
			Combat.EngageModel(target, wType, wName)
		else
			Quests.FarmTarget("Ship Deckhand", Vector3.new(911, 126, 33160), wType, wName)
		end
		return true
	end
	return false
end

local function stepUnlockSea3(wType, wName)
	local pd = State.PlayerData
	if pd.Sea ~= 2 or pd.Level < 1500 or not questCfg("UnlockSea3") then return false end

	local okZ, zVal = cachedCommF("ZQuest", 3.0, "ZQuestProgress", "Check")
	local zNum = okZ and tonumber(zVal) or nil
	if zNum == 1 then
		Core.SetStatus("Đang dịch chuyển sang Sea 3...", nil, "Mở khóa Sea 3")
		Core.InvokeCommF("TravelZou")
		task.wait(1.5)
		return true
	elseif zNum == 0 then
		if anyBossAlive("rip_indra") then
			return fightBoss("rip_indra", Vector3.new(-26880.93, 22.85, 473.19), "rip_indra (Sea 3)", wType, wName)
		end
		Core.SetStatus("Sea 3 Unlock: Nói chuyện King Red Head kích hoạt rip_indra", nil, "Mở khóa Sea 3")
		local _, myHrp = Move.GetCharParts()
		local redHeadPos = findNpcPos("King Red Head", Vector3.new(-1928.5, 12.2, 1738.3))
		if myHrp and myHrp.Position.X < -20000 then
			Move.StepTo(Vector3.new(-26880.93, 22.85, 473.19), 20)
		elseif Move.StepTo(redHeadPos, 14) then
			Core.InvokeCommF("ZQuestProgress", "Begin")
			invalidateCommCache("ZQuest")
		end
		return true
	elseif State.TrevorDone then
		-- ZQuestProgress == nil khi đã nộp trái Trevor xong -> cần hạ Don Swan trước
		local swanRoomPos = Vector3.new(2284.91, 15.15, 905.48)
		if anyBossAlive("Don Swan") then
			invalidateCommCache("ZQuest")
			return fightBoss("Don Swan", swanRoomPos, "Don Swan (Mở khóa Sea 3)", wType, wName)
		end
		Core.SetStatus("Sea 3 Unlock: Đang vào phòng Don Swan kiểm tra", nil, "Mở khóa Sea 3")
		Move.StepTo(swanRoomPos + Vector3.new(0, 12, 0), 20)
		return true
	end
	return false
end

local function stepAutoFactory(wType, wName)
	local pd = State.PlayerData
	if pd.Sea ~= 2 or Config.AutoFactory == false then return false end
	local enemies = workspace:FindFirstChild("Enemies")
	local core = enemies and enemies:FindFirstChild("Core")
	if core and Combat.IsAlive(core) then
		Core.SetStatus("Factory Raid: Đang đập lõi Core kiếm trái!", nil, "Sự kiện Factory")
		Combat.EngageModel(core, wType, wName, true)
		return true
	end
	return false
end

-- ============================================================================
-- 4. TIẾN HÓA TỘC V2 & V3 (ALCHEMIST 3 HOA + AROWE WENLOCKTOAD)
-- ============================================================================
local function stepRaceV2(wType, wName)
	local pd = State.PlayerData
	if pd.Sea ~= 2 or pd.Level < 850 or not questCfg("Evo Race V1") or pd.RaceGrade >= 2 then
		return false
	end

	local okA, st = cachedCommF("Alchemist", 3.0, "Alchemist", "1")
	if not okA then return false end
	invalidateCommCache("Alchemist")

	if st == 0 then
		Core.SetStatus("Nâng Tộc V2: Nhận nhiệm vụ Alchemist", nil, "Tộc V2")
		local alchPos = findNpcPos("Alchemist", Vector3.new(-2774.9, 71.7, -3568.6))
		if Move.StepTo(alchPos, 16) then
			Core.InvokeCommF("Alchemist", "2")
		end
		return true
	elseif st == 1 then
		local char = LocalPlayer.Character
		local bp = LocalPlayer:FindFirstChild("Backpack")
		local _, myHrp = Move.GetCharParts()
		local function hasFlower(n)
			return (char and char:FindFirstChild(n)) or (bp and bp:FindFirstChild(n))
		end
		if not hasFlower("Flower 1") then
			local f1 = workspace:FindFirstChild("Flower1")
			if f1 and f1:IsA("BasePart") and f1.Transparency < 1 then
				Core.SetStatus("Nâng Tộc V2: Nhặt Hoa Xanh (Flower 1)", nil, "Tộc V2")
				if Move.StepTo(f1.Position + Vector3.new(0, 2, 0), 8) then
					fireTouchPartPair(myHrp, f1)
				end
				return true
			end
		end
		if not hasFlower("Flower 2") then
			local f2 = workspace:FindFirstChild("Flower2")
			if f2 and f2:IsA("BasePart") and f2.Transparency < 1 then
				Core.SetStatus("Nâng Tộc V2: Nhặt Hoa Đỏ (Flower 2)", nil, "Tộc V2")
				if Move.StepTo(f2.Position + Vector3.new(0, 2, 0), 8) then
					fireTouchPartPair(myHrp, f2)
				end
				return true
			end
		end
		if not hasFlower("Flower 3") then
			Core.SetStatus("Nâng Tộc V2: Đánh Zombie rơi Hoa Vàng (Flower 3)", nil, "Tộc V2")
			Quests.FarmTarget("Zombie", Vector3.new(-5685, 48, -853), wType, wName)
			return true
		end
		if hasFlower("Flower 1") and hasFlower("Flower 2") and hasFlower("Flower 3") then
			Core.InvokeCommF("Alchemist", "3")
			return true
		end
		return false
	elseif st == 2 and pd.Beli >= 500000 then
		Core.SetStatus("Nâng Tộc V2: Hoàn tất trả 500k cho Alchemist!", nil, "Tộc V2")
		Core.InvokeCommF("Alchemist", "3")
		return true
	end
	return false
end

local function stepRaceV3(wType, wName)
	local pd = State.PlayerData
	if pd.Sea ~= 2 or pd.Level < 1000 or not questCfg("Evo Race V2") or pd.RaceGrade ~= 2 then
		return false
	end

	local okW, st = cachedCommF("Wenlocktoad", 3.0, "Wenlocktoad", "1")
	if not okW then return false end
	invalidateCommCache("Wenlocktoad")

	if st == 0 then
		Core.SetStatus("Nâng Tộc V3: Nhận nhiệm vụ Arowe (Wenlocktoad)", nil, "Tộc V3")
		local arowePos = findNpcPos("arowe", Vector3.new(-1988.9, 124.8, -70.9))
		if Move.StepTo(arowePos, 18) then
			Core.InvokeCommF("Wenlocktoad", "2")
		end
		return true
	elseif st == 1 then
		local race = pd.Race
		if race == "Human" then
			for _, bossName in ipairs({ "Diamond", "Jeremy", "Fajita", "Orbitus" }) do
				if anyBossAlive(bossName) then
					fightBoss(bossName, nil, bossName .. " (Race V3 Human)", wType, wName)
					return true
				end
			end
		elseif race == "Mink" or race == "Rabbit" then
			local chestModels = workspace:FindFirstChild("ChestModels")
			local _, myHrp = Move.GetCharParts()
			if chestModels and myHrp then
				local bestChest, bestPos, bestDist = nil, nil, math.huge
				for _, ch in ipairs(chestModels:GetChildren()) do
					local pos = ch:GetPivot().Position
					local d = (pos - myHrp.Position).Magnitude
					if d < bestDist then
						bestDist = d
						bestPos = pos
						bestChest = ch
					end
				end
				if bestChest and bestPos then
					Core.SetStatus("Nâng Tộc V3 Mink: Đang nhặt Rương", bestChest.Name, "Tộc V3")
					if Move.StepTo(bestPos + Vector3.new(0, 2, 0), 8) then
						local part = bestChest:IsA("BasePart") and bestChest or bestChest:FindFirstChildWhichIsA("BasePart")
						if part then fireTouchPartPair(myHrp, part) end
					end
					return true
				end
			end
		elseif race == "Fishman" or race == "Fish" then
			local sbFolder = workspace:FindFirstChild("SeaBeasts")
			if sbFolder then
				for _, sb in ipairs(sbFolder:GetChildren()) do
					if Combat.IsAlive(sb) then
						Core.SetStatus("Nâng Tộc V3 Fishman: Đang đánh Sea Beast", sb.Name, "Tộc V3")
						Combat.EngageModel(sb, wType, wName, true)
						return true
					end
				end
			end
		elseif race == "Skypiea" or race == "Angel" then
			local _, myHrp = Move.GetCharParts()
			for _, plr in ipairs(Players:GetPlayers()) do
				if plr ~= LocalPlayer then
					local dFolder = plr:FindFirstChild("Data")
					local rVal = dFolder and dFolder:FindFirstChild("Race")
					local rStr = rVal and tostring(rVal.Value) or ""
					if string.find(rStr, "Sky", 1, true) or string.find(rStr, "Angel", 1, true) then
						local pChar = plr.Character
						local pHrp = pChar and pChar:FindFirstChild("HumanoidRootPart")
						local pHum = pChar and pChar:FindFirstChildOfClass("Humanoid")
						if myHrp and pHrp and pHum and pHum.Health > 0 and (pHrp.Position - myHrp.Position).Magnitude <= 3500 then
							Core.SetStatus("Nâng Tộc V3 Skypiea: Đuổi đánh tộc Sky", plr.Name, "Tộc V3")
							Move.StepTo(pHrp.Position + Vector3.new(0, 8, 0), 10)
							Combat.AttackNearby(pChar)
							return true
						end
					end
				end
			end
		end
		return false
	elseif st == 2 and pd.Beli >= 2000000 then
		Core.SetStatus("Nâng Tộc V3: Thanh toán 2M lên V3!", nil, "Tộc V3")
		Core.InvokeCommF("Wenlocktoad", "3")
		return true
	end
	return false
end

-- ============================================================================
-- 5. RGB HAKI (HORNED MAN), YAMA, TUSHITA, CDK, SKULL GUITAR & BLUE GEAR
-- ============================================================================
local function stepRGBHaki(wType, wName)
	local pd = State.PlayerData
	if pd.Sea ~= 3 or pd.Level < 1950 or not questCfg("RGB Haki") or State.HasRGBHaki then
		return false
	end

	local okB, _ = cachedCommF("HornedBet", 8.0, "HornedMan", "Bet")
	local okP, msg = cachedCommF("HornedProg", 4.0, "HornedMan", "Progress")
	if not okP or type(msg) ~= "string" then return false end

	local targets = { "Stone", "Island Empress", "Kilo Admiral", "Captain Elephant", "Beautiful Pirate" }
	for _, bName in ipairs(targets) do
		if string.find(msg, bName, 1, true) then
			if anyBossAlive(bName) then
				return fightBoss(bName, nil, bName .. " (RGB Haki)", wType, wName)
			end
			return false
		end
	end
	return false
end

local function stepYama(wType, wName)
	local pd = State.PlayerData
	if pd.Sea ~= 3 or not questCfg("Yama") or State.HasItem("Yama") or State.HasItem("Cursed Dual Katana") then
		return false
	end

	local okC, eliteCnt = cachedCommF("EliteProg", 4.0, "EliteHunter", "Progress")
	local count = okC and tonumber(eliteCnt) or 0
	if count >= 30 then
		Core.SetStatus("Yama: Đủ 30 Elite -> Kéo kiếm dưới thác Hydra", nil, "Lấy Yama")
		local katanaPos = Vector3.new(5253, 17, 463)
		if not Move.StepTo(katanaPos, 16) then return true end
		for _, m in ipairs(Combat.GetEnemyPool()) do
			if m.Name == "Ghost" and Combat.IsAlive(m) then
				Combat.EngageModel(m, wType, wName)
				return true
			end
		end
		local sk = workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("Waterfall") and workspace.Map.Waterfall:FindFirstChild("SealedKatana")
		local cd = sk and sk:FindFirstChild("Hitbox") and sk.Hitbox:FindFirstChildOfClass("ClickDetector")
		if cd and type(fireclickdetector) == "function" then
			pcall(fireclickdetector, cd)
		end
		return true
	end

	-- Nếu đang có Elite Hunter trong server và nhân vật đủ mạnh (Lv >= 1700) -> săn luôn
	if pd.Level >= 1700 and anyBossAlive({ "Deandre", "Urban", "Diablo" }) then
		if (os.clock() - Special.LastEliteTalk) > 8 then
			Special.LastEliteTalk = os.clock()
			Core.InvokeCommF("EliteHunter")
		end
		return fightBoss({ "Deandre", "Urban", "Diablo" }, nil, "Elite Hunter (" .. count .. "/30)", wType, wName)
	end
	return false
end

local function stepTushita(wType, wName)
	local pd = State.PlayerData
	if pd.Sea ~= 3 or pd.Level < 2000 or not questCfg("Tushita") or State.HasItem("Tushita") or State.HasItem("Cursed Dual Katana") then
		return false
	end

	local okT, prog = cachedCommF("Tushita", 4.0, "TushitaProgress")
	if okT and type(prog) == "table" and prog.OpenedDoor then
		if anyBossAlive("Longma") then
			return fightBoss("Longma", Vector3.new(-10238, 389, -9549), "Longma (Tushita)", wType, wName)
		end
		return false
	end

	local char = LocalPlayer.Character
	local bp = LocalPlayer:FindFirstChild("Backpack")
	local hasTorch = (char and char:FindFirstChild("Holy Torch")) or (bp and bp:FindFirstChild("Holy Torch"))
	if hasTorch then
		Core.SetStatus("Tushita: Đang thắp 5 ngọn đuốc Floating Turtle", nil, "Lấy Tushita")
		Combat.EquipWeapon(nil, "Holy Torch")
		local turtle = workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("Turtle")
		local torches = turtle and turtle:FindFirstChild("QuestTorches")
		if not torches then
			Move.StepTo(Vector3.new(-10752, 412, -9366), 20)
			return true
		end
		for i = 1, 5 do
			local torch = torches:FindFirstChild("Torch" .. i)
			local lit = torch and torch:FindFirstChild("Particles") and torch.Particles:FindFirstChild("Main") and torch.Particles.Main.Enabled
			if torch and torch:IsA("BasePart") and not lit then
				if Move.GoToSync(torch.CFrame, 12, 16) then
					Core.InvokeCommF("TushitaProgress", "Torch", i)
					local pp = torch:FindFirstChildWhichIsA("ProximityPrompt", true)
					if pp and type(fireproximityprompt) == "function" then pcall(fireproximityprompt, pp) end
				end
				return true
			end
		end
		return true
	end

	if anyBossAlive("rip_indra True Form") and State.HasItem("Valkyrie Helm") then
		Core.SetStatus("Tushita: Vào thác nước lấy Holy Torch", nil, "Lấy Tushita")
		local portalPos = Vector3.new(5713, 18, 254)
		Move.StepTo(portalPos, 10)
		return true
	end
	return false
end

local function stepCDK(wType, wName)
	local pd = State.PlayerData
	if pd.Sea ~= 3 or pd.Level < 2200 or not questCfg("CDK") or State.HasItem("Cursed Dual Katana") then
		return false
	end
	if not (State.HasItem("Yama") and State.HasItem("Tushita")) then
		return false
	end
	if State.GetMastery("Yama") < 350 then
		Quests.StepLevelFarm("Sword", "Yama")
		return true
	elseif State.GetMastery("Tushita") < 350 then
		Quests.StepLevelFarm("Sword", "Tushita")
		return true
	end

	local openSt = select(2, cachedCommF("CDKOpen", 4.0, "CDKQuest", "OpenDoor"))
	if openSt == "can" then
		invalidateCommCache("CDKOpen")
		Core.InvokeCommF("CDKQuest", "OpenDoor", true)
	end
	local okQ, q = cachedCommF("CDKProg", 2.5, "CDKQuest", "Progress")
	if not okQ or type(q) ~= "table" then return false end

	if q.Evil == 0 or q.Evil == -3 then
		Core.SetStatus("CDK (Tà 1/3): Cho Mythological Pirate đánh", nil, "Làm CDK")
		Core.InvokeCommF("CDKQuest", "StartTrial", "Evil")
		local mob = Combat.FindNearestEnemy("Mythological Pirate")
		if mob and mob:FindFirstChild("HumanoidRootPart") then
			Move.StepTo(mob.HumanoidRootPart.Position + Vector3.new(0, 0, 5), 6)
		else
			Move.StepTo(Vector3.new(-13239, 520, -6813), 20)
		end
		return true
	elseif q.Evil == 1 or q.Evil == -4 then
		Core.SetStatus("CDK (Tà 2/3): Diệt sương mù (QuestHaze)", nil, "Làm CDK")
		Core.InvokeCommF("CDKQuest", "StartTrial", "Evil")
		local haze = LocalPlayer:FindFirstChild("QuestHaze")
		if haze then
			for _, v in ipairs(haze:GetChildren()) do
				if tonumber(v.Value) and v.Value > 0 then
					Quests.FarmTarget(v.Name, nil, wType, wName)
					return true
				end
			end
		end
		return true
	elseif q.Evil == 2 or q.Evil == -5 then
		Core.InvokeCommF("CDKQuest", "StartTrial", "Evil")
		local hellDim = workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("HellDimension")
		if hellDim then
			Core.SetStatus("CDK (Tà 3/3): Vượt Hell Dimension", nil, "Làm CDK")
			for i = 1, 3 do
				local t = hellDim:FindFirstChild("Torch" .. i)
				local pp = t and t:FindFirstChildOfClass("ProximityPrompt")
				if t and t:IsA("BasePart") and pp and pp.Enabled then
					if Move.GoToSync(t.CFrame, 10, 15) and type(fireproximityprompt) == "function" then
						pcall(fireproximityprompt, pp)
					end
					return true
				end
			end
			local _, myHrp = Move.GetCharParts()
			for _, m in ipairs(Combat.GetEnemyPool()) do
				local mHrp = m:FindFirstChild("HumanoidRootPart")
				if Combat.IsAlive(m) and mHrp and myHrp and (mHrp.Position - myHrp.Position).Magnitude <= 350 then
					Combat.EngageModel(m, wType, wName)
					return true
				end
			end
			return true
		elseif anyBossAlive("Soul Reaper") then
			local sr = Combat.FindNearestEnemy("Soul Reaper")
			if sr and sr:FindFirstChild("HumanoidRootPart") then
				Core.SetStatus("CDK (Tà 3/3): Vào Soul Reaper để sang Hell Dimension", nil, "Làm CDK")
				Move.StepTo(sr.HumanoidRootPart.Position, 6)
			end
			return true
		end
	elseif q.Good == 0 or q.Good == -3 then
		Core.SetStatus("CDK (Thiện 1/3): Nói chuyện 3 NPC Thuyền", nil, "Làm CDK")
		Core.InvokeCommF("CDKQuest", "StartTrial", "Good")
		for _, boatPos in ipairs({ Vector3.new(-9550, 21, 4690), Vector3.new(-6120, 16, -2250), Vector3.new(-9530, 7, -8370) }) do
			if Move.GoToSync(boatPos, 15, 25) then
				local npcs = workspace:FindFirstChild("NPCs")
				if npcs then
					for _, n in ipairs(npcs:GetChildren()) do
						if string.find(n.Name, "Boat") then
							Core.InvokeCommF("CDKQuest", "BoatQuest", n)
						end
					end
				end
			end
		end
		return true
	elseif q.Good == 1 or q.Good == -4 then
		Core.SetStatus("CDK (Thiện 2/3): Bảo vệ Lâu đài biển (Pirate Raid)", nil, "Làm CDK")
		Core.InvokeCommF("CDKQuest", "StartTrial", "Good")
		Move.StepTo(Vector3.new(-5240, 315, -3100), 25)
		return true
	elseif q.Good == 2 or q.Good == -5 then
		Core.InvokeCommF("CDKQuest", "StartTrial", "Good")
		local heav = workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("HeavenlyDimension")
		if heav then
			Core.SetStatus("CDK (Thiện 3/3): Vượt Heavenly Dimension", nil, "Làm CDK")
			for i = 1, 3 do
				local t = heav:FindFirstChild("Torch" .. i)
				local pp = t and t:FindFirstChildOfClass("ProximityPrompt")
				if t and t:IsA("BasePart") and pp and pp.Enabled then
					if Move.GoToSync(t.CFrame, 10, 15) and type(fireproximityprompt) == "function" then
						pcall(fireproximityprompt, pp)
					end
					return true
				end
			end
			local _, myHrp = Move.GetCharParts()
			for _, m in ipairs(Combat.GetEnemyPool()) do
				local mHrp = m:FindFirstChild("HumanoidRootPart")
				if Combat.IsAlive(m) and mHrp and myHrp and (mHrp.Position - myHrp.Position).Magnitude <= 350 then
					Combat.EngageModel(m, wType, wName)
					return true
				end
			end
			return true
		elseif anyBossAlive("Cake Queen") then
			return fightBoss("Cake Queen", nil, "Cake Queen (CDK Thiện 3)", wType, wName)
		end
	end
	return false
end

local BlankTablets = { "Segment6", "Segment2", "Segment8", "Segment9", "Segment5" }
local TrophyMap = { Segment1 = "Trophy1", Segment3 = "Trophy2", Segment4 = "Trophy3", Segment7 = "Trophy4", Segment10 = "Trophy5" }
local PipeColors = {
	Part1 = "Really black", Part2 = "Really black", Part3 = "Dusty Rose", Part4 = "Storm blue", Part5 = "Really black",
	Part6 = "Parsley green", Part7 = "Really black", Part8 = "Dusty Rose", Part9 = "Really black", Part10 = "Storm blue",
}

local function stepSkullGuitar(wType, wName)
	local pd = State.PlayerData
	if pd.Sea ~= 3 or pd.Level < 2300 or not questCfg("SkullGuitar") or State.HasItem("Skull Guitar") then
		return false
	end

	local okS, check = cachedCommF("GuitarCheck", 3.0, "GuitarPuzzleProgress", "Check")
	if not okS then return false end

	if not check then
		local isFM, isNight = checkFullMoonNight()
		if isFM and isNight then
			Core.SetStatus("Skull Guitar: Đang cầu nguyện Bia mộ (Full Moon)", nil, "Skull Guitar")
			if Move.StepTo(Vector3.new(-8654, 140, 6167), 15) then
				Core.InvokeCommF("gravestoneEvent", 2)
				Core.InvokeCommF("gravestoneEvent", 2, true)
			end
			return true
		end
		return false
	end

	local hc = workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("Haunted Castle")
	if not check.Swamp then
		local zombies = {}
		for _, m in ipairs(Combat.GetEnemyPool()) do
			if m.Name == "Living Zombie" and Combat.IsAlive(m) then table.insert(zombies, m) end
		end
		if #zombies >= 6 then
			Core.SetStatus("Skull Guitar 1/5: Gom diệt 6 Living Zombie", nil, "Skull Guitar")
			Combat.EngageModel(zombies[1], wType, wName)
		else
			Core.SetStatus("Skull Guitar 1/5: Chờ đủ 6 Living Zombie (" .. #zombies .. "/6)", nil, "Skull Guitar")
			Move.StepTo(Vector3.new(-10140, 210, 5954), 15)
		end
		return true
	elseif not check.Gravestones then
		Core.SetStatus("Skull Guitar 2/5: Xếp bia mộ", nil, "Skull Guitar")
		if hc and Move.StepTo(Vector3.new(-8762, 142, 6035), 18) then
			local sides = { Placard1="Right", Placard2="Right", Placard3="Left", Placard4="Right", Placard5="Left", Placard6="Left", Placard7="Left" }
			for pName, side in pairs(sides) do
				local pl = hc:FindFirstChild(pName)
				local part = pl and pl:FindFirstChild(side)
				local cd = part and part:FindFirstChildOfClass("ClickDetector")
				if cd and type(fireclickdetector) == "function" then pcall(fireclickdetector, cd); task.wait(0.12) end
			end
			Core.InvokeCommF("GuitarPuzzleProgress", "Gravestones")
		end
		return true
	elseif not check.Ghost then
		Core.SetStatus("Skull Guitar 3/5: Nói chuyện Ghost", nil, "Skull Guitar")
		if Move.StepTo(Vector3.new(-9755, 271, 6291), 18) then
			Core.InvokeCommF("GuitarPuzzleProgress", "Ghost")
		end
		return true
	elseif not check.Trophies then
		Core.SetStatus("Skull Guitar 4/5: Chỉnh bảng Trophy", nil, "Skull Guitar")
		local trophies = hc and hc:FindFirstChild("Trophies") and hc.Trophies:FindFirstChild("Quest")
		if not Special.TrophyDegCache and trophies then
			local cache = {}
			local cnt = 0
			for seg, tr in pairs(TrophyMap) do
				local handle = trophies:FindFirstChild(tr) and trophies[tr]:FindFirstChild("Handle")
				if handle then
					cache[seg] = (math.abs(handle.CFrame.RightVector.X) > 0.7) and 90 or 180
					cnt += 1
				end
			end
			if cnt >= 5 then Special.TrophyDegCache = cache end
		end
		if not Special.TrophyDegCache then
			Move.StepTo(Vector3.new(-9730, 200, 6190), 20)
			return true
		end
		local tablet = hc and hc:FindFirstChild("Tablet")
		if tablet and Move.StepTo(Vector3.new(-9530, 8, 6055), 18) then
			for _, segName in ipairs(BlankTablets) do
				local seg = tablet:FindFirstChild(segName)
				local line = seg and seg:FindFirstChild("Line")
				local cd = seg and seg:FindFirstChild("ClickDetector")
				if line and cd and type(fireclickdetector) == "function" then
					local tries = 0
					while math.abs(line.Rotation.Z) >= 5 and tries < 10 do
						tries += 1; pcall(fireclickdetector, cd); task.wait(0.12)
					end
				end
			end
			for segName, deg in pairs(Special.TrophyDegCache) do
				local seg = tablet:FindFirstChild(segName)
				local line = seg and seg:FindFirstChild("Line")
				local cd = seg and seg:FindFirstChild("ClickDetector")
				if line and cd and type(fireclickdetector) == "function" then
					local tries = 0
					while math.abs(math.abs(line.Rotation.Z) - deg) >= 5 and tries < 10 do
						tries += 1; pcall(fireclickdetector, cd); task.wait(0.12)
					end
				end
			end
			Core.InvokeCommF("GuitarPuzzleProgress", "Trophies")
			Special.TrophyDegCache = nil
		end
		return true
	elseif not check.Pipes then
		Core.SetStatus("Skull Guitar 5/5: Chỉnh màu Ống nước", nil, "Skull Guitar")
		local lab = hc and hc:FindFirstChild("Lab Puzzle") and hc["Lab Puzzle"]:FindFirstChild("ColorFloor") and hc["Lab Puzzle"].ColorFloor:FindFirstChild("Model")
		if lab and Move.StepTo(Vector3.new(-9553, 8, 6190), 20) then
			for pName, col in pairs(PipeColors) do
				local part = lab:FindFirstChild(pName)
				local cd = part and part:FindFirstChild("ClickDetector")
				if part and cd and type(fireclickdetector) == "function" then
					local tries = 0
					while part.BrickColor.Name ~= col and tries < 12 do
						tries += 1; pcall(fireclickdetector, cd); task.wait(0.12)
					end
				end
			end
			Core.InvokeCommF("GuitarPuzzleProgress", "Pipes")
		end
		return true
	elseif not check.CraftedOnce then
		if pd.Fragments >= 5000 and State.GetItemCount("Bones") >= 500 and State.GetItemCount("Ectoplasm") >= 250 then
			Core.SetStatus("Đang chế tạo Skull Guitar!", nil, "Skull Guitar")
			Core.InvokeCommF("soulGuitarBuy")
			return true
		end
	end
	return false
end

local function stepPullLeverMirage()
	local pd = State.PlayerData
	if pd.Sea ~= 3 or not questCfg("Pull Lerver") or State.HasBlueGear then
		return false
	end

	local okDoor, doorReady = cachedCommF("TempleDoor", 4.0, "CheckTempleDoor")
	if okDoor and doorReady == true then
		local temple = (workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("Temple of Time"))
		local lever = temple and temple:FindFirstChild("Lever")
		local promptPart = lever and lever:FindFirstChild("Prompt")
		local pp = promptPart and promptPart:FindFirstChildOfClass("ProximityPrompt")
		if promptPart and pp then
			Core.SetStatus("Race V4: Kéo cần gạt Temple of Time!", nil, "Pull Lever")
			if Move.StepTo(promptPart.Position + Vector3.new(0, 3, 0), 10) and type(fireproximityprompt) == "function" then
				pcall(fireproximityprompt, pp)
				State.HasBlueGear = true
			end
			return true
		end
	end

	local mirage = workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("MysticIsland")
	if mirage then
		local gear = mirage:FindFirstChild("Gear", true) or mirage:FindFirstChild("BlueGear", true)
		if gear and gear:IsA("BasePart") and gear.Transparency < 1 then
			Core.SetStatus("Đảo Bí Ẩn: Nhặt Blue Gear!", nil, "Mirage Island")
			if Move.StepTo(gear.Position + Vector3.new(0, 2, 0), 6) then
				local _, hrp = Move.GetCharParts()
				if hrp and type(firetouchinterest) == "function" then
					pcall(function() firetouchinterest(hrp, gear, 0); task.wait(); firetouchinterest(hrp, gear, 1) end)
				end
			end
			return true
		end

		local _, isNight = checkFullMoonNight()
		if isNight then
			local highestY, topPart = -math.huge, nil
			for _, p in ipairs(mirage:GetDescendants()) do
				if p:IsA("BasePart") and p.Position.Y > highestY and p.Position.Y < 1000 then
					highestY = p.Position.Y
					topPart = p
				end
			end
			if topPart then
				Core.SetStatus("Đảo Bí Ẩn: Đứng đỉnh cao nhất nhìn Trăng + bật Tộc V3", nil, "Mirage Island")
				if Move.StepTo(topPart.Position + Vector3.new(0, 4, 0), 8) then
					pcall(function()
						local cam = workspace.CurrentCamera
						if cam then cam.CFrame = CFrame.lookAt(cam.CFrame.Position, cam.CFrame.Position + Lighting:GetMoonDirection() * 100) end
						local remotes = ReplicatedStorage:FindFirstChild("Remotes")
						if remotes and remotes:FindFirstChild("CommE") then
							remotes.CommE:FireServer("ActivateAbility")
						end
					end)
				end
				return true
			end
		end
	end
	return false
end

-- ============================================================================
-- 6. SĂN BOSS ĐẦY ĐỦ ĐỒ / PHỤ KIỆN / KEY (TỰ NHẬN QUEST BOSS, BỎ CHẶN LEVEL)
-- ============================================================================
local BossDropsTable = {
	-- Sea 1
	{ Names = { "Saber Expert" }, Sea = 1, MinLv = 200, Drops = { { Name = "Saber", Wanted = true } }, Pos = Vector3.new(-1458, 30, -51) },
	{ Names = { "The Saw" }, Sea = 1, MinLv = 100, Drops = { { Name = "Shark Saw" } }, Pos = Vector3.new(-773, 5, 1605) },
	{ Names = { "Vice Admiral" }, Sea = 1, MinLv = 130, Drops = { { Name = "Coat", Accessory = true } }, Pos = Vector3.new(-5078, 99.6, 4402) },
	{ Names = { "Warden", "Chief Warden" }, Sea = 1, MinLv = 190, Drops = { { Name = "Wardens Sword", Wanted = true } }, Pos = Vector3.new(5623, 5, 734) },
	{ Names = { "Swan" }, Sea = 1, MinLv = 225, Drops = { { Name = "Pink Coat", Accessory = true } }, Pos = Vector3.new(5230, 39, 750) },
	{ Names = { "Magma Admiral", "Magma General" }, Sea = 1, MinLv = 325, Drops = { { Name = "Magma Blaster", Wanted = true } }, Pos = Vector3.new(-5626, 55, 8623) },
	{ Names = { "Fishman Lord" }, Sea = 1, MinLv = 400, Drops = { { Name = "Trident" } }, Pos = Vector3.new(61353, 62, 1029) },
	{ Names = { "Wysper" }, Sea = 1, MinLv = 475, Drops = { { Name = "Bazooka", Wanted = true } }, Pos = Vector3.new(-7925, 5550, -636) },
	{ Names = { "Thunder God" }, Sea = 1, MinLv = 550, Drops = { { Name = "Pole (1st Form)", Wanted = true } }, Pos = Vector3.new(-7748, 5658, -2273) },
	{ Names = { "Cyborg" }, Sea = 1, MinLv = 650, Drops = { { Name = "Cool Shades", Accessory = true } }, Pos = Vector3.new(6130, 10, 3915) },
	{ Names = { "Greybeard" }, Sea = 1, MinLv = 500, Drops = { { Name = "Dark Coat", Accessory = true } }, Pos = Vector3.new(-4955, 80, 4290) },
	-- Sea 2
	{ Names = { "Diamond" }, Sea = 2, MinLv = 720, Drops = { { Name = "Longsword", Wanted = true } }, Pos = Vector3.new(-1711, 211, -97) },
	{ Names = { "Jeremy" }, Sea = 2, MinLv = 800, Drops = { { Name = "Black Spikey Coat", Accessory = true } }, Pos = Vector3.new(2338, 451, 700) },
	{ Names = { "Orbitus", "Fajita" }, Sea = 2, MinLv = 875, Drops = { { Name = "Gravity Blade", Wanted = true } }, Pos = Vector3.new(-2139, 76, -4327) },
	{ Names = { "Smoke Admiral" }, Sea = 2, MinLv = 1075, Drops = { { Name = "Flail", Wanted = true } }, Pos = Vector3.new(-4857, 234, -5583) },
	{
		Names = { "Don Swan" },
		Sea = 2,
		MinLv = 1000,
		Drops = { { Name = "Swan Glasses", Accessory = true } },
		ExtraCheck = function()
			return State.TrevorDone == true
		end,
		RequireExtraToHunt = true,
		Pos = Vector3.new(2284.91, 15.15, 905.48),
	},
	{
		Names = { "Awakened Ice Admiral" },
		Sea = 2,
		MinLv = 1250,
		Drops = { { Name = "Rengoku", Wanted = true } },
		ExtraCheck = function()
			return not Progress.MeleeOwned["Death Step"] and not State.LibraryUnlocked and not State.HasItem("Library Key")
		end,
		Pos = Vector3.new(6552, 325, -6990),
	},
	{
		Names = { "Tide Keeper" },
		Sea = 2,
		MinLv = 1350,
		Drops = { { Name = "Dragon Trident" } },
		ExtraCheck = function()
			return not Progress.MeleeOwned["Sharkman Karate"] and not State.HasItem("Water Key")
		end,
		Pos = Vector3.new(-3760, 83, -11586),
	},
	{
		Names = { "Darkbeard" },
		Sea = 2,
		MinLv = 1000,
		Drops = { { Name = "Dark Coat", Accessory = true } },
		ExtraCheck = function()
			return State.GetItemCount("Dark Fragment") < 2
		end,
		Pos = Vector3.new(3780, 15, -3500),
	},
	-- Sea 3
	{ Names = { "Stone" }, Sea = 3, MinLv = 1500, Drops = { { Name = "Pilot Helmet", Accessory = true } }, Pos = Vector3.new(-1049, 40, 6791) },
	{ Names = { "Island Empress", "Hydra Leader" }, Sea = 3, MinLv = 1600, Drops = { { Name = "Venom Bow", Wanted = true } }, Pos = Vector3.new(5821, 1019, -73) },
	{ Names = { "Kilo Admiral" }, Sea = 3, MinLv = 1700, Drops = { { Name = "Lei", Accessory = true } }, Pos = Vector3.new(2904, 509, -7349) },
	{ Names = { "Captain Elephant" }, Sea = 3, MinLv = 1800, Drops = { { Name = "Twin Hooks" } }, Pos = Vector3.new(-13393, 319, -8423) },
	{ Names = { "Beautiful Pirate" }, Sea = 3, MinLv = 1900, Drops = { { Name = "Canvander" } }, Pos = Vector3.new(5312, 20, -10) },
	{ Names = { "Cake Queen" }, Sea = 3, MinLv = 2100, Drops = { { Name = "Buddy Sword" } }, Pos = Vector3.new(-715, 381, -11010) },
	{ Names = { "rip_indra True Form" }, Sea = 3, MinLv = 1800, Drops = { { Name = "Valkyrie Helm", Priority = true, Accessory = true }, { Name = "Dark Dagger" } }, Pos = Vector3.new(-5360, 424, -2735) },
	{ Names = { "Dough King" }, Sea = 3, MinLv = 2000, Drops = { { Name = "Mirror Fractal", Priority = true }, { Name = "Spikey Trident" }, { Name = "Pale Scarf", Accessory = true } }, Pos = Vector3.new(-2150, 70, -12330) },
	{ Names = { "Cake Prince" }, Sea = 3, MinLv = 2000, Drops = { { Name = "Spikey Trident" }, { Name = "Pale Scarf", Accessory = true } }, Pos = Vector3.new(-2150, 70, -12330) },
	{ Names = { "Soul Reaper" }, Sea = 3, MinLv = 2000, Drops = { { Name = "Hallow Scythe" } }, Pos = Vector3.new(-9520, 315, 6680) },
}

local function shouldHuntBossEntry(entry, priorityPass)
	local drops = entry.Drops or {}
	local hasPriorityNeed = false
	local hasAnyDropNeed = false

	for _, d in ipairs(drops) do
		if not State.HasItem(d.Name) then
			if d.Priority or isWantedWeapon(d.Name) then
				hasPriorityNeed = true
				hasAnyDropNeed = true
			elseif d.Accessory then
				hasAnyDropNeed = true
			end
		end
	end

	local extraNeeded = entry.ExtraCheck and entry.ExtraCheck() or false
	if entry.RequireExtraToHunt and not extraNeeded then
		return false
	end

	if priorityPass then
		return hasPriorityNeed or extraNeeded
	end
	return hasAnyDropNeed or extraNeeded
end

local function stepUnlockKeysAndBosses(wType, wName)
	local pd = State.PlayerData

	-- Sử dụng các Chìa khóa rơi ra từ Boss ngay khi nhặt được
	if (os.clock() - Special.LastKeyAction) >= 3 then
		if State.HasItem("Library Key") then
			Special.LastKeyAction = os.clock()
			Core.SetStatus("Mở cửa Library (Death Step) bằng Library Key", nil, "Mở khóa Võ")
			local map = workspace:FindFirstChild("Map")
			local door = map and map:FindFirstChild("IceCastle") and map.IceCastle:FindFirstChild("Hall")
				and map.IceCastle.Hall:FindFirstChild("LibraryDoor") and map.IceCastle.Hall.LibraryDoor:FindFirstChild("PhoeyuDoor")
			local doorPos = (door and door:IsA("BasePart") and door.Position) or Vector3.new(6371, 297, -6841)
			if Move.GoToSync(CFrame.new(doorPos + Vector3.new(0, 2, 3)), 16, 25) then
				local _, myHrp = Move.GetCharParts()
				Combat.EquipWeapon(nil, "Library Key")
				if door and door:IsA("BasePart") then fireTouchPartPair(myHrp, door) end
				local okOpen, resOpen = Core.InvokeCommF("OpenLibrary")
				if (door and door:IsA("BasePart") and door.CanCollide == false) or (okOpen and resOpen ~= false) then
					State.LibraryUnlocked = true
				end
			end
			return true
		elseif State.HasItem("Hidden Key") and not State.HasItem("Rengoku") then
			Special.LastKeyAction = os.clock()
			Core.SetStatus("Mở rương ẩn Ice Castle lấy kiếm Rengoku", nil, "Mở khóa Kiếm")
			if Move.GoToSync(CFrame.new(6571, 297, -6965), 14, 25) then
				Combat.EquipWeapon(nil, "Hidden Key")
				Core.InvokeCommF("OpenRengoku")
			end
			return true
		elseif State.HasItem("Water Key") and not Progress.MeleeOwned["Sharkman Karate"] then
			Special.LastKeyAction = os.clock()
			Core.SetStatus("Mang Water Key về cho Sharkman Teacher", nil, "Mở khóa Võ")
			local pos = findNpcPos("Sharkman Teacher", Vector3.new(-2602.40, 239.22, -10314.75))
			if Move.GoToSync(CFrame.new(pos + Vector3.new(0, 3, 2)), 12, 20) then
				Combat.EquipWeapon(nil, "Water Key")
				Core.InvokeCommF("BuySharkmanKarate", true)
				Core.InvokeCommF("BuySharkmanKarate")
			end
			return true
		end
	end

	-- Quét Boss hợp cấp theo Sea hiện tại (không lao vào boss quá cấp như Ice Admiral Lv1400 lúc mới Lv700)
	for _, priorityPass in ipairs({ true, false }) do
		for _, entry in ipairs(BossDropsTable) do
			local bossKey = entry.Names[1]
			if entry.Sea == pd.Sea and pd.Level >= (entry.MinLv or 1) and (Special.BossSkipUntil[bossKey] or 0) <= os.clock() then
				if shouldHuntBossEntry(entry, priorityPass) then
					local alive, matchedName = anyBossAlive(entry.Names)
					if alive then
						return fightBoss(entry.Names, entry.Pos, matchedName, wType, wName, bossKey)
					end
				end
			end
		end
	end

	return false
end

-- ============================================================================
-- 6B. TRIỆU HỒI BOSS SỰ KIỆN (CAKE LAND 500 KILL, HAKI COLORS/RIP_INDRA, FIST, HALLOW)
-- ============================================================================
local function findHeldTool(toolName)
	local targetLower = string.lower(toolName)
	local char = LocalPlayer.Character
	if char then
		for _, ch in ipairs(char:GetChildren()) do
			if ch:IsA("Tool") and string.lower(ch.Name) == targetLower then
				return ch
			end
		end
	end
	local bp = LocalPlayer:FindFirstChild("Backpack")
	if bp then
		for _, ch in ipairs(bp:GetChildren()) do
			if ch:IsA("Tool") and string.lower(ch.Name) == targetLower then
				return ch
			end
		end
	end
	return nil
end

local function inCdkDimension()
	local map = workspace:FindFirstChild("Map")
	return map ~= nil and (map:FindFirstChild("HellDimension") ~= nil or map:FindFirstChild("HeavenlyDimension") ~= nil)
end

local function touchSummonTarget(detPart, toolName, fallbackPos)
	local _, myHrp = Move.GetCharParts()
	if not myHrp then return false end
	local targetPos = (detPart and detPart:IsA("BasePart") and detPart.Position) or fallbackPos
	if not targetPos then return false end

	Move.RequestStream(targetPos)
	Move.StepTo(targetPos + Vector3.new(0, 2, 0), 8)
	if detPart and detPart:IsA("BasePart") and (myHrp.Position - targetPos).Magnitude <= 18 then
		local equipped = Combat.EquipWeapon(nil, toolName)
		local handle = equipped and equipped:FindFirstChild("Handle")
		if handle then
			fireTouchPartPair(handle, detPart)
		end
		fireTouchPartPair(myHrp, detPart)
		return true
	end
	return false
end

local IndraHakiPads = {
	{ Name = "Snow White", Brick = "Oyster", Pos = Vector3.new(-4971.48, 331.57, -3720.03) },
	{ Name = "Pure Red", Brick = "Really red", Pos = Vector3.new(-5414.41, 309.87, -2212.46) },
	{ Name = "Winter Sky", Brick = "Hot pink", Pos = Vector3.new(-5420.17, 1084.97, -2666.82) },
}

local function ownsHakiColor(colorName)
	local it = State.GetItem(colorName)
	return it ~= nil and it.Type ~= "Redeemable"
end

local function equipHakiColor(colorName)
	local now = os.clock()
	if (now - (Special.LastColorEquip or 0)) < 1.5 then return end
	Special.LastColorEquip = now

	local modules = ReplicatedStorage:FindFirstChild("Modules")
	local net = modules and modules:FindFirstChild("Net")
	local rf = net and net:FindFirstChild("RF/FruitCustomizerRF")
	if rf and rf:IsA("RemoteFunction") then
		pcall(function()
			rf:InvokeServer({ StorageName = colorName, Type = "AuraSkin", Context = "Equip" })
		end)
	end
	Core.InvokeCommF("activateColor", colorName)
end

local function evaluateHakiPads()
	local map = workspace:FindFirstChild("Map")
	local castle = map and map:FindFirstChild("Boat Castle")
	local summoner = castle and castle:FindFirstChild("Summoner")
	local circle = summoner and summoner:FindFirstChild("Circle")
	local detection = summoner and summoner:FindFirstChild("Detection")
	if not circle then
		return false, nil, nil, false, nil
	end

	local litCount = 0
	local nextOwnedEntry, nextOwnedPad = nil, nil
	local allMissingLitOwned = true

	for _, entry in ipairs(IndraHakiPads) do
		local foundPad = nil
		local isLit = false
		for _, obj in ipairs(circle:GetChildren()) do
			if obj:IsA("BasePart") and tostring(obj.BrickColor) == entry.Brick then
				foundPad = obj
				local indicator = obj:FindFirstChild("Part")
				if indicator and indicator:IsA("BasePart") and tostring(indicator.BrickColor) == "Lime green" then
					isLit = true
				end
				break
			end
		end
		if isLit then
			litCount += 1
		elseif ownsHakiColor(entry.Name) then
			if not nextOwnedEntry then
				nextOwnedEntry = entry
				nextOwnedPad = foundPad
			end
		else
			allMissingLitOwned = false
		end
	end

	return (litCount == #IndraHakiPads), nextOwnedEntry, nextOwnedPad, allMissingLitOwned, detection
end

local function stepCakeLand500Kills(wType, wName, hasSweetChalice)
	local pd = State.PlayerData
	if pd.Sea ~= 3 then return false end

	if anyBossAlive({ "Cake Prince", "Dough King" }) then
		local bName = Combat.IsBossAlive("Dough King") and "Dough King" or "Cake Prince"
		return fightBoss({ bName }, Vector3.new(-2150, 70, -12330), bName, wType, wName, bName)
	end

	local okSp, spRaw = cachedCommF("CakeSpawner", 2.0, "CakePrinceSpawner", true)
	local spTxt = okSp and spRaw and string.lower(tostring(spRaw)) or ""
	local needsMore = string.find(spTxt, "still need", 1, true) or string.find(spTxt, "more enemies", 1, true)
	local isPortalReady = (spTxt ~= "" and not needsMore and (
		string.find(spTxt, "open", 1, true)
		or string.find(spTxt, "dimension", 1, true)
		or string.find(spTxt, "rift", 1, true)
		or string.find(spTxt, "inside", 1, true)
		or string.find(spTxt, "ready", 1, true)
		or string.find(spTxt, "arrived", 1, true)
		or string.find(spTxt, "he is here", 1, true)
	))

	local loaf = workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("CakeLoaf")
	local mirror = loaf and loaf:FindFirstChild("BigMirror")
	local mirrorOpen = mirror and mirror:FindFirstChild("Other") and mirror.Other:IsA("BasePart") and mirror.Other.Transparency == 0

	if isPortalReady or mirrorOpen then
		invalidateCommCache("CakeSpawner")
		if hasSweetChalice then
			Combat.EquipWeapon(nil, "Sweet Chalice")
		end
		Core.InvokeCommF("CakePrinceSpawner")
		if anyBossAlive({ "Cake Prince", "Dough King" }) or mirrorOpen then
			return enterCakeBigMirrorIfNeeded(nil)
		end
	end

	local needCakePrinceDrops = (not State.HasItem("Spikey Trident")) or (not State.HasItem("Pale Scarf"))
	if not hasSweetChalice and not (pd.Level >= State.MaxLevel and needCakePrinceDrops) then
		return false
	end

	local remKills = tonumber(string.match(spTxt, "(%d+)%s*more") or string.match(spTxt, "%d+"))
	local bossLabel = hasSweetChalice and "Dough King (Sweet Chalice)" or "Cake Prince"
	Core.SetStatus(
		string.format("Cake Land %s còn %s quái", bossLabel, remKills and tostring(remKills) or "?"),
		hasSweetChalice and "Giữ Sweet Chalice - Ưu tiên cao nhất" or "Đủ 500 kill tự mở Gương",
		"Triệu hồi Boss"
	)

	local active = nil
	if pd.Level >= 2200 then
		active = Quests.GetActiveQuest()
		if not active or (active.QuestName ~= "CakeQuest1" and active.QuestName ~= "CakeQuest2") then
			if not Quests.EnsureQuest("CakeQuest1", 1, Vector3.new(-2021.32, 37.80, -12028.73), "Cookie Crafter") then
				return true
			end
			active = Quests.GetActiveQuest()
		end
	end

	local cakeMobs = { "Cookie Crafter", "Cake Guard", "Baking Staff", "Head Baker" }
	local target = (active and active.EnemyName and Combat.FindNearestEnemy(active.EnemyName))
		or Combat.FindNearestEnemy(cakeMobs)
	if target then
		Combat.EngageModel(target, wType, wName)
	else
		local fallbackPos = Vector3.new(-2021.32, 37.80, -12028.73)
		Move.RequestStream(fallbackPos)
		Move.StepTo(fallbackPos + Vector3.new(0, tonumber(Config.HeightOffset) or 32, 0), 16, fallbackPos)
	end
	return true
end

-- Khẩn cấp: Dùng Fist of Darkness, Hallow Essence, Sweet Chalice, God's Chalice & Tô màu Haki quanh Castle
local function stepUseSummonItemsAndColors(wType, wName)
	if Config.AutoSummonEventBosses == false or inCdkDimension() then
		return false
	end
	local pd = State.PlayerData

	if pd.Sea == 2 and findHeldTool("Fist of Darkness") and not anyBossAlive("Darkbeard") then
		local map = workspace:FindFirstChild("Map")
		local arena = map and map:FindFirstChild("DarkbeardArena")
		local det = arena and arena:FindFirstChild("Summoner") and arena.Summoner:FindFirstChild("Detection")
		Core.SetStatus("Sea 2: Dùng Fist of Darkness gọi Darkbeard!", nil, "Triệu hồi Boss")
		touchSummonTarget(det, "Fist of Darkness", Vector3.new(3780.0, 18.5, -3499.6))
		return true
	end

	if pd.Sea ~= 3 then
		return false
	end

	if findHeldTool("Hallow Essence") and not anyBossAlive("Soul Reaper") then
		local map = workspace:FindFirstChild("Map")
		local hc = map and map:FindFirstChild("Haunted Castle")
		local det = hc and hc:FindFirstChild("Summoner") and hc.Summoner:FindFirstChild("Detection")
		Core.SetStatus("Sea 3: Dùng Hallow Essence gọi Soul Reaper!", nil, "Triệu hồi Boss")
		touchSummonTarget(det, "Hallow Essence", Vector3.new(-8932.0, 144.0, 6063.0))
		return true
	end

	if findHeldTool("Sweet Chalice") then
		return stepCakeLand500Kills(wType, wName, true)
	end

	if findHeldTool("God's Chalice") then
		local allLit, nextColorEntry, nextPad, canFinishColors, detPart = evaluateHakiPads()
		local castleSummoner = workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("Boat Castle") and workspace.Map["Boat Castle"]:FindFirstChild("Summoner")
		if not castleSummoner then
			Core.SetStatus("God's Chalice: Bay về Boat Castle kiểm tra bệ Haki", nil, "Triệu hồi Boss")
			Move.RequestStream(Vector3.new(-5561, 314, -2663))
			Move.StepTo(Vector3.new(-5561, 314, -2663), 18)
			return true
		end

		local needValk = not State.HasItem("Valkyrie Helm")
		local needMirror = not State.HasItem("Mirror Fractal")
		local preferIndra = (not anyBossAlive("rip_indra True Form"))
			and (needValk or (not needMirror and not State.HasItem("Dark Dagger")))
			and (allLit or canFinishColors)

		if preferIndra then
			if nextColorEntry and nextPad then
				Core.SetStatus("Tô nút Haki Legend: " .. nextColorEntry.Name, "Mở khóa rip_indra True Form", "Màu Haki")
				equipHakiColor(nextColorEntry.Name)
				local padPos = nextPad.Position
				Move.StepTo(padPos + Vector3.new(0, 2, 0), 8)
				local _, myHrp = Move.GetCharParts()
				if myHrp and (myHrp.Position - padPos).Magnitude <= 14 then
					fireTouchPartPair(myHrp, nextPad)
				end
				return true
			elseif allLit then
				Core.SetStatus("Đủ 3 nút Haki -> Triệu hồi rip_indra True Form!", nil, "Triệu hồi Boss")
				touchSummonTarget(detPart, "God's Chalice", Vector3.new(-5561, 314, -2663))
				return true
			end
		end

		local cocoa = State.GetItemCount("Conjured Cocoa")
		if cocoa >= 10 then
			Core.SetStatus("Đổi 10 Cocoa + God's Chalice -> Sweet Chalice!", nil, "Sweet Chalice")
			local okSw = Core.InvokeCommF("SweetChaliceNpc")
			if okSw then task.wait(0.25) end
			return true
		end
		Core.SetStatus(string.format("God's Chalice: Farm Conjured Cocoa (%d/10)", cocoa), "Ghép Sweet Chalice (Dough King)", "Sweet Chalice")
		local cocoaMob = Combat.FindNearestEnemy({ "Cocoa Warrior", "Chocolate Bar Battler" })
		if cocoaMob then
			Combat.EngageModel(cocoaMob, wType, wName)
		else
			Move.RequestStream(Vector3.new(110, 81, -12245))
			Move.StepTo(Vector3.new(110, 81 + (tonumber(Config.HeightOffset) or 32), -12245), 16)
		end
		return true
	end

	-- Nếu đang ở gần Castle (< 1000 studs) và sở hữu màu Haki Legend chưa sáng -> tự tô sẵn nút
	if pd.Level >= 1950 and not anyBossAlive("rip_indra True Form") then
		local _, nextColorEntry, nextPad = evaluateHakiPads()
		local _, myHrp = Move.GetCharParts()
		if nextColorEntry and nextPad and myHrp and (myHrp.Position - nextPad.Position).Magnitude <= 1000 then
			Core.SetStatus("Tô sẵn nút Haki Legend: " .. nextColorEntry.Name, nil, "Màu Haki")
			equipHakiColor(nextColorEntry.Name)
			Move.StepTo(nextPad.Position + Vector3.new(0, 2, 0), 8)
			if (myHrp.Position - nextPad.Position).Magnitude <= 14 then
				fireTouchPartPair(myHrp, nextPad)
			end
			return true
		end
	end

	return false
end

-- Endgame (Max Level): Săn Elite kiếm God's Chalice và cày 500 Cake Land triệu hồi Cake Prince
local function stepCakeAndChaliceGrind(wType, wName)
	if Config.AutoSummonEventBosses == false or State.PlayerData.Sea ~= 3 then
		return false
	end
	local pd = State.PlayerData
	if pd.Level >= State.MaxLevel and ((not State.HasItem("Valkyrie Helm")) or (not State.HasItem("Mirror Fractal"))) then
		if anyBossAlive({ "Deandre", "Urban", "Diablo" }) then
			if (os.clock() - Special.LastEliteTalk) > 8 then
				Special.LastEliteTalk = os.clock()
				Core.InvokeCommF("EliteHunter")
			end
			return fightBoss({ "Deandre", "Urban", "Diablo" }, nil, "Elite Hunter (Kiếm God's Chalice)", wType, wName)
		end
	end
	return stepCakeLand500Kills(wType, wName, false)
end

-- ============================================================================
-- 7. TỰ KÍCH HOẠT TỘC V4, HOP NÉ NGƯỜI CHƠI & ĐIỀU PHỐI TỔNG (SPECIAL.STEP)
-- ============================================================================
function Special.StepAuxFeatures()
	local now = os.clock()
	-- 1. Auto Active Race V4 khi đầy thanh năng lượng Awakening
	if Config.AutoRaceV4 ~= false and (now - (Special.LastRaceV4Try or 0)) >= 1.2 then
		local char = LocalPlayer.Character
		local bp = LocalPlayer:FindFirstChild("Backpack")
		local transformed = char and char:FindFirstChild("RaceTransformed")
		local energy = char and char:FindFirstChild("RaceEnergy")
		local awakeTool = (char and char:FindFirstChild("Awakening")) or (bp and bp:FindFirstChild("Awakening"))
		if char and awakeTool and (not transformed or (transformed:IsA("BoolValue") and not transformed.Value)) then
			local energyVal = (energy and energy:IsA("ValueBase")) and (tonumber(energy.Value) or 0) or nil
			if energyVal and energyVal > 1.5 then
				Special.RaceEnergyScale100 = true
			end
			local ready = (not energyVal)
				or (Special.RaceEnergyScale100 and energyVal >= 99)
				or (not Special.RaceEnergyScale100 and energyVal >= 0.99)
			if ready then
				Special.LastRaceV4Try = now
				pcall(function()
					local rf = awakeTool:FindFirstChildWhichIsA("RemoteFunction", true)
					if rf then
						rf:InvokeServer(true)
					end
				end)
			end
		end
	end

	-- 2. Hop Near: tự đổi server ít người nếu có người chơi khác lại gần trong bán kính cài đặt
	local hn = Config.HopNear
	local hnExt = Config["Hop Near"]
	local hnEnabled = (type(hn) == "table" and (hn.Enabled == true or hn.enabled == true))
		or (type(hnExt) == "table" and (hnExt.Enabled == true or hnExt.enabled == true))
	if hnEnabled and (now - Core.StartClock) > 15 then
		local maxDist = tonumber((type(hnExt) == "table" and (hnExt.Distance or hnExt.distance)) or (type(hn) == "table" and (hn.Distance or hn.distance))) or 500
		local _, myHrp = Move.GetCharParts()
		if myHrp then
			for _, p in ipairs(Players:GetPlayers()) do
				if p ~= LocalPlayer then
					local pChar = p.Character
					local pHrp = pChar and pChar:FindFirstChild("HumanoidRootPart")
					local pHum = pChar and pChar:FindFirstChildOfClass("Humanoid")
					if pHrp and pHum and pHum.Health > 0 and (pHrp.Position - myHrp.Position).Magnitude <= maxDist then
						if Hop.Run("Có người chơi ở gần: " .. p.Name, true) then
							break
						end
					end
				end
			end
		end
	end
end

function Special.Step(wType, wName)
	Special.SyncProgressFlags()

	if stepUnlockSea2(wType, wName) then return true end
	if stepTrevorGift() then return true end
	if stepBartilo(wType, wName) then return true end
	if stepUnlockSea3(wType, wName) then return true end
	if stepAutoFactory(wType, wName) then return true end
	if stepRaceV2(wType, wName) then return true end
	if stepRaceV3(wType, wName) then return true end
	if stepSea2EctoplasmPrep(wType, wName) then return true end
	if stepUseSummonItemsAndColors(wType, wName) then return true end
	if stepPullLeverMirage() then return true end
	if stepSaber(wType, wName) then return true end
	if stepYama(wType, wName) then return true end
	if stepTushita(wType, wName) then return true end
	if stepCDK(wType, wName) then return true end
	if stepSkullGuitar(wType, wName) then return true end
	if stepRGBHaki(wType, wName) then return true end
	if stepUnlockKeysAndBosses(wType, wName) then return true end
	if stepCakeAndChaliceGrind(wType, wName) then return true end

	-- Nếu đã Max Level và không có boss -> cân nhắc Server Hop nếu AutoHop bật
	if State.PlayerData.Level >= State.MaxLevel and Config.HopWhenIdle then
		Hop.Run("Đã Max Level - Chuyển server tìm Boss & Sự kiện")
	end

	return false
end

Kaitun.Special = Special
Kaitun.Hop = Hop

end

-- ============================================================================
-- MODULE: 08_engine_orchestrator.lua
-- ============================================================================
do
-- 08_engine_orchestrator.lua
-- Điều phối nhiệm vụ tổng hợp (Pha 3: LevelFarm + Tiến độ Võ Godhuman + Mua Đồ Shop + Trái Ác Quỷ + Auto Raid)

local Core = Kaitun.Core
local Config = Core.Config
local State = Kaitun.State
local Quests = Kaitun.Quests

local Engine = {}

function Engine.StepAux()
	if Kaitun.Fruits then
		Kaitun.Fruits.AutoStoreStep()
		if Config.AutoFarm then
			Kaitun.Fruits.AutoGachaStep()
		end
	end
	if Config.AutoFarm and Kaitun.Progress then
		Kaitun.Progress.MeleeBuyStep()
		Kaitun.Progress.ShopStep()
	end
	if Config.AutoFarm and Kaitun.Special and type(Kaitun.Special.StepAuxFeatures) == "function" then
		Kaitun.Special.StepAuxFeatures()
	end
end

function Engine.StepMain()
	local _, hrp, hum = Kaitun.Move.GetCharParts()
	if not hrp or not hum or hum.Health <= 0 then
		Kaitun.Move.CancelTween()
		Core.SetStatus("Đang chờ nhân vật hồi sinh...", nil, "Hồi sinh")
		return
	end

	local targetMelee = "Melee"
	local exactTool = nil
	if Kaitun.Progress and type(Kaitun.Progress.GetDesiredWeapon) == "function" then
		targetMelee, exactTool = Kaitun.Progress.GetDesiredWeapon()
	end

	-- Ưu tiên Pha 4 (Mở Sea, Tộc, Puzzle đặc biệt, Săn Boss) nếu đã có
	if Kaitun.Special and type(Kaitun.Special.Step) == "function" then
		if Kaitun.Special.Step(targetMelee, exactTool) then
			return
		end
	end

	-- Ưu tiên tác vụ Pha 3 (Raid, nhặt Trái rơi, nhiệm vụ mở Võ, farm nguyên liệu)
	if Kaitun.Progress and type(Kaitun.Progress.StepSpecialTask) == "function" then
		if Kaitun.Progress.StepSpecialTask() then
			return
		end
	end

	if State.PlayerData.Level < State.MaxLevel then
		Quests.StepLevelFarm(targetMelee, exactTool)
	else
		Core.SetStatus("Đã đạt Max Level " .. tostring(State.MaxLevel) .. "!", "Hoàn tất cày cấp • Chờ săn đồ / boss", "Max Level")
	end
end

Kaitun.Engine = Engine

end

-- ============================================================================
-- MODULE: 99_main.lua
-- ============================================================================
do
-- 99_main.lua
-- Điểm khởi chạy tổng thể kết nối các vòng lặp Core -> State -> UI -> Engine

local Core = Kaitun.Core
local Config = Core.Config
local State = Kaitun.State
local UI = Kaitun.UI

Core.SetStatus("Đang chạy Pha 1: Lõi + Inventory + Glass UI", "Kiểm tra Stats / Codes / Haki", "Đang đồng bộ")

local lastInvRefresh = 0
local lastHakiCheck = 0

-- Vòng lặp đồng bộ dữ liệu, tự cộng điểm Stats, nhập Codes & đồng bộ UI
Core.SpawnLoop(0.8, "StateAndUiSync", function()
	State.RefreshPlayerData()
	State.AutoStatsStep()

	local now = os.clock()
	if now - lastInvRefresh >= 3 then
		lastInvRefresh = now
		State.RefreshInventory()
		State.RefreshChecklist()
	end

	if Config.AutoFarm and now - lastHakiCheck >= 5 then
		lastHakiCheck = now
		State.BuyHakiStep()
		State.RedeemCodesStep()
	end

	if Kaitun.Engine and type(Kaitun.Engine.StepAux) == "function" and Config.AutoFarm then
		Kaitun.Engine.StepAux()
	end

	UI.Sync()
end)

-- Vòng lặp chính cho Engine Farm (sẽ kích hoạt đầy đủ từ Pha 2+)
Core.SpawnLoop(0.1, "MainEngineLoop", function()
	if not Config.AutoFarm then
		Core.SetStatus("Đã tạm dừng (bấm AUTO: TẮT để bật lại)", nil, "Tạm dừng")
		return
	end
	if Kaitun.Engine and type(Kaitun.Engine.StepMain) == "function" then
		Kaitun.Engine.StepMain()
	else
		Core.SetStatus(
			string.format("Lv.%d (Sea %d) • Lõi & Glass UI hoạt động ổn định", State.PlayerData.Level, State.PlayerData.Sea),
			"Tự cộng Stats & Codes đang bật • Chờ nạp Engine Pha 2",
			"Pha 1 Sẵn Sàng"
		)
	end
end)

Core.Log("INFO", "Main", "Khởi động Kaitun Blox Fruits thành công (Session: " .. Core.SessionId .. ")")

end

return Kaitun

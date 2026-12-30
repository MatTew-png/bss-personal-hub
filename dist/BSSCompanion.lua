--[[
	BSS Companion Hub v2.0 — Obsidian & Amber Sidebar Edition
	Personal companion designed to run cleanly alongside Atlas BSS (or standalone).
	- UI: Left Sidebar + 2-Column Content + Search + Live FPS/Ping + Floating Stats HUD
	- Hotkeys: F8 Toggle Main Window | F7 Toggle 3D Rendering
	- Features Atlas doesn't have:
		* Live Floating Stats HUD (State, Honey, Pollen%, Honey/hr, Session, Earned, Quests, Bees, SSA)
		* Dynamic Roadmap & Gear Goal HUD (Petal Wand/Belt, Diamond Mask, Coconut Canister, SSA 40/40)
		* Hive Utility: Auto-Level Bees (with Keep-Fruit-for-Crafting), Auto-Buy Treats, Auto-Buy Basic Eggs,
		  Safe Auto-Roll Gifted Basic Bee, Go to Hive, Convert Now, SSA Missing Gifted Checklist
		* Toys & Shop: Auto-Blender (PlaceOrder), Auto Collect Badges
		* HUD & Performance: Toggle Stats HUD, Hide Other Players' Bees, Disable 3D Rendering, FPS Cap Slider
		* Movement & Server: WalkSpeed, JumpPower, Infinite Jump, Field Teleport, Anti-AFK, Rejoin
]]

-- Strict Game Guard: ONLY run in Bee Swarm Simulator (1537690962 / Hive Hub 4079902982)
if not game:IsLoaded() then
	game.Loaded:Wait()
end
local BSS_PLACES = { [1537690962] = true, [4079902982] = true }
if not BSS_PLACES[game.PlaceId] then
	print("[BSS Companion] Blocked: not Bee Swarm Simulator (PlaceId=" .. tostring(game.PlaceId) .. ")")
	return
end

local CLEANUP_KEY = "__BSS_COMPANION_V2_STOP__"
local function killPrev()
	pcall(function()
		local genv = getgenv()
		if type(genv) == "table" and type(genv[CLEANUP_KEY]) == "function" then
			pcall(genv[CLEANUP_KEY])
			genv[CLEANUP_KEY] = nil
		end
	end)
	if type(_G[CLEANUP_KEY]) == "function" then
		pcall(_G[CLEANUP_KEY])
		_G[CLEANUP_KEY] = nil
	end
end
killPrev()

local Players = game:GetService("Players")
local ContextActionService = game:GetService("ContextActionService")
local LogService = game:GetService("LogService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local StatsService = game:GetService("Stats")
local TeleportService = game:GetService("TeleportService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local VirtualUser = game:GetService("VirtualUser")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local ClientStatCache = require(ReplicatedStorage:WaitForChild("ClientStatCache"))
local Events = require(ReplicatedStorage:WaitForChild("Events"))
local HoneycombFileTools = require(ReplicatedStorage:WaitForChild("HoneycombFileTools"))
local BeeStats = require(ReplicatedStorage:WaitForChild("BeeStats"))
local BeeMutationsMod = nil
pcall(function()
	BeeMutationsMod = require(ReplicatedStorage.BeeStats:WaitForChild("BeeMutations"))
end)
local BeeTypes = require(ReplicatedStorage:WaitForChild("BeeTypes"))
local StatTools = require(ReplicatedStorage:WaitForChild("StatTools"))
local BadgesMod = nil
pcall(function()
	BadgesMod = require(ReplicatedStorage:WaitForChild("Badges"))
end)
local ItemPackagesMod = nil
pcall(function()
	ItemPackagesMod = require(ReplicatedStorage:WaitForChild("ItemPackages"))
end)
local StickersMod = nil
pcall(function()
	StickersMod = require(ReplicatedStorage:WaitForChild("Stickers"))
end)
local QuestsMod = nil
pcall(function()
	QuestsMod = require(ReplicatedStorage:WaitForChild("Quests"))
end)

local running = true
local connections = {}
local threads = {}

-- Obsidian & Amber Palette (high-contrast, crisp typography)
local C = {
	Bg = Color3.fromRGB(15, 16, 20),
	Sidebar = Color3.fromRGB(20, 21, 26),
	Card = Color3.fromRGB(25, 26, 32),
	CardAlt = Color3.fromRGB(34, 36, 44),
	CardHover = Color3.fromRGB(42, 44, 54),
	Input = Color3.fromRGB(18, 19, 24),
	Amber = Color3.fromRGB(245, 180, 52),
	AmberDim = Color3.fromRGB(165, 114, 28),
	Green = Color3.fromRGB(46, 158, 92),
	GreenHi = Color3.fromRGB(102, 232, 154),
	Blue = Color3.fromRGB(58, 132, 220),
	Red = Color3.fromRGB(186, 58, 64),
	Text = Color3.fromRGB(238, 240, 246),
	Dim = Color3.fromRGB(172, 176, 188),
	Muted = Color3.fromRGB(122, 126, 138),
	Border = Color3.fromRGB(46, 48, 58),
}

local function pickFont(preferred, fallback)
	local ok, f = pcall(function() return Enum.Font[preferred] end)
	if ok and f then return f end
	return Enum.Font[fallback]
end

local F = {
	Regular = pickFont("BuilderSans", "Gotham"),
	Medium = pickFont("BuilderSansMedium", "GothamMedium"),
	Bold = pickFont("BuilderSansBold", "GothamBold"),
}

local function make(cls, props, parent)
	local obj = Instance.new(cls)
	for k, v in pairs(props) do
		obj[k] = v
	end
	if parent then
		obj.Parent = parent
	end
	return obj
end

local function stroke(parent, col, thick, trans)
	return make("UIStroke", {
		Color = col or C.Border,
		Thickness = thick or 1,
		Transparency = trans or 0.25,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, parent)
end

local function fmtNum(n)
	n = tonumber(n) or 0
	local a = math.abs(n)
	if a >= 1e12 then return string.format("%.2fT", n / 1e12)
	elseif a >= 1e9 then return string.format("%.2fB", n / 1e9)
	elseif a >= 1e6 then return string.format("%.2fM", n / 1e6)
	elseif a >= 1e3 then return string.format("%.1fK", n / 1e3)
	end
	return tostring(math.floor(n + 0.5))
end

local function fmtDuration(sec)
	sec = math.max(0, math.floor(tonumber(sec) or 0))
	local h = math.floor(sec / 3600)
	local m = math.floor((sec % 3600) / 60)
	local s = sec % 60
	if h > 0 then return string.format("%dh %02dm", h, m) end
	return string.format("%dm %02ds", m, s)
end

local function notify(title, text)
	pcall(function()
		StarterGui:SetCore("SendNotification", {
			Title = title,
			Text = text,
			Duration = 4,
		})
	end)
end

-- =========================================================
-- CONFIG STATE (Saved per UserId)
-- =========================================================
local CFG = {
	STATS_HUD = true,
	DISABLE_3D = false,
	BLACK_SCREEN = false,
	FPS_CAP = 60,
	HIDE_OTHER_BEES = false,
	ANTI_AFK = true,
	ANTI_STUCK = true,
	-- Hive
	FEED_FOOD = "Treat",
	FEED_TARGET_LV = 10,
	FEED_BATCH = 100,
	KEEP_CRAFT_FRUIT = 500,
	AUTO_BUY_TREATS = false,
	AUTO_BUY_BASIC_EGG = false,
	MAX_BASIC_EGG_PRICE = 10000000,
	MUTATE_USE_NEON = true,
	MUTATE_TARGET = "Any",
	-- Blender
	AUTO_BLENDER = false,
	BLENDER_RECIPE = "AUTO (Diamond Mask)",
	BLENDER_COUNT = 10,
	-- Badges & Smart Director (Atlas v1.3 compatible: Atlas owns farm mask/tool/quests; Companion fills combat/anomalies/catcher gaps)
	AUTO_BADGES = true,
	SMART_MASK = false,
	COMBAT_ATTACK_MASK = true,
	SMART_TOOL = false,
	PETAL_CATCHER = false,
	SMART_CATCHER = true,
	CATCH_LOBS = true,
	CHASE_BEESMAS_PLANTS = true,
	SMART_BOSS_DODGE = true,
	AUTO_STICKER_INBOX = true,
	AUTO_TURNIN_QUESTS = false,
	-- Movement
	SPEED_ON = false,
	WALK_SPEED = 40,
	JUMP_ON = false,
	JUMP_POWER = 75,
	INF_JUMP = false,
	FREE_CAM = false,
	-- Discord Webhook Report (Atlas v1.3 companion)
	WEBHOOK_ENABLED = false,
	WEBHOOK_URL = "",
	WEBHOOK_INTERVAL = 10,
	WEBHOOK_PING_ID = "",
}

local CFG_FILE = "bss_companion_v2_" .. tostring(LocalPlayer.UserId) .. ".json"
local function saveCfg()
	pcall(function()
		if type(writefile) == "function" then
			writefile(CFG_FILE, game:GetService("HttpService"):JSONEncode(CFG))
		end
	end)
end
pcall(function()
	if type(readfile) == "function" and (type(isfile) ~= "function" or isfile(CFG_FILE)) then
		local raw = readfile(CFG_FILE)
		if type(raw) == "string" and #raw > 2 then
			local dec = game:GetService("HttpService"):JSONDecode(raw)
			if type(dec) == "table" then
				for k, v in pairs(dec) do
					if CFG[k] ~= nil then CFG[k] = v end
				end
			end
		end
	end
end)
CFG.DISABLE_3D = false -- always start visible on boot
CFG.BLACK_SCREEN = false -- always start visible on boot
CFG.FREE_CAM = false -- always start normal camera on boot

-- =========================================================
-- DATA HELPERS
-- =========================================================
local function getStats()
	local ok, s = pcall(function() return ClientStatCache:Get() end)
	return (ok and type(s) == "table") and s or nil
end

local function getCoreVal(name)
	local cs = LocalPlayer:FindFirstChild("CoreStats")
	local v = cs and cs:FindFirstChild(name)
	return (v and v:IsA("ValueBase")) and (tonumber(v.Value) or 0) or 0
end

local function getEggCount(stats, key)
	if not stats or type(stats.Eggs) ~= "table" then return 0 end
	return tonumber(stats.Eggs[key]) or 0
end

local function hasAccessory(stats, accName)
	if not stats then return false end
	if stats.EquippedCollector == accName then return true end
	if type(stats.Accessories) == "table" then
		for _, a in ipairs(stats.Accessories) do if a == accName then return true end end
	end
	if type(stats.Collectors) == "table" then
		for _, c in ipairs(stats.Collectors) do if c == accName then return true end end
	end
	return false
end

local function getModifierCombo(stats, modGroup, srcName)
	if not stats or type(stats.Modifiers) ~= "table" then return 0 end
	local grp = stats.Modifiers[modGroup]
	if type(grp) ~= "table" or type(grp._) ~= "table" or type(grp._.Mods) ~= "table" then return 0 end
	for _, m in ipairs(grp._.Mods) do
		if type(m) == "table" and m.Src == srcName then return tonumber(m.Combo) or 0 end
	end
	return 0
end

local function getCurrentField()
	local char = LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then return "Spawning..." end
	local fz = workspace:FindFirstChild("FlowerZones")
	if not fz then return "At Hive" end
	local pos = hrp.Position
	for _, zone in ipairs(fz:GetChildren()) do
		if zone:IsA("BasePart") then
			local rel = zone.CFrame:PointToObjectSpace(pos)
			if math.abs(rel.X) <= zone.Size.X * 0.5 + 2
				and math.abs(rel.Z) <= zone.Size.Z * 0.5 + 2
				and rel.Y >= -6 and rel.Y <= 40 then
				return zone.Name
			end
		end
	end
	return "At Hive / Moving"
end

local function getMyHivePlatform()
	local hcs = workspace:FindFirstChild("Honeycombs")
	if not hcs then return nil end
	for _, hc in ipairs(hcs:GetChildren()) do
		local owner = hc:FindFirstChild("Owner")
		if owner and owner.Value == LocalPlayer then
			return hc:FindFirstChild("Platform") or hc:FindFirstChild("SpawnPos")
		end
	end
	return nil
end

local function getHiveCells(stats)
	local cells = {}
	if not stats or type(stats.Honeycomb) ~= "table" then return cells end
	for kx, colTbl in pairs(stats.Honeycomb) do
		local bx = tonumber(string.match(tostring(kx), "^x(%d+)$"))
		if bx and type(colTbl) == "table" then
			for ky, cell in pairs(colTbl) do
				local by = tonumber(string.match(tostring(ky), "^y(%d+)$"))
				if by and type(cell) == "table" and type(cell.Type) == "string" then
					local okG, isG = pcall(function() return BeeStats.HasTrait(cell, "Gifted") == true end)
					table.insert(cells, {
						x = bx, y = by, type = cell.Type,
						lvl = tonumber(cell.Lvl) or 1,
						bond = tonumber(cell.Bond) or 0,
						gifted = (okG and isG) or false,
					})
				end
			end
		end
	end
	table.sort(cells, function(a, b)
		if a.y ~= b.y then return a.y < b.y end
		return a.x < b.x
	end)
	return cells
end

local function getGiftedSSAInfo(stats)
	local discMap, discCount = {}, 0
	pcall(function()
		discMap = StatTools.GetDiscoveredGiftedTypesMap(stats) or {}
		discCount = StatTools.GetDiscoveredGiftedTypesCount(stats) or 0
	end)
	local missing = { Common = {}, Rare = {}, Epic = {}, Legendary = {}, Event = {}, Mythic = {} }
	pcall(function()
		local allT = BeeTypes.Types or BeeTypes
		for name, def in pairs(allT) do
			if type(def) == "table" and type(def.Rarity) == "string" and missing[def.Rarity] then
				local bn = def.Name or tostring(name)
				if not discMap[bn] then table.insert(missing[def.Rarity], bn) end
			end
		end
		for _, arr in pairs(missing) do table.sort(arr) end
	end)
	return discCount, missing
end

-- =========================================================
-- SESSION & RUNTIME STATE
-- =========================================================
local sessionStartTime = os.clock()
local sessionStartHoney = getCoreVal("Honey")
local hiveJobActive = false
local rollSlotIndex = 1
local rollCandidates = {}
local hiveStatusMsg = "Ready"
local blenderStatusMsg = "Idle (enable Auto-Blender)"
local lastFpsVal = 60
local fpsFrames = 0
local fpsT0 = os.clock()

local FOOD_LIST = { "Treat", "SunflowerSeed", "Strawberry", "Pineapple", "Blueberry", "Bitterberry", "GingerbreadBear" }
local RECIPE_LIST = { "AUTO (Diamond Mask)", "Oil", "BlueExtract", "Glitter", "RedExtract", "Enzymes", "Glue", "TropicalDrink", "MoonCharm", "Gumdrops", "StarJelly", "SoftWax", "HardWax" }
local FIELD_LIST = {
	"Pine Tree Forest", "Sunflower Field", "Dandelion Field", "Mushroom Field", "Blue Flower Field",
	"Clover Field", "Strawberry Field", "Spider Field", "Bamboo Field", "Pineapple Patch",
	"Stump Field", "Cactus Field", "Pumpkin Patch", "Rose Field", "Mountain Top Field",
	"Coconut Field", "Pepper Patch",
}
local selectedFieldIdx = 1

-- =========================================================
-- UI ROOT + FLOATING STATS HUD + MAIN SIDEBAR WINDOW
-- =========================================================
local oldGui = PlayerGui:FindFirstChild("BSSCompanionV2Gui")
if oldGui then oldGui:Destroy() end

local gui = make("ScreenGui", {
	Name = "BSSCompanionV2Gui",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 145,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, PlayerGui)

-- 0) Fullscreen Black Screen AFK Overlay (Ultra-low power GPU mode with center live telemetry)
local blackScreenFrame = make("Frame", {
	Name = "BlackScreenAFK",
	Position = UDim2.fromOffset(0, 0),
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.fromRGB(5, 6, 8),
	BorderSizePixel = 0,
	Visible = false,
	Active = true,
	ZIndex = 900,
}, gui)
local bsCenter = make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(480, 230),
	BackgroundColor3 = Color3.fromRGB(12, 14, 18),
	BorderSizePixel = 0,
	ZIndex = 901,
}, blackScreenFrame)
make("UICorner", { CornerRadius = UDim.new(0, 14) }, bsCenter)
stroke(bsCenter, C.Amber, 1.2, 0.55)
make("TextLabel", {
	Position = UDim2.fromOffset(0, 18),
	Size = UDim2.new(1, 0, 0, 20),
	BackgroundTransparency = 1,
	Font = F.Bold,
	Text = LocalPlayer.Name .. "  ·  AFK BLACK SCREEN MODE",
	TextSize = 13,
	TextColor3 = C.Amber,
	ZIndex = 902,
}, bsCenter)
local bsHoneyLbl = make("TextLabel", {
	Position = UDim2.fromOffset(0, 44),
	Size = UDim2.new(1, 0, 0, 40),
	BackgroundTransparency = 1,
	Font = F.Bold,
	Text = "0",
	TextSize = 32,
	TextColor3 = C.Text,
	ZIndex = 902,
}, bsCenter)
local bsRateLbl = make("TextLabel", {
	Position = UDim2.fromOffset(0, 86),
	Size = UDim2.new(1, 0, 0, 24),
	BackgroundTransparency = 1,
	Font = F.Med,
	Text = "+0/hr  ·  Pollen 0%",
	TextSize = 16,
	TextColor3 = C.GreenHi,
	ZIndex = 902,
}, bsCenter)
local bsInfoLbl = make("TextLabel", {
	Position = UDim2.fromOffset(20, 116),
	Size = UDim2.new(1, -40, 0, 22),
	BackgroundTransparency = 1,
	Font = F.Reg,
	Text = "Field: --",
	TextSize = 13,
	TextColor3 = C.Dim,
	TextTruncate = Enum.TextTruncate.AtEnd,
	ZIndex = 902,
}, bsCenter)
local bsGoalLbl = make("TextLabel", {
	Position = UDim2.fromOffset(20, 140),
	Size = UDim2.new(1, -40, 0, 22),
	BackgroundTransparency = 1,
	Font = F.Med,
	Text = "Goal: --",
	TextSize = 13,
	TextColor3 = C.Amber,
	TextTruncate = Enum.TextTruncate.AtEnd,
	ZIndex = 902,
}, bsCenter)
local bsExitBtn = make("TextButton", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 174),
	Size = UDim2.fromOffset(220, 34),
	BackgroundColor3 = C.CardAlt,
	BorderSizePixel = 0,
	Font = F.Bold,
	Text = "Exit Black Screen (F7)",
	TextSize = 13,
	TextColor3 = C.Text,
	AutoButtonColor = true,
	ZIndex = 902,
}, bsCenter)
make("UICorner", { CornerRadius = UDim.new(0, 8) }, bsExitBtn)
stroke(bsExitBtn, C.Border, 1, 0.2)

-- 1) Floating Stats HUD (Left-side monitor card)
local statsHud = make("Frame", {
	Name = "StatsHudCard",
	Position = UDim2.new(0, 14, 0.5, -185),
	Size = UDim2.fromOffset(260, 382),
	BackgroundColor3 = C.Bg,
	BackgroundTransparency = 0.05,
	BorderSizePixel = 0,
	Active = true,
	Visible = CFG.STATS_HUD,
	ZIndex = 15,
}, gui)
make("UICorner", { CornerRadius = UDim.new(0, 10) }, statsHud)
stroke(statsHud, C.Amber, 1.3, 0.3)

local hudHeader = make("Frame", {
	Size = UDim2.new(1, 0, 0, 32),
	BackgroundColor3 = C.Sidebar,
	BorderSizePixel = 0,
	Active = true,
	ZIndex = 16,
}, statsHud)
make("UICorner", { CornerRadius = UDim.new(0, 10) }, hudHeader)
make("TextLabel", {
	Position = UDim2.fromOffset(12, 0),
	Size = UDim2.new(1, -24, 1, 0),
	BackgroundTransparency = 1,
	Font = F.Bold,
	Text = LocalPlayer.Name .. "  ·  LIVE HUD",
	TextSize = 13,
	TextColor3 = C.Amber,
	TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 17,
}, hudHeader)

local hudBody = make("Frame", {
	Position = UDim2.fromOffset(12, 38),
	Size = UDim2.new(1, -24, 1, -48),
	BackgroundTransparency = 1,
	ZIndex = 16,
}, statsHud)
make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4) }, hudBody)

local function makeHudRow(order, labelTxt)
	local row = make("Frame", {
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, 20),
		BackgroundTransparency = 1,
		ZIndex = 16,
	}, hudBody)
	make("TextLabel", {
		Size = UDim2.new(0.44, 0, 1, 0),
		BackgroundTransparency = 1,
		Font = F.Medium,
		Text = labelTxt,
		TextSize = 12,
		TextColor3 = C.Dim,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 17,
	}, row)
	local val = make("TextLabel", {
		Position = UDim2.fromScale(0.44, 0),
		Size = UDim2.new(0.56, 0, 1, 0),
		BackgroundTransparency = 1,
		Font = F.Bold,
		Text = "-",
		TextSize = 12,
		TextColor3 = C.Text,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 17,
	}, row)
	return val
end

local hudAtlasStatusVal = make("TextLabel", {
	LayoutOrder = 0,
	Size = UDim2.new(1, 0, 0, 44),
	BackgroundColor3 = C.CardAlt,
	BorderSizePixel = 0,
	TextWrapped = true,
	Font = F.Bold,
	Text = "Quest: Scanning...",
	TextSize = 11,
	LineHeight = 1.18,
	TextColor3 = C.Amber,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Center,
	ZIndex = 17,
}, hudBody)
make("UICorner", { CornerRadius = UDim.new(0, 6) }, hudAtlasStatusVal)
make("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4) }, hudAtlasStatusVal)

local hudStateVal = makeHudRow(1, "Field")
local hudHoneyVal = makeHudRow(2, "Honey")
local hudPollenVal = makeHudRow(3, "Pollen")
local hudRateVal = makeHudRow(4, "Honey / hr")
local hudEarnedVal = makeHudRow(5, "Earned")
local hudSessionVal = makeHudRow(6, "Session")
local hudQuestsVal = makeHudRow(7, "Quests")
local hudBeesVal = makeHudRow(8, "Bee Levels")
local hudSsaVal = makeHudRow(9, "SSA Gifted")
local hudPolarVal = makeHudRow(10, "Polar / Sci")
local hudNextVal = make("TextLabel", {
	LayoutOrder = 11,
	Size = UDim2.new(1, 0, 0, 38),
	BackgroundColor3 = C.Card,
	BorderSizePixel = 0,
	TextWrapped = true,
	Font = F.Medium,
	Text = "Loading next goal...",
	TextSize = 11,
	LineHeight = 1.15,
	TextColor3 = C.GreenHi,
	ZIndex = 17,
}, hudBody)
make("UICorner", { CornerRadius = UDim.new(0, 7) }, hudNextVal)
make("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4) }, hudNextVal)

-- 2) Mini Pill (when main window is minimized)
local miniPill = make("TextButton", {
	Name = "MiniHudPill",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 10),
	Size = UDim2.fromOffset(280, 32),
	BackgroundColor3 = C.Bg,
	BackgroundTransparency = 0.06,
	BorderSizePixel = 0,
	AutoButtonColor = false,
	Font = F.Bold,
	Text = "BSS Companion v2.0  ·  Open (F8)",
	TextSize = 13,
	TextColor3 = C.Amber,
	Visible = false,
	ZIndex = 20,
}, gui)
make("UICorner", { CornerRadius = UDim.new(1, 0) }, miniPill)
stroke(miniPill, C.Amber, 1.3, 0.25)

-- 3) Main Window (720x500 Obsidian + Left Sidebar + 2 Columns)
local panel = make("Frame", {
	Name = "MainWindow",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 50, 0.5, 0),
	Size = UDim2.fromOffset(720, 500),
	BackgroundColor3 = C.Bg,
	BorderSizePixel = 0,
	Visible = true,
	ZIndex = 2,
}, gui)
make("UICorner", { CornerRadius = UDim.new(0, 12) }, panel)
stroke(panel, C.Border, 1.5, 0.1)
local panelScale = make("UIScale", { Scale = 1 }, panel)

-- Left Sidebar
local sidebar = make("Frame", {
	Name = "Sidebar",
	Size = UDim2.new(0, 168, 1, 0),
	BackgroundColor3 = C.Sidebar,
	BorderSizePixel = 0,
	ZIndex = 3,
}, panel)
make("UICorner", { CornerRadius = UDim.new(0, 12) }, sidebar)

local sideBrand = make("Frame", {
	Size = UDim2.new(1, 0, 0, 52),
	BackgroundTransparency = 1,
	Active = true,
	ZIndex = 4,
}, sidebar)
make("TextLabel", {
	Position = UDim2.fromOffset(14, 8),
	Size = UDim2.new(1, -20, 0, 20),
	BackgroundTransparency = 1,
	Font = F.Bold,
	Text = "BEE SWARM",
	TextSize = 15,
	TextColor3 = C.Amber,
	TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 5,
}, sideBrand)
make("TextLabel", {
	Position = UDim2.fromOffset(14, 28),
	Size = UDim2.new(1, -20, 0, 16),
	BackgroundTransparency = 1,
	Font = F.Medium,
	Text = "Companion Hub v2.0",
	TextSize = 12,
	TextColor3 = C.Muted,
	TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 5,
}, sideBrand)

local navList = make("Frame", {
	Position = UDim2.fromOffset(10, 58),
	Size = UDim2.new(1, -20, 1, -124),
	BackgroundTransparency = 1,
	ZIndex = 4,
}, sidebar)
make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 5) }, navList)

-- Sidebar Footer (Live FPS + Ping)
local perfFooter = make("Frame", {
	Position = UDim2.new(0, 10, 1, -60),
	Size = UDim2.new(1, -20, 0, 50),
	BackgroundColor3 = C.Card,
	BorderSizePixel = 0,
	ZIndex = 4,
}, sidebar)
make("UICorner", { CornerRadius = UDim.new(0, 8) }, perfFooter)
stroke(perfFooter, C.Border, 1, 0.3)
local fpsPingLbl = make("TextLabel", {
	Position = UDim2.fromOffset(10, 6),
	Size = UDim2.new(1, -20, 0, 18),
	BackgroundTransparency = 1,
	Font = F.Bold,
	Text = "60 fps · 40 ms",
	TextSize = 12,
	TextColor3 = C.Amber,
	TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 5,
}, perfFooter)
make("TextLabel", {
	Position = UDim2.fromOffset(10, 25),
	Size = UDim2.new(1, -20, 0, 18),
	BackgroundTransparency = 1,
	Font = F.Medium,
	Text = LocalPlayer.Name,
	TextSize = 12,
	TextColor3 = C.Dim,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextTruncate = Enum.TextTruncate.AtEnd,
	ZIndex = 5,
}, perfFooter)

-- Right Topbar (Draggable + Tab Title + Search + Min/Close)
local topbar = make("Frame", {
	Position = UDim2.fromOffset(168, 0),
	Size = UDim2.new(1, -168, 0, 50),
	BackgroundTransparency = 1,
	Active = true,
	ZIndex = 3,
}, panel)
local pageTitleLbl = make("TextLabel", {
	Position = UDim2.fromOffset(16, 0),
	Size = UDim2.fromOffset(200, 50),
	BackgroundTransparency = 1,
	Font = F.Bold,
	Text = "Roadmap",
	TextSize = 17,
	TextColor3 = C.Text,
	TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 4,
}, topbar)

local searchBox = make("TextBox", {
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -84, 0.5, 0),
	Size = UDim2.fromOffset(185, 30),
	BackgroundColor3 = C.Card,
	BorderSizePixel = 0,
	Font = F.Regular,
	PlaceholderText = "Search features...",
	PlaceholderColor3 = C.Muted,
	Text = "",
	TextSize = 13,
	TextColor3 = C.Text,
	TextXAlignment = Enum.TextXAlignment.Left,
	ClearTextOnFocus = false,
	ZIndex = 4,
}, topbar)
make("UICorner", { CornerRadius = UDim.new(0, 7) }, searchBox)
stroke(searchBox, C.Border, 1, 0.2)
make("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, searchBox)

local minBtn = make("TextButton", {
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -46, 0.5, 0),
	Size = UDim2.fromOffset(28, 28),
	BackgroundColor3 = C.CardAlt,
	BorderSizePixel = 0,
	AutoButtonColor = false,
	Font = F.Bold,
	Text = "-",
	TextSize = 16,
	TextColor3 = C.Amber,
	ZIndex = 4,
}, topbar)
make("UICorner", { CornerRadius = UDim.new(0, 6) }, minBtn)

local closeBtn = make("TextButton", {
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -12, 0.5, 0),
	Size = UDim2.fromOffset(28, 28),
	BackgroundColor3 = C.Red,
	BorderSizePixel = 0,
	AutoButtonColor = false,
	Font = F.Bold,
	Text = "X",
	TextSize = 13,
	TextColor3 = C.Text,
	ZIndex = 4,
}, topbar)
make("UICorner", { CornerRadius = UDim.new(0, 6) }, closeBtn)

make("Frame", {
	Position = UDim2.fromOffset(168, 50),
	Size = UDim2.new(1, -168, 0, 1),
	BackgroundColor3 = C.Border,
	BorderSizePixel = 0,
	ZIndex = 3,
}, panel)

local contentRoot = make("Frame", {
	Position = UDim2.fromOffset(168, 52),
	Size = UDim2.new(1, -168, 1, -52),
	BackgroundTransparency = 1,
	ZIndex = 3,
}, panel)

-- =========================================================
-- REUSABLE UI BUILDERS (2-Column Cards, Switches, Steppers)
-- =========================================================
local tabs = {}
local allCards = {} -- for search filtering

local function addSidebarTab(id, order, label)
	local btn = make("TextButton", {
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, 34),
		BackgroundColor3 = C.Sidebar,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Font = F.Medium,
		Text = "   " .. label,
		TextSize = 13,
		TextColor3 = C.Dim,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 5,
	}, navList)
	make("UICorner", { CornerRadius = UDim.new(0, 7) }, btn)
	local bar = make("Frame", {
		Size = UDim2.new(0, 3, 0.6, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		BackgroundColor3 = C.Amber,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 6,
	}, btn)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, bar)

	local page = make("ScrollingFrame", {
		Name = "Page_" .. id,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = C.Amber,
		Visible = false,
		ZIndex = 3,
	}, contentRoot)
	make("UIPadding", { PaddingTop = UDim.new(0, 12), PaddingBottom = UDim.new(0, 14), PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14) }, page)

	local colL = make("Frame", {
		Size = UDim2.new(0.5, -6, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		ZIndex = 3,
	}, page)
	make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 10) }, colL)

	local colR = make("Frame", {
		Position = UDim2.new(0.5, 6, 0, 0),
		Size = UDim2.new(0.5, -6, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		ZIndex = 3,
	}, page)
	make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 10) }, colR)

	tabs[id] = { btn = btn, bar = bar, page = page, label = label, colL = colL, colR = colR }
	return colL, colR
end

local function makeCard(parent, order, title)
	local card = make("Frame", {
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = C.Card,
		BorderSizePixel = 0,
		ZIndex = 4,
	}, parent)
	make("UICorner", { CornerRadius = UDim.new(0, 9) }, card)
	stroke(card, C.Border, 1, 0.25)
	make("UIPadding", { PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10), PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }, card)
	make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 7) }, card)
	if title then
		make("TextLabel", {
			LayoutOrder = 0,
			Size = UDim2.new(1, 0, 0, 18),
			BackgroundTransparency = 1,
			Font = F.Bold,
			Text = title,
			TextSize = 13,
			TextColor3 = C.Amber,
			TextXAlignment = Enum.TextXAlignment.Left,
			ZIndex = 5,
		}, card)
	end
	table.insert(allCards, { frame = card, key = string.lower(title or "") })
	return card
end

local function makeLabel(parent, order, txt, col, sz)
	return make("TextLabel", {
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		TextWrapped = true,
		Font = F.Regular,
		Text = txt or "",
		TextSize = sz or 12,
		LineHeight = 1.25,
		TextColor3 = col or C.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 5,
	}, parent)
end

local function makeSwitch(parent, order, labelTxt, getVal, setVal, onToggle)
	local row = make("Frame", {
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, 28),
		BackgroundTransparency = 1,
		ZIndex = 5,
	}, parent)
	make("TextLabel", {
		Size = UDim2.new(1, -48, 1, 0),
		BackgroundTransparency = 1,
		Font = F.Medium,
		Text = labelTxt,
		TextSize = 13,
		TextColor3 = C.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 5,
	}, row)
	local pill = make("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(40, 22),
		BackgroundColor3 = C.CardAlt,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		ZIndex = 5,
	}, row)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, pill)
	local knob = make("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 3, 0.5, 0),
		Size = UDim2.fromOffset(16, 16),
		BackgroundColor3 = C.Text,
		BorderSizePixel = 0,
		ZIndex = 6,
	}, pill)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, knob)

	local function paint()
		local on = getVal() == true
		pill.BackgroundColor3 = on and C.Amber or C.CardAlt
		knob.Position = on and UDim2.new(1, -19, 0.5, 0) or UDim2.new(0, 3, 0.5, 0)
	end
	paint()
	table.insert(connections, pill.Activated:Connect(function()
		setVal(not (getVal() == true))
		paint()
		saveCfg()
		if onToggle then onToggle(getVal()) end
	end))
	return paint
end

local function makeStepper(parent, order, labelTxt, unit, minV, maxV, step, getVal, setVal, onChg)
	local row = make("Frame", {
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, 28),
		BackgroundTransparency = 1,
		ZIndex = 5,
	}, parent)
	make("TextLabel", {
		Size = UDim2.new(1, -112, 1, 0),
		BackgroundTransparency = 1,
		Font = F.Medium,
		Text = labelTxt,
		TextSize = 12,
		TextColor3 = C.Dim,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 5,
	}, row)
	local minus = make("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -82, 0.5, 0),
		Size = UDim2.fromOffset(24, 24),
		BackgroundColor3 = C.CardAlt,
		BorderSizePixel = 0,
		Font = F.Bold,
		Text = "-",
		TextSize = 15,
		TextColor3 = C.Amber,
		ZIndex = 5,
	}, row)
	make("UICorner", { CornerRadius = UDim.new(0, 6) }, minus)
	local valLbl = make("TextLabel", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -26, 0.5, 0),
		Size = UDim2.fromOffset(54, 24),
		BackgroundTransparency = 1,
		Font = F.Bold,
		Text = tostring(getVal()) .. unit,
		TextSize = 12,
		TextColor3 = C.Amber,
		ZIndex = 5,
	}, row)
	local plus = make("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(24, 24),
		BackgroundColor3 = C.CardAlt,
		BorderSizePixel = 0,
		Font = F.Bold,
		Text = "+",
		TextSize = 15,
		TextColor3 = C.Amber,
		ZIndex = 5,
	}, row)
	make("UICorner", { CornerRadius = UDim.new(0, 6) }, plus)
	local function adj(d)
		local nv = math.clamp(getVal() + d, minV, maxV)
		setVal(nv)
		valLbl.Text = tostring(nv) .. unit
		saveCfg()
		if onChg then onChg(nv) end
	end
	table.insert(connections, minus.Activated:Connect(function() adj(-step) end))
	table.insert(connections, plus.Activated:Connect(function() adj(step) end))
	return valLbl
end

local function makeActionBtn(parent, order, txt, bgCol, onClick)
	local btn = make("TextButton", {
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, 30),
		BackgroundColor3 = bgCol or C.CardAlt,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Font = F.Bold,
		Text = txt,
		TextSize = 13,
		TextColor3 = C.Text,
		ZIndex = 5,
	}, parent)
	make("UICorner", { CornerRadius = UDim.new(0, 7) }, btn)
	table.insert(connections, btn.Activated:Connect(onClick))
	return btn
end

-- =========================================================
-- BUILD ALL 6 SIDEBAR TABS
-- =========================================================
local roadL, roadR = addSidebarTab("roadmap", 1, "Roadmap")
local hiveL, hiveR = addSidebarTab("hive", 2, "Hive")
local shopL, shopR = addSidebarTab("shop", 3, "Toys & Shop")
local hudL, hudR = addSidebarTab("hud", 4, "HUD & Perf")
local moveL, moveR = addSidebarTab("move", 5, "Movement")
local atlasL, atlasR = addSidebarTab("atlas", 6, "Atlas Guide")

-- ---------- TAB 1: ROADMAP & LIVE GOALS ----------
local nextStepCard = makeCard(roadL, 1, "Recommended Next Step")
local nextStepLbl = makeLabel(nextStepCard, 1, "Analyzing profile...", C.GreenHi, 13)

local gearMatCard = makeCard(roadL, 2, "Gear & Materials")
local gearMatLbl = makeLabel(gearMatCard, 1, "Loading...", C.Dim, 12)
local dumpReportBtn = makeActionBtn(gearMatCard, 2, "Dump Profile & Quests (Save + Copy)", C.Blue, function() end)

local goalDefs = {
	{
		id = "petal_wand", col = "L", order = 3, title = "1. Petal Wand (Fast)",
		ownedCheck = function(s) return hasAccessory(s, "Petal Wand") end,
		reqs = {
			{ kind = "honey", need = 1.5e9, label = "Honey" },
			{ kind = "egg", key = "StarJelly", need = 10, label = "Star Jelly" },
			{ kind = "egg", key = "Glitter", need = 25, label = "Glitter" },
			{ kind = "egg", key = "Enzymes", need = 75, label = "Enzymes" },
		},
	},
	{
		id = "petal_belt", col = "L", order = 4, title = "2. Petal Belt (Long-Term)",
		ownedCheck = function(s) return hasAccessory(s, "Petal Belt") end,
		reqs = {
			{ kind = "honey", need = 15e9, label = "Honey" },
			{ kind = "egg", key = "Glitter", need = 25, label = "Glitter" },
			{ kind = "egg", key = "Glue", need = 50, label = "Glue" },
			{ kind = "egg", key = "StarJelly", need = 100, label = "Star Jelly" },
		},
	},
	{
		id = "diamond_mask", col = "R", order = 1, title = "3. Diamond Mask (Pine Tree)",
		ownedCheck = function(s) return hasAccessory(s, "Diamond Mask") end,
		reqs = {
			{ kind = "honey", need = 5e9, label = "Honey" },
			{ kind = "egg", key = "Diamond", need = 5, label = "Diamond Egg" },
			{ kind = "egg", key = "BlueExtract", need = 250, label = "Blue Extract" },
			{ kind = "egg", key = "Oil", need = 150, label = "Oil" },
			{ kind = "egg", key = "Glitter", need = 100, label = "Glitter" },
		},
	},
	{
		id = "coco_canister", col = "R", order = 2, title = "4. Coconut Canister (25B)",
		ownedCheck = function(s) return hasAccessory(s, "Coconut Canister") end,
		reqs = {
			{ kind = "honey", need = 25e9, label = "Honey" },
			{ kind = "egg", key = "TropicalDrink", need = 150, label = "Tropical Drink" },
			{ kind = "egg", key = "Coconut", need = 250, label = "Coconut" },
			{ kind = "egg", key = "RedExtract", need = 150, label = "Red Extract" },
			{ kind = "egg", key = "BlueExtract", need = 150, label = "Blue Extract" },
		},
	},
	{
		id = "ssa", col = "R", order = 3, title = "5. Supreme Star Amulet (SSA)",
		ownedCheck = function(s)
			local c = 0
			pcall(function() c = StatTools.GetDiscoveredGiftedTypesCount(s) or 0 end)
			return c >= 40
		end,
		reqs = {
			{ kind = "ssa", need = 40, label = "Unique Gifted Types" },
			{ kind = "honey", need = 10e9, label = "Honey (SSA Roll)" },
		},
	},
}
local goalLabels = {}
for _, g in ipairs(goalDefs) do
	local card = makeCard(g.col == "L" and roadL or roadR, g.order, g.title)
	goalLabels[g.id] = makeLabel(card, 1, "Loading...", C.Dim, 12)
end

-- ---------- TAB 2: HIVE UTILITY ----------
local hiveSummaryCard = makeCard(hiveL, 1, "Hive Summary & Status")
local hiveSummaryLbl = makeLabel(hiveSummaryCard, 1, "Loading...", C.Text, 12)
local hiveStatusLbl = makeLabel(hiveSummaryCard, 2, "Status: Ready", C.Amber, 12)

local feedCard = makeCard(hiveL, 2, "Auto Level Bees")
local feedFoodIdx = 1
for i, f in ipairs(FOOD_LIST) do if f == CFG.FEED_FOOD then feedFoodIdx = i end end
local feedFoodBtn = makeActionBtn(feedCard, 1, "Food: " .. CFG.FEED_FOOD, C.CardAlt, function() end)
makeStepper(feedCard, 2, "Stop at level", "", 2, 20, 1, function() return CFG.FEED_TARGET_LV end, function(v) CFG.FEED_TARGET_LV = v end)
makeStepper(feedCard, 3, "Max per feed", "", 10, 1000, 50, function() return CFG.FEED_BATCH end, function(v) CFG.FEED_BATCH = v end)
makeStepper(feedCard, 4, "Keep fruit for crafting", "", 0, 5000, 250, function() return CFG.KEEP_CRAFT_FRUIT end, function(v) CFG.KEEP_CRAFT_FRUIT = v end)
local feedStartBtn = makeActionBtn(feedCard, 5, "Start Auto Level", C.Green, function() end)

local buyCard = makeCard(hiveL, 3, "Auto Buy Treats & Basic Eggs")
makeSwitch(buyCard, 1, "Auto buy treats (100/cycle)", function() return CFG.AUTO_BUY_TREATS end, function(v) CFG.AUTO_BUY_TREATS = v end)
makeSwitch(buyCard, 2, "Auto buy basic eggs", function() return CFG.AUTO_BUY_BASIC_EGG end, function(v) CFG.AUTO_BUY_BASIC_EGG = v end)
makeStepper(buyCard, 3, "Max egg price (M)", "M", 1, 50, 1,
	function() return math.floor(CFG.MAX_BASIC_EGG_PRICE / 1e6 + 0.5) end,
	function(v) CFG.MAX_BASIC_EGG_PRICE = v * 1e6 end
)

local rollCard = makeCard(hiveR, 1, "Safe Gifted Basic Bee Roller")
local rollSlotLbl = makeLabel(rollCard, 1, "Target slot: scanning...", C.Dim, 12)
local rollNextBtn = makeActionBtn(rollCard, 2, "Next Ungifted Slot", C.CardAlt, function() end)
local rollStartBtn = makeActionBtn(rollCard, 3, "Start Gifted Basic Roller", C.Blue, function() end)
makeLabel(rollCard, 4, "Alternates Basic Egg and Royal Jelly. Stops immediately on any Gifted bee (never overwrites existing Gifted).", C.Muted, 11)

local mutateCard = makeCard(hiveR, 2, "Auto Mutate Bees (Neon + Bitterberry)")
local MUTATE_TARGETS = { "Any", "Ability Rate", "Energy", "Gather Amount", "Attack", "Convert Rate", "Critical Chance", "Movespeed" }
local mutateTargetIdx = 1
for i, mt in ipairs(MUTATE_TARGETS) do if mt == CFG.MUTATE_TARGET then mutateTargetIdx = i end end
local mutateSlotLbl = makeLabel(mutateCard, 1, "Target bee: Auto (Next Unmutated Bee)", C.Dim, 12)
local mutateSlotBtn = makeActionBtn(mutateCard, 2, "Cycle Bee Slot (Auto / Specific)", C.CardAlt, function() end)
local mutateGoalBtn = makeActionBtn(mutateCard, 3, "Want Mutation: " .. CFG.MUTATE_TARGET, C.CardAlt, function() end)
makeSwitch(mutateCard, 4, "Feed 1 Neonberry first (4x chance)", function() return CFG.MUTATE_USE_NEON end, function(v) CFG.MUTATE_USE_NEON = v end)
local mutateStartBtn = makeActionBtn(mutateCard, 5, "Start Auto Mutate", C.Green, function() end)
makeLabel(mutateCard, 6, "Feeds 1 Neonberry -> 10 Bitterberry batches until target mutation lands. Ideal for DBQuest5, ScienceBearXmas26, and Endgame Hive Combos!", C.Muted, 11)

local hiveQuickCard = makeCard(hiveR, 3, "Hive Actions")
makeActionBtn(hiveQuickCard, 1, "Go to Hive", C.CardAlt, function()
	local plat = getMyHivePlatform()
	local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
	if plat and hrp then
		hrp.CFrame = plat.CFrame + Vector3.new(0, 4, 0)
		notify("BSS Companion", "Teleported to your hive")
	else
		notify("BSS Companion", "Hive not found")
	end
end)
makeActionBtn(hiveQuickCard, 2, "Convert Now", C.AmberDim, function()
	pcall(function() Events.ClientCall("PlayerHiveCommand", "ToggleHoneyMaking") end)
end)

local ssaCard = makeCard(hiveR, 4, "SSA Missing Gifted Checklist")
local ssaMissingLbl = makeLabel(ssaCard, 1, "Loading...", C.Dim, 12)

-- ---------- TAB 3: TOYS & SHOP (AUTO-BLENDER + BADGES) ----------
local blenderCard = makeCard(shopL, 1, "Auto-Blender")
local recipeIdx = 1
for i, r in ipairs(RECIPE_LIST) do if r == CFG.BLENDER_RECIPE then recipeIdx = i end end
local recipeBtn = makeActionBtn(blenderCard, 1, "Recipe: " .. CFG.BLENDER_RECIPE, C.CardAlt, function() end)
makeStepper(blenderCard, 2, "Craft count", "", 1, 50, 1, function() return CFG.BLENDER_COUNT end, function(v) CFG.BLENDER_COUNT = v end)
makeSwitch(blenderCard, 3, "Auto-Blender (craft when idle)", function() return CFG.AUTO_BLENDER end, function(v) CFG.AUTO_BLENDER = v end)
local blenderNowBtn = makeActionBtn(blenderCard, 4, "Place Blender Order Now", C.AmberDim, function() end)
local blenderStatusLbl = makeLabel(blenderCard, 5, "Status: Idle", C.Dim, 12)

local badgeCard = makeCard(shopR, 1, "Badges & Quick Claims")
makeSwitch(badgeCard, 1, "Auto Collect Badges", function() return CFG.AUTO_BADGES end, function(v) CFG.AUTO_BADGES = v end)
makeActionBtn(badgeCard, 2, "Collect All Ready Badges", C.Green, function()
	pcall(function()
		if BadgesMod and type(BadgesMod.List) == "table" then
			for name in pairs(BadgesMod.List) do
				pcall(function() Events.ClientCall("BadgeEvent", "Collect", name) end)
			end
		end
	end)
	notify("Collect Badges", "Requested collection for all badges")
end)
makeActionBtn(badgeCard, 3, "Redeem All Safe Promo Codes", C.Blue, function()
	task.spawn(function()
		local stats = getStats()
		local used = (stats and type(stats.Codes) == "table") and stats.Codes or {}
		local SAFE_CODES = { "BeesBuzz123", "38217", "Bopmaster", "Connoisseur", "Crawlers", "Roof", "Wax", "Nectar", "GumdropsForScience" }
		local tried = 0
		for _, code in ipairs(SAFE_CODES) do
			local lc = string.lower(code)
			if not used[code] and not used[lc] and not used[string.upper(code)] then
				pcall(function() Events.ClientCall("PromoCodeEvent", code) end)
				tried += 1
				task.wait(0.35)
			end
		end
		notify("Promo Codes", tried > 0 and ("Tried " .. tried .. " unredeemed safe codes!") or "All safe item/ticket codes already redeemed!")
	end)
end)
makeActionBtn(badgeCard, 4, "Auto-Sort & Equip Best Beequips (1-Click)", C.AmberDim, function()
	task.spawn(function()
		-- Teleport to Hive first so HiveReach passes!
		local plat = getMyHivePlatform()
		local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
		if plat and hrp then
			hrp.CFrame = plat.CFrame + Vector3.new(0, 4, 0)
			task.wait(0.35)
		end

		local stats = getStats()
		local bq = stats and stats.Beequips
		if type(bq) ~= "table" then
			notify("Beequips", "Beequip data not loaded yet")
			return
		end

		-- 1) Move low-potential (<0.35) unequipped Beequips from Case to Storage
		local movedOut, movedIn, equippedNow = 0, 0, 0
		if type(bq.Case) == "table" then
			for _, entry in ipairs(bq.Case) do
				if type(entry) == "table" and not entry.Bee then
					local f = entry.File or entry
					if type(f) == "table" and type(f.IDs) == "table" and (tonumber(f.Q) or 0) < 0.35 then
						pcall(function() Events.ClientCall("BeequipEvent", "Store", { BeequipIDs = f.IDs }) end)
						movedOut += 1
						task.wait(0.22)
					end
				end
			end
		end

		-- 2) Sort Storage by highest Potential (Q) and move top ones into Case
		if type(bq.Storage) == "table" then
			local list = {}
			for _, f in ipairs(bq.Storage) do
				if type(f) == "table" and type(f.IDs) == "table" then
					table.insert(list, f)
				end
			end
			table.sort(list, function(a, b) return (tonumber(a.Q) or 0) > (tonumber(b.Q) or 0) end)
			for _, f in ipairs(list) do
				if movedIn >= 5 then break end
				if (tonumber(f.Q) or 0) >= 0.35 then
					local okM = pcall(function() Events.ClientCall("BeequipEvent", "MoveToCase", { BeequipIDs = f.IDs }) end)
					if okM then movedIn += 1 end
					task.wait(0.22)
				end
			end
		end

		-- 3) Refresh stats and auto-equip every unequipped Beequip in Case onto the best matching bee!
		task.wait(0.4)
		stats = getStats()
		bq = stats and stats.Beequips
		local cells = getHiveCells(stats)
		local usedCells = {}
		if type(bq) == "table" and type(bq.Case) == "table" then
			for _, entry in ipairs(bq.Case) do
				if type(entry) == "table" and type(entry.Bee) == "table" and entry.Bee.X and entry.Bee.Y then
					usedCells[entry.Bee.X .. "," .. entry.Bee.Y] = true
				end
			end

			local PREFS = {
				["Peppermint Antennas"] = { "Photon", "Tabby", "Bear", "Festive", "Gummy", "Spicy", "Crimson", "Riley", "Fire", "Shy" },
				["Elf Cap"] = { "Tabby", "Diamond", "Cobalt", "Gummy", "Frosty", "Bubble", "Bucko", "Honey", "Cool", "Bumble", "Bear" },
				["Thimble"] = { "Carpenter", "Music", "Bubble", "Frosty", "Cool", "Diamond", "Tabby" },
				["Sweatband"] = { "Vicious", "Music", "Photon", "Bear", "Lion", "Commander", "Looker" },
				["Beesmas Top"] = { "Tabby", "Photon", "Bear", "Gummy", "Festive", "Vicious" },
			}

			local unequipped = {}
			for _, entry in ipairs(bq.Case) do
				if type(entry) == "table" and not entry.Bee then
					local f = entry.File or entry
					if type(f) == "table" and type(f.IDs) == "table" and f.T then
						table.insert(unequipped, f)
					end
				end
			end
			table.sort(unequipped, function(a, b) return (tonumber(a.Q) or 0) > (tonumber(b.Q) or 0) end)

			for _, f in ipairs(unequipped) do
				local prefOrder = PREFS[f.T] or {}
				local candidates = {}
				for _, bt in ipairs(prefOrder) do
					for _, c in ipairs(cells) do
						if c.type == bt and not usedCells[c.x .. "," .. c.y] then
							table.insert(candidates, c)
						end
					end
				end
				for _, c in ipairs(cells) do
					if not usedCells[c.x .. "," .. c.y] then
						table.insert(candidates, c)
					end
				end
				for _, c in ipairs(candidates) do
					local okCall, res = pcall(function()
						return Events.ClientCall("BeequipEvent", "Equip", { BeequipIDs = f.IDs, X = c.x, Y = c.y })
					end)
					if okCall and res ~= false and res ~= nil then
						usedCells[c.x .. "," .. c.y] = true
						equippedNow += 1
						task.wait(0.25)
						break
					end
					task.wait(0.08)
				end
			end
		end

		notify("Beequips Auto-Equipped!", string.format("Equipped %d Beequips onto your best bees! (Stored %d, Moved %d)", equippedNow, movedOut, movedIn))
	end)
end)
makeLabel(badgeCard, 5, "Safe: Never deletes Beequips or spends Boost codes/Tickets.", C.Muted, 11)

local directorCard = makeCard(shopR, 2, "Smart Auto-Director (Brain Upgrade)")
makeSwitch(directorCard, 1, "Smart Auto-Mask (Blue/Red/White field)", function() return CFG.SMART_MASK end, function(v) CFG.SMART_MASK = v end)
makeSwitch(directorCard, 2, "Combat Attack Mask (Fire/Demon vs Bosses)", function() return CFG.COMBAT_ATTACK_MASK end, function(v) CFG.COMBAT_ATTACK_MASK = v end)
makeSwitch(directorCard, 3, "Smart Auto-Tool (Restore best tool)", function() return CFG.SMART_TOOL end, function(v) CFG.SMART_TOOL = v end)
makeSwitch(directorCard, 4, "Play Anomalies (Bamboo/Sunflower/Brambles)", function() return CFG.CHASE_BEESMAS_PLANTS end, function(v) CFG.CHASE_BEESMAS_PLANTS = v end)
makeSwitch(directorCard, 5, "Smart Catcher (Own Stars/Coconuts/Precise)", function() return CFG.SMART_CATCHER end, function(v) CFG.SMART_CATCHER = v end)
makeSwitch(directorCard, 6, "Auto-Catch Lobs (Own Lobs only)", function() return CFG.CATCH_LOBS end, function(v) CFG.CATCH_LOBS = v end)
makeSwitch(directorCard, 7, "Smart Boss & Ant Challenge Dodge", function() return CFG.SMART_BOSS_DODGE end, function(v) CFG.SMART_BOSS_DODGE = v end)
makeSwitch(directorCard, 8, "Auto-Catch Bloom Petals (100% catch)", function() return CFG.PETAL_CATCHER end, function(v) CFG.PETAL_CATCHER = v end)
makeSwitch(directorCard, 9, "Auto-Claim Sticker Inbox (safe)", function() return CFG.AUTO_STICKER_INBOX end, function(v) CFG.AUTO_STICKER_INBOX = v end)
makeSwitch(directorCard, 10, "Auto Turn-In Completed Quests", function() return CFG.AUTO_TURNIN_QUESTS end, function(v) CFG.AUTO_TURNIN_QUESTS = v end)
local directorStatusLbl = makeLabel(directorCard, 11, "Director Pro: Own-Only Catcher + Anomalies + AttackMask + Dodge", C.GreenHi, 11)

-- Ownership & Touch-Fail Blacklist for Lobs / Crosshairs / Disks (prevents chasing OTHER players' Lobs!)
local ignoredCatchParts = setmetatable({}, { __mode = "k" })
local catchTouchStarted = setmetatable({}, { __mode = "k" })

-- Track Ball spawn position immediately on ChildAdded: if another player is closer at spawn, ignore it!
pcall(function()
	local particles = workspace:FindFirstChild("Particles")
	if particles then
		table.insert(connections, particles.ChildAdded:Connect(function(child)
			if not running then return end
			if child:IsA("BasePart") and child.Name == "Ball" then
				task.defer(function()
					if not child or not child.Parent then return end
					local myHrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
					if not myHrp then return end
					local bPos = child.Position
					local myDist = (bPos - myHrp.Position).Magnitude
					for _, plr in ipairs(Players:GetPlayers()) do
						if plr ~= LocalPlayer and plr.Character then
							local oHrp = plr.Character:FindFirstChild("HumanoidRootPart")
							if oHrp then
								local oDist = (bPos - oHrp.Position).Magnitude
								if oDist < (myDist - 4) then
									ignoredCatchParts[child] = true
									return
								end
							end
						end
					end
				end)
			end
		end))
	end
end)

-- Verified WarningDisk Classifier (audited against all 6 MakeWarningDisk callers in BSS client dump)
-- Returns: "hostile" | "combo_mine" | "combo_other" | "meteor" | "friendly" | "other"
local function classifyWarningDisk(obj)
	if not obj or not obj:IsA("BasePart") then return "other" end
	local col = obj.Color
	-- Blue inner Coconut Combo ring: RGB(2, 78, 255) -> ONLY spawns when ComboOwner == LocalPlayer!
	if col.B > 0.70 and col.R < 0.25 and col.G < 0.50 then return "combo_mine" end
	-- Dark Green inner Coconut Combo ring: RGB(11, 61, 0) -> OTHER player's combo (never chase, never dodge!)
	if col.G > 0.15 and col.R < 0.12 and col.B < 0.10 then return "combo_other" end
	-- Purple Mythic Meteor Shower: RGB(95, 57, 239) -> shared catchable
	if col.B > 0.70 and col.R > 0.25 and col.G < 0.40 then return "meteor" end
	-- Green Falling Star / Festive Light / Friendly Coconut: RGB(50, 255, 50) / RGB(135, 255, 99)
	if col.G > col.R + 0.15 and col.G > 0.45 then return "friendly" end
	-- Bright Red Hostile WarningDisk (Crab Coconut / Hostile Drop)
	if col.R > 0.65 and col.G < 0.35 and col.B < 0.35 then return "hostile" end
	return "other"
end

-- Verified Crosshair ownership check (from LocalTargetPracticeBeam L92625-92634):
-- Other player's Crosshair = Grey RGB(100,99,92); Own untouched = Brown RGB(144,119,87) or Purple RGB(119,85,255)
local function isMyUntouchedCrosshair(obj)
	if not obj or not obj:IsA("BasePart") then return false end
	local c = obj.Color
	-- Grey (other player's target): R, G, B nearly equal (~0.39, 0.39, 0.36)
	if math.abs(c.R - c.G) < 0.04 and math.abs(c.G - c.B) < 0.06 then return false end
	-- Already activated/shot (Red/Orange: R > 0.68 and G < 0.35)
	if c.R > 0.65 and c.G < 0.35 and c.B < 0.25 then return false end
	-- Own Brown (0.56, 0.47, 0.34) or Own Purple Mark (0.47, 0.33, 1.0)
	return (c.B > 0.75 and c.R > 0.30) or (c.R > 0.45 and c.G > 0.38 and c.R > c.B + 0.12)
end

-- Beesmas 2026 Play Anomalies Pro (100% Verified against BambooMinigameListener, BrambleAnomalyListener, SunflowerBeamsAnomalyListener)
-- Returns: targetPos, label, mode ("dodge" | "claim3d" | "orbit"), orbitRadius
local function findActiveAnomalyAction()
	local hap = workspace:FindFirstChild("Happenings")
	if not hap then return nil end
	local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
	local myPos = hrp and hrp.Position or Vector3.zero
	local fz = workspace:FindFirstChild("FlowerZones")

	local function fieldGroundY(zoneName, fallbackY)
		local z = fz and fz:FindFirstChild(zoneName)
		if z and z:IsA("BasePart") then return z.Position.Y + z.Size.Y * 0.5 end
		return fallbackY
	end

	-- 1) SunflowerBeamsAnomaly (Server-replicated Good index + Beam1..N with On/Pos/Radius attributes!)
	local sfAnom = hap:FindFirstChild("SunflowerBeamsAnomaly")
	if sfAnom then
		local goodIdx = sfAnom:GetAttribute("Good")
		local goodPos, goodRad = nil, 6
		local sfZone = fz and fz:FindFirstChild("Sunflower Field")
		local groundY = fieldGroundY("Sunflower Field", myPos.Y)
		for _, node in ipairs(sfAnom:GetChildren()) do
			local idxStr = string.match(node.Name, "^Beam(%d+)$")
			if idxStr and node:GetAttribute("On") == true then
				local idx = tonumber(idxStr)
				local bPos = node:GetAttribute("Pos")
				local bRad = tonumber(node:GetAttribute("Radius")) or 7
				if typeof(bPos) == "Vector3" then
					if goodIdx ~= nil and idx == tonumber(goodIdx) then
						goodPos = Vector3.new(bPos.X, groundY + 3, bPos.Z)
						goodRad = math.clamp(bRad * 0.55, 2.5, 6)
					else
						-- Active BAD red laser beam: dodge immediately if inside its radius!
						local diff = Vector3.new(myPos.X - bPos.X, 0, myPos.Z - bPos.Z)
						if diff.Magnitude < (bRad + 3.5) then
							local dir = (diff.Magnitude > 0.1) and diff.Unit or Vector3.new(1, 0, 0)
							local escape = Vector3.new(bPos.X + dir.X * (bRad + 7), groundY + 3, bPos.Z + dir.Z * (bRad + 7))
							if sfZone then
								escape = Vector3.new(
									math.clamp(escape.X, sfZone.Position.X - sfZone.Size.X * 0.45, sfZone.Position.X + sfZone.Size.X * 0.45),
									groundY + 3,
									math.clamp(escape.Z, sfZone.Position.Z - sfZone.Size.Z * 0.45, sfZone.Position.Z + sfZone.Size.Z * 0.45)
								)
							end
							return escape, "Sunflower Bad Laser", "dodge", 0
						end
					end
				end
			end
		end
		if goodPos then
			return goodPos, "Sunflower Good Beam", "orbit", goodRad
		end
	end

	-- 2) BambooMinigame (Verified from BambooMinigameListener L44552-44820):
	--    A) First claim UNLOCKED reward token in mid-air (Transparency < 0.15; locked tokens have Transparency ~0.6!)
	local particles = workspace:FindFirstChild("Particles")
	if particles then
		for _, obj in ipairs(particles:GetChildren()) do
			if obj:IsA("BasePart") and obj.Name == "BambooMinigameToken" and obj.Transparency < 0.15 and obj.Size.X > 0.5 then
				return obj.Position, "Bamboo Reward Token (3D Claim!)", "claim3d", 0
			end
		end
	end
	--    B) Find UNFINISHED shoots ONLY: Locked ~= true AND Need > 0 AND Meter < Need!
	local bambooFolder = hap:FindFirstChild("BambooMinigame")
	if bambooFolder then
		local groundY = fieldGroundY("Bamboo Field", myPos.Y)
		local bestPos, bestName, bestScore = nil, nil, -1e9
		for _, obj in ipairs(bambooFolder:GetChildren()) do
			local locked = obj:GetAttribute("Locked") == true
			local need = tonumber(obj:GetAttribute("Need")) or 0
			local meter = tonumber(obj:GetAttribute("Meter")) or 0
			if (not locked) and need > 0 and meter < need then
				local refPart = obj:FindFirstChild("Platform") or obj:FindFirstChild("Top")
				if refPart and refPart:IsA("BasePart") then
					local p = Vector3.new(refPart.Position.X, groundY + 3, refPart.Position.Z)
					local d = (p - myPos).Magnitude
					-- Prefer nearly-finished or closer active shoots
					local score = (meter / need) * 30 - d * 0.25
					if score > bestScore then
						bestScore = score
						bestPos = p
						bestName = string.format("Bamboo Shoot (%d%%)", math.floor((meter / need) * 100))
					end
				end
			end
		end
		if bestPos then return bestPos, bestName, "orbit", 6.5 end
	end

	-- 3) BrambleAnomaly (Verified from BrambleAnomalyListener L142399-142432):
	--    ONLY target Models where State == "Up" AND Need > 0 AND Meter < Need!
	local brambleFolder = hap:FindFirstChild("BrambleAnomaly")
	if brambleFolder then
		local groundY = fieldGroundY("Rose Field", myPos.Y)
		local bestPos, bestName, bestDist = nil, nil, 1e9
		for _, obj in ipairs(brambleFolder:GetChildren()) do
			if obj:IsA("Model") and obj:GetAttribute("State") == "Up" then
				local need = tonumber(obj:GetAttribute("Need")) or 0
				local meter = tonumber(obj:GetAttribute("Meter")) or 0
				if need > 0 and meter < need then
					local top = obj:FindFirstChild("Top")
					if top and top:IsA("BasePart") then
						local p = Vector3.new(top.Position.X, groundY + 3, top.Position.Z)
						local d = (p - myPos).Magnitude
						if d < bestDist then
							bestDist = d
							bestPos = p
							bestName = string.format("Bramble (%d%%)", math.floor((meter / need) * 100))
						end
					end
				end
			end
		end
		if bestPos then return bestPos, bestName, "orbit", 6.5 end
	end

	-- 4) PoppablePlants (Natural Bamboo Shoot / Rosebud)
	local plants = hap:FindFirstChild("PoppablePlants")
	if plants then
		for _, model in ipairs(plants:GetChildren()) do
			local n = string.lower(model.Name)
			if string.find(n, "bamboo", 1, true) or string.find(n, "rosebud", 1, true) or string.find(n, "bramble", 1, true) then
				local core = (model:IsA("BasePart") and model)
					or (model:IsA("Model") and (model.PrimaryPart or model:FindFirstChild("CorePart") or model:FindFirstChildWhichIsA("BasePart")))
				if core then
					return core.Position, model.Name, "orbit", 6.5
				end
			end
		end
	end

	return nil
end

-- Smart Catcher Pro Finder (100% Verified against LocalFX.Lob, MakeCrosshairDisk, FallingStar, FallingCoconut, Meteor, BambooMinigame)
local function findPriorityCatchTarget(fieldName)
	if not fieldName or fieldName == "At Hive / Moving" then return nil end
	local particles = workspace:FindFirstChild("Particles")
	if not particles then return nil end
	local fz = workspace:FindFirstChild("FlowerZones")
	local zone = fz and fz:FindFirstChild(fieldName)
	if not zone or not zone:IsA("BasePart") then return nil end

	local fieldTopY = zone.Position.Y + zone.Size.Y * 0.5
	local halfX = zone.Size.X * 0.5 + 8
	local halfZ = zone.Size.Z * 0.5 + 8

	local function inField(p)
		local rel = zone.CFrame:PointToObjectSpace(p)
		return math.abs(rel.X) <= halfX and math.abs(rel.Z) <= halfZ
	end

	local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
	local myPos = hrp and hrp.Position or zone.Position

	local bestCross, bestCrossDist = nil, 1e9
	local bestCombo, bestComboDist = nil, 1e9
	local bestLob, bestLobY = nil, 1e9
	local bestDisk, bestDiskDist, bestDiskLabel = nil, 1e9, "Star/Coconut"

	-- Pre-collect active ShadowDisc XZ positions to guarantee we never chase already-caught Lob Balls!
	local lobShadows = {}
	local children = particles:GetChildren()
	for _, obj in ipairs(children) do
		if obj:IsA("BasePart") and obj.Name == "ShadowDisc" then
			table.insert(lobShadows, obj.Position)
		end
	end

	local function hasActiveLobShadow(p)
		if #lobShadows == 0 then return false end
		for _, sp in ipairs(lobShadows) do
			if math.abs(sp.X - p.X) <= 6 and math.abs(sp.Z - p.Z) <= 6 then
				return true
			end
		end
		return false
	end

	for _, obj in ipairs(children) do
		if obj:IsA("BasePart") and not ignoredCatchParts[obj] then
			local n = obj.Name
			if n == "Crosshair" and obj.Size.X > 1.5 and obj.Transparency < 0.9 and isMyUntouchedCrosshair(obj) then
				if inField(obj.Position) then
					local d = (obj.Position - myPos).Magnitude
					if d < bestCrossDist then bestCrossDist = d; bestCross = obj end
				end
			elseif CFG.CATCH_LOBS and n == "Ball" and obj.Transparency < 0.85 and obj:FindFirstChild("FrontDecal") then
				local p = obj.Position
				local dXZ = math.sqrt((p.X - myPos.X) ^ 2 + (p.Z - myPos.Z) ^ 2)
				if dXZ <= 32 and inField(p) and p.Y >= fieldTopY - 2 and p.Y <= fieldTopY + 18 and hasActiveLobShadow(p) then
					if p.Y < bestLobY then bestLobY = p.Y; bestLob = obj end
				end
			elseif n == "WarningDisk" and obj.Transparency < 0.9 then
				local kind = classifyWarningDisk(obj)
				if kind == "combo_mine" and inField(obj.Position) then
					local d = (obj.Position - myPos).Magnitude
					if d < bestComboDist then bestComboDist = d; bestCombo = obj end
				elseif (kind == "friendly" or kind == "meteor") and inField(obj.Position) then
					local d = (obj.Position - myPos).Magnitude
					if d < bestDiskDist then
						bestDiskDist = d
						bestDisk = obj
						bestDiskLabel = (kind == "meteor") and "Mythic Meteor" or "Star/Light/Coconut"
					end
				end
			end
		end
	end

	if bestCross then return bestCross.Position, "Precise Target", fieldTopY, true, bestCross end
	if bestCombo then return bestCombo.Position, "Coconut Combo", fieldTopY, true, bestCombo end
	if bestLob then return bestLob.Position, "Lob", fieldTopY, (bestLob.Position.Y <= fieldTopY + 10), bestLob end
	if bestDisk then return bestDisk.Position, bestDiskLabel, fieldTopY, true, bestDisk end
	return nil
end

-- Live Falling Bloom Petal Finder (verified from LocalFX.PluckedPetal: workspace.Particles -> PetalPart without CollectSound!)
local function findLowestUncaughtPetal(fieldName)
	if not fieldName or fieldName == "At Hive / Moving" then return nil end
	local particles = workspace:FindFirstChild("Particles")
	if not particles then return nil end
	local fz = workspace:FindFirstChild("FlowerZones")
	local zone = fz and fz:FindFirstChild(fieldName)
	if not zone or not zone:IsA("BasePart") then return nil end
	local fieldTopY = zone.Position.Y + zone.Size.Y * 0.5
	local bestPart, bestY = nil, 1e9
	for _, obj in ipairs(particles:GetChildren()) do
		if obj:IsA("BasePart") and obj.Name == "PetalPart" and not obj:FindFirstChild("CollectSound") then
			local p = obj.Position
			local rel = zone.CFrame:PointToObjectSpace(p)
			if math.abs(rel.X) <= zone.Size.X * 0.5 + 8 and math.abs(rel.Z) <= zone.Size.Z * 0.5 + 8 then
				if p.Y >= fieldTopY - 3 and p.Y < bestY then
					bestY = p.Y
					bestPart = obj
				end
			end
		end
	end
	return bestPart, fieldTopY
end

-- ---------- TAB 4: HUD & PERFORMANCE ----------
local hudOptCard = makeCard(hudL, 1, "Stats HUD")
makeSwitch(hudOptCard, 1, "Show Floating Stats HUD", function() return CFG.STATS_HUD end, function(v)
	CFG.STATS_HUD = v
	statsHud.Visible = v
end)
makeActionBtn(hudOptCard, 2, "Reset Session & Honey/hr", C.CardAlt, function()
	sessionStartTime = os.clock()
	sessionStartHoney = getCoreVal("Honey")
end)

-- Custom Discord Webhook Report Card (All-In-One: Economy, Balloon, Nectars, Planters, Mats, Drives, Blender, Stickers, Beequips, Quests, Console, Live Chart)
local webhookCard = makeCard(hudL, 2, "Discord Webhook Report (Full)")
local webhookStatusLbl = nil
local lastWebhookAt = 0
local webhookHistory = {} -- rolling samples for live Honey/hr chart

local function urlEncode(str)
	return (tostring(str):gsub("[^%w%-_%.~]", function(c)
		return string.format("%%%02X", string.byte(c))
	end))
end

local function makeTextInput(parent, order, placeholder, getVal, setVal)
	local box = make("TextBox", {
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, 28),
		BackgroundColor3 = C.CardAlt,
		TextColor3 = C.Text,
		PlaceholderColor3 = C.Muted,
		PlaceholderText = placeholder,
		Text = tostring(getVal() or ""),
		ClearTextOnFocus = false,
		Font = Enum.Font.Gotham,
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, parent)
	make("UICorner", { CornerRadius = UDim.new(0, 6) }, box)
	make("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, box)
	table.insert(connections, box.FocusLost:Connect(function()
		setVal(box.Text)
		saveCfg()
	end))
	return box
end

local function getLiveBalloonText()
	local txt = "None"
	pcall(function()
		local balloons = workspace:FindFirstChild("Balloons")
		local hiveB = balloons and balloons:FindFirstChild("HiveBalloons")
		if not hiveB then return end
		for _, b in ipairs(hiveB:GetChildren()) do
			local gui = b:FindFirstChild("BalloonBody") and b.BalloonBody:FindFirstChild("GuiAttach")
			local lbl = gui and gui:FindFirstChild("Gui") and gui.Gui:FindFirstChild("Bar") and gui.Gui.Bar:FindFirstChild("TextLabel")
			if lbl and lbl:IsA("TextLabel") and #lbl.Text > 0 then
				txt = lbl.Text
				break
			end
		end
	end)
	return txt
end

local function getLiveNectarsText()
	local order = { "Comforting", "Motivating", "Satisfying", "Refreshing", "Invigorating" }
	local out = {}
	pcall(function()
		local buffs = LocalPlayer.PlayerGui:FindFirstChild("ScreenGui")
		if not buffs then return end
		local found = {}
		for _, d in ipairs(buffs:GetDescendants()) do
			if d:IsA("ImageLabel") or d:IsA("Frame") then
				local n = tostring(d.Name)
				for _, k in ipairs(order) do
					if string.find(n, k, 1, true) and string.find(n, "Nectar", 1, true) then
						local bar = d:FindFirstChild("Bar")
						local pct = (bar and bar:IsA("GuiObject")) and math.floor(math.clamp(bar.Size.Y.Scale, 0, 1) * 100 + 0.5) or nil
						if pct then found[k] = pct end
					end
				end
			end
		end
		for _, k in ipairs(order) do
			table.insert(out, string.format("%s: `%s`", string.sub(k, 1, 4), found[k] and (tostring(found[k]) .. "%") or "0%"))
		end
	end)
	if #out == 0 then return "Unavailable" end
	return table.concat(out, " · ")
end

local function getLivePlantersText()
	local lines = {}
	pcall(function()
		local lpMod = ReplicatedStorage:FindFirstChild("LocalPlanters")
		if lpMod and type(debug) == "table" and type(debug.getupvalue) == "function" then
			local okR, fn = pcall(require, lpMod)
			if okR and type(fn) == "function" then
				local okU, tbl = pcall(debug.getupvalue, fn, 1)
				if okU and type(tbl) == "table" then
					for _, p in pairs(tbl) do
						if type(p) == "table" and p.Type then
							local pct = math.floor(math.clamp(tonumber(p.GrowthPercent) or 0, 0, 1) * 100 + 0.5)
							table.insert(lines, string.format("• %s (`%d%%`)", tostring(p.Type), pct))
						end
					end
				end
			end
		end
	end)
	if #lines == 0 then return "No active planters detected" end
	return table.concat(lines, "\n")
end

local function sendDiscordWebhook(isTest, disconnectReason)
	local url = tostring(CFG.WEBHOOK_URL or ""):gsub("^%s+", ""):gsub("%s+$", "")
	if url == "" or (not string.find(url, "^https://discord%.com/api/webhooks/") and not string.find(url, "^https://discordapp%.com/api/webhooks/")) then
		if webhookStatusLbl then webhookStatusLbl.Text = "Webhook: Paste valid Discord Webhook URL first" end
		if isTest then notify("Webhook Error", "Please paste a valid Discord Webhook URL first") end
		return false
	end

	local reqFn = (type(request) == "function" and request)
		or (type(http_request) == "function" and http_request)
		or (type(syn) == "table" and syn.request)
	if not reqFn then
		if webhookStatusLbl then webhookStatusLbl.Text = "Webhook: Executor missing request() function" end
		if isTest then notify("Webhook Error", "Executor does not support HTTP request()") end
		return false
	end

	local okBuild, payloadStr = pcall(function()
		local HttpService = game:GetService("HttpService")
		local stats = getStats()
		local honey = getCoreVal("Honey")
		local pollen = getCoreVal("Pollen")
		local cap = math.max(1, getCoreVal("Capacity"))
		local pct = math.floor(math.clamp(pollen / cap, 0, 1) * 100 + 0.5)
		local elapsed = math.max(1, os.clock() - sessionStartTime)
		local earned = math.max(0, honey - sessionStartHoney)
		local honeyPerHr = earned / (elapsed / 3600)
		local fieldName = getCurrentField()
		local cells = stats and getHiveCells(stats) or {}
		local ssaCount = stats and getGiftedSSAInfo(stats) or 0
		local eqAcc = (stats and type(stats.EquippedAccessories) == "table") and stats.EquippedAccessories or {}
		local maskName = tostring(eqAcc.Hat or "None")
		local toolName = tostring((stats and stats.EquippedCollector) or "None")
		local bagName = tostring(eqAcc.Container or "None")
		local beltName = tostring(eqAcc.Belt or "None")

		-- Record rolling history for live QuickChart graph
		table.insert(webhookHistory, { t = os.date("%H:%M"), rateM = math.floor((honeyPerHr / 1e6) * 10 + 0.5) / 10, bag = pct })
		if #webhookHistory > 16 then table.remove(webhookHistory, 1) end

		local labels, rates, bags = {}, {}, {}
		for _, pt in ipairs(webhookHistory) do
			table.insert(labels, pt.t)
			table.insert(rates, pt.rateM)
			table.insert(bags, pt.bag)
		end
		local chartCfg = HttpService:JSONEncode({
			type = "line",
			data = {
				labels = labels,
				datasets = {
					{ label = "Honey/hr (M)", data = rates, borderColor = "#f59e0b", backgroundColor = "rgba(245,158,11,0.18)", fill = true, tension = 0.35, yAxisID = "y" },
					{ label = "Bag %", data = bags, borderColor = "#38bdf8", fill = false, tension = 0.35, yAxisID = "y1" },
				},
			},
			options = {
				plugins = { legend = { labels = { color = "#e2e8f0" } } },
				scales = {
					x = { ticks = { color = "#94a3b8" }, grid = { color = "rgba(148,163,184,0.12)" } },
					y = { position = "left", ticks = { color = "#fbbf24" }, grid = { color = "rgba(148,163,184,0.12)" } },
					y1 = { position = "right", min = 0, max = 100, ticks = { color = "#38bdf8" }, grid = { drawOnChartArea = false } },
				},
			},
		})
		local chartUrl = "https://quickchart.io/chart?w=640&h=240&bkg=%23111827&v=4&c=" .. urlEncode(chartCfg)

		-- Materials & Drives
		local dEgg = stats and getEggCount(stats, "Diamond") or 0
		local bExt = stats and getEggCount(stats, "BlueExtract") or 0
		local rExt = stats and getEggCount(stats, "RedExtract") or 0
		local oil = stats and getEggCount(stats, "Oil") or 0
		local enz = stats and getEggCount(stats, "Enzymes") or 0
		local glue = stats and getEggCount(stats, "Glue") or 0
		local glit = stats and getEggCount(stats, "Glitter") or 0
		local trop = stats and getEggCount(stats, "TropicalDrink") or 0
		local stin = stats and getEggCount(stats, "Stinger") or 0
		local gum = stats and getEggCount(stats, "Gumdrops") or 0
		local tick = stats and getEggCount(stats, "Ticket") or 0
		local sj = stats and getEggCount(stats, "StarJelly") or 0
		local gbb = stats and getEggCount(stats, "GingerbreadBear") or 0
		local snow = stats and getEggCount(stats, "Snowflake") or 0

		local wDrv = stats and getEggCount(stats, "WhiteDrive") or 0
		local rDrv = stats and getEggCount(stats, "RedDrive") or 0
		local bDrv = stats and getEggCount(stats, "BlueDrive") or 0
		local gDrv = stats and getEggCount(stats, "GlitchedDrive") or 0

		-- Blender
		local blenderTxt = "Idle"
		if stats and type(stats.BlenderState) == "table" and stats.BlenderState.Recipe then
			blenderTxt = string.format("%s (x%d)", tostring(stats.BlenderState.Recipe), tonumber(stats.BlenderState.Count) or 0)
		end

		-- Stickers & Beequips
		local stkBook, stkInbox, stkStack = 0, 0, 0
		if stats and type(stats.Stickers) == "table" then
			if type(stats.Stickers.Book) == "table" then for _ in pairs(stats.Stickers.Book) do stkBook += 1 end end
			if type(stats.Stickers.Inbox) == "table" then stkInbox = #stats.Stickers.Inbox end
			if type(stats.Stickers.Stack) == "table" then for _ in pairs(stats.Stickers.Stack) do stkStack += 1 end end
		end
		local bqEq, bqCase, bqStore = 0, 0, 0
		if stats and type(stats.Beequips) == "table" then
			if type(stats.Beequips.Case) == "table" then
				for _, e in ipairs(stats.Beequips.Case) do
					if type(e) == "table" then
						bqCase += 1
						if e.Bee then bqEq += 1 end
					end
				end
			end
			if type(stats.Beequips.Storage) == "table" then bqStore = #stats.Beequips.Storage end
		end

		-- Quests
		local activeQ, readyQ = 0, 0
		if stats and type(stats.Quests) == "table" and type(stats.Quests.Active) == "table" then
			activeQ = #stats.Quests.Active
			for _, q in ipairs(stats.Quests.Active) do
				pcall(function()
					local qName = type(q) == "table" and q.Name or tostring(q)
					if QuestsMod and type(QuestsMod.Progress) == "function" then
						local prog = QuestsMod:Progress(qName, stats)
						if type(prog) == "table" and #prog > 0 then
							local allDone = true
							for _, t in ipairs(prog) do
								if type(t) ~= "table" or (tonumber(t[1]) or 0) < 1 then allDone = false; break end
							end
							if allDone then readyQ += 1 end
						end
					end
				end)
			end
		end

		-- Console tail (last 3 lines)
		local logTail = "No recent logs"
		if type(liveLogLines) == "table" and #liveLogLines > 0 then
			local slice = {}
			for i = math.max(1, #liveLogLines - 2), #liveLogLines do
				local ln = tostring(liveLogLines[i])
				if #ln > 95 then ln = string.sub(ln, 1, 92) .. "..." end
				table.insert(slice, ln)
			end
			logTail = "```\n" .. table.concat(slice, "\n") .. "\n```"
		end

		local title = disconnectReason and ("Disconnected: " .. tostring(disconnectReason))
			or (isTest and "BSS Companion — Full Test Report" or "BSS Companion — Full Interval Report")
		local color = disconnectReason and 15548997 or (isTest and 5793266 or 3447003)

		local pingId = tostring(CFG.WEBHOOK_PING_ID or ""):gsub("%D+", "")
		local content = (disconnectReason and pingId ~= "") and ("<@" .. pingId .. "> Game disconnected!") or nil

		local body = {
			username = "BSS Companion Pro (Atlas v1.3)",
			content = content,
			embeds = {
				{
					title = title,
					description = string.format("**Account:** `%s` · **Field:** `%s` · **Session:** `%s`", LocalPlayer.Name, fieldName, fmtDuration(elapsed)),
					color = color,
					fields = {
						{
							name = "Economy & Balloon",
							value = string.format("Honey: **%s**\nEarned: **+%s** (`%s/hr`)\nBag: **%s / %s (%d%%)**\nBalloon: `%s`", fmtNum(honey), fmtNum(earned), fmtNum(honeyPerHr), fmtNum(pollen), fmtNum(cap), pct, getLiveBalloonText()),
							inline = true,
						},
						{
							name = "Hive & Gear",
							value = string.format("Bees: **%d / 50** · SSA: **%d / 40**\nMask: **%s**\nTool: **%s**\nBag/Belt: `%s` · `%s`", #cells, ssaCount, maskName, toolName, bagName, beltName),
							inline = true,
						},
						{
							name = "Nectars",
							value = getLiveNectarsText(),
							inline = false,
						},
						{
							name = "Active Planters",
							value = getLivePlantersText(),
							inline = true,
						},
						{
							name = "Drives & Blender",
							value = string.format("W:`%d` R:`%d` B:`%d` G:`%d`\nBlender: `%s`", wDrv, rDrv, bDrv, gDrv, blenderTxt),
							inline = true,
						},
						{
							name = "Diamond Mask Progress",
							value = string.format("Honey: `%s / 5B` · Diamond Eggs: `%d / 5`\nBlue Extract: `%d / 250` · Oil: `%d / 150` · Glitter: `%d / 100`", fmtNum(honey), dEgg, bExt, oil, glit),
							inline = false,
						},
						{
							name = "Key Inventory Items",
							value = string.format("Tickets: `%d` · Star Jelly: `%d` · Red Ext: `%d` · Enzymes: `%d`\nGlue: `%d` · Trop Drink: `%d` · Stingers: `%d` · Gumdrops: `%d`\nGingerbread: `%d` · Snowflakes: `%d`", tick, sj, rExt, enz, glue, trop, stin, gum, gbb, snow),
							inline = false,
						},
						{
							name = "Quests, Stickers & Beequips",
							value = string.format("Quests: **%d active** (**%d ready**) · Stickers: `%d book / %d inbox / %d stack`\nBeequips: `%d/%d equipped (%d storage)` · Director: `%s`", activeQ, readyQ, stkBook, stkInbox, stkStack, bqEq, bqCase, bqStore, directorStatusLbl and directorStatusLbl.Text or "Active"),
							inline = false,
						},
						{
							name = "Recent Console Log",
							value = logTail,
							inline = false,
						},
					},
					image = { url = chartUrl },
					footer = { text = "BSS Companion v2.4.4 Pro · Atlas v1.3 Mode" },
					timestamp = os.date("!%Y-%m-%dT%H:%M:%SZ"),
				},
			},
		}
		return HttpService:JSONEncode(body)
	end)

	if not okBuild then
		if webhookStatusLbl then webhookStatusLbl.Text = "Webhook build error: " .. tostring(payloadStr) end
		return false
	end

	local okReq, res = pcall(reqFn, {
		Url = url,
		Method = "POST",
		Headers = { ["Content-Type"] = "application/json" },
		Body = payloadStr,
	})
	local code = (okReq and type(res) == "table") and (res.StatusCode or res.Status or 0) or 0
	if okReq and (code == 200 or code == 204) then
		lastWebhookAt = os.clock()
		if webhookStatusLbl then webhookStatusLbl.Text = string.format("Webhook: Sent OK (%d) at %s", code, os.date("%H:%M:%S")) end
		if isTest then notify("Webhook Sent!", "Discord full report delivered (" .. tostring(code) .. ")") end
		return true
	else
		local errTxt = okReq and ("HTTP " .. tostring(code)) or tostring(res)
		if webhookStatusLbl then webhookStatusLbl.Text = "Webhook failed: " .. errTxt end
		if isTest then notify("Webhook Failed", errTxt) end
		return false
	end
end

makeSwitch(webhookCard, 1, "Enable Discord Webhook", function() return CFG.WEBHOOK_ENABLED end, function(v) CFG.WEBHOOK_ENABLED = v end)
makeTextInput(webhookCard, 2, "https://discord.com/api/webhooks/...", function() return CFG.WEBHOOK_URL end, function(v) CFG.WEBHOOK_URL = v end)
makeStepper(webhookCard, 3, "Interval", " min", 1, 60, 1, function() return CFG.WEBHOOK_INTERVAL end, function(v) CFG.WEBHOOK_INTERVAL = v end)
makeTextInput(webhookCard, 4, "Discord User ID for Disconnect Ping (optional)", function() return CFG.WEBHOOK_PING_ID end, function(v) CFG.WEBHOOK_PING_ID = v end)
makeActionBtn(webhookCard, 5, "Send Test Report Now", C.Accent, function()
	task.spawn(function() sendDiscordWebhook(true, nil) end)
end)
webhookStatusLbl = makeLabel(webhookCard, 6, "Webhook: Ready (paste URL & click Send Test)", C.Muted, 11)

pcall(function()
	local GuiService = game:GetService("GuiService")
	table.insert(connections, GuiService.ErrorMessageChanged:Connect(function()
		local errMsg = GuiService:GetErrorMessage()
		if CFG.WEBHOOK_ENABLED and type(errMsg) == "string" and #errMsg > 0 then
			task.spawn(function() sendDiscordWebhook(false, errMsg) end)
		end
	end))
end)

local perfCard = makeCard(hudR, 1, "Performance & AFK Black Screen")
local paint3DSwitch = nil
local paintBlackSwitch = nil
local function applyBlackScreen(on)
	CFG.BLACK_SCREEN = on
	blackScreenFrame.Visible = on
	if paintBlackSwitch then paintBlackSwitch() end
end
local function apply3DState(disabled)
	CFG.DISABLE_3D = disabled
	pcall(function() RunService:Set3dRenderingEnabled(not disabled) end)
	applyBlackScreen(disabled)
	if paint3DSwitch then paint3DSwitch() end
end
paint3DSwitch = makeSwitch(perfCard, 1, "Disable 3D + Black Screen (F7)", function() return CFG.DISABLE_3D end, function(v) apply3DState(v) end)
paintBlackSwitch = makeSwitch(perfCard, 2, "Black Screen Overlay Only", function() return CFG.BLACK_SCREEN end, function(v) applyBlackScreen(v) end)
makeSwitch(perfCard, 3, "Hide other players' bees", function() return CFG.HIDE_OTHER_BEES end, function(v) CFG.HIDE_OTHER_BEES = v end)
makeStepper(perfCard, 4, "FPS Cap", " fps", 10, 120, 5, function() return CFG.FPS_CAP end, function(v)
	CFG.FPS_CAP = v
	pcall(function() if type(setfpscap) == "function" then setfpscap(v) end end)
end)
table.insert(connections, bsExitBtn.Activated:Connect(function()
	apply3DState(false)
end))

-- ---------- TAB 5: MOVEMENT & SERVER ----------
local moveCard = makeCard(moveL, 1, "Movement & Camera")
makeSwitch(moveCard, 1, "Custom WalkSpeed", function() return CFG.SPEED_ON end, function(v) CFG.SPEED_ON = v end)
makeStepper(moveCard, 2, "WalkSpeed", "", 16, 100, 4, function() return CFG.WALK_SPEED end, function(v) CFG.WALK_SPEED = v end)
makeSwitch(moveCard, 3, "Custom JumpPower", function() return CFG.JUMP_ON end, function(v) CFG.JUMP_ON = v end)
makeStepper(moveCard, 4, "JumpPower", "", 50, 140, 5, function() return CFG.JUMP_POWER end, function(v) CFG.JUMP_POWER = v end)
makeSwitch(moveCard, 5, "Infinite Jump", function() return CFG.INF_JUMP end, function(v) CFG.INF_JUMP = v end)

local freeCamPos = Vector3.zero
local freeCamYaw, freeCamPitch = 0, 0
local freeCamKeys = {}
local freeCamLastMouse = nil
local FREECAM_ACTION = "BSSCompanionFreeCamSink"
local paintFreeCamSwitch = nil
local function freeCamSink(_, inputState, inputObj)
	if not CFG.FREE_CAM then return Enum.ContextActionResult.Pass end
	if UserInputService:GetFocusedTextBox() then return Enum.ContextActionResult.Pass end
	local kc = inputObj.KeyCode
	if inputState == Enum.UserInputState.Begin then
		freeCamKeys[kc] = true
	elseif inputState == Enum.UserInputState.End or inputState == Enum.UserInputState.Cancel then
		freeCamKeys[kc] = nil
	end
	return Enum.ContextActionResult.Sink
end
local function setFreeCam(on)
	CFG.FREE_CAM = on
	table.clear(freeCamKeys)
	freeCamLastMouse = nil
	pcall(function() ContextActionService:UnbindAction(FREECAM_ACTION) end)
	pcall(function() UserInputService.MouseBehavior = Enum.MouseBehavior.Default end)
	local cam = workspace.CurrentCamera
	if on then
		if cam then
			freeCamPos = cam.CFrame.Position
			local rx, ry = cam.CFrame:ToEulerAnglesYXZ()
			freeCamPitch = rx
			freeCamYaw = ry
			cam.CameraType = Enum.CameraType.Scriptable
		end
		pcall(function()
			ContextActionService:BindActionAtPriority(
				FREECAM_ACTION,
				freeCamSink,
				false,
				Enum.ContextActionPriority.High.Value + 500,
				Enum.KeyCode.W, Enum.KeyCode.A, Enum.KeyCode.S, Enum.KeyCode.D,
				Enum.KeyCode.Q, Enum.KeyCode.E, Enum.KeyCode.Space,
				Enum.KeyCode.LeftShift, Enum.KeyCode.LeftControl,
				Enum.KeyCode.Up, Enum.KeyCode.Down, Enum.KeyCode.Left, Enum.KeyCode.Right
			)
		end)
		notify("Free Cam ON (F6)", "WASD + Q/E flies camera ONLY (character keeps farming!) · Right-Click drag to look")
	else
		if cam then
			cam.CameraType = Enum.CameraType.Custom
			local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
			if hum then cam.CameraSubject = hum end
		end
	end
	if paintFreeCamSwitch then paintFreeCamSwitch() end
end
paintFreeCamSwitch = makeSwitch(moveCard, 6, "Free Cam (F6 · Independent Camera)", function() return CFG.FREE_CAM end, function(v) setFreeCam(v) end)

local tpCard = makeCard(moveR, 1, "Field Teleport")
local fieldSelBtn = makeActionBtn(tpCard, 1, "Field: " .. FIELD_LIST[selectedFieldIdx], C.CardAlt, function() end)
makeActionBtn(tpCard, 2, "Teleport to Selected Field", C.Blue, function()
	local fname = FIELD_LIST[selectedFieldIdx]
	local fz = workspace:FindFirstChild("FlowerZones")
	local z = fz and fz:FindFirstChild(fname)
	local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
	if z and z:IsA("BasePart") and hrp then
		hrp.CFrame = z.CFrame + Vector3.new(0, 5, 0)
		notify("Field Teleport", "Teleported to " .. fname)
	end
end)

local srvCard = makeCard(moveR, 2, "Server & Safety")
makeSwitch(srvCard, 1, "Anti-AFK (20m idle guard)", function() return CFG.ANTI_AFK end, function(v) CFG.ANTI_AFK = v end)
makeSwitch(srvCard, 2, "Anti-Stuck (Hop over Gift Boxes/Walls)", function() return CFG.ANTI_STUCK end, function(v) CFG.ANTI_STUCK = v end)
makeActionBtn(srvCard, 3, "Hot-Reload Latest Companion", C.AmberDim, function()
	notify("BSS Companion", "Fetching latest commit from GitHub...")
	task.spawn(function()
		local sha = nil
		pcall(function()
			local atom = game:HttpGet("https://github.com/MatTew-png/bss-personal-hub/commits/main.atom?t=" .. tostring(os.time()))
			if type(atom) == "string" then
				sha = string.match(atom, "Commit/([0-9a-fA-F]+)")
			end
		end)
		local url = (sha and #sha == 40)
			and ("https://raw.githubusercontent.com/MatTew-png/bss-personal-hub/" .. sha .. "/dist/BSSCompanion.lua")
			or ("https://raw.githubusercontent.com/MatTew-png/bss-personal-hub/main/dist/BSSCompanion.lua?t=" .. tostring(os.time()))
		local ok, src = pcall(function() return game:HttpGet(url) end)
		if ok and type(src) == "string" and #src > 100 then
			local fn = loadstring(src)
			if type(fn) == "function" then fn() end
		end
	end)
end)
makeActionBtn(srvCard, 4, "Rejoin Current Server", C.CardAlt, function()
	pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer) end)
end)

local crabCard = makeCard(moveL, 2, "Smart Coconut Crab (100% Winrate)")
local crabStatusLbl = makeLabel(crabCard, 1, "Status: Idle (Pause Atlas Autofarm while fighting Crab)", C.Dim, 12)
local crabToggleBtn = makeActionBtn(crabCard, 2, "Start Smart Coconut Crab", C.Green, function() end)
makeLabel(crabCard, 3, "Priority: 1) Stay in Coconut Field bounds (no HP reset) -> 2) Hover +14.5 studs above claws (0 claw dmg) -> 3) Sidestep hostile WarningDisks -> 4) Auto-Loot sweep on kill.", C.Muted, 11)

-- Smart Coconut Crab Priority Engine
local smartCrabActive = false
local crabPlatform = nil

local function destroyCrabPlatform()
	if crabPlatform and crabPlatform.Parent then
		pcall(function() crabPlatform:Destroy() end)
	end
	crabPlatform = nil
end

local function findCoconutCrabModel()
	local monsters = workspace:FindFirstChild("Monsters")
	if not monsters then return nil end
	for _, m in ipairs(monsters:GetChildren()) do
		if string.find(m.Name, "Coconut Crab", 1, true) then
			return m
		end
	end
	return nil
end

local function getHostileWarningDisks(fieldPos, halfX, halfZ)
	local dangers = {}
	local pf = workspace:FindFirstChild("Particles")
	if not pf then return dangers end
	for _, obj in ipairs(pf:GetChildren()) do
		if obj:IsA("BasePart") and (obj.Name == "WarningDisk" or string.find(obj.Name, "Warning", 1, true)) then
			local p = obj.Position
			if math.abs(p.X - fieldPos.X) <= halfX + 20 and math.abs(p.Z - fieldPos.Z) <= halfZ + 20 then
				-- Only bright RED WarningDisks are hostile (never dodge green/blue/purple friendly/combo/meteor disks!)
				if classifyWarningDisk(obj) == "hostile" then
					local rad = math.max(obj.Size.X, obj.Size.Z) * 0.5 + 7.5
					table.insert(dangers, { x = p.X, z = p.Z, r = rad })
				end
			end
		end
	end
	return dangers
end

local function pickSafestPoint(fieldPos, safeHalfX, safeHalfZ, dangers, crabPos)
	local bestX, bestZ = fieldPos.X, fieldPos.Z
	local bestScore = -1e9
	for ix = -2, 2 do
		for iz = -2, 2 do
			local cx = fieldPos.X + (ix / 2) * safeHalfX
			local cz = fieldPos.Z + (iz / 2) * safeHalfZ
			local minDangerMargin = 1e6
			for _, d in ipairs(dangers) do
				local dist = math.sqrt((cx - d.x) ^ 2 + (cz - d.z) ^ 2) - d.r
				if dist < minDangerMargin then minDangerMargin = dist end
			end
			local crabBonus = 0
			if crabPos then
				crabBonus = math.min(40, math.sqrt((cx - crabPos.X) ^ 2 + (cz - crabPos.Z) ^ 2)) * 0.15
			end
			local score = minDangerMargin + crabBonus
			if score > bestScore then
				bestScore = score
				bestX, bestZ = cx, cz
			end
		end
	end
	return bestX, bestZ
end

table.insert(connections, crabToggleBtn.Activated:Connect(function()
	if smartCrabActive then
		smartCrabActive = false
		destroyCrabPlatform()
		crabToggleBtn.BackgroundColor3 = C.Green
		crabToggleBtn.Text = "Start Smart Coconut Crab"
		crabStatusLbl.Text = "Status: Stopped"
		return
	end
	local fz = workspace:FindFirstChild("FlowerZones")
	local cocoField = fz and fz:FindFirstChild("Coconut Field")
	if not cocoField or not cocoField:IsA("BasePart") then
		crabStatusLbl.Text = "Status: Coconut Field not found!"
		return
	end

	smartCrabActive = true
	crabToggleBtn.BackgroundColor3 = C.Red
	crabToggleBtn.Text = "Stop Smart Coconut Crab"
	crabStatusLbl.Text = "Status: Engaging Coconut Crab (Safe Hover)..."

	task.spawn(function()
		local fPos = cocoField.Position
		local halfX = cocoField.Size.X * 0.5
		local halfZ = cocoField.Size.Z * 0.5
		local safeHalfX = math.max(8, halfX * 0.45)
		local safeHalfZ = math.max(8, halfZ * 0.45)
		local fieldTopY = fPos.Y + cocoField.Size.Y * 0.5
		local hoverY = fieldTopY + 25.0

		destroyCrabPlatform()
		crabPlatform = make("Part", {
			Name = "BSSCompanion_CrabSafePlatform",
			Size = Vector3.new(10, 1, 10),
			Anchored = true,
			CanCollide = true,
			Transparency = 0.82,
			Color = C.Amber,
			Material = Enum.Material.Neon,
			CFrame = CFrame.new(fPos.X, hoverY, fPos.Z),
		}, workspace)

		local curX, curZ = fPos.X, fPos.Z
		local seenAlive = false
		local missingSince = nil

		pcall(function()
			while running and smartCrabActive do
				local char = LocalPlayer.Character
				local hrp = char and char:FindFirstChild("HumanoidRootPart")
				local hum = char and char:FindFirstChildOfClass("Humanoid")
				if not hrp or not hum or hum.Health <= 0 then
					seenAlive = false
					missingSince = nil
					crabStatusLbl.Text = "Status: Waiting for character..."
					task.wait(0.5)
				else
					local crabModel = findCoconutCrabModel()
					if crabModel then
						seenAlive = true
						missingSince = nil
						local crabHum = crabModel:FindFirstChildOfClass("Humanoid")
						local crabPos = nil
						pcall(function()
							local cf = crabModel:GetBoundingBox()
							crabPos = cf.Position
						end)

						-- Priority 2: Scan hostile WarningDisks + keep horizontal distance > 28 studs from Crab
						local dangers = getHostileWarningDisks(fPos, halfX, halfZ)
						local inDanger = false
						for _, d in ipairs(dangers) do
							if math.sqrt((curX - d.x) ^ 2 + (curZ - d.z) ^ 2) < d.r then
								inDanger = true
								break
							end
						end
						local tooCloseToCrab = crabPos and (math.sqrt((curX - crabPos.X) ^ 2 + (curZ - crabPos.Z) ^ 2) < 28) or false

						if inDanger or tooCloseToCrab then
							curX, curZ = pickSafestPoint(fPos, safeHalfX, safeHalfZ, dangers, crabPos)
							crabStatusLbl.Text = inDanger
								and string.format("Status: Dodging Coconut! (%d active)", #dangers)
								or "Status: Moving away from Crab..."
						else
							local hpTxt = crabHum and fmtNum(crabHum.Health) or "Alive"
							crabStatusLbl.Text = string.format("Status: Safe Hover (+24) | Crab HP: %s", hpTxt)
						end

						-- Priority 1: Enforce Coconut Field bounds + Hover Platform (+24 studs, ZERO ground dip!)
						curX = math.clamp(curX, fPos.X - safeHalfX, fPos.X + safeHalfX)
						curZ = math.clamp(curZ, fPos.Z - safeHalfZ, fPos.Z + safeHalfZ)
						if crabPlatform then
							crabPlatform.CFrame = CFrame.new(curX, hoverY, curZ)
						end
						local distXZ = math.sqrt((hrp.Position.X - curX) ^ 2 + (hrp.Position.Z - curZ) ^ 2)
						if distXZ > 3.0 or hrp.Position.Y < hoverY + 0.5 or hrp.Position.Y > hoverY + 7 then
							hrp.AssemblyLinearVelocity = Vector3.zero
							hrp.CFrame = CFrame.new(curX, hoverY + 3.2, curZ)
						end
					elseif seenAlive then
						-- Confirm Crab is actually dead (missing for >= 2.0s while we are alive in Coconut Field)
						if not missingSince then missingSince = os.clock() end
						if (os.clock() - missingSince) >= 2.0 then
							crabStatusLbl.Text = "Status: Crab defeated! Sweeping loot..."
							notify("Smart Coconut Crab", "Coconut Crab defeated! Collecting loot...")
							destroyCrabPlatform()
							local tEnd = os.clock() + 9
							while running and smartCrabActive and os.clock() < tEnd do
								local colFolder = workspace:FindFirstChild("Collectibles")
								local swept = false
								if colFolder and hrp and hrp.Parent then
									for _, tok in ipairs(colFolder:GetChildren()) do
										if tok:IsA("BasePart") and tok.Transparency < 0.9 then
											local tp = tok.Position
											if math.abs(tp.X - fPos.X) <= halfX + 6 and math.abs(tp.Z - fPos.Z) <= halfZ + 6 and math.abs(tp.Y - fieldTopY) <= 12 then
												hrp.CFrame = CFrame.new(tp.X, fieldTopY + 3, tp.Z)
												swept = true
												task.wait(0.08)
											end
										end
									end
								end
								if not swept then task.wait(0.25) end
							end
							crabStatusLbl.Text = "Status: Victory! Loot collected."
							break
						end
					else
						-- Stand on hover platform inside Coconut Field to safely trigger Crab spawn
						if crabPlatform then
							crabPlatform.CFrame = CFrame.new(fPos.X, hoverY, fPos.Z)
						end
						hrp.AssemblyLinearVelocity = Vector3.zero
						hrp.CFrame = CFrame.new(fPos.X, hoverY + 3.2, fPos.Z)
						crabStatusLbl.Text = "Status: Waiting for Coconut Crab spawn..."
						task.wait(0.6)
					end
				end
				task.wait(0.08)
			end
		end)

		smartCrabActive = false
		destroyCrabPlatform()
		crabToggleBtn.BackgroundColor3 = C.Green
		crabToggleBtn.Text = "Start Smart Coconut Crab"
	end)
end))

local antHoverCard = makeCard(moveR, 3, "Ant Challenge Hover Mode (Safe)")
local antHoverStatusLbl = makeLabel(antHoverCard, 1, "Status: Idle (Start Ant Challenge, then hover above ground ants)", C.Dim, 12)
local antHoverBtn = makeActionBtn(antHoverCard, 2, "Start Ant Challenge Hover", C.Blue, function() end)
makeLabel(antHoverCard, 3, "Floats +13.5 studs above Ant Field floor (ground ants cannot touch you) and dodges Flying Ants horizontally while your bees rack up score!", C.Muted, 11)

local antHoverActive = false
local antPlatform = nil
local function destroyAntPlatform()
	if antPlatform and antPlatform.Parent then pcall(function() antPlatform:Destroy() end) end
	antPlatform = nil
end

table.insert(connections, antHoverBtn.Activated:Connect(function()
	if antHoverActive then
		antHoverActive = false
		destroyAntPlatform()
		antHoverBtn.BackgroundColor3 = C.Blue
		antHoverBtn.Text = "Start Ant Challenge Hover"
		antHoverStatusLbl.Text = "Status: Stopped"
		return
	end
	antHoverActive = true
	antHoverBtn.BackgroundColor3 = C.Red
	antHoverBtn.Text = "Stop Ant Challenge Hover"
	notify("Ant Hover ON", "Enter Ant Challenge — character will float safely above ants!")
	task.spawn(function()
		pcall(function()
			while running and antHoverActive do
				local fz = workspace:FindFirstChild("FlowerZones")
				local antZone = fz and fz:FindFirstChild("Ant Field")
				local char = LocalPlayer.Character
				local hrp = char and char:FindFirstChild("HumanoidRootPart")
				local hum = char and char:FindFirstChildOfClass("Humanoid")
				if not antZone or not hrp or not hum or hum.Health <= 0 then
					antHoverStatusLbl.Text = "Status: Waiting for character..."
					task.wait(0.4)
				else
					local fPos = antZone.Position
					local halfX = antZone.Size.X * 0.42
					local halfZ = antZone.Size.Z * 0.42
					local rel = antZone.CFrame:PointToObjectSpace(hrp.Position)
					local inAntField = (math.abs(rel.X) <= antZone.Size.X * 0.55 and math.abs(rel.Z) <= antZone.Size.Z * 0.55)
					if not inAntField then
						destroyAntPlatform()
						antHoverStatusLbl.Text = "Status: Waiting to enter Ant Field..."
						task.wait(0.4)
					else
						local hoverY = fPos.Y + antZone.Size.Y * 0.5 + 13.5
						if not antPlatform or not antPlatform.Parent then
							antPlatform = Instance.new("Part")
							antPlatform.Name = "BSSAntHoverPlatform"
							antPlatform.Size = Vector3.new(12, 1, 12)
							antPlatform.Anchored = true
							antPlatform.CanCollide = true
							antPlatform.Transparency = 0.85
							antPlatform.Material = Enum.Material.ForceField
							antPlatform.Color = Color3.fromRGB(59, 130, 246)
							antPlatform.Parent = workspace
						end
						local targetX, targetZ = fPos.X, fPos.Z
						local flyingThreat = Vector3.zero
						local flyingCnt = 0
						local monsters = workspace:FindFirstChild("Monsters")
						if monsters then
							for _, m in ipairs(monsters:GetChildren()) do
								if string.find(string.lower(m.Name), "flying ant", 1, true) then
									local mp = m:IsA("Model") and (m.PrimaryPart or m:FindFirstChild("HumanoidRootPart") or m:FindFirstChildWhichIsA("BasePart")) or (m:IsA("BasePart") and m)
									if mp then
										local diff = Vector3.new(hrp.Position.X - mp.Position.X, 0, hrp.Position.Z - mp.Position.Z)
										if diff.Magnitude < 16 and diff.Magnitude > 0.05 then
											flyingThreat += diff.Unit * (16 - diff.Magnitude)
											flyingCnt += 1
										end
									end
								end
							end
						end
						if flyingCnt > 0 then
							local d = flyingThreat.Unit
							targetX = math.clamp(hrp.Position.X + d.X * 15, fPos.X - halfX, fPos.X + halfX)
							targetZ = math.clamp(hrp.Position.Z + d.Z * 15, fPos.Z - halfZ, fPos.Z + halfZ)
							antHoverStatusLbl.Text = "Status: Hovering + Dodging " .. tostring(flyingCnt) .. " Flying Ant(s)!"
						else
							local t = os.clock() * 0.8
							targetX = fPos.X + math.cos(t) * math.min(12, halfX * 0.6)
							targetZ = fPos.Z + math.sin(t) * math.min(8, halfZ * 0.5)
							antHoverStatusLbl.Text = "Status: Hovering safely (+13.5 studs) in Ant Field"
						end
						antPlatform.CFrame = CFrame.new(targetX, hoverY, targetZ)
						hrp.AssemblyLinearVelocity = Vector3.zero
						hrp.CFrame = CFrame.new(targetX, hoverY + 3.1, targetZ)
						task.wait(0.10)
					end
				end
			end
		end)
		antHoverActive = false
		destroyAntPlatform()
		antHoverBtn.BackgroundColor3 = C.Blue
		antHoverBtn.Text = "Start Ant Challenge Hover"
	end)
end))

-- ---------- TAB 6: ATLAS GUIDE ----------
local atlasCardL = makeCard(atlasL, 1, "Atlas v1.0 Auto-Max Preset (1-Click)")
makeActionBtn(atlasCardL, 1, "Copy Atlas v1.0 Auto-Max JSON", C.AmberDim, function()
	task.spawn(function()
		local ok, body = pcall(function()
			return game:HttpGet("https://raw.githubusercontent.com/MatTew-png/bss-personal-hub/main/dist/atlas_v1_auto_max.json?t=" .. tostring(os.time()))
		end)
		if ok and type(body) == "string" and #body > 100 then
			if type(setclipboard) == "function" then
				setclipboard(body)
				notify("Atlas Preset Copied!", "Paste into Atlas -> Config -> Import Config and press Enter")
			else
				notify("Clipboard Unavailable", "Use dist/atlas_v1_auto_max.json from GitHub")
			end
		else
			notify("Download Failed", "Could not fetch atlas_v1_auto_max.json")
		end
	end)
end)
makeLabel(atlasCardL, 2, table.concat({
	"- Farming: Pine Tree Forest + Bubble Mask + Auto Convert (98%)",
	"- Quests: ALL 13 NPCs + Beesmas/Xmas Event Quests + Auto Claim",
	"- Minigames: All 5 Memory Matches (Basic/Mega/Night/Extreme/Winter)",
	"- Toys: All 9 Free Dispensers + All Beesmas Toys + Nectar Planters",
}, "\n"), C.Text, 12)

local atlasCardR = makeCard(atlasR, 1, "Atlas BSS (Combat + Planters + Toys)")
makeLabel(atlasCardR, 1, table.concat({
	"- Combat -> Wait For Baby Love + King Beetle + Tunnel Bear + Coconut Crab",
	"- Planters -> Cycle Blue Clay / Red Clay / Plastic for Comforting + Motivating + Satisfying",
	"- Toys -> Auto Toys + Glue Dispenser + Wealth Clock + Memory Match",
	"- Settings -> Use Red Cannon + Use Glider + Auto Rejoin",
}, "\n"), C.Text, 12)

-- =========================================================
-- WIRE DYNAMIC BUTTONS & HIVE/BLENDER ACTIONS
-- =========================================================
table.insert(connections, feedFoodBtn.Activated:Connect(function()
	feedFoodIdx = (feedFoodIdx % #FOOD_LIST) + 1
	CFG.FEED_FOOD = FOOD_LIST[feedFoodIdx]
	feedFoodBtn.Text = "Food: " .. CFG.FEED_FOOD
	saveCfg()
end))
table.insert(connections, recipeBtn.Activated:Connect(function()
	recipeIdx = (recipeIdx % #RECIPE_LIST) + 1
	CFG.BLENDER_RECIPE = RECIPE_LIST[recipeIdx]
	recipeBtn.Text = "Recipe: " .. CFG.BLENDER_RECIPE
	saveCfg()
end))
table.insert(connections, fieldSelBtn.Activated:Connect(function()
	selectedFieldIdx = (selectedFieldIdx % #FIELD_LIST) + 1
	fieldSelBtn.Text = "Field: " .. FIELD_LIST[selectedFieldIdx]
end))

local function setHiveStatus(msg)
	hiveStatusMsg = msg
	hiveStatusLbl.Text = "Status: " .. msg
end

local function updateRollSlotLabel()
	if #rollCandidates == 0 then
		rollSlotLbl.Text = "Target slot: No ungifted slots found"
		return
	end
	if rollSlotIndex > #rollCandidates then rollSlotIndex = 1 end
	local c = rollCandidates[rollSlotIndex]
	rollSlotLbl.Text = string.format("Slot [%d/%d]: (%d,%d) %s Lv.%d", rollSlotIndex, #rollCandidates, c.x, c.y, c.type, c.lvl)
end

table.insert(connections, rollNextBtn.Activated:Connect(function()
	if #rollCandidates > 0 then
		rollSlotIndex = (rollSlotIndex % #rollCandidates) + 1
		updateRollSlotLabel()
	end
end))

-- Auto Mutate Bees State & Logic (Verified against ReplicatedStorage.BeeStats.BeeMutations -> cell.Mutas)
local mutateSlotIndex = 0 -- 0 = Auto (Next Unmutated Bee), 1..N = Specific cell index
local mutateAllCells = {}
local function getCellMutationLabel(stats, x, y)
	local hc = stats and stats.Honeycomb
	if type(hc) ~= "table" then return nil, nil end
	local col = hc[x] or hc[tostring(x)]
	local cell = type(col) == "table" and (col[y] or col[tostring(y)]) or nil
	if type(cell) ~= "table" or type(cell.Mutas) ~= "table" then return nil, nil end
	for k, v in pairs(cell.Mutas) do
		local grp = tostring(k)
		if BeeMutationsMod and type(BeeMutationsMod.GetMutationDef) == "function" then
			local okD, def = pcall(BeeMutationsMod.GetMutationDef, k)
			if okD and type(def) == "table" and def.Group then grp = tostring(def.Group) end
		end
		return grp, k
	end
	return nil, nil
end

local function updateMutateSlotLabel()
	if mutateSlotIndex == 0 or #mutateAllCells == 0 then
		mutateSlotLbl.Text = "Target bee: Auto (Next Unmutated Bee)"
		return
	end
	if mutateSlotIndex > #mutateAllCells then mutateSlotIndex = 0; mutateSlotLbl.Text = "Target bee: Auto (Next Unmutated Bee)"; return end
	local c = mutateAllCells[mutateSlotIndex]
	local mGrp = getCellMutationLabel(getStats(), c.x, c.y)
	mutateSlotLbl.Text = string.format("Slot [%d/%d]: (%d,%d) %s Lv.%d [%s]", mutateSlotIndex, #mutateAllCells, c.x, c.y, c.type, c.lvl, mGrp or "No Mut")
end

table.insert(connections, mutateSlotBtn.Activated:Connect(function()
	local stats = getStats()
	mutateAllCells = getHiveCells(stats)
	if #mutateAllCells == 0 then mutateSlotIndex = 0 else mutateSlotIndex = (mutateSlotIndex + 1) % (#mutateAllCells + 1) end
	updateMutateSlotLabel()
end))

table.insert(connections, mutateGoalBtn.Activated:Connect(function()
	mutateTargetIdx = (mutateTargetIdx % #MUTATE_TARGETS) + 1
	CFG.MUTATE_TARGET = MUTATE_TARGETS[mutateTargetIdx]
	mutateGoalBtn.Text = "Want Mutation: " .. CFG.MUTATE_TARGET
	saveCfg()
end))

table.insert(connections, mutateStartBtn.Activated:Connect(function()
	if hiveJobActive then
		hiveJobActive = false
		setHiveStatus("Stopping Auto Mutate...")
		return
	end
	hiveJobActive = true
	mutateStartBtn.BackgroundColor3 = C.Red
	mutateStartBtn.Text = "Stop Auto Mutate"
	task.spawn(function()
		pcall(function()
			local stats = getStats()
			if not stats then return end
			mutateAllCells = getHiveCells(stats)
			local targetCell = nil
			if mutateSlotIndex > 0 and mutateSlotIndex <= #mutateAllCells then
				targetCell = mutateAllCells[mutateSlotIndex]
			else
				for _, c in ipairs(mutateAllCells) do
					local mGrp = getCellMutationLabel(stats, c.x, c.y)
					if not mGrp then targetCell = c; break end
				end
				if not targetCell and #mutateAllCells > 0 then targetCell = mutateAllCells[1] end
			end
			if not targetCell then
				setHiveStatus("Auto Mutate: No hive bees found!")
				return
			end

			local want = CFG.MUTATE_TARGET
			local tx, ty = targetCell.x, targetCell.y
			local initGrp, initKey = getCellMutationLabel(stats, tx, ty)

			-- Step 1: Feed 1 Neonberry first for 4x Bitterberry mutation chance!
			if CFG.MUTATE_USE_NEON and getEggCount(stats, "Neonberry") >= 1 then
				setHiveStatus(string.format("Mutating (%d,%d) %s: Feeding 1 Neonberry...", tx, ty, targetCell.type))
				local nc, okN, nhc = Events.ClientCall("ConstructHiveCellFromEgg", tx, ty, "Neonberry", 1, false, nil)
				if okN then
					pcall(function()
						ClientStatCache:Set({ "Eggs", "Neonberry" }, nc)
						if type(nhc) == "table" then ClientStatCache:Set("Honeycomb", nhc) end
					end)
				end
				task.wait(0.35)
			end

			-- Step 2: Feed Bitterberries in batches of 10 until target mutation lands!
			local fedTotal = 0
			while running and hiveJobActive do
				stats = getStats()
				if not stats then break end
				local curGrp, curKey = getCellMutationLabel(stats, tx, ty)
				local matched = false
				if curGrp then
					if want == "Any" then
						matched = (initKey == nil) or (fedTotal > 0 and curKey ~= initKey)
					else
						matched = (string.lower(curGrp) == string.lower(want))
					end
				end
				if matched then
					local msg = string.format("Mutated (%d,%d) %s -> %s! (%d Bitterberries)", tx, ty, targetCell.type, tostring(curGrp), fedTotal)
					setHiveStatus(msg)
					notify("Auto Mutate Success!", msg)
					updateMutateSlotLabel()
					break
				end

				local bbOwned = getEggCount(stats, "Bitterberry")
				if bbOwned < 1 then
					setHiveStatus("Stopped: Out of Bitterberries! (" .. fedTotal .. " used)")
					notify("Auto Mutate Stopped", "Out of Bitterberries!")
					break
				end
				local batch = math.min(10, bbOwned)
				setHiveStatus(string.format("Mutating (%d,%d) %s -> %s (%d BB used, %d left)", tx, ty, targetCell.type, want, fedTotal, bbOwned))
				local nc, okB, nhc = Events.ClientCall("ConstructHiveCellFromEgg", tx, ty, "Bitterberry", batch, false, nil)
				if okB then
					fedTotal += batch
					pcall(function()
						ClientStatCache:Set({ "Eggs", "Bitterberry" }, nc)
						if type(nhc) == "table" then ClientStatCache:Set("Honeycomb", nhc) end
					end)
				else
					setHiveStatus("Mutate failed (stand closer to your hive!)")
					break
				end
				task.wait(0.35)
			end
		end)
		hiveJobActive = false
		mutateStartBtn.BackgroundColor3 = C.Green
		mutateStartBtn.Text = "Start Auto Mutate"
	end)
end))

local function pickDiamondMaskRecipe(stats)
	if not stats then return nil, 0 end
	local rj = getEggCount(stats, "RoyalJelly")
	local oil = getEggCount(stats, "Oil")
	local blueE = getEggCount(stats, "BlueExtract")
	local glit = getEggCount(stats, "Glitter")
	local sf = getEggCount(stats, "SunflowerSeed")
	local bb = getEggCount(stats, "Blueberry")
	local mc = getEggCount(stats, "MoonCharm")
	local mb = getEggCount(stats, "MagicBean")

	if oil < 150 and sf >= 50 and rj >= 10 then
		local maxC = math.min(CFG.BLENDER_COUNT, 150 - oil, math.floor(sf / 50), math.floor(rj / 10))
		if maxC >= 1 then return "Oil", maxC end
	end
	if blueE < 250 and bb >= 50 and rj >= 10 then
		local maxC = math.min(CFG.BLENDER_COUNT, 250 - blueE, math.floor(bb / 50), math.floor(rj / 10))
		if maxC >= 1 then return "BlueExtract", maxC end
	end
	if glit < 100 and mc >= 25 and mb >= 1 then
		local maxC = math.min(CFG.BLENDER_COUNT, 100 - glit, math.floor(mc / 25), mb)
		if maxC >= 1 then return "Glitter", maxC end
	end
	return nil, 0
end

local function placeBlenderOrderOnce()
	local targetRecipe = CFG.BLENDER_RECIPE
	local targetCount = CFG.BLENDER_COUNT
	if targetRecipe == "AUTO (Diamond Mask)" then
		local autoR, autoC = pickDiamondMaskRecipe(getStats())
		if not autoR then
			blenderStatusMsg = "AUTO: Waiting for fruits/MoonCharm"
			blenderStatusLbl.Text = "Status: " .. blenderStatusMsg
			return false
		end
		targetRecipe, targetCount = autoR, autoC
	end
	local ok, res = pcall(function()
		return Events.ClientCall("BlenderCommand", "PlaceOrder", {
			Recipe = targetRecipe,
			Count = targetCount,
		})
	end)
	if ok and res then
		pcall(function() ClientStatCache:Set("BlenderState", res) end)
		blenderStatusMsg = string.format("Ordered %s x%d", targetRecipe, targetCount)
		blenderStatusLbl.Text = "Status: " .. blenderStatusMsg
		return true
	end
	blenderStatusMsg = "Failed (Blender busy or missing mats)"
	blenderStatusLbl.Text = "Status: " .. blenderStatusMsg
	return false
end
table.insert(connections, blenderNowBtn.Activated:Connect(function()
	task.spawn(placeBlenderOrderOnce)
end))

table.insert(connections, feedStartBtn.Activated:Connect(function()
	if hiveJobActive then
		hiveJobActive = false
		setHiveStatus("Stopping...")
		return
	end
	hiveJobActive = true
	feedStartBtn.BackgroundColor3 = C.Red
	feedStartBtn.Text = "Stop Auto Level"
	task.spawn(function()
		pcall(function()
			while running and hiveJobActive do
				local stats = getStats()
				if not stats then break end
				local food = CFG.FEED_FOOD
				local owned = getEggCount(stats, food)
				local keepMin = (food == "Treat") and 0 or CFG.KEEP_CRAFT_FRUIT
				local avail = owned - keepMin
				if avail < 10 then
					setHiveStatus(string.format("Stopped: %s left %d (reserved %d)", food, owned, keepMin))
					break
				end
				local cells = getHiveCells(stats)
				local lowest = nil
				for _, c in ipairs(cells) do
					if c.lvl < CFG.FEED_TARGET_LV then
						if not lowest or c.lvl < lowest.lvl or (c.lvl == lowest.lvl and c.bond < lowest.bond) then
							lowest = c
						end
					end
				end
				if not lowest then
					setHiveStatus("All bees reached Lv." .. CFG.FEED_TARGET_LV .. "!")
					notify("Hive Auto-Level", "All bees reached Lv." .. CFG.FEED_TARGET_LV)
					break
				end
				local amt = math.min(CFG.FEED_BATCH, avail)
				setHiveStatus(string.format("Feeding %d %s -> (%d,%d) %s Lv.%d", amt, food, lowest.x, lowest.y, lowest.type, lowest.lvl))
				local newCnt, resOk, newHc = Events.ClientCall("ConstructHiveCellFromEgg", lowest.x, lowest.y, food, amt, false, nil)
				if resOk then
					pcall(function()
						ClientStatCache:Set({ "Eggs", food }, newCnt)
						if type(newHc) == "table" then ClientStatCache:Set("Honeycomb", newHc) end
					end)
				else
					setHiveStatus("Feed failed (stand closer to hive)")
					break
				end
				task.wait(0.32)
			end
		end)
		hiveJobActive = false
		feedStartBtn.BackgroundColor3 = C.Green
		feedStartBtn.Text = "Start Auto Level"
	end)
end))

table.insert(connections, rollStartBtn.Activated:Connect(function()
	if hiveJobActive then
		hiveJobActive = false
		setHiveStatus("Stopping roller...")
		return
	end
	local target = rollCandidates[rollSlotIndex]
	if not target then
		setHiveStatus("No ungifted slots found")
		return
	end
	hiveJobActive = true
	rollStartBtn.BackgroundColor3 = C.Red
	rollStartBtn.Text = "Stop Roller"
	task.spawn(function()
		local tries = 0
		pcall(function()
			while running and hiveJobActive do
				local stats = getStats()
				if not stats then break end
				local cell = HoneycombFileTools.GetBeeFile(stats.Honeycomb, target.x, target.y)
				if not cell then break end
				local isG = false
				pcall(function() isG = BeeStats.HasTrait(cell, "Gifted") == true end)
				if isG then
					setHiveStatus("Gifted " .. tostring(cell.Type) .. " rolled! (" .. tries .. " tries)")
					notify("Gifted Stop!", "Rolled Gifted " .. tostring(cell.Type) .. " at (" .. target.x .. "," .. target.y .. ")")
					break
				end
				local useItem = (cell.Type == "Basic") and "RoyalJelly" or "Basic"
				if getEggCount(stats, useItem) <= 0 then
					setHiveStatus("Stopped: out of " .. useItem)
					break
				end
				tries += 1
				setHiveStatus(string.format("Roll #%d: %s -> (%d,%d)", tries, useItem, target.x, target.y))
				local newCnt, resOk, newHc, newDisc = Events.ClientCall("ConstructHiveCellFromEgg", target.x, target.y, useItem, 1, false, nil)
				if resOk then
					pcall(function()
						ClientStatCache:Set({ "Eggs", useItem }, newCnt)
						if type(newHc) == "table" then ClientStatCache:Set("Honeycomb", newHc) end
						if type(newDisc) == "table" then ClientStatCache:Set("DiscoveredBees", newDisc) end
					end)
				else
					setHiveStatus("Roll failed - stopped safely")
					break
				end
				task.wait(0.32)
			end
		end)
		hiveJobActive = false
		rollStartBtn.BackgroundColor3 = C.Blue
		rollStartBtn.Text = "Start Gifted Basic Roller"
	end)
end))

-- =========================================================
-- NAVIGATION, SEARCH & DRAGGING
-- =========================================================
local function selectTab(id)
	for tid, t in pairs(tabs) do
		local sel = (tid == id)
		t.page.Visible = sel
		t.btn.BackgroundColor3 = sel and C.CardAlt or C.Sidebar
		t.btn.TextColor3 = sel and C.Amber or C.Dim
		t.bar.Visible = sel
		if sel then pageTitleLbl.Text = t.label end
	end
end
for tid, t in pairs(tabs) do
	table.insert(connections, t.btn.Activated:Connect(function() selectTab(tid) end))
end

table.insert(connections, searchBox:GetPropertyChangedSignal("Text"):Connect(function()
	local q = string.lower(searchBox.Text or "")
	for _, entry in ipairs(allCards) do
		entry.frame.Visible = (#q == 0) or (string.find(entry.key, q, 1, true) ~= nil)
	end
end))

local function makeDraggable(handle, target, onClickNoDrag)
	local dragging, moved = false, false
	local dragStart, startPos = Vector2.zero, UDim2.new()
	table.insert(connections, handle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging, moved = true, false
			dragStart = Vector2.new(input.Position.X, input.Position.Y)
			startPos = target.Position
		end
	end))
	table.insert(connections, UserInputService.InputChanged:Connect(function(input)
		if not dragging then return end
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			local d = Vector2.new(input.Position.X, input.Position.Y) - dragStart
			if d.Magnitude > 5 then moved = true end
			if moved then
				target.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
			end
		end
	end))
	table.insert(connections, UserInputService.InputEnded:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
			dragging = false
			if not moved and onClickNoDrag then onClickNoDrag() end
		end
	end))
end
makeDraggable(topbar, panel, nil)
makeDraggable(sideBrand, panel, nil)
makeDraggable(hudHeader, statsHud, nil)
makeDraggable(miniPill, miniPill, function()
	miniPill.Visible = false
	panel.Visible = true
	panelScale.Scale = 0.95
	TweenService:Create(panelScale, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end)

local function hideToPill()
	panel.Visible = false
	miniPill.Visible = true
	saveCfg()
end
table.insert(connections, minBtn.Activated:Connect(hideToPill))
table.insert(connections, closeBtn.Activated:Connect(hideToPill))

table.insert(connections, UserInputService.InputBegan:Connect(function(input, gp)
	if gp or UserInputService:GetFocusedTextBox() then return end
	if input.KeyCode == Enum.KeyCode.F8 then
		if panel.Visible then hideToPill() else
			miniPill.Visible = false
			panel.Visible = true
			panelScale.Scale = 0.95
			TweenService:Create(panelScale, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		end
	elseif input.KeyCode == Enum.KeyCode.F7 then
		apply3DState(not CFG.DISABLE_3D)
	elseif input.KeyCode == Enum.KeyCode.F6 then
		setFreeCam(not CFG.FREE_CAM)
	end
end))

table.insert(connections, UserInputService.JumpRequest:Connect(function()
	if CFG.INF_JUMP then
		local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
		if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
	end
end))

table.insert(connections, LocalPlayer.Idled:Connect(function()
	if CFG.ANTI_AFK then
		pcall(function()
			VirtualUser:CaptureController()
			VirtualUser:ClickButton2(Vector2.new())
		end)
	end
end))

table.insert(connections, RunService.RenderStepped:Connect(function(dt)
	fpsFrames += 1
	local now = os.clock()
	if (now - fpsT0) >= 0.8 then
		lastFpsVal = math.floor(fpsFrames / (now - fpsT0) + 0.5)
		fpsFrames = 0
		fpsT0 = now
	end
	if CFG.SPEED_ON or CFG.JUMP_ON then
		local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			if CFG.SPEED_ON then hum.WalkSpeed = CFG.WALK_SPEED end
			if CFG.JUMP_ON then hum.JumpPower = CFG.JUMP_POWER end
		end
	end
	if CFG.FREE_CAM then
		local cam = workspace.CurrentCamera
		if cam then
			cam.CameraType = Enum.CameraType.Scriptable
			if UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
				UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
				local delta = UserInputService:GetMouseDelta()
				local curLoc = UserInputService:GetMouseLocation()
				if delta.Magnitude < 0.001 and freeCamLastMouse then
					delta = curLoc - freeCamLastMouse
				end
				freeCamLastMouse = curLoc
				freeCamYaw -= delta.X * 0.0045
				freeCamPitch = math.clamp(freeCamPitch - delta.Y * 0.0045, -1.48, 1.48)
			else
				if freeCamLastMouse ~= nil or UserInputService.MouseBehavior == Enum.MouseBehavior.LockCurrentPosition then
					UserInputService.MouseBehavior = Enum.MouseBehavior.Default
					freeCamLastMouse = nil
				end
			end
			if not UserInputService:GetFocusedTextBox() then
				local rot = CFrame.fromEulerAnglesYXZ(freeCamPitch, freeCamYaw, 0)
				local spd = freeCamKeys[Enum.KeyCode.LeftShift] and 115 or 48
				local mv = Vector3.zero
				if freeCamKeys[Enum.KeyCode.W] or freeCamKeys[Enum.KeyCode.Up] then mv += rot.LookVector end
				if freeCamKeys[Enum.KeyCode.S] or freeCamKeys[Enum.KeyCode.Down] then mv -= rot.LookVector end
				if freeCamKeys[Enum.KeyCode.D] or freeCamKeys[Enum.KeyCode.Right] then mv += rot.RightVector end
				if freeCamKeys[Enum.KeyCode.A] or freeCamKeys[Enum.KeyCode.Left] then mv -= rot.RightVector end
				if freeCamKeys[Enum.KeyCode.E] or freeCamKeys[Enum.KeyCode.Space] then mv += Vector3.new(0, 1, 0) end
				if freeCamKeys[Enum.KeyCode.Q] or freeCamKeys[Enum.KeyCode.LeftControl] then mv -= Vector3.new(0, 1, 0) end
				if mv.Magnitude > 0.01 then
					freeCamPos += mv.Unit * spd * math.clamp(dt or 0.016, 0.001, 0.1)
				end
				cam.CFrame = CFrame.new(freeCamPos) * rot
			else
				cam.CFrame = CFrame.new(freeCamPos) * CFrame.fromEulerAnglesYXZ(freeCamPitch, freeCamYaw, 0)
			end
		end
	end
end))

table.insert(connections, UserInputService.InputChanged:Connect(function(input, gp)
	if gp or not CFG.FREE_CAM then return end
	if input.UserInputType == Enum.UserInputType.MouseWheel then
		local rot = CFrame.fromEulerAnglesYXZ(freeCamPitch, freeCamYaw, 0)
		freeCamPos += rot.LookVector * (input.Position.Z * 10)
	end
end))

-- Fast Pro Loop: Smart Boss & Ant Dodge -> Play Anomalies -> Smart Catcher (Lobs/Stars/Coconuts/Precise) -> Bloom Petals
local petalCatchCount = 0
local proCatchCount = 0
local lastBeesmasPlantName = nil
table.insert(threads, task.spawn(function()
	while running do
		if not smartCrabActive and not antHoverActive then
			pcall(function()
				local char = LocalPlayer.Character
				local hrp = char and char:FindFirstChild("HumanoidRootPart")
				local hum = char and char:FindFirstChildOfClass("Humanoid")
				if not hrp or not hum or hum.Health <= 0 then return end

				local fName = getCurrentField()

				-- 0) Highest Priority: Smart Boss & Ant Challenge Dodge
				if CFG.SMART_BOSS_DODGE then
					local myPos = hrp.Position
					-- 0A) Ant Challenge Dodge (stay alive while letting Atlas sweep tokens!)
					if fName == "Ant Field" then
						local fz = workspace:FindFirstChild("FlowerZones")
						local antZone = fz and fz:FindFirstChild("Ant Field")
						local monsters = workspace:FindFirstChild("Monsters")
						if antZone and monsters then
							local fieldTopY = antZone.Position.Y + antZone.Size.Y * 0.5
							local threatVec = Vector3.zero
							local threatCount = 0
							for _, m in ipairs(monsters:GetChildren()) do
								if string.find(string.lower(m.Name), "ant", 1, true) then
									local mp = m:IsA("Model") and (m.PrimaryPart or m:FindFirstChild("HumanoidRootPart") or m:FindFirstChildWhichIsA("BasePart")) or (m:IsA("BasePart") and m)
									if mp then
										local diff = Vector3.new(myPos.X - mp.Position.X, 0, myPos.Z - mp.Position.Z)
										local d = diff.Magnitude
										if d < 13.5 and d > 0.05 then
											threatVec += diff.Unit * (13.5 - d)
											threatCount += 1
										end
									end
								end
							end
							if threatCount > 0 then
								local dodgeDir = threatVec.Unit
								local targetX = math.clamp(myPos.X + dodgeDir.X * 13, antZone.Position.X - antZone.Size.X * 0.44, antZone.Position.X + antZone.Size.X * 0.44)
								local targetZ = math.clamp(myPos.Z + dodgeDir.Z * 13, antZone.Position.Z - antZone.Size.Z * 0.44, antZone.Position.Z + antZone.Size.Z * 0.44)
								local dodgeY = (threatCount >= 3) and (fieldTopY + 10.0) or (fieldTopY + 4.2)
								hum.Jump = true
								hrp.AssemblyLinearVelocity = Vector3.zero
								hrp.CFrame = CFrame.new(targetX, dodgeY, targetZ)
								directorStatusLbl.Text = "Ant Dodge: Sidestepping " .. tostring(threatCount) .. " ants"
								return
							end
						end
					elseif fName ~= "At Hive / Moving" then
						-- 0B) Hostile RED WarningDisk Dodge ONLY (never dodges friendly green, blue combo, or purple meteor disks!)
						local particles = workspace:FindFirstChild("Particles")
						local fz = workspace:FindFirstChild("FlowerZones")
						local zone = fz and fz:FindFirstChild(fName)
						if particles and zone and zone:IsA("BasePart") then
							for _, obj in ipairs(particles:GetChildren()) do
								if obj:IsA("BasePart") and obj.Name == "WarningDisk" and obj.Transparency < 0.88 then
									if classifyWarningDisk(obj) == "hostile" then
										local rad = math.max(obj.Size.X, obj.Size.Z) * 0.5
										local diff = Vector3.new(myPos.X - obj.Position.X, 0, myPos.Z - obj.Position.Z)
										if diff.Magnitude < (rad + 3.5) then
											local dir = (diff.Magnitude > 0.1) and diff.Unit or Vector3.new(1, 0, 0)
											local safeX = math.clamp(obj.Position.X + dir.X * (rad + 7), zone.Position.X - zone.Size.X * 0.46, zone.Position.X + zone.Size.X * 0.46)
											local safeZ = math.clamp(obj.Position.Z + dir.Z * (rad + 7), zone.Position.Z - zone.Size.Z * 0.46, zone.Position.Z + zone.Size.Z * 0.46)
											hrp.AssemblyLinearVelocity = Vector3.zero
											hrp.CFrame = CFrame.new(safeX, zone.Position.Y + zone.Size.Y * 0.5 + 3.5, safeZ)
											directorStatusLbl.Text = "Boss Dodge: Evaded red hazard in " .. fName
											return
										end
									end
								end
							end
						end
					end
				end

				local cap = math.max(1, getCoreVal("Capacity"))
				local bagPct = getCoreVal("Pollen") / cap
				if bagPct >= 0.94 then return end

				-- 1) Play Anomalies Pro: Sunflower Beams / Bamboo Minigame (Unfinished only + 3D Token Claim) / Brambles (State=Up only)
				if CFG.CHASE_BEESMAS_PLANTS then
					local spPos, spName, spMode, orbitRad = findActiveAnomalyAction()
					if spPos then
						if spMode == "dodge" then
							hrp.AssemblyLinearVelocity = Vector3.zero
							hrp.CFrame = CFrame.new(spPos.X, spPos.Y, spPos.Z)
							directorStatusLbl.Text = "Anomaly Dodge: " .. tostring(spName)
							return
						elseif spMode == "claim3d" then
							-- Snap directly to exact 3D height of unlocked BambooMinigameToken to grab reward!
							hrp.AssemblyLinearVelocity = Vector3.zero
							hrp.CFrame = CFrame.new(spPos.X, spPos.Y, spPos.Z)
							directorStatusLbl.Text = "Anomaly Claim: " .. tostring(spName)
							return
						end
						if spName ~= lastBeesmasPlantName then
							lastBeesmasPlantName = spName
						end
						local distXZ = math.sqrt((spPos.X - hrp.Position.X) ^ 2 + (spPos.Z - hrp.Position.Z) ^ 2)
						if distXZ > 55 then
							hrp.AssemblyLinearVelocity = Vector3.zero
							hrp.CFrame = CFrame.new(spPos.X, spPos.Y + 2, spPos.Z)
						else
							-- Actively orbit in a tight circle around the shoot/bramble/beam so bees collect pollen & fill the Meter bar!
							local r = orbitRad or 6.5
							local ang = os.clock() * 2.4
							local goal = Vector3.new(spPos.X + math.cos(ang) * r, spPos.Y, spPos.Z + math.sin(ang) * r)
							hum:MoveTo(goal)
						end
						directorStatusLbl.Text = "Anomaly: " .. tostring(spName)
						return
					else
						lastBeesmasPlantName = nil
					end
				end

				-- 2) Smart Catcher Pro: Own Precise Crosshair / Own Coconut Combo / Own Beesmas Lobs (0.3s auto-blacklist!) / Stars & Meteors
				if CFG.SMART_CATCHER then
					local cPos, cType, fieldTopY, instantSnap, cObj = findPriorityCatchTarget(fName)
					if cPos then
						local distXZ = math.sqrt((cPos.X - hrp.Position.X) ^ 2 + (cPos.Z - hrp.Position.Z) ^ 2)
						if cObj and cType == "Lob" and distXZ <= 5.0 and cPos.Y <= fieldTopY + 8 then
							-- Touch-fail guard: if we stood on a Lob for 0.30s and server didn't let us catch it, it belongs to another player -> blacklist!
							local t0 = catchTouchStarted[cObj]
							if not t0 then
								catchTouchStarted[cObj] = os.clock()
							elseif (os.clock() - t0) >= 0.30 then
								ignoredCatchParts[cObj] = true
								catchTouchStarted[cObj] = nil
								return
							end
						end
						if distXZ > 3.5 then
							if instantSnap then
								hrp.AssemblyLinearVelocity = Vector3.zero
								hrp.CFrame = CFrame.new(cPos.X, fieldTopY + 3.0, cPos.Z)
								if cObj and cType == "Lob" and not catchTouchStarted[cObj] then
									catchTouchStarted[cObj] = os.clock()
								end
								proCatchCount += 1
								directorStatusLbl.Text = string.format("Smart Catcher: %s (#%d)", cType, proCatchCount)
							else
								hum:MoveTo(Vector3.new(cPos.X, fieldTopY + 2, cPos.Z))
							end
						end
						return
					end
				end

				-- 3) Optional: Auto-Catch Falling Bloom Petals
				if CFG.PETAL_CATCHER then
					local petal, fieldTopY = findLowestUncaughtPetal(fName)
					if petal and petal.Parent then
						local pp = petal.Position
						local distXZ = math.sqrt((pp.X - hrp.Position.X) ^ 2 + (pp.Z - hrp.Position.Z) ^ 2)
						if pp.Y <= fieldTopY + 15 and distXZ > 3 then
							hrp.AssemblyLinearVelocity = Vector3.zero
							hrp.CFrame = CFrame.new(pp.X, fieldTopY + 3.0, pp.Z)
							petalCatchCount += 1
							directorStatusLbl.Text = string.format("Petal Catcher: Caught in %s (#%d)", fName, petalCatchCount)
						elseif distXZ > 3 then
							hum:MoveTo(Vector3.new(pp.X, fieldTopY + 2, pp.Z))
						end
					end
				end
			end)
		end
		task.wait(0.10)
	end
end))

-- =========================================================
-- MAIN REFRESH + BACKGROUND AUTOMATIONS
-- =========================================================
local function refreshUI()
	local stats = getStats()
	local honey = getCoreVal("Honey")
	local pollen = getCoreVal("Pollen")
	local cap = math.max(1, getCoreVal("Capacity"))
	local pct = math.floor(math.clamp(pollen / cap, 0, 1) * 100 + 0.5)
	local elapsed = math.max(1, os.clock() - sessionStartTime)
	local earned = math.max(0, honey - sessionStartHoney)
	local rateHr = (earned / elapsed) * 3600
	local fieldName = getCurrentField()

	-- Comprehensive Live Activity Detector (Boss/Combat -> Puffshroom -> Toy/Event -> Hive Convert -> Field Quest -> General Farm)
	local liveQuestBanner = nil
	pcall(function()
		local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
		local pos = hrp and hrp.Position or nil

		-- 1) Nearby Boss / Monster Combat (within 45 studs)
		if pos then
			local monsters = workspace:FindFirstChild("Monsters")
			if monsters then
				local bestM, bestDist = nil, 45
				for _, m in ipairs(monsters:GetChildren()) do
					local mp = m.PrimaryPart or m:FindFirstChild("HumanoidRootPart") or m:FindFirstChildWhichIsA("BasePart")
					if mp then
						local d = (mp.Position - pos).Magnitude
						if d < bestDist then
							bestDist = d
							bestM = m.Name
						end
					end
				end
				if bestM then
					liveQuestBanner = "Combat: Fighting " .. bestM .. "\nField: " .. fieldName
				end
			end
		end

		-- 2) Active Puffshroom nearby (within 65 studs)
		if not liveQuestBanner and pos then
			local hap = workspace:FindFirstChild("Happenings")
			local puffs = hap and hap:FindFirstChild("Puffshrooms")
			if puffs then
				local bestP, bestDist = nil, 65
				for _, pf in ipairs(puffs:GetChildren()) do
					local pp = (pf:IsA("BasePart") and pf) or (pf:IsA("Model") and (pf.PrimaryPart or pf:FindFirstChildWhichIsA("BasePart")))
					if pp then
						local d = (pp.Position - pos).Magnitude
						if d < bestDist then
							bestDist = d
							bestP = pf.Name
						end
					end
				end
				if bestP then
					liveQuestBanner = "Event: Chasing Puffshroom (" .. bestP .. ")\nField: " .. fieldName
				end
			end
		end

		-- 2b) Active Falling Bloom Petal in current field
		if not liveQuestBanner and pos and fieldName ~= "At Hive / Moving" then
			local petal = findLowestUncaughtPetal(fieldName)
			if petal then
				liveQuestBanner = "Event: Catching Bloom Petals!\nField: " .. fieldName
			end
		end

		-- 3) Near a Toy / Dispenser / Beesmas Event (within 18 studs when not in a field)
		if not liveQuestBanner and pos and fieldName == "At Hive / Moving" then
			local toys = workspace:FindFirstChild("Toys")
			if toys then
				local bestT, bestDist = nil, 18
				for _, t in ipairs(toys:GetChildren()) do
					local tp = (t:IsA("BasePart") and t) or (t:IsA("Model") and (t.PrimaryPart or t:FindFirstChildWhichIsA("BasePart")))
					if tp then
						local d = (tp.Position - pos).Magnitude
						if d < bestDist then
							bestDist = d
							bestT = t.Name
						end
					end
				end
				if bestT then
					liveQuestBanner = "Toy / Event: " .. bestT .. "\nCollecting reward / buff"
				end
			end
		end

		-- 4) Converting Honey at Hive
		if not liveQuestBanner and pos and fieldName == "At Hive / Moving" then
			local hivePlat = getMyHivePlatform()
			if hivePlat and (hivePlat.Position - pos).Magnitude < 16 then
				liveQuestBanner = string.format("At Hive: Converting Honey\nBag: %s / %s (%d%%)", fmtNum(pollen), fmtNum(cap), pct)
			end
		end

		-- 5) Matching Active Field / Tool Quest
		if not liveQuestBanner and stats and QuestsMod and type(stats.Quests) == "table" and type(stats.Quests.Active) == "table" then
			local eqTool = tostring(stats.EquippedCollector or "")
			local bestScore = 0
			local bestText = nil
			for _, q in ipairs(stats.Quests.Active) do
				local qName = type(q) == "table" and q.Name or tostring(q)
				local qDef = (type(QuestsMod.Get) == "function") and QuestsMod:Get(qName) or nil
				if type(qDef) == "table" then
					local npc = tostring(qDef.NPC or qName)
					local title = (type(qDef.DisplayName) == "string" and qDef.DisplayName) or qName
					local rawTasks = qDef.Tasks
					if type(rawTasks) == "function" then
						local okT, resT = pcall(rawTasks, stats)
						if okT and type(resT) == "table" then rawTasks = resT end
					end
					local prog = (type(QuestsMod.Progress) == "function") and QuestsMod:Progress(qName, stats) or nil
					if type(rawTasks) == "table" then
						for idx, tInfo in ipairs(rawTasks) do
							local p = (type(prog) == "table" and type(prog[idx]) == "table") and (tonumber(prog[idx][1]) or 0) or 0
							if p < 1 and type(tInfo) == "table" then
								local desc = (type(tInfo.Description) == "string" and tInfo.Description)
									or (tostring(tInfo.Type or "") .. " " .. tostring(tInfo.Zone or tInfo.MonsterType or tInfo.Tag or ""))
								local score = 0
								if tInfo.Zone == fieldName or (fieldName ~= "At Hive / Moving" and string.find(desc, fieldName, 1, true)) then
									score = (qDef.Theme == "Xmas") and 30 or 20
								elseif eqTool ~= "" and eqTool ~= "Porcelain Dipper" and eqTool ~= "Petal Wand" and string.find(desc, eqTool, 1, true) then
									score = 40
								end
								if score > bestScore then
									bestScore = score
									local pctNum = math.floor(math.clamp(p, 0, 1) * 100 + 0.5)
									if #desc > 42 then desc = string.sub(desc, 1, 39) .. "..." end
									bestText = string.format("%s: %s\n%s (%d%%)", npc, title, desc, pctNum)
								end
							end
						end
					end
				end
			end
			liveQuestBanner = bestText
		end
	end)
	hudAtlasStatusVal.Text = liveQuestBanner or ("Moving / Farming: " .. fieldName .. "\n(Planters / Travel / General)")

	local pingMs = 0
	pcall(function() pingMs = math.floor(StatsService.Network.ServerStatsItem["Data Ping"]:GetValue() + 0.5) end)
	fpsPingLbl.Text = string.format("%d fps · %d ms", lastFpsVal, pingMs)

	hudStateVal.Text = fieldName
	hudHoneyVal.Text = fmtNum(honey)
	hudPollenVal.Text = string.format("%s/%s (%d%%)", fmtNum(pollen), fmtNum(cap), pct)
	hudRateVal.Text = "+" .. fmtNum(rateHr) .. "/hr"
	hudEarnedVal.Text = "+" .. fmtNum(earned)
	hudSessionVal.Text = fmtDuration(elapsed)
	miniPill.Text = string.format("BSS  |  %s (+%s/hr)  |  %d%%  |  F8", fmtNum(honey), fmtNum(rateHr), pct)
	if CFG.BLACK_SCREEN then
		bsHoneyLbl.Text = fmtNum(honey)
		bsRateLbl.Text = string.format("+%s/hr  ·  Pollen %d%%  ·  Earned +%s", fmtNum(rateHr), pct, fmtNum(earned))
		bsInfoLbl.Text = "Field: " .. fieldName .. "  ·  " .. string.gsub(hudAtlasStatusVal.Text, "\n", " | ")
		bsGoalLbl.Text = hudGoalVal.Text
	end

	if not stats then return end

	local cells = getHiveCells(stats)
	local giftedCnt, lvlSum, minLv, maxLv = 0, 0, 99, 0
	local typeCounts, ungiftedDups, ungiftedAll = {}, {}, {}
	for _, c in ipairs(cells) do
		lvlSum += c.lvl
		if c.lvl < minLv then minLv = c.lvl end
		if c.lvl > maxLv then maxLv = c.lvl end
		if c.gifted then giftedCnt += 1 end
		typeCounts[c.type] = (typeCounts[c.type] or 0) + 1
	end
	for _, c in ipairs(cells) do
		if not c.gifted then
			table.insert(ungiftedAll, c)
			if (typeCounts[c.type] or 0) > 1 then table.insert(ungiftedDups, c) end
		end
	end
	rollCandidates = (#ungiftedDups > 0) and ungiftedDups or ungiftedAll
	updateRollSlotLabel()

	local ssaCount, missingByRarity = getGiftedSSAInfo(stats)
	local avgLv = (#cells > 0) and (lvlSum / #cells) or 0
	local activeQ = (type(stats.Quests) == "table" and type(stats.Quests.Active) == "table") and #stats.Quests.Active or 0
	local polar = getModifierCombo(stats, "MaxBeeEnergy", "Polar Power")
	local sci = getModifierCombo(stats, "BaseProductionRate", "Science Enhancement")

	hudQuestsVal.Text = tostring(activeQ)
	hudBeesVal.Text = string.format("Lv.%.1f (%d-%d)", avgLv, (#cells > 0 and minLv or 0), maxLv)
	hudSsaVal.Text = string.format("%d / 40", ssaCount)
	hudPolarVal.Text = string.format("%d / %d", polar, sci)

	local eqAcc = type(stats.EquippedAccessories) == "table" and stats.EquippedAccessories or {}
	local nextStep = ""
	if eqAcc.Hat == "Fire Mask" and fieldName == "Pine Tree Forest" and hasAccessory(stats, "Bubble Mask") then
		nextStep = "Equip Bubble Mask! (Farming Pine Tree)"
	elseif not hasAccessory(stats, "Petal Wand") and not hasAccessory(stats, "Petal Belt") then
		nextStep = "Finish Spirit Bear Quest 10 -> 1st Spirit Petal"
	elseif not hasAccessory(stats, "Diamond Mask") then
		nextStep = string.format("Save for Diamond Mask (Eggs %d/5, BlueExt %d/250)", getEggCount(stats, "Diamond"), getEggCount(stats, "BlueExtract"))
	elseif not hasAccessory(stats, "Coconut Canister") then
		nextStep = string.format("Save for Coconut Canister (TropDrink %d/150)", getEggCount(stats, "TropicalDrink"))
	elseif ssaCount < 40 then
		nextStep = string.format("Push SSA Gifted Types (%d / 40)", ssaCount)
	else
		nextStep = "SSA Ready! Roll Pop Star -> Full Blue Hive"
	end
	nextStepLbl.Text = nextStep
	hudNextVal.Text = nextStep

	gearMatLbl.Text = string.format(
		"Tool: %s  |  Mask: %s\nBag: %s  |  Belt: %s\nTickets: %d  |  DiaEgg: %d  |  StarJ: %d  |  Treats: %s\nBlueE: %d  |  RedE: %d  |  Oil: %d  |  Glue: %d  |  Glit: %d  |  Trop: %d",
		tostring(stats.EquippedCollector or "-"), tostring(eqAcc.Hat or "-"),
		tostring(eqAcc.Container or "-"), tostring(eqAcc.Belt or "-"),
		getEggCount(stats, "Ticket"), getEggCount(stats, "Diamond"), getEggCount(stats, "StarJelly"), fmtNum(getEggCount(stats, "Treat")),
		getEggCount(stats, "BlueExtract"), getEggCount(stats, "RedExtract"), getEggCount(stats, "Oil"),
		getEggCount(stats, "Glue"), getEggCount(stats, "Glitter"), getEggCount(stats, "TropicalDrink")
	)

	for _, g in ipairs(goalDefs) do
		local lbl = goalLabels[g.id]
		if lbl then
			if g.ownedCheck(stats) then
				lbl.Text = "[OWNED] Completed"
				lbl.TextColor3 = C.GreenHi
			else
				local parts, allOk = {}, true
				for _, r in ipairs(g.reqs) do
					local cur = (r.kind == "honey") and honey or ((r.kind == "ssa") and ssaCount or getEggCount(stats, r.key))
					if cur < r.need then allOk = false end
					local icon = (cur >= r.need) and "[OK]" or "[-]"
					table.insert(parts, string.format("%s %s: %s / %s", icon, r.label, (r.kind == "honey" and fmtNum(cur) or tostring(cur)), (r.kind == "honey" and fmtNum(r.need) or tostring(r.need))))
				end
				lbl.Text = table.concat(parts, "\n")
				lbl.TextColor3 = allOk and C.GreenHi or C.Dim
			end
		end
	end

	local dupList, lowCnt = {}, 0
	for bt, cnt in pairs(typeCounts) do if cnt >= 2 then table.insert(dupList, bt .. " x" .. cnt) end end
	table.sort(dupList)
	for _, c in ipairs(cells) do if c.lvl < CFG.FEED_TARGET_LV then lowCnt += 1 end end
	hiveSummaryLbl.Text = string.format(
		"Bees: %d (Gifted: %d | SSA: %d/40) | Below Lv.%d: %d\nDuplicates: %s",
		#cells, giftedCnt, ssaCount, CFG.FEED_TARGET_LV, lowCnt, (#dupList > 0 and table.concat(dupList, ", ") or "None")
	)

	local missLines = {}
	for _, rar in ipairs({ "Common", "Rare", "Epic", "Legendary", "Event", "Mythic" }) do
		local arr = missingByRarity[rar]
		if arr and #arr > 0 then
			table.insert(missLines, string.format("[%s %d] %s", rar, #arr, table.concat(arr, ", ")))
		end
	end
	ssaMissingLbl.Text = (#missLines > 0) and table.concat(missLines, "\n") or "All Gifted Bee types discovered!"
end

-- Live Snapshot Dumper (auto-saves bss_live_snapshot_<UserId>.json every 20s + 1-click Copy)
local lastDumpAt = 0
local function dumpLiveSnapshot(copyToClip)
	local ok, err = pcall(function()
		local stats = getStats()
		if not stats then return end
		local HttpService = game:GetService("HttpService")
		local eqAcc = type(stats.EquippedAccessories) == "table" and stats.EquippedAccessories or {}
		local cells = getHiveCells(stats)
		local ssaCount = getGiftedSSAInfo(stats)

		local matKeys = {
			"Ticket", "Diamond", "StarJelly", "Treat", "BlueExtract", "RedExtract",
			"Oil", "Enzymes", "Glue", "Glitter", "TropicalDrink", "Coconut",
			"Stinger", "Gumdrops", "GingerbreadBear", "AgedGingerbreadBear",
			"Snowflake", "RoyalJelly", "Basic", "Mythic", "StarTreat",
			"PhotonBeeJelly", "CrimsonBeeJelly",
			"Blueberry", "SunflowerSeed", "Strawberry", "Pineapple", "MoonCharm", "MagicBean",
		}
		local mats = {}
		for _, k in ipairs(matKeys) do
			mats[k] = getEggCount(stats, k)
		end

		local questsOut = {}
		local active = type(stats.Quests) == "table" and stats.Quests.Active
		if type(active) == "table" then
			for _, q in ipairs(active) do
				local qName = type(q) == "table" and q.Name or tostring(q)
				local qEntry = { name = qName, npc = "", theme = "", tasks = {} }
				pcall(function()
					if QuestsMod then
						local qDef = (type(QuestsMod.Get) == "function") and QuestsMod:Get(qName) or nil
						if type(qDef) == "table" then
							qEntry.npc = tostring(qDef.NPC or "")
							qEntry.theme = tostring(qDef.Theme or "")
							local rawTasks = qDef.Tasks
							if type(rawTasks) == "function" then
								local okT, resT = pcall(rawTasks, stats)
								if okT and type(resT) == "table" then rawTasks = resT end
							end
							local prog = (type(QuestsMod.Progress) == "function") and QuestsMod:Progress(qName, stats) or nil
							if type(rawTasks) == "table" then
								for idx, tInfo in ipairs(rawTasks) do
									local p = (type(prog) == "table" and type(prog[idx]) == "table") and (tonumber(prog[idx][1]) or 0) or 0
									local desc = ""
									if type(tInfo) == "table" then
										if type(tInfo.Description) == "string" then
											desc = tInfo.Description
										else
											desc = tostring(tInfo.Type or "") .. " " .. tostring(tInfo.Zone or tInfo.MonsterType or tInfo.Tag or tInfo.Item or "")
										end
									end
									table.insert(qEntry.tasks, {
										desc = desc,
										pct = math.floor(math.clamp(p, 0, 1) * 100 + 0.5),
									})
								end
							end
						end
					end
				end)
				table.insert(questsOut, qEntry)
			end
		end

		-- Beequip & Sticker live summary
		local bqSummary = { caseCount = 0, equippedCount = 0, storageCount = 0, caseItems = {} }
		pcall(function()
			local bq = stats.Beequips
			if type(bq) == "table" then
				if type(bq.Case) == "table" then
					for _, e in ipairs(bq.Case) do
						if type(e) == "table" then
							local f = e.File or e
							if type(f) == "table" and f.T then
								bqSummary.caseCount += 1
								if e.Bee then bqSummary.equippedCount += 1 end
								table.insert(bqSummary.caseItems, { t = f.T, q = tonumber(f.Q) or 0, equipped = (e.Bee ~= nil) })
							end
						end
					end
				end
				if type(bq.Storage) == "table" then
					bqSummary.storageCount = #bq.Storage
				end
			end
		end)

		local stkSummary = { bookCount = 0, inboxCount = 0, stackCount = 0 }
		pcall(function()
			local st = stats.Stickers
			if type(st) == "table" then
				if type(st.Book) == "table" then
					for _ in pairs(st.Book) do stkSummary.bookCount += 1 end
				end
				if type(st.Inbox) == "table" then stkSummary.inboxCount = #st.Inbox end
				if type(st.Stack) == "table" then
					for _ in pairs(st.Stack) do stkSummary.stackCount += 1 end
				end
			end
		end)

		local snap = {
			ts = os.time(),
			user = LocalPlayer.Name,
			userId = LocalPlayer.UserId,
			field = getCurrentField(),
			atlasStatus = hudAtlasStatusVal and hudAtlasStatusVal.Text or "",
			honey = getCoreVal("Honey"),
			pollen = getCoreVal("Pollen"),
			capacity = getCoreVal("Capacity"),
			ssaCount = ssaCount,
			gear = {
				collector = tostring(stats.EquippedCollector or ""),
				hat = tostring(eqAcc.Hat or ""),
				container = tostring(eqAcc.Container or ""),
				belt = tostring(eqAcc.Belt or ""),
				boots = tostring(eqAcc.Boots or ""),
			},
			materials = mats,
			blender = type(stats.BlenderState) == "table" and stats.BlenderState or {},
			codes = type(stats.Codes) == "table" and stats.Codes or {},
			beequips = bqSummary,
			stickers = stkSummary,
			bees = cells,
			activeQuests = questsOut,
		}

		local encoded = HttpService:JSONEncode(snap)
		if type(writefile) == "function" then
			writefile("bss_live_snapshot_" .. tostring(LocalPlayer.UserId) .. ".json", encoded)
		end

		if copyToClip then
			if type(setclipboard) == "function" then
				setclipboard(encoded)
				notify("Profile Dumped!", "Saved JSON & copied to clipboard (" .. #questsOut .. " quests, " .. #cells .. " bees)")
			else
				notify("Profile Saved!", "Saved bss_live_snapshot_" .. tostring(LocalPlayer.UserId) .. ".json")
			end
		end
	end)
	if not ok and copyToClip then
		notify("Dump Error", tostring(err))
	end
end

table.insert(connections, dumpReportBtn.Activated:Connect(function()
	task.spawn(function() dumpLiveSnapshot(true) end)
end))

-- Live Console Log Mirror (writes last 120 LogService lines to bss_live_log_<UserId>.txt for instant debugging!)
local liveLogLines = {}
local liveLogDirty = false
local LIVE_LOG_FILE = "bss_live_log_" .. tostring(LocalPlayer.UserId) .. ".txt"
table.insert(connections, LogService.MessageOut:Connect(function(msg, msgType)
	local tag = "INFO"
	if msgType == Enum.MessageType.MessageWarning then tag = "WARN"
	elseif msgType == Enum.MessageType.MessageError then tag = "ERR"
	end
	local line = string.format("[%s] [%s] %s", os.date("%H:%M:%S"), tag, tostring(msg))
	table.insert(liveLogLines, line)
	if #liveLogLines > 120 then
		table.remove(liveLogLines, 1)
	end
	liveLogDirty = true
end))

-- Background automation thread (Auto-Blender, Auto-Badges, Auto-Buy, Hide Other Bees, Anti-Stuck)
local stuckLastPos = nil
local stuckTimer = 0
table.insert(threads, task.spawn(function()
	while running do
		pcall(refreshUI)
		if liveLogDirty and type(writefile) == "function" then
			liveLogDirty = false
			pcall(function()
				writefile(LIVE_LOG_FILE, table.concat(liveLogLines, "\n"))
			end)
		end
		if CFG.ANTI_STUCK and not smartCrabActive and not antHoverActive then
			pcall(function()
				local char = LocalPlayer.Character
				local hrp = char and char:FindFirstChild("HumanoidRootPart")
				local hum = char and char:FindFirstChildOfClass("Humanoid")
				if hrp and hum and hum.Health > 0 and hum.MoveDirection.Magnitude > 0.25 then
					local pos = hrp.Position
					if stuckLastPos and (pos - stuckLastPos).Magnitude < 1.3 then
						stuckTimer += 1.8
						if stuckTimer >= 3.6 then
							hum.Jump = true
							local dir = Vector3.new(hum.MoveDirection.X, 0, hum.MoveDirection.Z)
							if dir.Magnitude > 0.1 then
								hrp.CFrame = hrp.CFrame + Vector3.new(0, 5.2, 0) + dir.Unit * 3.8
							else
								hrp.CFrame = hrp.CFrame + Vector3.new(0, 5.2, 0)
							end
							stuckTimer = 0
						end
					else
						stuckLastPos = pos
						stuckTimer = 0
					end
				else
					stuckLastPos = nil
					stuckTimer = 0
				end
			end)
		end
		if (os.clock() - lastDumpAt) >= 20 then
			lastDumpAt = os.clock()
			task.spawn(function() dumpLiveSnapshot(false) end)
		end
		if CFG.WEBHOOK_ENABLED and (os.clock() - lastWebhookAt) >= (math.max(1, tonumber(CFG.WEBHOOK_INTERVAL) or 10) * 60) then
			lastWebhookAt = os.clock()
			task.spawn(function() sendDiscordWebhook(false, nil) end)
		end

		if CFG.HIDE_OTHER_BEES then
			pcall(function()
				local beesFolder = workspace:FindFirstChild("Bees")
				if beesFolder then
					for _, b in ipairs(beesFolder:GetChildren()) do
						local owner = b:FindFirstChild("Owner")
						if owner and owner.Value ~= LocalPlayer then
							for _, d in ipairs(b:GetDescendants()) do
								if d:IsA("BasePart") then d.LocalTransparencyModifier = 1 end
							end
						end
					end
				end
			end)
		end

		if CFG.AUTO_BLENDER then
			local stats = getStats()
			local bs = stats and stats.BlenderState
			local busy = type(bs) == "table" and bs.Recipe ~= nil and (tonumber(bs.Count) or 0) > 0
			if not busy then
				placeBlenderOrderOnce()
			end
		end

		if CFG.AUTO_BUY_TREATS then
			if getCoreVal("Honey") >= 1000000 then
				pcall(function()
					Events.ClientCall("ItemPackageEvent", "Purchase", { Category = "Eggs", Type = "Treat", Amount = 100 })
				end)
			end
		end

		if CFG.AUTO_BUY_BASIC_EGG then
			local stats = getStats()
			if stats and getEggCount(stats, "Basic") < 50 and getCoreVal("Honey") >= CFG.MAX_BASIC_EGG_PRICE then
				pcall(function()
					Events.ClientCall("ItemPackageEvent", "Purchase", { Category = "Eggs", Type = "Basic", Amount = 1 })
				end)
			end
		end

		if CFG.AUTO_BADGES and BadgesMod and type(BadgesMod.List) == "table" then
			for name in pairs(BadgesMod.List) do
				pcall(function() Events.ClientCall("BadgeEvent", "Collect", name) end)
			end
		end

		-- Smart Auto-Mask: Combat Attack Mask vs Bosses/Ant Field, otherwise optimal field color mask (no shop walk!)
		if CFG.SMART_MASK or CFG.COMBAT_ATTACK_MASK then
			pcall(function()
				local stats = getStats()
				if not stats then return end
				local fieldName = getCurrentField()
				local order = nil
				local reason = fieldName

				-- Priority 1: Combat Attack Mask (Demon Mask -> Fire Mask) when fighting Bosses or in Ant Challenge!
				if CFG.COMBAT_ATTACK_MASK then
					local inBossCombat = smartCrabActive or antHoverActive or (fieldName == "Ant Field")
					if not inBossCombat then
						local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
						local monsters = workspace:FindFirstChild("Monsters")
						if hrp and monsters then
							local myPos = hrp.Position
							for _, m in ipairs(monsters:GetChildren()) do
								local mn = string.lower(m.Name)
								if string.find(mn, "crab", 1, true) or string.find(mn, "snail", 1, true) or string.find(mn, "king beetle", 1, true)
									or string.find(mn, "tunnel bear", 1, true) or string.find(mn, "mondo", 1, true) or string.find(mn, "vicious", 1, true)
									or string.find(mn, "windy", 1, true) or string.find(mn, "stick bug", 1, true) or string.find(mn, "snowbear", 1, true) then
									local mp = m:IsA("Model") and (m.PrimaryPart or m:FindFirstChild("HumanoidRootPart") or m:FindFirstChildWhichIsA("BasePart")) or (m:IsA("BasePart") and m)
									if mp and (mp.Position - myPos).Magnitude <= 75 then
										inBossCombat = true
										reason = "Boss: " .. m.Name
										break
									end
								end
							end
						end
					else
						reason = "Combat (" .. fieldName .. ")"
					end
					if inBossCombat then
						order = { "Demon Mask", "Fire Mask" }
					end
				end

				-- Priority 2: Optimal Field Color Mask when farming
				if not order and CFG.SMART_MASK then
					local BLUE_F = { ["Pine Tree Forest"] = true, ["Bamboo Field"] = true, ["Blue Flower Field"] = true, ["Stump Field"] = true }
					local RED_F = { ["Pepper Patch"] = true, ["Rose Field"] = true, ["Strawberry Field"] = true, ["Mushroom Field"] = true }
					local WHITE_F = { ["Coconut Field"] = true, ["Spider Field"] = true, ["Pineapple Patch"] = true, ["Pumpkin Patch"] = true, ["Dandelion Field"] = true, ["Sunflower Field"] = true, ["Clover Field"] = true, ["Cactus Field"] = true, ["Mountain Top Field"] = true }
					if BLUE_F[fieldName] then
						order = { "Diamond Mask", "Bubble Mask" }
					elseif RED_F[fieldName] then
						order = { "Demon Mask", "Fire Mask" }
					elseif WHITE_F[fieldName] then
						order = { "Gummy Mask", "Honey Mask", "Diamond Mask", "Bubble Mask" }
					end
				end

				if order then
					local eqHat = type(stats.EquippedAccessories) == "table" and stats.EquippedAccessories.Hat or ""
					local best = nil
					for _, m in ipairs(order) do
						if hasAccessory(stats, m) then best = m; break end
					end
					if best and best ~= eqHat then
						local pack = { Category = "Accessory", Type = best }
						if Events.ClientCall("ItemPackageEvent", "Equip", pack) then
							pcall(function()
								if ItemPackagesMod and type(ItemPackagesMod.Equip) == "function" then
									pack.Mute = true
									ItemPackagesMod.Equip(pack, stats)
								end
							end)
							directorStatusLbl.Text = "Auto-Mask: Equipped " .. best .. " (" .. reason .. ")"
						end
					end
				end
			end)
		end

		-- Smart Auto-Tool: restore best owned collector whenever no incomplete quest needs the current weak tool!
		if CFG.SMART_TOOL then
			pcall(function()
				local stats = getStats()
				if not stats then return end
				local eqTool = tostring(stats.EquippedCollector or "")
				local BEST_TOOLS = { "Tide Popper", "Dark Scythe", "Gummyballer", "Petal Wand", "Porcelain Dipper", "Golden Rake", "Spark Staff" }
				local bestTool = nil
				for _, t in ipairs(BEST_TOOLS) do
					if hasAccessory(stats, t) then bestTool = t; break end
				end
				if bestTool and eqTool ~= "" and eqTool ~= bestTool then
					local stillNeeded = false
					if QuestsMod and type(stats.Quests) == "table" and type(stats.Quests.Active) == "table" then
						for _, q in ipairs(stats.Quests.Active) do
							local qName = type(q) == "table" and q.Name or tostring(q)
							local qDef = (type(QuestsMod.Get) == "function") and QuestsMod:Get(qName) or nil
							if type(qDef) == "table" then
								local rawTasks = qDef.Tasks
								if type(rawTasks) == "function" then
									local okT, resT = pcall(rawTasks, stats)
									if okT and type(resT) == "table" then rawTasks = resT end
								end
								local prog = (type(QuestsMod.Progress) == "function") and QuestsMod:Progress(qName, stats) or nil
								if type(rawTasks) == "table" then
									for idx, tInfo in ipairs(rawTasks) do
										local p = (type(prog) == "table" and type(prog[idx]) == "table") and (tonumber(prog[idx][1]) or 0) or 0
										if p < 1 and type(tInfo) == "table" then
											local desc = (type(tInfo.Description) == "string" and tInfo.Description) or ""
											if tInfo.Tag == eqTool or string.find(desc, eqTool, 1, true) then
												stillNeeded = true
												break
											end
										end
									end
								end
							end
							if stillNeeded then break end
						end
					end
					if not stillNeeded then
						local pack = { Category = "Collector", Type = bestTool }
						if Events.ClientCall("ItemPackageEvent", "Equip", pack) then
							pcall(function()
								if ItemPackagesMod and type(ItemPackagesMod.Equip) == "function" then
									pack.Mute = true
									ItemPackagesMod.Equip(pack, stats)
								end
							end)
							directorStatusLbl.Text = "Auto-Tool: Restored " .. bestTool
						end
					end
				end
			end)
		end

		-- Auto-Claim Sticker Inbox into empty Sticker Book slots (never discards)
		if CFG.AUTO_STICKER_INBOX and StickersMod then
			pcall(function()
				local stats = getStats()
				local inbox = stats and type(stats.Stickers) == "table" and stats.Stickers.Inbox
				if type(inbox) == "table" and #inbox > 0 then
					local sf = inbox[1]
					if sf and type(StickersMod.MoveStickerFromInboxToBook) == "function" then
						local okMove = StickersMod.MoveStickerFromInboxToBook(stats, sf, nil)
						if okMove then
							Events.ClientCall("StickerClaimFromInbox", sf)
							directorStatusLbl.Text = "Inbox: Claimed sticker to Sticker Book"
						end
					end
				end
			end)
		end

		-- Auto Turn-In Completed Quests (remote instant turn-in when all tasks >= 100%)
		if CFG.AUTO_TURNIN_QUESTS and QuestsMod then
			pcall(function()
				local stats = getStats()
				local active = stats and type(stats.Quests) == "table" and stats.Quests.Active
				if type(active) == "table" then
					for _, q in ipairs(active) do
						local qName = type(q) == "table" and q.Name
						if type(qName) == "string" and type(QuestsMod.Progress) == "function" then
							local prog = QuestsMod:Progress(qName, stats)
							if type(prog) == "table" and #prog > 0 then
								local allDone = true
								for _, p in ipairs(prog) do
									if type(p) ~= "table" or (tonumber(p[1]) or 0) < 1 then
										allDone = false
										break
									end
								end
								if allDone then
									Events.ClientCall("CompleteQuest", qName)
									directorStatusLbl.Text = "Quest Turn-In: " .. qName
								end
							end
						end
					end
				end
			end)
		end

		task.wait(1.8)
	end
end))

local function stopAll()
	if not running then return end
	running = false
	hiveJobActive = false
	smartCrabActive = false
	antHoverActive = false
	destroyCrabPlatform()
	destroyAntPlatform()
	if CFG.FREE_CAM then pcall(function() setFreeCam(false) end) end
	pcall(function() ContextActionService:UnbindAction(FREECAM_ACTION) end)
	pcall(function() UserInputService.MouseBehavior = Enum.MouseBehavior.Default end)
	saveCfg()
	for _, c in ipairs(connections) do pcall(function() c:Disconnect() end) end
	table.clear(connections)
	for _, th in ipairs(threads) do pcall(task.cancel, th) end
	table.clear(threads)
	pcall(function() RunService:Set3dRenderingEnabled(true) end)
	pcall(function() if type(setfpscap) == "function" then setfpscap(60) end end)
	if gui and gui.Parent then gui:Destroy() end
end
_G[CLEANUP_KEY] = stopAll
pcall(function()
	local genv = getgenv()
	if type(genv) == "table" then genv[CLEANUP_KEY] = stopAll end
end)

if CFG.FPS_CAP ~= 60 then
	pcall(function() if type(setfpscap) == "function" then setfpscap(CFG.FPS_CAP) end end)
end

selectTab("roadmap")
pcall(refreshUI)
notify("BSS Companion v2.4.4 Pro", "Atlas v1.3 Mode + Full Discord Webhook Report & Live Chart Ready")

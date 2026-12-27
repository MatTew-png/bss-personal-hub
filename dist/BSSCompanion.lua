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
local BeeTypes = require(ReplicatedStorage:WaitForChild("BeeTypes"))
local StatTools = require(ReplicatedStorage:WaitForChild("StatTools"))
local BadgesMod = nil
pcall(function()
	BadgesMod = require(ReplicatedStorage:WaitForChild("Badges"))
end)

local running = true
local connections = {}
local threads = {}

-- Obsidian & Amber Palette (matches reference Hub aesthetic)
local C = {
	Bg = Color3.fromRGB(14, 14, 17),
	Sidebar = Color3.fromRGB(18, 18, 22),
	Card = Color3.fromRGB(22, 22, 27),
	CardAlt = Color3.fromRGB(30, 30, 37),
	Input = Color3.fromRGB(16, 16, 20),
	Amber = Color3.fromRGB(245, 176, 46),
	AmberDim = Color3.fromRGB(145, 102, 28),
	Green = Color3.fromRGB(52, 168, 98),
	GreenHi = Color3.fromRGB(96, 228, 148),
	Blue = Color3.fromRGB(64, 138, 224),
	Red = Color3.fromRGB(184, 58, 62),
	Text = Color3.fromRGB(242, 240, 234),
	Dim = Color3.fromRGB(152, 150, 160),
	Border = Color3.fromRGB(44, 44, 54),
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
	FPS_CAP = 60,
	HIDE_OTHER_BEES = false,
	ANTI_AFK = true,
	-- Hive
	FEED_FOOD = "Treat",
	FEED_TARGET_LV = 10,
	FEED_BATCH = 100,
	KEEP_CRAFT_FRUIT = 500,
	AUTO_BUY_TREATS = false,
	AUTO_BUY_BASIC_EGG = false,
	MAX_BASIC_EGG_PRICE = 10000000,
	-- Blender
	AUTO_BLENDER = false,
	BLENDER_RECIPE = "BlueExtract",
	BLENDER_COUNT = 5,
	-- Badges
	AUTO_BADGES = false,
	-- Movement
	SPEED_ON = false,
	WALK_SPEED = 40,
	JUMP_ON = false,
	JUMP_POWER = 75,
	INF_JUMP = false,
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
local hiveStatusMsg = "พร้อมใช้งาน"
local blenderStatusMsg = "รอเปิด Auto-Blender"
local lastFpsVal = 60
local fpsFrames = 0
local fpsT0 = os.clock()

local FOOD_LIST = { "Treat", "SunflowerSeed", "Strawberry", "Pineapple", "Blueberry", "Bitterberry", "GingerbreadBear" }
local RECIPE_LIST = { "BlueExtract", "RedExtract", "Oil", "Enzymes", "Glue", "Glitter", "TropicalDrink", "MoonCharm", "Gumdrops", "StarJelly", "SoftWax", "HardWax" }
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

-- 1) Floating Stats HUD (Left-side monitor card like reference video!)
local statsHud = make("Frame", {
	Name = "StatsHudCard",
	Position = UDim2.new(0, 14, 0.5, -145),
	Size = UDim2.fromOffset(215, 290),
	BackgroundColor3 = C.Bg,
	BackgroundTransparency = 0.06,
	BorderSizePixel = 0,
	Active = true,
	Visible = CFG.STATS_HUD,
	ZIndex = 15,
}, gui)
make("UICorner", { CornerRadius = UDim.new(0, 10) }, statsHud)
stroke(statsHud, C.Amber, 1.4, 0.25)

local hudHeader = make("Frame", {
	Size = UDim2.new(1, 0, 0, 28),
	BackgroundColor3 = C.Sidebar,
	BorderSizePixel = 0,
	Active = true,
	ZIndex = 16,
}, statsHud)
make("UICorner", { CornerRadius = UDim.new(0, 10) }, hudHeader)
make("TextLabel", {
	Position = UDim2.fromOffset(10, 0),
	Size = UDim2.new(1, -20, 1, 0),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	Text = "🐝 " .. LocalPlayer.Name .. " · Live HUD",
	TextSize = 11,
	TextColor3 = C.Amber,
	TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 17,
}, hudHeader)

local hudBody = make("Frame", {
	Position = UDim2.fromOffset(10, 34),
	Size = UDim2.new(1, -20, 1, -42),
	BackgroundTransparency = 1,
	ZIndex = 16,
}, statsHud)
make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4) }, hudBody)

local function makeHudRow(order, labelTxt)
	local row = make("Frame", {
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, 18),
		BackgroundTransparency = 1,
		ZIndex = 16,
	}, hudBody)
	make("TextLabel", {
		Size = UDim2.new(0.45, 0, 1, 0),
		BackgroundTransparency = 1,
		Font = Enum.Font.Gotham,
		Text = labelTxt,
		TextSize = 10,
		TextColor3 = C.Dim,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 17,
	}, row)
	local val = make("TextLabel", {
		Position = UDim2.fromScale(0.45, 0),
		Size = UDim2.new(0.55, 0, 1, 0),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		Text = "-",
		TextSize = 10,
		TextColor3 = C.Text,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 17,
	}, row)
	return val
end

local hudStateVal = makeHudRow(1, "State / Field")
local hudHoneyVal = makeHudRow(2, "Honey")
local hudPollenVal = makeHudRow(3, "Pollen")
local hudRateVal = makeHudRow(4, "Honey / hour")
local hudEarnedVal = makeHudRow(5, "Earned")
local hudSessionVal = makeHudRow(6, "Session")
local hudQuestsVal = makeHudRow(7, "Active quests")
local hudBeesVal = makeHudRow(8, "Bee levels")
local hudSsaVal = makeHudRow(9, "SSA Gifted")
local hudPolarVal = makeHudRow(10, "Polar / Sci")
local hudNextVal = make("TextLabel", {
	LayoutOrder = 11,
	Size = UDim2.new(1, 0, 0, 32),
	BackgroundColor3 = C.Card,
	BorderSizePixel = 0,
	TextWrapped = true,
	Font = Enum.Font.GothamBold,
	Text = "🎯 Loading...",
	TextSize = 9,
	TextColor3 = C.GreenHi,
	ZIndex = 17,
}, hudBody)
make("UICorner", { CornerRadius = UDim.new(0, 6) }, hudNextVal)

-- 2) Mini Pill (when main window is minimized)
local miniPill = make("TextButton", {
	Name = "MiniHudPill",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 10),
	Size = UDim2.fromOffset(250, 28),
	BackgroundColor3 = C.Bg,
	BackgroundTransparency = 0.08,
	BorderSizePixel = 0,
	AutoButtonColor = false,
	Font = Enum.Font.GothamBold,
	Text = "🐝 BSS Companion v2.0 · กดเปิด (F8)",
	TextSize = 11,
	TextColor3 = C.Amber,
	Visible = false,
	ZIndex = 20,
}, gui)
make("UICorner", { CornerRadius = UDim.new(1, 0) }, miniPill)
stroke(miniPill, C.Amber, 1.3, 0.2)

-- 3) Main Window (660x470 Obsidian + Left Sidebar + 2 Columns)
local panel = make("Frame", {
	Name = "MainWindow",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 45, 0.5, 0),
	Size = UDim2.fromOffset(660, 470),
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
	Size = UDim2.new(0, 152, 1, 0),
	BackgroundColor3 = C.Sidebar,
	BorderSizePixel = 0,
	ZIndex = 3,
}, panel)
make("UICorner", { CornerRadius = UDim.new(0, 12) }, sidebar)

local sideBrand = make("Frame", {
	Size = UDim2.new(1, 0, 0, 44),
	BackgroundTransparency = 1,
	Active = true,
	ZIndex = 4,
}, sidebar)
make("TextLabel", {
	Position = UDim2.fromOffset(12, 6),
	Size = UDim2.new(1, -18, 0, 18),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	Text = "🐝 BEE SWARM",
	TextSize = 12,
	TextColor3 = C.Amber,
	TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 5,
}, sideBrand)
make("TextLabel", {
	Position = UDim2.fromOffset(12, 23),
	Size = UDim2.new(1, -18, 0, 14),
	BackgroundTransparency = 1,
	Font = Enum.Font.Gotham,
	Text = "Personal Hub v2.0",
	TextSize = 10,
	TextColor3 = C.Dim,
	TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 5,
}, sideBrand)

local navList = make("Frame", {
	Position = UDim2.fromOffset(8, 50),
	Size = UDim2.new(1, -16, 1, -110),
	BackgroundTransparency = 1,
	ZIndex = 4,
}, sidebar)
make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4) }, navList)

-- Sidebar Footer (Live FPS + Ping)
local perfFooter = make("Frame", {
	Position = UDim2.new(0, 8, 1, -54),
	Size = UDim2.new(1, -16, 0, 46),
	BackgroundColor3 = C.Card,
	BorderSizePixel = 0,
	ZIndex = 4,
}, sidebar)
make("UICorner", { CornerRadius = UDim.new(0, 8) }, perfFooter)
stroke(perfFooter, C.Border, 1, 0.35)
local fpsPingLbl = make("TextLabel", {
	Position = UDim2.fromOffset(8, 4),
	Size = UDim2.new(1, -16, 0, 16),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	Text = "60 fps · 40 ms",
	TextSize = 10,
	TextColor3 = C.Amber,
	TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 5,
}, perfFooter)
make("TextLabel", {
	Position = UDim2.fromOffset(8, 22),
	Size = UDim2.new(1, -16, 0, 18),
	BackgroundTransparency = 1,
	Font = Enum.Font.Gotham,
	Text = "👤 " .. LocalPlayer.Name,
	TextSize = 10,
	TextColor3 = C.Dim,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextTruncate = Enum.TextTruncate.AtEnd,
	ZIndex = 5,
}, perfFooter)

-- Right Topbar (Draggable + Tab Title + Search + Min/Close)
local topbar = make("Frame", {
	Position = UDim2.fromOffset(152, 0),
	Size = UDim2.new(1, -152, 0, 44),
	BackgroundTransparency = 1,
	Active = true,
	ZIndex = 3,
}, panel)
local pageTitleLbl = make("TextLabel", {
	Position = UDim2.fromOffset(14, 0),
	Size = UDim2.fromOffset(180, 44),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	Text = "Roadmap & Goals",
	TextSize = 15,
	TextColor3 = C.Text,
	TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 4,
}, topbar)

local searchBox = make("TextBox", {
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -76, 0.5, 0),
	Size = UDim2.fromOffset(170, 26),
	BackgroundColor3 = C.Card,
	BorderSizePixel = 0,
	Font = Enum.Font.Gotham,
	PlaceholderText = "🔍 ค้นหาฟีเจอร์...",
	PlaceholderColor3 = C.Dim,
	Text = "",
	TextSize = 11,
	TextColor3 = C.Text,
	ClearTextOnFocus = false,
	ZIndex = 4,
}, topbar)
make("UICorner", { CornerRadius = UDim.new(0, 6) }, searchBox)
stroke(searchBox, C.Border, 1, 0.2)
make("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, searchBox)

local minBtn = make("TextButton", {
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -40, 0.5, 0),
	Size = UDim2.fromOffset(26, 26),
	BackgroundColor3 = C.CardAlt,
	BorderSizePixel = 0,
	AutoButtonColor = false,
	Font = Enum.Font.GothamBold,
	Text = "—",
	TextSize = 13,
	TextColor3 = C.Amber,
	ZIndex = 4,
}, topbar)
make("UICorner", { CornerRadius = UDim.new(0, 6) }, minBtn)

local closeBtn = make("TextButton", {
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -10, 0.5, 0),
	Size = UDim2.fromOffset(26, 26),
	BackgroundColor3 = C.Red,
	BorderSizePixel = 0,
	AutoButtonColor = false,
	Font = Enum.Font.GothamBold,
	Text = "✕",
	TextSize = 13,
	TextColor3 = C.Text,
	ZIndex = 4,
}, topbar)
make("UICorner", { CornerRadius = UDim.new(0, 6) }, closeBtn)

make("Frame", {
	Position = UDim2.fromOffset(152, 44),
	Size = UDim2.new(1, -152, 0, 1),
	BackgroundColor3 = C.Border,
	BorderSizePixel = 0,
	ZIndex = 3,
}, panel)

local contentRoot = make("Frame", {
	Position = UDim2.fromOffset(152, 46),
	Size = UDim2.new(1, -152, 1, -46),
	BackgroundTransparency = 1,
	ZIndex = 3,
}, panel)

-- =========================================================
-- REUSABLE UI BUILDERS (2-Column Cards, Switches, Steppers)
-- =========================================================
local tabs = {}
local allCards = {} -- for search filtering

local function addSidebarTab(id, order, icon, label)
	local btn = make("TextButton", {
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, 32),
		BackgroundColor3 = C.Sidebar,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Font = Enum.Font.GothamBold,
		Text = "  " .. icon .. "  " .. label,
		TextSize = 11,
		TextColor3 = C.Dim,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 5,
	}, navList)
	make("UICorner", { CornerRadius = UDim.new(0, 7) }, btn)
	local bar = make("Frame", {
		Size = UDim2.new(0, 3, 0.65, 0),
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
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = C.Amber,
		Visible = false,
		ZIndex = 3,
	}, contentRoot)
	make("UIPadding", { PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 12), PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }, page)

	local colL = make("Frame", {
		Size = UDim2.new(0.5, -5, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		ZIndex = 3,
	}, page)
	make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 8) }, colL)

	local colR = make("Frame", {
		Position = UDim2.new(0.5, 5, 0, 0),
		Size = UDim2.new(0.5, -5, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		ZIndex = 3,
	}, page)
	make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 8) }, colR)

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
	make("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, card)
	make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 6) }, card)
	if title then
		make("TextLabel", {
			LayoutOrder = 0,
			Size = UDim2.new(1, 0, 0, 16),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamBold,
			Text = title,
			TextSize = 11,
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
		Font = Enum.Font.Gotham,
		Text = txt or "",
		TextSize = sz or 10,
		TextColor3 = col or C.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 5,
	}, parent)
end

local function makeSwitch(parent, order, labelTxt, getVal, setVal, onToggle)
	local row = make("Frame", {
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, 24),
		BackgroundTransparency = 1,
		ZIndex = 5,
	}, parent)
	make("TextLabel", {
		Size = UDim2.new(1, -46, 1, 0),
		BackgroundTransparency = 1,
		Font = Enum.Font.Gotham,
		Text = labelTxt,
		TextSize = 11,
		TextColor3 = C.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 5,
	}, row)
	local pill = make("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(38, 20),
		BackgroundColor3 = C.CardAlt,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		ZIndex = 5,
	}, row)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, pill)
	local knob = make("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 2, 0.5, 0),
		Size = UDim2.fromOffset(16, 16),
		BackgroundColor3 = C.Text,
		BorderSizePixel = 0,
		ZIndex = 6,
	}, pill)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, knob)

	local function paint()
		local on = getVal() == true
		pill.BackgroundColor3 = on and C.Amber or C.CardAlt
		knob.Position = on and UDim2.new(1, -18, 0.5, 0) or UDim2.new(0, 2, 0.5, 0)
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
		Size = UDim2.new(1, 0, 0, 24),
		BackgroundTransparency = 1,
		ZIndex = 5,
	}, parent)
	make("TextLabel", {
		Size = UDim2.new(1, -102, 1, 0),
		BackgroundTransparency = 1,
		Font = Enum.Font.Gotham,
		Text = labelTxt,
		TextSize = 10,
		TextColor3 = C.Dim,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 5,
	}, row)
	local minus = make("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -76, 0.5, 0),
		Size = UDim2.fromOffset(22, 20),
		BackgroundColor3 = C.CardAlt,
		BorderSizePixel = 0,
		Font = Enum.Font.GothamBold,
		Text = "-",
		TextSize = 13,
		TextColor3 = C.Amber,
		ZIndex = 5,
	}, row)
	make("UICorner", { CornerRadius = UDim.new(0, 5) }, minus)
	local valLbl = make("TextLabel", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -24, 0.5, 0),
		Size = UDim2.fromOffset(50, 20),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		Text = tostring(getVal()) .. unit,
		TextSize = 10,
		TextColor3 = C.Amber,
		ZIndex = 5,
	}, row)
	local plus = make("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(22, 20),
		BackgroundColor3 = C.CardAlt,
		BorderSizePixel = 0,
		Font = Enum.Font.GothamBold,
		Text = "+",
		TextSize = 13,
		TextColor3 = C.Amber,
		ZIndex = 5,
	}, row)
	make("UICorner", { CornerRadius = UDim.new(0, 5) }, plus)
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
		Size = UDim2.new(1, 0, 0, 26),
		BackgroundColor3 = bgCol or C.CardAlt,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Font = Enum.Font.GothamBold,
		Text = txt,
		TextSize = 10,
		TextColor3 = C.Text,
		ZIndex = 5,
	}, parent)
	make("UICorner", { CornerRadius = UDim.new(0, 6) }, btn)
	table.insert(connections, btn.Activated:Connect(onClick))
	return btn
end

-- =========================================================
-- BUILD ALL 6 SIDEBAR TABS
-- =========================================================
local roadL, roadR = addSidebarTab("roadmap", 1, "🗺️", "Roadmap")
local hiveL, hiveR = addSidebarTab("hive", 2, "🐝", "Hive")
local shopL, shopR = addSidebarTab("shop", 3, "🧪", "Toys & Shop")
local hudL, hudR = addSidebarTab("hud", 4, "📊", "HUD & Perf")
local moveL, moveR = addSidebarTab("move", 5, "⚡", "Movement")
local atlasL, atlasR = addSidebarTab("atlas", 6, "⚙️", "Atlas Guide")

-- ---------- TAB 1: ROADMAP & LIVE GOALS ----------
local nextStepCard = makeCard(roadL, 1, "🎯 เป้าหมายถัดไปที่แนะนำ")
local nextStepLbl = makeLabel(nextStepCard, 1, "กำลังวิเคราะห์ไอดี...", C.GreenHi, 11)

local gearMatCard = makeCard(roadL, 2, "🎒 อุปกรณ์ & คลังวัตถุดิบ")
local gearMatLbl = makeLabel(gearMatCard, 1, "กำลังโหลด...", C.Dim, 10)

local goalDefs = {
	{
		id = "petal_wand", col = "L", order = 3, title = "1. Petal Wand (ทำไว)",
		ownedCheck = function(s) return hasAccessory(s, "Petal Wand") end,
		reqs = {
			{ kind = "honey", need = 1.5e9, label = "Honey" },
			{ kind = "egg", key = "StarJelly", need = 10, label = "Star Jelly" },
			{ kind = "egg", key = "Glitter", need = 25, label = "Glitter" },
			{ kind = "egg", key = "Enzymes", need = 75, label = "Enzymes" },
		},
	},
	{
		id = "petal_belt", col = "L", order = 4, title = "2. Petal Belt (แรงระยะยาว)",
		ownedCheck = function(s) return hasAccessory(s, "Petal Belt") end,
		reqs = {
			{ kind = "honey", need = 15e9, label = "Honey" },
			{ kind = "egg", key = "Glitter", need = 25, label = "Glitter" },
			{ kind = "egg", key = "Glue", need = 50, label = "Glue" },
			{ kind = "egg", key = "StarJelly", need = 100, label = "Star Jelly" },
		},
	},
	{
		id = "diamond_mask", col = "R", order = 1, title = "3. Diamond Mask (Pine Tree!)",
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
			{ kind = "honey", need = 10e9, label = "Honey (สุ่ม SSA)" },
		},
	},
}
local goalLabels = {}
for _, g in ipairs(goalDefs) do
	local card = makeCard(g.col == "L" and roadL or roadR, g.order, g.title)
	goalLabels[g.id] = makeLabel(card, 1, "กำลังโหลด...", C.Dim, 10)
end

-- ---------- TAB 2: HIVE UTILITY ----------
local hiveSummaryCard = makeCard(hiveL, 1, "🐝 สรุปรังผึ้ง & สถานะ")
local hiveSummaryLbl = makeLabel(hiveSummaryCard, 1, "กำลังโหลด...", C.Text, 10)
local hiveStatusLbl = makeLabel(hiveSummaryCard, 2, "สถานะ: พร้อมใช้งาน", C.Amber, 10)

local feedCard = makeCard(hiveL, 2, "🍖 Auto Level Bees")
local feedFoodIdx = 1
for i, f in ipairs(FOOD_LIST) do if f == CFG.FEED_FOOD then feedFoodIdx = i end end
local feedFoodBtn = makeActionBtn(feedCard, 1, "อาหาร: " .. CFG.FEED_FOOD, C.CardAlt, function() end)
makeStepper(feedCard, 2, "Stop at level", "", 2, 20, 1, function() return CFG.FEED_TARGET_LV end, function(v) CFG.FEED_TARGET_LV = v end)
makeStepper(feedCard, 3, "Max per feed", "", 10, 1000, 50, function() return CFG.FEED_BATCH end, function(v) CFG.FEED_BATCH = v end)
makeStepper(feedCard, 4, "Keep fruit for crafting", "", 0, 5000, 250, function() return CFG.KEEP_CRAFT_FRUIT end, function(v) CFG.KEEP_CRAFT_FRUIT = v end)
local feedStartBtn = makeActionBtn(feedCard, 5, "▶ เริ่มป้อนอาหารอัปเลเวล", C.Green, function() end)

local buyCard = makeCard(hiveL, 3, "🛒 Auto Buy Treats & Basic Eggs")
makeSwitch(buyCard, 1, "Auto buy treats (100/รอบ)", function() return CFG.AUTO_BUY_TREATS end, function(v) CFG.AUTO_BUY_TREATS = v end)
makeSwitch(buyCard, 2, "Auto buy basic eggs", function() return CFG.AUTO_BUY_BASIC_EGG end, function(v) CFG.AUTO_BUY_BASIC_EGG = v end)
makeStepper(buyCard, 3, "Max egg price (M)", "M", 1, 50, 1,
	function() return math.floor(CFG.MAX_BASIC_EGG_PRICE / 1e6 + 0.5) end,
	function(v) CFG.MAX_BASIC_EGG_PRICE = v * 1e6 end
)

local rollCard = makeCard(hiveR, 1, "⭐ Safe Gifted Basic Bee Roller")
local rollSlotLbl = makeLabel(rollCard, 1, "ช่องเป้าหมาย: กำลังค้นหา...", C.Dim, 10)
local rollNextBtn = makeActionBtn(rollCard, 2, "🔄 เปลี่ยนช่องเป้าหมาย (Ungifted)", C.CardAlt, function() end)
local rollStartBtn = makeActionBtn(rollCard, 3, "▶ เริ่มสุ่ม Gifted Basic Bee", C.Blue, function() end)
makeLabel(rollCard, 4, "สลับ Basic Egg ↔ Royal Jelly · หยุดทันทีเมื่อติด Gifted (ไม่สุ่มทับ Gifted เดิมเด็ดขาด)", C.Dim, 9)

local hiveQuickCard = makeCard(hiveR, 2, "⚡ Hive Actions")
makeActionBtn(hiveQuickCard, 1, "🏠 Go to Hive (วาร์ปกลับรัง)", C.CardAlt, function()
	local plat = getMyHivePlatform()
	local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
	if plat and hrp then
		hrp.CFrame = plat.CFrame + Vector3.new(0, 4, 0)
		notify("BSS Companion", "กลับมารังผึ้งแล้ว")
	else
		notify("BSS Companion", "ยังไม่พบรังผึ้งของคุณ")
	end
end)
makeActionBtn(hiveQuickCard, 2, "🍯 Convert Now (เริ่มแปลงน้ำผึ้ง)", C.AmberDim, function()
	pcall(function() Events.ClientCall("PlayerHiveCommand", "ToggleHoneyMaking") end)
end)

local ssaCard = makeCard(hiveR, 3, "✨ SSA Missing Gifted Checklist")
local ssaMissingLbl = makeLabel(ssaCard, 1, "กำลังโหลด...", C.Dim, 10)

-- ---------- TAB 3: TOYS & SHOP (AUTO-BLENDER + BADGES) ----------
local blenderCard = makeCard(shopL, 1, "🧪 Auto-Blender (คราฟต์อัตโนมัติ)")
local recipeIdx = 1
for i, r in ipairs(RECIPE_LIST) do if r == CFG.BLENDER_RECIPE then recipeIdx = i end end
local recipeBtn = makeActionBtn(blenderCard, 1, "สูตร: " .. CFG.BLENDER_RECIPE, C.CardAlt, function() end)
makeStepper(blenderCard, 2, "จำนวนต่อรอบ", "", 1, 50, 1, function() return CFG.BLENDER_COUNT end, function(v) CFG.BLENDER_COUNT = v end)
makeSwitch(blenderCard, 3, "Auto-Blender (สั่งคราฟต์เมื่อว่าง)", function() return CFG.AUTO_BLENDER end, function(v) CFG.AUTO_BLENDER = v end)
local blenderNowBtn = makeActionBtn(blenderCard, 4, "⚡ สั่งคราฟต์ตอนนี้ทันที", C.AmberDim, function() end)
local blenderStatusLbl = makeLabel(blenderCard, 5, "สถานะ: พร้อมใช้งาน", C.Dim, 10)

local badgeCard = makeCard(shopR, 1, "🏅 Badges & Quick Claims")
makeSwitch(badgeCard, 1, "Auto Collect Badges (รับแบดจ์อัตโนมัติ)", function() return CFG.AUTO_BADGES end, function(v) CFG.AUTO_BADGES = v end)
makeActionBtn(badgeCard, 2, "🏅 กดรับ Badges ที่พร้อมทั้งหมดตอนนี้", C.Green, function()
	local claimed = 0
	pcall(function()
		if BadgesMod and type(BadgesMod.List) == "table" then
			for name in pairs(BadgesMod.List) do
				pcall(function() Events.ClientCall("BadgeEvent", "Collect", name) end)
				claimed += 1
			end
		end
	end)
	notify("Collect Badges", "ส่งคำขอรับ Badges ครบทุกหมวดแล้ว")
end)
makeLabel(badgeCard, 3, "Tip: เปิด Glue Dispenser + Memory Match + Planters ใน Atlas BSS ควบคู่ได้เลย", C.Dim, 9)

-- ---------- TAB 4: HUD & PERFORMANCE ----------
local hudOptCard = makeCard(hudL, 1, "📊 Stats HUD")
makeSwitch(hudOptCard, 1, "แสดง Floating Stats HUD (ขอบจอซ้าย)", function() return CFG.STATS_HUD end, function(v)
	CFG.STATS_HUD = v
	statsHud.Visible = v
end)
makeActionBtn(hudOptCard, 2, "🔄 รีเซ็ตตัวนับ Honey/ชม. & Session", C.CardAlt, function()
	sessionStartTime = os.clock()
	sessionStartHoney = getCoreVal("Honey")
end)

local perfCard = makeCard(hudR, 1, "⚡ Performance (สายเปิดหลายจอ)")
local paint3DSwitch = nil
local function apply3DState(disabled)
	CFG.DISABLE_3D = disabled
	pcall(function() RunService:Set3dRenderingEnabled(not disabled) end)
	if paint3DSwitch then paint3DSwitch() end
end
paint3DSwitch = makeSwitch(perfCard, 1, "Disable 3D rendering (F7)", function() return CFG.DISABLE_3D end, function(v) apply3DState(v) end)
makeSwitch(perfCard, 2, "Hide other players' bees", function() return CFG.HIDE_OTHER_BEES end, function(v) CFG.HIDE_OTHER_BEES = v end)
makeStepper(perfCard, 3, "FPS Cap", " fps", 10, 120, 5, function() return CFG.FPS_CAP end, function(v)
	CFG.FPS_CAP = v
	pcall(function() if type(setfpscap) == "function" then setfpscap(v) end end)
end)

-- ---------- TAB 5: MOVEMENT & SERVER ----------
local moveCard = makeCard(moveL, 1, "🏃 Movement")
makeSwitch(moveCard, 1, "Custom WalkSpeed", function() return CFG.SPEED_ON end, function(v) CFG.SPEED_ON = v end)
makeStepper(moveCard, 2, "WalkSpeed", "", 16, 100, 4, function() return CFG.WALK_SPEED end, function(v) CFG.WALK_SPEED = v end)
makeSwitch(moveCard, 3, "Custom JumpPower", function() return CFG.JUMP_ON end, function(v) CFG.JUMP_ON = v end)
makeStepper(moveCard, 4, "JumpPower", "", 50, 140, 5, function() return CFG.JUMP_POWER end, function(v) CFG.JUMP_POWER = v end)
makeSwitch(moveCard, 5, "Infinite Jump", function() return CFG.INF_JUMP end, function(v) CFG.INF_JUMP = v end)

local tpCard = makeCard(moveR, 1, "📍 Field Teleport")
local fieldSelBtn = makeActionBtn(tpCard, 1, "ทุ่ง: " .. FIELD_LIST[selectedFieldIdx], C.CardAlt, function() end)
makeActionBtn(tpCard, 2, "⚡ วาร์ปไปทุ่งที่เลือก", C.Blue, function()
	local fname = FIELD_LIST[selectedFieldIdx]
	local fz = workspace:FindFirstChild("FlowerZones")
	local z = fz and fz:FindFirstChild(fname)
	local hrp = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
	if z and z:IsA("BasePart") and hrp then
		hrp.CFrame = z.CFrame + Vector3.new(0, 5, 0)
		notify("Field Teleport", "วาร์ปไป " .. fname .. " แล้ว")
	end
end)

local srvCard = makeCard(moveR, 2, "🌐 Server & Safety")
makeSwitch(srvCard, 1, "Anti-AFK (กันเตะหลุด 20 นาที)", function() return CFG.ANTI_AFK end, function(v) CFG.ANTI_AFK = v end)
makeActionBtn(srvCard, 2, "🔁 Rejoin Server เดิม", C.CardAlt, function()
	pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer) end)
end)

-- ---------- TAB 6: ATLAS GUIDE ----------
local atlasCardL = makeCard(atlasL, 1, "⚙️ ตั้งค่า Atlas BSS (Farming + Quests)")
makeLabel(atlasCardL, 1, table.concat({
	"• Farming → Field: Pine Tree Forest",
	"• สวม Bubble Mask ตอนฟาร์ม Pine Tree",
	"• Farming → Autofarm + Face Bubbles + Auto Convert (95–100%)",
	"• Quests → Auto Complete Quests: เปิด",
	"• Auto Claim: Spirit Bear, Science Bear, Polar Bear, Onett, Panda Bear",
	"• Best Blue Field: Pine Tree Forest",
}, "\n"), C.Text, 10)

local atlasCardR = makeCard(atlasR, 1, "⚙️ ตั้งค่า Atlas BSS (Combat + Planters + Toys)")
makeLabel(atlasCardR, 1, table.concat({
	"• Combat → Wait For Baby Love + King Beetle + Tunnel Bear + Coconut Crab",
	"• Planters → วน Blue Clay / Red Clay / Plastic เก็บ Comforting + Motivating + Satisfying",
	"• Toys → Auto Toys + Glue Dispenser + Wealth Clock + Memory Match",
	"• Settings → Use Red Cannon + Use Glider + Auto Rejoin",
}, "\n"), C.Text, 10)

-- =========================================================
-- WIRE DYNAMIC BUTTONS & HIVE/BLENDER ACTIONS
-- =========================================================
table.insert(connections, feedFoodBtn.Activated:Connect(function()
	feedFoodIdx = (feedFoodIdx % #FOOD_LIST) + 1
	CFG.FEED_FOOD = FOOD_LIST[feedFoodIdx]
	feedFoodBtn.Text = "อาหาร: " .. CFG.FEED_FOOD
	saveCfg()
end))
table.insert(connections, recipeBtn.Activated:Connect(function()
	recipeIdx = (recipeIdx % #RECIPE_LIST) + 1
	CFG.BLENDER_RECIPE = RECIPE_LIST[recipeIdx]
	recipeBtn.Text = "สูตร: " .. CFG.BLENDER_RECIPE
	saveCfg()
end))
table.insert(connections, fieldSelBtn.Activated:Connect(function()
	selectedFieldIdx = (selectedFieldIdx % #FIELD_LIST) + 1
	fieldSelBtn.Text = "ทุ่ง: " .. FIELD_LIST[selectedFieldIdx]
end))

local function setHiveStatus(msg)
	hiveStatusMsg = msg
	hiveStatusLbl.Text = "สถานะ: " .. msg
end

local function updateRollSlotLabel()
	if #rollCandidates == 0 then
		rollSlotLbl.Text = "ช่องเป้าหมาย: ไม่พบช่อง Ungifted"
		return
	end
	if rollSlotIndex > #rollCandidates then rollSlotIndex = 1 end
	local c = rollCandidates[rollSlotIndex]
	rollSlotLbl.Text = string.format("ช่อง [%d/%d]: (%d,%d) %s Lv.%d", rollSlotIndex, #rollCandidates, c.x, c.y, c.type, c.lvl)
end

table.insert(connections, rollNextBtn.Activated:Connect(function()
	if #rollCandidates > 0 then
		rollSlotIndex = (rollSlotIndex % #rollCandidates) + 1
		updateRollSlotLabel()
	end
end))

local function placeBlenderOrderOnce()
	local ok, res = pcall(function()
		return Events.ClientCall("BlenderCommand", "PlaceOrder", {
			Recipe = CFG.BLENDER_RECIPE,
			Count = CFG.BLENDER_COUNT,
		})
	end)
	if ok and res then
		pcall(function() ClientStatCache:Set("BlenderState", res) end)
		blenderStatusMsg = string.format("สั่งคราฟต์ %s ×%d แล้ว!", CFG.BLENDER_RECIPE, CFG.BLENDER_COUNT)
		blenderStatusLbl.Text = "สถานะ: " .. blenderStatusMsg
		return true
	end
	blenderStatusMsg = "สั่งไม่สำเร็จ (Blender ไม่ว่าง หรือวัตถุดิบไม่พอ)"
	blenderStatusLbl.Text = "สถานะ: " .. blenderStatusMsg
	return false
end
table.insert(connections, blenderNowBtn.Activated:Connect(function()
	task.spawn(placeBlenderOrderOnce)
end))

table.insert(connections, feedStartBtn.Activated:Connect(function()
	if hiveJobActive then
		hiveJobActive = false
		setHiveStatus("กำลังหยุดงาน...")
		return
	end
	hiveJobActive = true
	feedStartBtn.BackgroundColor3 = C.Red
	feedStartBtn.Text = "⏹ หยุดป้อนอาหาร"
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
					setHiveStatus(string.format("หยุด: %s เหลือ %d (สำรองคราฟต์ %d)", food, owned, keepMin))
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
					setHiveStatus("ผึ้งทุกตัวถึง Lv." .. CFG.FEED_TARGET_LV .. " ครบแล้ว!")
					notify("Hive Auto-Level", "อัปผึ้งถึง Lv." .. CFG.FEED_TARGET_LV .. " ครบทั้งรัง!")
					break
				end
				local amt = math.min(CFG.FEED_BATCH, avail)
				setHiveStatus(string.format("ป้อน %d %s → (%d,%d) %s Lv.%d", amt, food, lowest.x, lowest.y, lowest.type, lowest.lvl))
				local newCnt, resOk, newHc = Events.ClientCall("ConstructHiveCellFromEgg", lowest.x, lowest.y, food, amt, false, nil)
				if resOk then
					pcall(function()
						ClientStatCache:Set({ "Eggs", food }, newCnt)
						if type(newHc) == "table" then ClientStatCache:Set("Honeycomb", newHc) end
					end)
				else
					setHiveStatus("ป้อนไม่สำเร็จ (เช็กว่าอยู่ใกล้รัง)")
					break
				end
				task.wait(0.32)
			end
		end)
		hiveJobActive = false
		feedStartBtn.BackgroundColor3 = C.Green
		feedStartBtn.Text = "▶ เริ่มป้อนอาหารอัปเลเวล"
	end)
end))

table.insert(connections, rollStartBtn.Activated:Connect(function()
	if hiveJobActive then
		hiveJobActive = false
		setHiveStatus("กำลังหยุดสุ่ม...")
		return
	end
	local target = rollCandidates[rollSlotIndex]
	if not target then
		setHiveStatus("ไม่พบช่อง Ungifted")
		return
	end
	hiveJobActive = true
	rollStartBtn.BackgroundColor3 = C.Red
	rollStartBtn.Text = "⏹ หยุดสุ่มทันที"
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
					setHiveStatus("🎉 ติด Gifted " .. tostring(cell.Type) .. " แล้ว! (ใช้ " .. tries .. " รอบ)")
					notify("🎉 Gifted Stop!", "ติด Gifted " .. tostring(cell.Type) .. " ที่ (" .. target.x .. "," .. target.y .. ")")
					break
				end
				local useItem = (cell.Type == "Basic") and "RoyalJelly" or "Basic"
				if getEggCount(stats, useItem) <= 0 then
					setHiveStatus("หยุด: " .. useItem .. " หมด!")
					break
				end
				tries += 1
				setHiveStatus(string.format("สุ่ม #%d: %s → (%d,%d)", tries, useItem, target.x, target.y))
				local newCnt, resOk, newHc, newDisc = Events.ClientCall("ConstructHiveCellFromEgg", target.x, target.y, useItem, 1, false, nil)
				if resOk then
					pcall(function()
						ClientStatCache:Set({ "Eggs", useItem }, newCnt)
						if type(newHc) == "table" then ClientStatCache:Set("Honeycomb", newHc) end
						if type(newDisc) == "table" then ClientStatCache:Set("DiscoveredBees", newDisc) end
					end)
				else
					setHiveStatus("สุ่มไม่สำเร็จ — หยุดเพื่อความปลอดภัย")
					break
				end
				task.wait(0.32)
			end
		end)
		hiveJobActive = false
		rollStartBtn.BackgroundColor3 = C.Blue
		rollStartBtn.Text = "▶ เริ่มสุ่ม Gifted Basic Bee"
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

table.insert(connections, RunService.RenderStepped:Connect(function()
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

	local pingMs = 0
	pcall(function() pingMs = math.floor(StatsService.Network.ServerStatsItem["Data Ping"]:GetValue() + 0.5) end)
	fpsPingLbl.Text = string.format("%d fps · %d ms", lastFpsVal, pingMs)

	hudStateVal.Text = fieldName
	hudHoneyVal.Text = fmtNum(honey)
	hudPollenVal.Text = string.format("%s/%s (%d%%)", fmtNum(pollen), fmtNum(cap), pct)
	hudRateVal.Text = "+" .. fmtNum(rateHr) .. "/hr"
	hudEarnedVal.Text = "+" .. fmtNum(earned)
	hudSessionVal.Text = fmtDuration(elapsed)
	miniPill.Text = string.format("🐝 %s (+%s/hr) · %d%% · F8", fmtNum(honey), fmtNum(rateHr), pct)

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
		nextStep = "⚡ สลับใส่ Bubble Mask! (ยืน Pine Tree อยู่)"
	elseif not hasAccessory(stats, "Petal Wand") and not hasAccessory(stats, "Petal Belt") then
		nextStep = "🎯 ปิด Spirit Bear เควสต์ 10 → รับ Spirit Petal แรก"
	elseif not hasAccessory(stats, "Diamond Mask") then
		nextStep = string.format("🎯 เก็บ Diamond Mask (Egg %d/5, BlueExt %d/250)", getEggCount(stats, "Diamond"), getEggCount(stats, "BlueExtract"))
	elseif not hasAccessory(stats, "Coconut Canister") then
		nextStep = string.format("🎯 เก็บ Coconut Canister (TropDrink %d/150)", getEggCount(stats, "TropicalDrink"))
	elseif ssaCount < 40 then
		nextStep = string.format("🎯 ปั่น SSA Gifted ให้ครบ (%d/40)", ssaCount)
	else
		nextStep = "🏆 ครบ SSA! สุ่ม Pop Star → Blue Hive เต็มตัว"
	end
	nextStepLbl.Text = nextStep
	hudNextVal.Text = nextStep

	gearMatLbl.Text = string.format(
		"อาวุธ: %s | หมวก: %s\nกระเป๋า: %s | เข็มขัด: %s\nTicket:%d | DiaEgg:%d | StarJ:%d | Treat:%s\nBlueE:%d | RedE:%d | Oil:%d | Glue:%d | Glit:%d | Trop:%d",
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
				lbl.Text = "✅ สำเร็จ / มีแล้ว!"
				lbl.TextColor3 = C.GreenHi
			else
				local parts, allOk = {}, true
				for _, r in ipairs(g.reqs) do
					local cur = (r.kind == "honey") and honey or ((r.kind == "ssa") and ssaCount or getEggCount(stats, r.key))
					if cur < r.need then allOk = false end
					local icon = (cur >= r.need) and "✓" or "•"
					table.insert(parts, string.format("%s %s: %s / %s", icon, r.label, (r.kind == "honey" and fmtNum(cur) or tostring(cur)), (r.kind == "honey" and fmtNum(r.need) or tostring(r.need))))
				end
				lbl.Text = table.concat(parts, "\n")
				lbl.TextColor3 = allOk and C.GreenHi or C.Dim
			end
		end
	end

	local dupList, lowCnt = {}, 0
	for bt, cnt in pairs(typeCounts) do if cnt >= 2 then table.insert(dupList, bt .. "×" .. cnt) end end
	table.sort(dupList)
	for _, c in ipairs(cells) do if c.lvl < CFG.FEED_TARGET_LV then lowCnt += 1 end end
	hiveSummaryLbl.Text = string.format(
		"ผึ้ง: %d (Gifted:%d | SSA:%d/40) | <Lv.%d: %d ตัว\nตัวซ้ำ: %s",
		#cells, giftedCnt, ssaCount, CFG.FEED_TARGET_LV, lowCnt, (#dupList > 0 and table.concat(dupList, ", ") or "-")
	)

	local missLines = {}
	for _, rar in ipairs({ "Common", "Rare", "Epic", "Legendary", "Event", "Mythic" }) do
		local arr = missingByRarity[rar]
		if arr and #arr > 0 then
			table.insert(missLines, string.format("[%s %d] %s", rar, #arr, table.concat(arr, ", ")))
		end
	end
	ssaMissingLbl.Text = (#missLines > 0) and table.concat(missLines, "\n") or "🎉 ครบทุก Gifted แล้ว!"
end

-- Background automation thread (Auto-Blender, Auto-Badges, Auto-Buy, Hide Other Bees)
table.insert(threads, task.spawn(function()
	while running do
		pcall(refreshUI)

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

		task.wait(1.8)
	end
end))

local function stopAll()
	if not running then return end
	running = false
	hiveJobActive = false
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
notify("🐝 BSS Personal Hub v2.0", "พร้อมใช้งาน (F8 เปิด/ย่อ · F7 ปิด/เปิด 3D)")

-- Personal All-in-One BSS Loader (Atlas BSS v1.3.0 + BSS Companion v2.4.2 Pro)
-- Permanent loadstring — auto-fetches latest commit SHA of your personal repo!
-- Usage:
--   loadstring(game:HttpGet("https://raw.githubusercontent.com/MatTew-png/bss-personal-hub/main/dist/loader.lua"))()
-- Credit: Atlas BSS (https://github.com/Chris12089/atlasbss, AGPL-3.0)

-- Strict Game Guard: ONLY run in Bee Swarm Simulator (1537690962 / Hive Hub 4079902982) — never in Suwana!
if not game:IsLoaded() then
	game.Loaded:Wait()
end
local BSS_PLACES = { [1537690962] = true, [4079902982] = true }
if not BSS_PLACES[game.PlaceId] then
	print("[BSS Personal Hub] Blocked: not Bee Swarm Simulator (PlaceId=" .. tostring(game.PlaceId) .. ")")
	return
end

local REPO = "MatTew-png/bss-personal-hub"
local COMPANION_FILE = "dist/BSSCompanion.lua"
local ATLAS_SOURCES = {
	{ name = "v1.3.0-upstream", url = "https://github.com/Chris12089/atlasbss/releases/download/v1.3.0/script.luau" },
	{ name = "v1.0-upstream-fallback", url = "https://raw.githubusercontent.com/Chris12089/atlasbss/main/script.lua" },
	{ name = "v1.0-fork-backup", url = "https://raw.githubusercontent.com/MatTew-png/atlasbss/main/script.lua" },
}

-- 0) Auto-provision optimal Atlas BSS preset ("auto_max") on first run BEFORE Atlas loads
pcall(function()
	if type(writefile) ~= "function" or type(makefolder) ~= "function" then return end
	if type(isfolder) ~= "function" or not isfolder("atlas") then
		makefolder("atlas")
	end
	local presetPath = "atlas/auto_max.json"
	if type(isfile) ~= "function" or not isfile(presetPath) then
		local HttpService = game:GetService("HttpService")
		local Players = game:GetService("Players")
		local lp = Players.LocalPlayer
		local preset = {
			-- Farming (Pine Tree + Bubble Mask + Convert)
			field = "Pine Tree Forest",
			autofarm = true,
			face_bubbles = true,
			face_gbubbles = true,
			face_blooms = true,
			face_method = "BodyGyro",
			bubbles = true,
			blooms = true,
			petals = true,
			leaves = true,
			clouds = false,
			coconuts = true,
			showers = true,
			combo = true,
			precise = true,
			precise_mark = true,
			convert_honey = true,
			convert_honey_at = 98,
			convert_balloon_at = 48,
			convert_default_mask = "Bubble Mask",
			convert_instant = true,
			convert_allowed_instants = { ["Honey Wreath"] = true },
			convert_festive_gift = true,
			convert_cool_breeze = true,
			badges_claim = true,
			sprouts_enabled = true,
			puffs_enabled = true,
			puffs_min_lvl = 1,
			puffs_max_lvl = 15,
			puffs_min_rarity = "Common",
			-- Quests (ALL 13 NPCs + Event/Beesmas Quests)
			quest_enabled = true,
			quest_claim = {
				["Bee Bear"] = true, ["Black Bear"] = true, ["Brown Bear"] = true,
				["Bucko Bee"] = true, ["Dapper Bear"] = true, ["Honey Bee"] = true,
				["Mother Bear"] = true, ["Onett"] = true, ["Panda Bear"] = true,
				["Polar Bear"] = true, ["Riley Bee"] = true, ["Science Bear"] = true,
				["Spirit Bear"] = true,
			},
			quest_xmas = true,
			quest_xmas_prio = true,
			quest_beebear = true,
			quest_blackbear = true,
			quest_motherbear = true,
			quest_pandabear = true,
			quest_sciencebear = true,
			quest_dapperbear = true,
			quest_onett = true,
			quest_spiritbear = true,
			quest_blackbear2 = true,
			quest_brownbear = true,
			quest_buckobee = true,
			quest_rileybee = true,
			quest_honeybee = true,
			quest_polarbear = true,
			quest_pollen = true,
			quest_goo = true,
			quest_mobs = true,
			quest_rage_tokens = true,
			quest_puffs = true,
			quest_petals = true,
			quest_near_blooms = false,
			quest_memory_match = true,
			quest_toys = true,
			quest_tools = true,
			quest_planters = true,
			quest_allowed_planters = {
				["Plastic Planter"] = true, ["Candy Planter"] = true,
				["Red Clay Planter"] = true, ["Blue Clay Planter"] = true,
				["Tacky Planter"] = true, ["Pesticide Planter"] = true,
			},
			quest_best_blue_field = "Pine Tree Forest",
			quest_best_red_field = "Pepper Patch",
			quest_best_white_field = "Coconut Field",
			quest_goo_method = "Gumdrops",
			-- Toys, Beesmas Event Toys, All Dispensers, All 5 Memory Matches
			toys_enabled = true,
			toys_interrupt = true,
			toys_int_wl = { Combat = true, Planters = true, Quests = true, Toys = true },
			wealth_clock = true,
			honeystorm = true,
			sprout_summoner = true,
			beesmas_feast = true,
			candles = true,
			gingerbread_house = true,
			onett_lid_art = true,
			samovar = true,
			stockings = true,
			snow_machine = true,
			dispenser_blueberry = true,
			dispenser_honey = true,
			dispenser_strawberry = true,
			dispenser_treat = true,
			dispenser_coconut = true,
			dispenser_antpass = true,
			dispenser_robopass = true,
			dispenser_royaljelly = true,
			dispenser_glue = true,
			memorymatch_basic = true,
			memorymatch_mega = true,
			memorymatch_night = false,
			memorymatch_extreme = true,
			memorymatch_winter = true,
			-- Free Map Boosters (keep OFF while rushing main quests like Sway Away so bot stays on Quest fields!)
			boosters_enabled = false,
			boosters_allowed = {
				["Field Booster"] = true,
				["Blue Field Booster"] = true,
				["Red Field Booster"] = true,
			},
			boosters_min = 1,
			boosters_wanted = 1,
			-- Planters (Nectar Blue — strictly avoid Field Degradation & never plant in Pine Tree Forest)
			planters_enabled = true,
			planters_method = "Nectar",
			planters_nectar_preset = "Blue",
			planters_nectar_fields_bl = { ["Pine Tree Forest"] = true },
			planters_nectar_ignore_field_degradation = false,
			planters_nectar_comforting = true,
			planters_nectar_motivating = true,
			planters_nectar_satisfying = true,
			planters_nectar_harvest_after_time = true,
			planters_nectar_time_to_harvest = 2,
			planters_nectar_allowed_planters = {
				["Plastic Planter"] = true, ["Candy Planter"] = true,
				["Red Clay Planter"] = true, ["Blue Clay Planter"] = true,
				["Tacky Planter"] = true, ["Pesticide Planter"] = true,
			},
			-- Combat (High-value bosses + Aphid only; normal mobs killed ONLY when needed by Quests!)
			avoid_mobs = true,
			aphid = true,
			baby_love = false,
			king_beetle = true,
			tunnel_bear = true,
			vicious = true,
			mondo = true,
			mondo_loot = true,
			ladybug = false,
			beetle = false,
			spider = false,
			mantis = false,
			scorpion = false,
			werewolf = false,
			crab = false,
			-- Settings
			cannon = true,
			jump_shortcuts = true,
			glider = true,
			auto_rejoin = true,
		}
		writefile(presetPath, HttpService:JSONEncode(preset))
		local autoPath = "atlas/_autoload.json"
		local map = {}
		if type(readfile) == "function" and type(isfile) == "function" and isfile(autoPath) then
			local okR, raw = pcall(readfile, autoPath)
			if okR and type(raw) == "string" then
				local okD, dec = pcall(HttpService.JSONDecode, HttpService, raw)
				if okD and type(dec) == "table" then map = dec end
			end
		end
		if lp then
			map[tostring(lp.UserId)] = { "auto_max", lp.Name }
			writefile(autoPath, HttpService:JSONEncode(map))
		end
		print("[BSS Personal Hub] Provisioned optimal Atlas preset: atlas/auto_max.json")
	end
end)

local function fetchLatestSha()
	-- 1) GitHub Atom feed: zero API rate-limit, no User-Agent block, always latest commit!
	local okAtom, atom = pcall(function()
		return game:HttpGet("https://github.com/" .. REPO .. "/commits/main.atom?t=" .. tostring(os.time()))
	end)
	if okAtom and type(atom) == "string" then
		local sha = string.match(atom, "Commit/([0-9a-fA-F]+)")
		if sha and #sha == 40 then return sha end
	end
	-- 2) Fallback: GitHub API via executor request()
	local req = (type(request) == "function" and request) or (type(http_request) == "function" and http_request) or (type(syn) == "table" and syn.request)
	if req then
		local ok, res = pcall(req, {
			Url = "https://api.github.com/repos/" .. REPO .. "/commits/main",
			Method = "GET",
			Headers = { ["User-Agent"] = "BSSCompanion/2.0", ["Accept"] = "application/vnd.github+json" },
		})
		local body = (ok and type(res) == "table") and (res.Body or res.body) or nil
		if type(body) == "string" then
			local sha = string.match(body, '"sha"%s*:%s*"([0-9a-fA-F]+)"')
			if sha and #sha == 40 then return sha end
		end
	end
	return nil
end

-- 1) Load Personal BSS Companion v2.0 first (Floating Stats HUD, Roadmap, Hive Utility, Auto-Blender, Perf)
task.spawn(function()
	local sha = fetchLatestSha()
	local url = sha
		and ("https://raw.githubusercontent.com/" .. REPO .. "/" .. sha .. "/" .. COMPANION_FILE)
		or ("https://raw.githubusercontent.com/" .. REPO .. "/main/" .. COMPANION_FILE .. "?t=" .. tostring(os.time()))
	local okGet, src = pcall(function()
		return game:HttpGet(url)
	end)
	if okGet and type(src) == "string" and #src > 100 then
		local fn, err = loadstring(src)
		if type(fn) == "function" then
			print("[BSS Personal Hub] Companion loaded @ " .. (sha and string.sub(sha, 1, 7) or "main"))
			fn()
		else
			warn("[BSS Personal Hub] Companion compile error:", err)
		end
	else
		warn("[BSS Personal Hub] Failed to download Companion from:", url)
	end
end)

-- 2) Load Atlas BSS (Autofarm, Quests, Combat, Planters, Toys, RBC) with automatic fork fallback
if not _G.__ATLAS_BSS_LOADED__ then
	_G.__ATLAS_BSS_LOADED__ = true
	task.spawn(function()
		local loaded = false
		for _, source in ipairs(ATLAS_SOURCES) do
			local okA, srcA = pcall(function()
				return game:HttpGet(source.url)
			end)
			if okA and type(srcA) == "string" and #srcA > 1000 then
				local fnA, errA = loadstring(srcA)
				if type(fnA) == "function" then
					loaded = true
					print("[BSS Personal Hub] Atlas BSS loaded (" .. source.name .. ").")
					fnA()
					break
				else
					warn("[BSS Personal Hub] Atlas compile error (" .. source.name .. "):", errA)
				end
			else
				warn("[BSS Personal Hub] Atlas source unavailable (" .. source.name .. "), trying fallback...")
			end
		end
		if not loaded then
			_G.__ATLAS_BSS_LOADED__ = false
			warn("[BSS Personal Hub] All Atlas BSS sources failed to load.")
		end
	end)
end

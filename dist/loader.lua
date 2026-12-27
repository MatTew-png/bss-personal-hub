-- Personal All-in-One BSS Loader (Atlas BSS + BSS Companion v2.0)
-- Permanent loadstring — auto-fetches latest commit SHA of your personal repo!
-- Usage:
--   loadstring(game:HttpGet("https://raw.githubusercontent.com/MatTew-png/bss-personal-hub/main/dist/loader.lua"))()
-- Credit: Atlas BSS (https://github.com/Chris12089/atlasbss, AGPL-3.0)

local REPO = "MatTew-png/bss-personal-hub"
local COMPANION_FILE = "dist/BSSCompanion.lua"
local ATLAS_SOURCES = {
	{ name = "upstream", url = "https://raw.githubusercontent.com/Chris12089/atlasbss/main/script.lua" },
	{ name = "fork-backup", url = "https://raw.githubusercontent.com/MatTew-png/atlasbss/main/script.lua" },
}

local function fetchLatestSha()
	local ok, body = pcall(function()
		return game:HttpGet("https://api.github.com/repos/" .. REPO .. "/commits/main")
	end)
	if ok and type(body) == "string" then
		local sha = string.match(body, '"sha"%s*:%s*"([0-9a-fA-F]+)"')
		if sha and #sha == 40 then
			return sha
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

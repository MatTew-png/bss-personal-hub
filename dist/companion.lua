-- Standalone BSS Companion v2.0 Loader (without Atlas BSS)
-- Usage:
--   loadstring(game:HttpGet("https://raw.githubusercontent.com/MatTew-png/bss-personal-hub/main/dist/companion.lua"))()

-- Strict Game Guard: ONLY run in Bee Swarm Simulator (1537690962 / Hive Hub 4079902982) — never in Suwana!
if not game:IsLoaded() then
	game.Loaded:Wait()
end
local BSS_PLACES = { [1537690962] = true, [4079902982] = true }
if not BSS_PLACES[game.PlaceId] then
	print("[BSS Companion] Blocked: not Bee Swarm Simulator (PlaceId=" .. tostring(game.PlaceId) .. ")")
	return
end

local REPO = "MatTew-png/bss-personal-hub"
local FILE = "dist/BSSCompanion.lua"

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

local sha = fetchLatestSha()
local url = sha
	and ("https://raw.githubusercontent.com/" .. REPO .. "/" .. sha .. "/" .. FILE)
	or ("https://raw.githubusercontent.com/" .. REPO .. "/main/" .. FILE .. "?t=" .. tostring(os.time()))

local okGet, src = pcall(function()
	return game:HttpGet(url)
end)
assert(okGet and type(src) == "string" and #src > 100, "[BSS Companion] Failed to download from " .. url)

local fn, err = loadstring(src)
assert(type(fn) == "function", "[BSS Companion] Compile error: " .. tostring(err))

print("[BSS Companion] Loaded @ " .. (sha and string.sub(sha, 1, 7) or "main"))
return fn()

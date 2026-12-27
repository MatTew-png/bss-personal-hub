-- Standalone BSS Companion v2.0 Loader (without Atlas BSS)
-- Usage:
--   loadstring(game:HttpGet("https://raw.githubusercontent.com/MatTew-png/bss-personal-hub/main/dist/companion.lua"))()

local REPO = "MatTew-png/bss-personal-hub"
local FILE = "dist/BSSCompanion.lua"

local function fetchLatestSha()
	local req = (type(request) == "function" and request) or (type(http_request) == "function" and http_request) or (type(syn) == "table" and syn.request)
	if req then
		local ok, res = pcall(req, {
			Url = "https://api.github.com/repos/" .. REPO .. "/commits/main",
			Method = "GET",
			Headers = { ["User-Agent"] = "BSSCompanion/2.0", ["Accept"] = "application/vnd.github+json" },
		})
		if ok and type(res) == "table" and type(res.Body) == "string" then
			local sha = string.match(res.Body, '"sha"%s*:%s*"([0-9a-fA-F]+)"')
			if sha and #sha == 40 then return sha end
		end
	end
	local ok, body = pcall(function()
		return game:HttpGet("https://api.github.com/repos/" .. REPO .. "/commits/main")
	end)
	if ok and type(body) == "string" then
		local sha = string.match(body, '"sha"%s*:%s*"([0-9a-fA-F]+)"')
		if sha and #sha == 40 then return sha end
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

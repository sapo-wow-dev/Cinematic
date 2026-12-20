-- The frames scan meeting a frame whose name is secret (the audit kit's matrix; fix card
-- Tools/audits/2026-12-20-secret-scan-names.md):
--   python -I Tools/offline/run.py Tools/offline/secretscanmatrix.lua [forever|retail] < /dev/null
-- site: the look over UIParent's children with no addon row (top), a row's name pattern (pattern), a
-- row's function for unnamed frames (matchFn), a row's list of names (listed). name: one the row
-- wants, another, secret, none. A secret name must leave the frame alone, with no error.
-- LIMIT (secretstandin.lua): plain Lua accepts a stand-in as a table key, so the old code's error at
-- "listed" doesn't show offline; there the old code takes the frame.
local client = arg and arg[1] or "forever"
local Secret = dofile("Tools/offline/secretstandin.lua")
local realType = type
-- luacheck: push ignore 111 112 113 121 122
local ns, wow = dofile("Tools/offline/load.lua")(client, nil, function() Secret.Install() end)
-- luacheck: pop
ns.db.addonFrames = ns.db.addonFrames or {}
ns.db.handleAddonFrames = true
ns.db.handleFrames, ns.db.handleMeters, ns.db.handleSwing = true, true, true
rawset(ns, "PageOn", function() return true end)
rawset(ns, "ShowInSectionOn", function() return true end)

local function Taken(frame)
	for _, entry in ipairs(ns.managed or {}) do
		if entry.frame == frame then return "taken" end
	end
	return "left"
end

local cell = 0
local Matrix = dofile("Tools/offline/matrix.lua")
local cells = Matrix.Run({
	name = "secret-scan",
	fixed = { client = client },
	dims = {
		{ "site", { "top", "pattern", "matchFn", "listed" } },
		{ "name", { "wanted", "other", "secret", "none" } },
	},
	cell = function(c)
		cell = cell + 1
		local wanted = (c.site == "top" and "DamageMeter" or "") .. "Sn" .. cell .. "_want"
		local own = c.name == "wanted" and wanted or c.name == "other" and ("Sn" .. cell .. "_other") or nil
		local frame = wow.CreateFrame("Frame", own, UIParent)
		if own then rawset(_G, own, frame) end
		if c.name == "secret" then
			local hidden = Secret.New("string")
			rawset(frame, "GetName", function() return hidden end)
			if c.site == "listed" then rawset(_G, wanted, frame) end
		end
		local rows = {}
		if c.site == "pattern" then
			rows[1] = { key = "snP", loaded = true, patterns = { "_want$" } }
		elseif c.site == "matchFn" then
			rows[1] = { key = "snM", loaded = true, match = function(f) return f == frame end }
		elseif c.site == "listed" then
			rows[1] = { key = "snL", loaded = true, names = { wanted } }
		end
		ns.ADDON_FRAMES = rows
		ns.db.addonFrames.snP, ns.db.addonFrames.snM, ns.db.addonFrames.snL = true, true, true
		local ok, problem = pcall(ns.BuildManagedList)
		local outcome = ok and Taken(frame) or "error"
		frame:SetParent(nil) -- (so it can't break the cells after it)
		if not ok and os.getenv("MATRIX_NOPINS") ~= "1" then print(problem) end
		return outcome
	end,
	pins = {
		{ "", "left" },
		{ "site=matchFn name=none", "taken" },
		{ "site=top name=wanted", "taken" },
		{ "site=pattern name=wanted", "taken" },
		{ "site=listed name=wanted", "taken" },
	},
})
type = realType -- luacheck: ignore 121
if os.getenv("MATRIX_NOPINS") ~= "1" and (cells.fails or 0) > 0 then os.exit(1) end

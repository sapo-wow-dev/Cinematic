-- The Vision pages' live previews and their page's off card, and Emote
-- Vision's bands watched for its preview (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-11-vision-preview-gate.md):
--   python -I Tools/offline/run.py Tools/offline/visionpreviewgatematrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/visionpreviewgatematrix.lua --base <ref>
-- 1. vision-preview-gate: each registered preview (ns.visionPreviews), its page's
--    switch on or off, then the page switches painted (ns.PaintPageSwitches). The
--    outcome: the preview shown or hidden. The rule: with the page's off card up
--    the preview hides (held at the page's top it sat over the card, run qb077:
--    Damage Vision had the gate, the rest didn't).

local client = arg and arg[1] or "forever"
local timers = {}
local function RunTimers()
	local now = timers
	timers = {}
	for _, fn in ipairs(now) do pcall(fn) end
end
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	C_Timer.After = function(_, fn) timers[#timers + 1] = fn end -- luacheck: ignore 122
	-- (Hooks run, as in the game: the stand-in's never do.)
	-- luacheck: push ignore 111 121 122
	hooksecurefunc = function(target, name, post)
		if type(target) == "string" then target, name, post = _G, target, name end
		local old = target[name]
		rawset(target, name, function(...)
			local a, b, c, d = old(...)
			post(...)
			return a, b, c, d
		end)
	end
	-- luacheck: pop
	-- (The game's Damage Meter on, so only the page's switch gates Damage's: the
	-- stand-in doesn't know that setting.)
	local get = _G.GetCVar
	_G.GetCVar = function(name, ...) -- luacheck: ignore 121 122
		if name == "damageMeterEnabled" then return "1" end
		return get(name, ...)
	end
end)
RunTimers()
if ns.MakeLazyPages then ns.MakeLazyPages("visionpreviewgate test") end
RunTimers()
local db = ns.db
db.visionsAll, db.loadVisions = true, true
local PAGES = { quest = "Quest Vision",
	roll = "Roll Vision", duel = "Duel Vision" }
local IDS = { "quest", "roll", "duel" } -- (Vitals' and Damage's pictures are on their pages: vitalspage.lua, damagepage.lua; Emote's: emotepage.lua)
-- (Each page made once, its switch on, so its preview registers.)
for _, id in ipairs(IDS) do
	local key = ns.PageSwitchKey(PAGES[id])
	if key then db[key] = true end
	ns.OpenOptions(PAGES[id])
	RunTimers()
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "vision-preview-gate",
	fixed = { client = client },
	dims = { { "preview", IDS }, { "page", { "on", "off" } } },
	cell = function(c)
		local entry = ns.visionPreviews and ns.visionPreviews[c.preview]
		if not entry then return "not made" end
		local key = ns.PageSwitchKey(PAGES[c.preview])
		if not key then return "no switch" end
		ns.OpenOptions(PAGES[c.preview])
		RunTimers()
		db[key] = c.page == "on"
		if ns.PaintPageSwitches then ns.PaintPageSwitches() end
		local shown = entry.preview:IsShown() and "shown" or "hidden"
		db[key] = true
		if ns.PaintPageSwitches then ns.PaintPageSwitches() end
		return shown
	end,
	pins = {
		{ "page=on", "shown" },
		{ "page=off", "hidden" },
	},
})

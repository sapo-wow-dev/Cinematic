-- What only the frames' pass lets go of, as the pass goes to rest (the audit
-- kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-12-frames-rest-let-go.md), on the replay bench:
--   python -I Tools/offline/run.py Tools/offline/restletgomatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/restletgomatrix.lua forever --base <ref>
-- A player on Cinema, everything faded in CineMode, then nothing can fade any
-- more: a switch to Blank Slate, or every row of the HUD on Always. Or to
-- Subtle, whose rows still fade (no rest). The chat window's button column and
-- the personal resource display's power and class bars beside the frames they
-- belong to (the chat window, the display), the game's display on or off.
-- Each cell: the part / the frame it belongs to after the change, after a
-- fight, and on Balanced after it, in CineMode, where they must hide again.
-- (The display off and the pass awake: "not drawn", the pass leaves its frames
-- out. Resting it's read all the same: turned on later, the bars must be up.)
-- (Found by Tools/offline/switchreload.lua, 2026-12-12: both stayed hidden
-- till a reload, since the pass could rest at all, v2.1.40.)
-- luacheck: push ignore 111 112 113 121 122 142 143
local client = arg and arg[1] or "forever"
local Bench = dofile("Tools/sim/bench.lua")
local frameMap = assert(Bench.FrameMap(nil, client), "no frame map")
-- (The map's alphas are from a faded UI: the game's frames start drawn.)
for _, info in pairs(frameMap) do info.alpha = "1" end
local FPS = 20

local function Play(bench, seconds)
	for _ = 1, seconds * FPS do bench:Step(1 / FPS) end
end
local function Up(frame)
	local a = frame:GetAlpha()
	return type(a) == "number" and (a > 0.99 and "up" or a < 0.01 and "hidden" or ("%.2f"):format(a)) or "?"
end
local function Seen(ns)
	local display = PersonalResourceDisplayFrame
	return { rests = ns.framesResting, strip = Up(ChatFrame1.buttonFrame) .. "/" .. Up(ChatFrame1),
		power = Up(display.PowerBar) .. "/" .. Up(display), class = Up(display.ClassFrameContainer) .. "/" .. Up(display) }
end

-- Every row Always, as their ticks write it, and the Swing timer's fades off.
local function Always(ns)
	local db = ns.db
	for _, item in ipairs(ns.COMBAT_SHOW) do
		local key = ns.FollowKey(item.key)
		local setting = ns.CINE_SHOW_SETTING[key] or ns.CINE_SHOW_SETTING[item.key]
		if setting then db[setting] = true end
		db.cineShow[item.key], db.cineShow[key] = true, true
	end
	db.swingSmartShow, db.swingHideOffHand = false, false
	ns.BumpSettings()
end

-- (Each change played once, its parts read from the same play.)
local played = {}
local function Case(to, display)
	local key = to .. display
	if played[key] then return played[key] end
	local bench = Bench.New({ client = client, fps = FPS, frameMap = frameMap,
		cvars = { nameplateShowSelf = display == "on" and "1" or "0" } })
	local ns = bench.ns
	bench:Fire("PLAYER_ENTERING_WORLD", true, false)
	bench:Fire("LOADING_SCREEN_DISABLED")
	Play(bench, 2)
	assert(ns.SetProfile("Cinema"))
	Play(bench, 20)
	SetCVar("nameplateShowSelf", display == "on" and "1" or "0")
	Play(bench, 5)
	if to == "always" then
		Always(ns)
	else
		assert(ns.SetProfile(to == "blank" and "Blank Slate" or "Subtle"))
	end
	Play(bench, 30)
	local after = Seen(ns)
	bench.state.player.combat = true
	bench:Fire("PLAYER_REGEN_DISABLED")
	Play(bench, 4)
	bench.state.player.combat = false
	bench:Fire("PLAYER_REGEN_ENABLED")
	Play(bench, 20)
	local fought = Seen(ns)
	assert(ns.SetProfile("Balanced"))
	Play(bench, 30)
	played[key] = { after = after, fought = fought, back = Seen(ns), errors = next(bench.count.errors) }
	return played[key]
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "rest-let-go",
	fixed = { client = client },
	dims = {
		{ "to", { "blank", "always", "subtle" } },
		{ "display", { "on", "off" } },
		{ "part", { "strip", "power", "class" } },
		{ "when", { "after", "fought", "back" } },
	},
	cell = function(c)
		local case = Case(c.to, c.display)
		if case.errors then return "error: " .. case.errors end
		local seen = case[c.when]
		if c.display == "off" and c.part ~= "strip" and not seen.rests then return "awake not drawn" end
		return (seen.rests and "resting " or "awake ") .. seen[c.part]
	end,
	pins = {
		{ "", "resting up/up" },
		{ "to=subtle", "awake up/up" },
		{ "when=back", "awake hidden/hidden" },
		{ "to=subtle display=off part=power", "awake not drawn" },
		{ "to=subtle display=off part=class", "awake not drawn" },
		{ "when=back display=off part=power", "awake not drawn" },
		{ "when=back display=off part=class", "awake not drawn" },
	},
})
-- luacheck: pop

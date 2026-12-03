-- /cine debug selftextstyle: the Text on You page (Style/SelfTextStyle.lua)
-- in game, one run, ONE thing to do (2026-11-21, the user: no more test after
-- test): heal yourself once, or take one hit. The rest it does itself, each
-- screenshot its own (the kit paces them).
--
-- A kit test (Dev/TestKit.lua). Steps:
--   1 samples  the page on, Free side, Up: a sample of each kind drawn by us
--              at your spot (PASS: drawn)
--   2 looks    Split, Arc, Damage taken pink: samples again (PASS: drawn,
--              the shot shows the look)
--   3 real     "heal yourself once (or take a hit)": waits for the game's own
--              message, no time limit; copied into ours, the game's hidden
--              (PASS: copied, shown)
--   4 game's   Who draws The game's: its frame back, our copying stopped
--              (PASS: state)
-- An error in a step fails its verdict. Your settings put back at the end
-- (the kit's undo), the page refreshed. Into CinematicDB.selfTextStyleLog.
-- Dev copy only.
local _, ns = ...

local KEYS = { "styleGeneral", "selfTextStyle", "selfTextBy", "selfTextSide", "selfTextMotion", "selfText_damageColor",
	"selfText_damageR", "selfText_damageG", "selfText_damageB", "selfTextFollow", "selfText_healColor" }

-- (Step 3: the game's last drawn message's color, as it gave it to its
-- AddMessage, to hold ours against. Audit 2026-12-03: mana gains showed red.)
local lastGame
local function TapGame()
	local frame = _G.CombatText
	if lastGame ~= nil or type(frame) ~= "table" or type(frame.AddMessage) ~= "function" then return lastGame ~= nil end
	lastGame = false
	hooksecurefunc(frame, "AddMessage", function(_, _, _, r, g, b) lastGame = { r, g, b } end)
	return true
end
local SAMPLES = { { "-26", "damage" }, { "+120", "heal" }, { "Dodge", "miss" }, { "-74", "damage", true },
	{ "<2 Combo Points>", "combo" }, { "Mana Low", "low" } }

local errors, errorsAt, firstError = 0, 0, nil
local logHooked = false

local function Counts()
	local state = ns.SelfTextState()
	return { copied = state.stats.copied, shown = state.stats.shown }, state
end
local function StateLine(state)
	local kinds = {}
	for kind, n in pairs(state.stats.kinds) do kinds[#kinds + 1] = kind .. "=" .. n end
	table.sort(kinds)
	local frame = _G.CombatText
	return ("by %s hidden %s (game's alpha %s) hooked %s live %d spot %.0f | kinds %s"):format(tostring(state.by),
		tostring(state.hidden), type(frame) == "table" and tostring(frame:GetAlpha()) or "-", tostring(state.hooked), state.live,
		state.spot or 0, #kinds > 0 and table.concat(kinds, " ") or "none")
end
local function Set(r, values)
	for key, value in pairs(values) do r:Set(key, value) end
	ns.RefreshSelfTextStyle()
end
local function Verdict(r, pass, detail)
	if errors > errorsAt then
		pass, detail = false, ("ERRORS %d (first: %s)"):format(errors - errorsAt, firstError or "?")
	end
	errorsAt, firstError = errors, nil
	r:Verdict(pass, ("%s | %s"):format(detail, StateLine(select(2, Counts()))))
end
local function Samples(r)
	for index, sample in ipairs(SAMPLES) do
		ns.SelfTextSample(sample[1], sample[2], sample[3])
		if index < #SAMPLES then r:Sleep(0.15) end
	end
end
local function SampleStep(r, values, label)
	Set(r, values)
	r:Log(StateLine(select(2, Counts())))
	local before = Counts()
	Samples(r)
	r:Sleep(0.6)
	local drawn = Counts().shown - before.shown
	r:Shot(label)
	Verdict(r, drawn == #SAMPLES, ("%d of %d drawn"):format(drawn, #SAMPLES))
end

ns.TestKit.Define({
	name = "selftextstyle",
	key = "selfTextStyle",
	title = "Text on You",
	about = "the Text on You page: samples, two looks, one real message copied, the game's back",
	needs = "A way to heal yourself or take one hit (a mob, a fall)",
	settings = KEYS,
	cvars = { "enableFloatingCombatText" },
	files = { "Style/SelfTextStyle.lua" },
	context = function()
		return ("Shoulder Cam %s"):format(tostring(ns.db.shoulderCam))
	end,
	setup = function(r)
		ns.debugNoCopyWindow = true
		if not logHooked then
			logHooked = true
			hooksecurefunc(ns, "Log", function(kind, text)
				if kind == "deverror" and ns.TestKit.Running() and ns.TestKit.Running().def.name == "selftextstyle" then
					errors = errors + 1
					firstError = firstError or tostring(text):sub(1, 160)
				end
			end)
		end
		errorsAt, firstError = errors, nil
		r:Set("styleGeneral", true)
		r:Set("selfTextStyle", true)
		r:Set("selfTextFollow", true)
	end,
	putBack = function()
		if ns.RefreshSelfTextStyle then ns.RefreshSelfTextStyle() end
		return "the page refreshed"
	end,
	steps = {
		{ key = "samples", title = "samples beside you", handsOff = true, run = function(r)
			SampleStep(r, { selfTextBy = "ours", selfTextSide = "free", selfTextMotion = "up" }, "1 samples")
		end },
		{ key = "looks", title = "hits pink on one side, heals on the other, arcing", handsOff = true, run = function(r)
			SampleStep(r, { selfTextSide = "split", selfTextMotion = "arc", selfText_damageColor = "custom",
				selfText_damageR = 1, selfText_damageG = 0.3, selfText_damageB = 1 }, "2 looks")
		end },
		{ key = "real", title = "the game's own text copied", run = function(r)
			-- (The game's colors, to hold ours against them.)
			Set(r, { selfTextBy = "ours", selfTextSide = "free", selfTextMotion = "up",
				selfText_damageColor = "game", selfText_healColor = "game" })
			local tapped = TapGame()
			local startState = select(2, Counts())
			r:Log(StateLine(startState))
			local before = Counts()
			local noEventBefore = startState.stats.noEvent
			r:WaitFor("HEAL YOURSELF ONCE (or take one hit).",
				{ check = function() return Counts().shown > before.shown end })
			r:Sleep(0.4)
			local now, state = Counts()
			r:Shot("3 real")
			-- (Each copy named by the event the game drew it for: none without one;
			-- the newest of ours in the color the game gave its own.)
			local text = state.stats.lastShown
			local game = lastGame or nil
			local function C(c) return c and ("%.2f %.2f %.2f"):format(c[1] or -1, c[2] or -1, c[3] or -1) or "-" end
			local same = game and text and text.r == game[1] and text.g == game[2] and text.b == game[3]
			local noEvent = state.stats.noEvent - noEventBefore
			Verdict(r, now.copied > before.copied and state.hidden and state.hooked == true and noEvent == 0 and same,
				("%d copied, %d shown, the game's hidden %s, hooked %s, with no event %d, color game %s ours %s (tap %s)")
					:format(now.copied - before.copied, now.shown - before.shown, tostring(state.hidden),
						tostring(state.hooked), noEvent, C(game), text and C({ text.r, text.g, text.b }) or "-",
						tostring(tapped)))
		end },
		{ key = "games", title = "the game's own text back", handsOff = true, run = function(r)
			Set(r, { selfTextBy = "game" })
			local frame = _G.CombatText
			local state = select(2, Counts())
			-- (An alpha that isn't a plain number can't be judged: not held against it.)
			local alpha = type(frame) == "table" and frame:GetAlpha()
			Verdict(r, not state.hidden and state.by == "game" and (type(alpha) ~= "number" or alpha > 0),
				("hidden %s, by %s"):format(tostring(state.hidden), tostring(state.by)))
		end },
	},
})

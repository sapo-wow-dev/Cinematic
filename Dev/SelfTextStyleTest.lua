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
--   5 gamemotion  Motion The game's (2026-12-09), Over you, following the
--              Shoulder Cam: samples, a crit among them (PASS: drawn, hits 25
--              tall and crits 30, at your spot)
--   6 mirror   the defaults (2026-12-09: the game's text mirrored, only moved
--              with the Shoulder Cam): the game's own shown too, ours 150 to
--              its right (Across 150, Follow off). "Fight, heal yourself; keep
--              on till a crit". Shots of the first message (0.15, 1.4 s) and
--              of a crit (as seen, 1.2 s), for the pixel check
--              (Tools/tests/self-text-mirror.md). PASS: mirrored, none
--              unread, a crit mirrored, the twin unseen, no errors.
--              (Was gamematch, samples beside the game's: q1a0e, replaced.)
-- Steps 5-6 alone: /cine debug selftextstyle gamemotion mirror.
-- An error in a step fails its verdict. Your settings put back at the end
-- (the kit's undo), the page refreshed. Into CinematicDB.selfTextStyleLog.
-- Dev copy only.
local _, ns = ...

local KEYS = { "styleGeneral", "selfTextStyle", "selfTextBy", "selfTextSide", "selfTextMotion", "selfText_damageColor",
	"selfText_damageR", "selfText_damageG", "selfText_damageB", "selfTextFollow", "selfText_healColor", "selfTextAcross", "selfTextMerge",
	"selfTextSize", "selfTextFont", "selfTextEdge", "selfTextHeight", "selfText_healMotion", "selfText_damageMotion",
	"shoulderCam", "shoulderCamFrames", "shoulderCamFollowSelfText", "selfTextAlways" }

-- Every combo text up, on the screen's board and the mirror's: one line each
-- (its board, motion, side, mirrored, age, where it sits, where it started).
-- (A number we can read: the game's places are secret in fights, ours from its start.)
local function Num(v)
	if type(v) ~= "number" or (issecretvalue and issecretvalue(v)) then return nil end
	return v
end
local function Show(v)
	if v == nil then return "nil" end
	if issecretvalue and issecretvalue(v) then return "secret" end
	return tostring(v)
end
local function ComboTexts()
	local list = {}
	for name, board in pairs({ screen = ns.SelfTextScreenBoard, mirror = ns.SelfTextMirrorBoard }) do
		for _, text in ipairs(board and board.live or {}) do
			if text.group == "combo" then
				local _, _, _, x, y = text:GetPoint(1)
				local okB, bottom = pcall(text.GetBottom, text)
				list[#list + 1] = { board = name, text = text, motion = text.motion, side = text.side, mirror = text.mirror and true or false,
					born = text.born or 0, x = Num(x), y = Num(y), rawX = x, rawY = y,
					bottom = okB and Num(bottom) or nil, gy0 = Num(text.gy0), startY = Num(text.startY), yPos = Num(text.yPos) }
			end
		end
	end
	table.sort(list, function(a, b) return a.born < b.born end)
	return list
end
local function ComboLines(r, list)
	local t0 = list[1] and list[1].born or 0
	for index, c in ipairs(list) do
		r:Log(("combo %d: board %s, motion %s, side %s, mirrored %s, +%.3f s, point x %s y %s, bottom %s, gy0 %s, startY %s, yPos %s"):format(
			index, c.board, tostring(c.motion), tostring(c.side), tostring(c.mirror), c.born - t0, Show(c.rawX), Show(c.rawY),
			Show(c.bottom), Show(c.gy0), Show(c.startY), Show(c.yPos)))
	end
end
-- Two combo texts told apart: 12 UI units either way (a line is 25 tall).
local function ComboApart(list, least)
	if #list < 2 then return false, "fewer than 2 up" end
	local a, b = list[1], list[2]
	local dx = (a.x and b.x) and math.abs(a.x - b.x) or 0
	local dy = (a.bottom and b.bottom) and math.abs(a.bottom - b.bottom) or (a.y and b.y and math.abs(a.y - b.y)) or (a.yPos and b.yPos and math.abs(a.yPos - b.yPos)) or nil
	if dy == nil then return false, ("places unreadable (secret): across %.1f"):format(dx) end
	-- (Beside: the 2nd on another side than the 1st, the user 2026-12-16; the x is
	-- secret on the mirror, the side is ours and plain. Both q7d39 and q0105 passed
	-- on "up" alone with the two in one column.)
	local beside = a.side ~= nil and b.side ~= nil and a.side ~= b.side
	return (beside or dx >= (least or 12)) and dy >= 12, ("apart across %.1f, up %.1f, sides %s and %s"):format(dx, dy,
		tostring(a.side), tostring(b.side))
end

-- (Step 3: the game's last drawn message's color, as it gave it to its
-- AddMessage, to hold ours against. Audit 2026-12-03: mana gains showed red.)
local lastGame
local function TapGame()
	local frame = _G.CombatText
	if lastGame ~= nil or type(frame) ~= "table" or type(frame.AddMessage) ~= "function" then return lastGame ~= nil end
	lastGame = false
	hooksecurefunc(frame, "AddMessage", function(_, _, _, r, g, b)
		lastGame = { r, g, b }
	end)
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
		ns.selfTextGameShown = nil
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
		{ key = "gamemotion", title = "Motion The game's: samples at your spot", handsOff = true,
			proven = "qb2b9: sizes 25 and 30, at your spot, no errors", run = function(r)
			Set(r, { selfTextBy = "ours", selfTextSide = "over", selfTextMotion = "game", selfTextAcross = 0,
				selfText_damageColor = "game", selfText_healColor = "game" })
			local shift = ns.ShoulderYouShift and ns.ShoulderYouShift() or 0
			r:Log(("Shoulder Cam slide %.0f, Float mode %s, WorldFrame %.0f x %.0f, UIParent %.0f tall"):format(shift,
				tostring(GetCVar("floatingCombatTextFloatMode_v2")), WorldFrame:GetWidth(), WorldFrame:GetHeight(),
				UIParent:GetHeight()))
			local before = Counts()
			local hit = ns.SelfTextSample("-26", "damage")
			r:Sleep(0.15)
			local crit = ns.SelfTextSample("-74", "damage", true)
			r:Sleep(0.15)
			local heal = ns.SelfTextSample("+120", "heal")
			r:Sleep(0.3)
			local drawn = Counts().shown - before.shown
			r:Shot("5 the game's motion, at your spot")
			local function Size(text) return text and select(2, text:GetFont()) or 0 end
			local function X(text)
				if not text then return 0 end
				local x = select(4, text:GetPoint(1)) -- (not "text and text:GetPoint": and keeps one value)
				return type(x) == "number" and x or 0
			end
			local spot = ns.SelfTextScreenBoard.youX or 0
			r:Log(("hit %.1f tall at x %.1f, crit %.1f at %.1f, heal %.1f at %.1f; your spot %.1f"):format(Size(hit), X(hit),
				Size(crit), X(crit), Size(heal), X(heal), spot))
			Verdict(r, drawn == 3 and math.abs(Size(hit) - 25) < 0.6 and math.abs(Size(crit) - 30) < 0.6
				and math.abs(X(heal) - spot) < 12,
				("%d of 3 drawn; hit %.1f (25), crit %.1f (30); heal %.1f from your spot"):format(drawn, Size(hit),
					Size(crit), X(heal) - spot))
		end },
		{ key = "mirror", title = "the default: the game's text mirrored, beside the game's own", run = function(r)
			-- (The defaults, each set: the game's own look; only Across 150 so the
			-- shots show both, and Follow off so the gap is just that.)
			Set(r, { selfTextBy = "ours", selfTextSide = "over", selfTextMotion = "game", selfTextFollow = false,
				selfTextAcross = 150, selfTextHeight = 0, selfTextMerge = false, selfTextSize = 1, selfTextFont = "game",
				selfTextEdge = "game", selfText_healColor = "game", selfText_damageColor = "game",
				selfText_healMotion = "general", selfText_damageMotion = "general" })
			ns.selfTextGameShown = true
			ns.RefreshSelfTextStyle()
			local _, state = Counts()
			local stats = state.stats
			local game = _G.CombatText
			r:Log(("mirror hooked %s; the game's frame alpha %s, strata %s; WorldFrame %.0f x %.0f, float mode %s"):format(
				tostring(state.mirrorHooked), tostring(game and game:GetAlpha()), tostring(game and game:GetFrameStrata()),
				WorldFrame:GetWidth(), WorldFrame:GetHeight(), tostring(GetCVar("floatingCombatTextFloatMode_v2"))))
			local mirrored0, crits0, unread0, dropped0 = stats.mirrored or 0, stats.mirrorCrits or 0,
				stats.mirrorUnread or 0, stats.dropped or 0
			local copied0 = stats.copied
			local lastAt0 = stats.mirrorLastAt
			r:WaitFor("FIGHT A MOB and HEAL YOURSELF.\nOurs shows 150 right of the game's own, the same.",
				{ check = function() return stats.mirrorLastAt ~= lastAt0 and "mirrored" end })
			local function ShotAt(from, at, label)
				local wait = from + at - GetTime()
				if wait > 0 then r:Sleep(wait) end
				r:Log(("shot %.2f s after it"):format(GetTime() - from))
				r:Shot(label, { before = 0 })
			end
			local first = stats.mirrorLastAt
			ShotAt(first, 0.15, "6 mirror: first message, 0.15 s (game's left, ours 150 right)")
			ShotAt(first, 1.4, "6 mirror: first message, 1.4 s")
			r:Log(("twin's alpha on screen %s"):format(tostring(ns.SelfTextState().twinAlpha)))
			if (stats.mirrorCrits or 0) == crits0 then
				-- (Sitting: the mob's next hit is a crit, the user 2026-12-09.)
				r:WaitFor("SIT DOWN in the fight: the mob's next hit is a CRIT.", { check = function()
					return (stats.mirrorCrits or 0) > crits0 and "a crit"
				end })
			end
			local critAt = stats.mirrorCritAt
			-- (Seen within 0.2 s, the wait's poll: its pop, 0.2 s long, is mostly
			-- over; the pop's steps are the offline check's, selftextstyle.lua 18.
			-- One shot a second at most, the kit's.)
			ShotAt(critAt, 0.1, "6 mirror: a crit, as soon as seen")
			ShotAt(critAt, 1.2, "6 mirror: the crit, 1.2 s (crits don't climb)")
			r:Sleep(2)
			state = select(2, Counts())
			local mirrored = (stats.mirrored or 0) - mirrored0
			local unread = (stats.mirrorUnread or 0) - unread0
			r:Log(("copied %d, mirrored %d, unread %d, crits %d, dropped %d; up now %d; twin's alpha %s"):format(
				stats.copied - copied0, mirrored, unread, (stats.mirrorCrits or 0) - crits0, (stats.dropped or 0) - dropped0,
				state.mirrorLive, tostring(state.twinAlpha)))
			ns.selfTextGameShown = nil
			ns.RefreshSelfTextStyle()
			Verdict(r, state.mirrorHooked and mirrored > 0 and unread == 0 and (stats.mirrorCrits or 0) > crits0
				and state.twinAlpha == 0,
				("mirrored %d, unread %d, a crit %s, the twin unseen %s"):format(mirrored, unread,
					tostring((stats.mirrorCrits or 0) > crits0), tostring(state.twinAlpha == 0)))
		end },
		-- Two combo texts at once with the page OFF (the Follow HUD's row draws
		-- them, WoW Forever, defaults): the user 2026-12-16, "<2 Combo Points>"
		-- and "<3 Combo Points>" stack on each other. Asked: are the 2nd's
		-- start and place set from the 1st (GameStart / MirrorStart), or one
		-- event? First two of ours made by hand in one frame, then the real ones.
		{ key = "combopair", title = "row on, page off: two combo texts in one frame, apart?", handsOff = true, run = function(r)
			r:Set("selfTextStyle", false)
			r:Set("shoulderCam", true)
			r:Set("shoulderCamFrames", true)
			r:Set("shoulderCamFollowSelfText", true)
			ns.RefreshSelfTextStyle()
			r:NeedsOn("Text on You's row on the Follow HUD", function()
				local on = ns.ShoulderTextFollows and ns.ShoulderTextFollows()
				return on, on and "on" or "off here (retail, or the Shoulder Cam paused)"
			end)
			local state = ns.SelfTextState()
			r:Log(("row %s, by %s, page draws %s, side %s, merge %s, Float mode %s, UIParent %.0f tall"):format(
				tostring(state.row), tostring(state.by), tostring(ns.SelfTextPageDraws()),
				tostring(ns.db.selfTextSide), tostring(ns.db.selfTextMerge), tostring(GetCVar("floatingCombatTextFloatMode_v2")),
				UIParent:GetHeight()))
			-- (The row's own defaults: the same words the game gives, one frame.)
			ns.SelfTextSample("<2 Combo Points>", "combo")
			ns.SelfTextSample("<3 Combo Points>", "combo")
			r:Sleep(0.3)
			local list = ComboTexts()
			ComboLines(r, list)
			r:Shot("combopair made by hand", { behind = list[1] and list[1].text })
			local apart, detail = ComboApart(list)
			Verdict(r, apart, detail)
		end },
		{ key = "comboreal", title = "row on, page off: the game's real two combo texts, apart?", run = function(r)
			r:Set("selfTextStyle", false)
			r:Set("shoulderCam", true)
			r:Set("shoulderCamFrames", true)
			r:Set("shoulderCamFollowSelfText", true)
			ns.RefreshSelfTextStyle()
			r:NeedsOn("Text on You's row on the Follow HUD", function()
				local on = ns.ShoulderTextFollows and ns.ShoulderTextFollows()
				return on, on and "on" or "off here (retail, or the Shoulder Cam paused)"
			end)
			local stats = ns.SelfTextState().stats
			local mirrored0, unread0 = stats.mirrored or 0, stats.mirrorUnread or 0
			r:WaitFor("GAIN 2 COMBO POINTS TOGETHER, the way it stacks for you\n(two <N Combo Points> texts born within 0.3 s; later pairs are ignored).",
				{ check = function()
					-- (Together: born within 0.3 s, the user's case. qfb48 took a pair 1.3 s apart.)
					local list = ComboTexts()
					for i = 2, #list do
						if list[i].born - list[i - 1].born < 0.3 then return "two combo texts up together" end
					end
				end })
			local list = ComboTexts()
			ComboLines(r, list)
			r:Shot("combo real", { behind = list[1] and list[1].text, before = 0 })
			r:Log(("mirrored %d, unread %d"):format((stats.mirrored or 0) - mirrored0, (stats.mirrorUnread or 0) - unread0))
			-- (The pair that was born together, not the first two up: q1e80's 2nd and 3rd were
			-- 0.017 s apart and the 1st 1.4 s before them; the verdict took the 1st and 2nd.)
			local pair = list
			for i = 2, #list do
				if list[i].born - list[i - 1].born < 0.3 then pair = { list[i - 1], list[i] } break end
			end
			local apart, detail = ComboApart(pair, 30)
			Verdict(r, apart, detail)
		end },
	},
})

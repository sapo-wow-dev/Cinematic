-- /cine debug cursortest: one run checking Cursor Hide's Replace cursor icon
-- (2026-11-19): ours over open ground and the UI, the game's own over things
-- with one (a mailbox, an NPC, an enemy). It sets itself up (the page on,
-- its warning accepted, Replace on with the fishing hook; the kit keeps
-- CineMode off), runs the cursor name probe (/cine debug cursorsize names),
-- then each step waits as long as it takes for the mouse to be over the right
-- thing, and asks Yes / No / Skip with buttons. Every change of state is
-- logged, with each step's flips between ours and the game's.
--
-- /cine debug cursortest methods: what the flashing is. Our way of seeing
-- what's under the mouse steps our cover aside, and the game shows its
-- pointer while it's aside (the logs: every flash is a look). This tries the
-- other ways, each for two questions: does it flash as you move over open
-- ground, and does the game's own cursor show over an NPC.
--   cover: ours always, never looking (no flash expected, no NPC cursor)
--   nocover: no cover, ours set every frame (the game may put its own back)
--   propagate: the cover passes the mouse's movement on to the world
--
-- A kit test (Dev/TestKit.lua), into CinematicDB.cursortestTestLog. Steps:
--   1-5   (cursortest) open ground, still, object, npc, ui: PASS / FAIL by
--         your answer
--   6-10  (cursortest methods) cover flash, nocover flash, nocover npc,
--         propagate flash, propagate npc: your answers logged
-- Plain cursortest runs 1-5, cursortest methods 6-10 (step numbers pick
-- any). Your settings and the warning's answer put back at the end.
local _, ns = ...

local PICK = { "Interface\\Cursor\\Crosshair\\Fishing", "Interface\\Cursor\\Fishing", "Interface\\Cursor\\Attack" }
local HOLD = 0.6 -- seconds the mouse must stay over the right thing before the question
local MOVE_FOR = 4 -- seconds of moving the mouse over open ground before the question (methods)

local runner -- (the per-frame watcher)
local function Watch(fn)
	runner = runner or CreateFrame("Frame")
	ns.SetOnUpdate(runner, fn)
end

-- Which mode a run is: methods (6-10) or the replace check (1-5); step
-- numbers typed run what they name.
local function Methods(r) return (r.arg or ""):find("methods") ~= nil end
local function Numbered(r) return (" " .. (r.arg or "") .. " "):find("%s%d+%s") ~= nil end

-- A Replace step's run (its step table, r.step: what to do, the state
-- wanted, the question, how long to hold).
local function RunReplace(r)
	local s = r.step
	local name, todo, wanted, question, hold = s.title, s.todo, s.wanted, s.question, s.hold
	do
		if Methods(r) and not Numbered(r) then return r:Skip("cursortest methods: the method steps only") end
		local heldSince, asking, flips, lastGame, lastKey, reached = nil, false, 0, nil, nil, false
		Watch(function()
			local now = GetTime()
			local ok, where, game, under, cover, focus, probeWhy = pcall(ns.CursorReplaceState)
			if not ok then
				r:Log("state error: " .. tostring(where))
				ns.SetOnUpdate(runner, nil)
				return
			end
			if game ~= lastGame then
				if not asking then flips = flips + 1 end -- (moving to the buttons doesn't count)
				lastGame = game
			end
			local key = ("where=%s game=%s under=%s cover=%s focus=%s"):format(where, tostring(game), tostring(under),
				tostring(cover), tostring(focus))
				.. (cover == false and (" lookedBecause=" .. tostring(probeWhy)) or "")
			if key ~= lastKey then
				r:Log(key)
				lastKey = key
			end
			if asking then return end
			if wanted(where, game) then
				heldSince = heldSince or now
				if now - heldSince >= (hold or HOLD) then asking, reached = true, true end
			else
				heldSince = nil
			end
		end)
		r:WaitFor(todo, { check = function() return reached end })
		local _, answer = r:WaitFor(question .. " Keep the mouse there, look, then click Yes or No.",
			{ buttons = { "Yes", "No", "Skip" } })
		ns.SetOnUpdate(runner, nil)
		if answer == "Skip" then return r:Skip(("%s: skipped (flips %d)"):format(name, flips)) end
		r:Verdict(answer == "Yes", ("%s: %s, you said %s (flips between ours and the game's: %d)"):format(name,
			question, tostring(answer), flips))
	end
end

-- A method step's run (its step table: method, kind).
local function RunMethod(r)
	local method, kind = r.step.method, r.step.kind
	do
		if not Methods(r) and not Numbered(r) then return r:Skip("cursortest methods runs these") end
		ns.cursorPickMethod = method
		local moved, asking, lastKey, lastX, lastY, lastMoveAt, lastT = 0, kind ~= "flash", nil, nil, nil, 0, nil
		local ready = false
		Watch(function()
			local now = GetTime()
			local ok, where, game, under, cover, focus = pcall(ns.CursorReplaceState)
			if not ok then
				r:Log("state error: " .. tostring(where))
				ns.SetOnUpdate(runner, nil)
				return
			end
			local key = ("where=%s game=%s under=%s mouseover=%s cover=%s focus=%s"):format(where, tostring(game),
				tostring(under), tostring(UnitExists("mouseover")), tostring(cover), tostring(focus))
			if key ~= lastKey then
				r:Log(("%s: %s"):format(method, key))
				lastKey = key
			end
			if asking then return end
			local x, y = GetCursorPosition()
			if lastX and (math.abs(x - lastX) > 2 or math.abs(y - lastY) > 2) then lastMoveAt = now end
			lastX, lastY = x, y
			if lastT and where ~= "ui" and now - lastMoveAt < 0.3 then moved = moved + (now - lastT) end
			lastT = now
			if moved >= MOVE_FOR then asking, ready = true, true end
		end)
		local question
		if kind == "flash" then
			r:WaitFor("Move the mouse around over open ground and watch the fishing hook. (It asks in a few seconds.)",
				{ check = function() return ready end })
			question = "Did the fishing hook flash (the normal pointer for a moment) while you moved?"
		else
			question = "Put the mouse on an NPC and leave it there. Is the cursor the game's own (speech bubble or sword) while on it?"
		end
		local _, answer = r:WaitFor(question, { buttons = { "Yes", "No", "Skip" } })
		ns.SetOnUpdate(runner, nil)
		ns.cursorPickMethod = nil
		local text = kind == "flash" and ("flashes " .. (answer == "Yes" and "YES" or answer == "No" and "no" or "skip"))
			or ("game's cursor on NPC " .. (answer == "Yes" and "YES" or answer == "No" and "no" or "skip"))
		if answer == "Skip" then return r:Skip(method .. ": " .. text) end
		r:Log(("method %s (%s): %s"):format(method, kind, text))
		r:Pass(("%s: %s (recorded)"):format(method, text))
	end
end

ns.TestKit.Define({
	name = "cursortest",
	key = "cursortestTest",
	title = "Cursor test",
	about = "Replace cursor icon: your pick over open ground and the UI, the game's own over things (methods: 6-10)",
	needs = "Somewhere with open ground, a mailbox or named object, an NPC or enemy, out of a fight",
	settings = { "cursorHide", "cursorReplaceIcon", "cursorHideIcon", "cursorReplaceGameCursors" },
	files = { "UI/CursorHide.lua" },
	context = function()
		local pc = CreateFrame("Frame")
		return ("GetFileIDFromPath %s, GetMouseFoci %s, SetPropagateMouseMotion %s"):format(type(GetFileIDFromPath),
			type(GetMouseFoci), type(pc.SetPropagateMouseMotion))
	end,
	-- (Both modes: the page on, its warning accepted, Replace on with the
	-- fishing hook: easy to tell from the game's own.)
	setup = function(r)
		r:Keep("accepted", CinematicDB.cursorHideAccepted == true)
		local pick
		for _, path in ipairs(PICK) do
			if GetFileIDFromPath == nil or GetFileIDFromPath(path) then pick = path break end
		end
		r:Set("cursorHide", true)
		r:Set("cursorReplaceIcon", true)
		r:Set("cursorHideIcon", pick or PICK[3])
		r:Set("cursorReplaceGameCursors", true) -- (the test checks the game's cursor over things)
		CinematicDB.cursorHideAccepted = true
		if ns.ApplyCursorHide then ns.ApplyCursorHide() end
		-- (The cursor names this client has that the picker doesn't list: in the log.)
		if not Methods(r) and ns.CursorSizeTest then pcall(ns.CursorSizeTest, "names") end
	end,
	putBack = function(extra)
		if runner then ns.SetOnUpdate(runner, nil) end
		ns.cursorPickMethod = nil
		if extra.accepted ~= nil then CinematicDB.cursorHideAccepted = extra.accepted == true or nil end
		if ns.ApplyCursorHide then ns.ApplyCursorHide() end
		return "the cursor's warning answer as it was, the cursor applied"
	end,
	steps = {
		{ key = "open-ground", title = "open ground", run = RunReplace,
			todo = "Move the mouse over open ground: nothing with a name under it.",
			wanted = function(where) return where == "world" end, question = "Is your cursor the fishing hook (your pick)?" },
		{ key = "still", title = "still", run = RunReplace,
			todo = "Keep the mouse STILL over open ground and watch the cursor for a few seconds.",
			wanted = function(where) return where == "world" end,
			question = "Did it stay the fishing hook the whole time, with NO flashing?", hold = 4 },
		{ key = "object", title = "object", run = RunReplace,
			todo = "Move the mouse over a mailbox, or any object that shows a name (a chair, a herb, a door).",
			wanted = function(where, game) return where == "game's" and game == "object" end,
			question = "Is your cursor the game's own for it now (NOT the fishing hook)?" },
		{ key = "npc", title = "npc", run = RunReplace, todo = "Move the mouse over an NPC or an enemy.",
			wanted = function(where, game) return where == "game's" and game == "unit" end,
			question = "Is your cursor the game's own for it now (NOT the fishing hook)?" },
		{ key = "ui", title = "ui", run = RunReplace, todo = "Move the mouse over an action bar button.",
			wanted = function(where) return where == "ui" end, question = "Is your cursor the fishing hook (your pick)?" },
		{ key = "cover-flash", title = "method cover: flash", run = RunMethod, method = "cover", kind = "flash" },
		{ key = "nocover-flash", title = "method nocover: flash", run = RunMethod, method = "nocover", kind = "flash" },
		{ key = "nocover-npc", title = "method nocover: npc", run = RunMethod, method = "nocover", kind = "npc" },
		{ key = "propagate-flash", title = "method propagate: flash", run = RunMethod, method = "propagate", kind = "flash" },
		{ key = "propagate-npc", title = "method propagate: npc", run = RunMethod, method = "propagate", kind = "npc" },
	},
})

-- /cine debug undo: the settings pages' Undo (UI/Undo.lua, the arrow by the dots) in the game. Offline
-- (Tools/offline/undo.lua) clicks every page's controls and takes each edit back; here what only the game shows.
--   1 arrow   on each kind of page: hidden with no edit, there after one, clear of what's beside it, gone after its
--             click with the setting back; its tip and its glow (PASS/FAIL, shots)
--   2 redo    Redo makes the edit again, a new edit drops it; pages apart (PASS/FAIL)
--   3 cost    ms of the copy as the settings open, of a click's compare, of an undo (logged; PASS under a limit)
--   4 yours   you click any tick or switch on the page, then press Ctrl+Z: one step, all of it back (PASS/FAIL)
-- Hands off but for step 4. Every setting is put back. Into CinematicDB.undoTestLog. Dev copy only.
local _, ns = ...
local L = ns.L
-- (One page of each kind: links beside the arrow, a Style page that had its own Undo word, cards, sliders, a chat page.)
local PAGES = { "Nameplates", "Name Style", "Letterbox", "Shoulder Cam", "Chat Style" }
local EDIT = "letterbox" -- (a switch every page can stand in for: what's judged is the arrow, not the setting)

local function Bar() return ns.UndoBarShown() end
local function Open(r, page)
	ns.OpenOptions(page)
	return r:WaitStable(function() return ns.EditsPage() == page and Bar().undo:GetLeft() ~= nil end, 0.3, 6, 0.1)
end
local function Copy(value)
	if type(value) ~= "table" then return value end
	local made = {}
	for key, each in pairs(value) do made[key] = Copy(each) end
	return made
end
local function Same(a, b)
	if type(a) ~= "table" or type(b) ~= "table" then return a == b end
	for key, each in pairs(a) do if not Same(each, b[key]) then return false end end
	for key in pairs(b) do if a[key] == nil then return false end end
	return true
end
local function Settings()
	local made = {}
	for key, value in pairs(ns.db) do if ns.IsUndoSetting(key) then made[key] = Copy(value) end end
	return made
end
local function Changed(before)
	local now, list = Settings(), {}
	for key, value in pairs(before) do if not Same(value, now[key]) then list[#list + 1] = key end end
	for key in pairs(now) do if before[key] == nil then list[#list + 1] = key end end
	return list
end
-- An edit as a click makes it: written, then looked for the next frame.
local function Edit(r)
	r:Set(EDIT, not ns.db[EDIT])
	ns.LookForEdits(true)
	r:Sleep(0.2)
end

ns.TestKit.Define({
	name = "undo",
	key = "undoTest",
	title = "Settings undo",
	about = "the arrow by the dots takes back a page's edits: hidden, shown, clicked, Redo, cost, and one of yours with Ctrl+Z",
	gamepad = false,
	files = { "UI/Undo.lua", "Options.lua" },
	settings = { EDIT },
	steps = {
		{ key = "arrow", title = "the arrow on five kinds of page", run = function(r)
			ns.ClearEdits()
			for i, page in ipairs(PAGES) do
				if not Open(r, page) then
					r:Fail(page .. " didn't open: " .. tostring(ns.EditsPage()))
				else
					local bar, was = Bar(), ns.db[EDIT]
					r:Sleep(0.3)
					r:Verdict(not bar.undo:IsShown(), page .. ": no edit, no arrow")
					Edit(r)
					r:Verdict(bar.undo:IsShown(), page .. ": the arrow after an edit")
					local over = r:Overlaps(bar.undo, bar.parent)
					r:Verdict(#over == 0, page .. ": clear of what's beside it" .. (#over > 0 and ": " .. table.concat(over, ", ") or ""))
					local gap = bar.more:GetLeft() - bar.undo:GetRight()
					r:Verdict(gap > 0 and gap < 12, ("%s: left of the dots, %.1f apart"):format(page, gap))
					bar.undo:GetScript("OnEnter")(bar.undo)
					r:Log(("%s: the tip says \"%s\""):format(page, tostring(GameTooltipTextLeft1 and GameTooltipTextLeft1:GetText())))
					r:Shot(page .. ", the arrow under the mouse")
					bar.undo:GetScript("OnLeave")(bar.undo)
					if i <= 2 then r:Shot(page .. ", the arrow at rest") end
					bar.undo:Click()
					r:Sleep(0.2)
					r:Verdict(not bar.undo:IsShown() and ns.db[EDIT] == was, page .. ": clicked, the setting back, the arrow gone")
				end
			end
		end },
		{ key = "redo", title = "Redo, and pages apart", run = function(r)
			ns.ClearEdits()
			if not Open(r, "Letterbox") then return r:Fail("Letterbox didn't open") end
			local was = ns.db[EDIT]
			Edit(r)
			ns.UndoHere()
			r:Sleep(0.2)
			local function Redo()
				local words = ns.EditWords(ns.CanRedoEdit(ns.EditsPage()))
				words = words and L["Redo %s"]:format(words) or L["Redo"]
				for _, item in ipairs(Bar().MenuItems()) do if item[1] == words then return item end end
			end
			local item = Redo()
			r:Verdict(item ~= nil, "Redo in the dots' menu: " .. tostring(item and item[1]))
			if item then item[2]() end
			r:Sleep(0.2)
			r:Verdict(ns.db[EDIT] ~= was and Bar().undo:IsShown() and not Redo(), "made again, the arrow back, no Redo left")
			if not Open(r, "Shoulder Cam") then return r:Fail("Shoulder Cam didn't open") end
			r:Verdict(not Bar().undo:IsShown(), "another page has no arrow for it")
			if not Open(r, "Letterbox") then return r:Fail("Letterbox didn't open again") end
			r:Verdict(Bar().undo:IsShown(), "back on its page the arrow is there")
			ns.UndoHere()
			r:Sleep(0.2)
			r:Verdict(ns.db[EDIT] == was, "and takes it back")
		end },
		{ key = "cost", title = "what it costs", run = function(r)
			if not Open(r, "Nameplates") then return r:Fail("Nameplates didn't open") end
			local function Ms(fn)
				local at = debugprofilestop()
				fn()
				return debugprofilestop() - at
			end
			ns.WatchEdits(false)
			local copy = Ms(function() ns.WatchEdits(true) end)
			r:Sleep(0.2)
			local most, sum = 0, 0
			for _ = 1, 10 do
				-- (An edit waiting is looked for at once when the settings are shown again: one compare.)
				ns.LookForEdits()
				local ms = Ms(function() ns.WatchEdits(true) end)
				most, sum = math.max(most, ms), sum + ms
				r:Sleep(0.05)
			end
			Edit(r)
			local undo = Ms(ns.UndoHere)
			r:Log(("the copy %.1f ms, a click's compare %.1f ms (most %.1f), an undo %.1f ms"):format(copy, sum / 10, most, undo))
			r:Verdict(sum / 10 < 8 and copy < 40, "a click's compare under 8 ms, the copy as the settings open under 40 ms")
		end },
		{ key = "yours", title = "your own click, then Ctrl+Z", gameOnly = "a real click and a real key press", run = function(r)
			ns.ClearEdits()
			if not Open(r, "Letterbox") then return r:Fail("Letterbox didn't open") end
			local before = Settings()
			r:WaitFor("Click any switch, or drag any slider, on this page", { check = function() return ns.CanUndoEdit("Letterbox") end })
			r:Sleep(0.3)
			local count = #ns.edits.hist
			r:Verdict(count == 1, ("one click, one step (%d)"):format(count))
			r:Log(("it calls itself \"%s\""):format(tostring(ns.EditWords(ns.CanUndoEdit("Letterbox")))))
			r:WaitFor("Now press Ctrl+Z", { check = function() return not ns.CanUndoEdit("Letterbox") end })
			r:Sleep(0.3)
			local left = Changed(before)
			r:Verdict(#left == 0, "Ctrl+Z put it all back" .. (#left > 0 and ": " .. table.concat(left, ", ") or ""))
			r:Shot("after Ctrl+Z: what it put back glows")
		end },
	},
})

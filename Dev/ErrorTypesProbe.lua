-- /cine debug errortypes: probe for "hide specific error messages" (feature
-- ledger 2026-12-11, Tools/tests/error-types.md). Nothing for you to do. Steps:
--   list    every game message type (GetGameMessageInfo 1..n): how many, the
--           highest id, how many have a text (_G[name]), the cost of building
--           the list once (ms, KB garbage), and the game's own hidden list
--           (BLACK_LISTED_MESSAGE_TYPES, Forever's Camelot override)
--   switch  the game's per-type switch from our code: a line of one type
--           reaches AddMessage, then UIErrorsFrame:SetMessageTypeEnabled(type,
--           false) and the same line doesn't; put back as it was; the key's
--           taint after (PASS/FAIL)
--   hide    (2026-12-11, the feature built, UI/ErrorText.lua) the spell errors
--           that share one kind told apart by the game's own words: "Can't do
--           that while moving" hidden, "Interrupted" still once, put back
--   row     the Error messages Show in row in CineMode: Always off hides the
--           error frame, on brings it back; outside CineMode the page's switch
--   page    the Error Messages page: its lines, a search, a tick; overlaps, shots
-- Into CinematicDB.errorTypesProbeLog. Dev copy only.
local _, ns = ...

-- (The game's hidden list, read when the step runs: Forever's override
-- replaces the table at load.)
local function HiddenList() return _G.BLACK_LISTED_MESSAGE_TYPES end

-- (Plain, as CardMoments.lua's: a secret or odd value reads as nil.)
local function Plain(value)
	if value == nil or (issecretvalue and issecretvalue(value)) then return nil end
	local kind = type(value)
	if kind ~= "string" and kind ~= "number" then return nil end
	return value
end

-- Every switch over the Error Messages page on.
local function PageOn(r)
	for _, key in ipairs({ "enabled", "handleFrames", "showInInterface", "handleErrors" }) do r:Set(key, true) end
end

ns.TestKit.Define({
	name = "errortypes",
	key = "errorTypesProbe",
	title = "Error message types probe",
	about = "the game's error message types and its per-type hide switch, nothing to do",
	-- (gamepad left unset: the error frame and its switch don't depend on input mode.)
	context = function() return "error types probe: no setup needed" end,
	putBack = function(extra)
		if extra and extra.cineMode ~= nil and ns.IsCineModeOn and (ns.IsCineModeOn() and true or false) ~= extra.cineMode then
			_G.Cinematic_ToggleCineMode()
		end
	end,
	steps = {
		{ key = "list", title = "every message type, and its cost", handsOff = true, run = function(r)
			if not GetGameMessageInfo then
				r:Verdict(false, "GetGameMessageInfo missing on this client")
				return
			end
			collectgarbage("stop")
			local kb = collectgarbage("count")
			local t0 = debugprofilestop()
			local count, withText, highest, misses = 0, 0, 0, 0
			local list = {}
			local i = 1
			while misses < 300 and i < 20000 do
				local ok, name = pcall(GetGameMessageInfo, i)
				name = ok and Plain(name) or nil
				if name then
					count, highest, misses = count + 1, i, 0
					local text = Plain(_G[name])
					if text then withText = withText + 1 end
					list[#list + 1] = { i, name, text }
				else
					misses = misses + 1
				end
				i = i + 1
			end
			local ms = debugprofilestop() - t0
			local garbage = collectgarbage("count") - kb
			collectgarbage("restart")
			r:Log(("types: %d, highest id %d, with a text %d; built in %.2f ms, %.1f KB"):format(
				count, highest, withText, ms, garbage))
			r:Verdict(count > 0, "the game names its message types")
			-- (A few well-known ones, by their LE_ constant: id, name, text.)
			for _, constant in ipairs({ "LE_GAME_ERR_SPELL_OUT_OF_RANGE", "LE_GAME_ERR_OUT_OF_RANGE",
				"LE_GAME_ERR_OUT_OF_MANA", "LE_GAME_ERR_OUT_OF_RAGE", "LE_GAME_ERR_OUT_OF_ENERGY",
				"LE_GAME_ERR_ABILITY_COOLDOWN", "LE_GAME_ERR_SPELL_COOLDOWN", "LE_GAME_ERR_SPELL_FAILED_ANOTHER_IN_PROGRESS",
				"LE_GAME_ERR_GENERIC_NO_TARGET", "LE_GAME_ERR_BADATTACKFACING", "LE_GAME_ERR_BADATTACKPOS",
				"LE_GAME_ERR_INV_FULL", "LE_GAME_ERR_NOT_WHILE_MOVING", "LE_GAME_ERR_SPELL_FAILED_S" }) do
				local id = Plain(_G[constant])
				local name = id and select(2, pcall(GetGameMessageInfo, id))
				r:Log(("  %s = %s  %s  %q"):format(constant, tostring(id), tostring(Plain(name)),
					tostring(name and Plain(_G[name]))))
			end
			-- (Names with LOS / FACING / RANGE in them: what a "common" list could hold.)
			local shown = 0
			for _, row in ipairs(list) do
				local name = row[2]
				if shown < 40 and (name:find("LINE_OF_SIGHT") or name:find("LOS") or name:find("FACING")
					or name:find("_RANGE") or name:find("MOVING") or name:find("NO_TARGET")) then
					shown = shown + 1
					r:Log(("  near: %d %s %q"):format(row[1], name, tostring(row[3])))
				end
			end
			local hidden = {}
			if type(HiddenList()) == "table" then
				for id, on in pairs(HiddenList()) do
					if on then
						local okName, name = pcall(GetGameMessageInfo, id)
						hidden[#hidden + 1] = tostring(id) .. " " .. tostring(okName and Plain(name))
					end
				end
				table.sort(hidden)
			end
			r:Log("game's hidden list (" .. #hidden .. "): " .. table.concat(hidden, ", "))
		end },
		{ key = "switch", title = "the game's per-type switch from our code", handsOff = true, run = function(r)
			local frame = UIErrorsFrame
			local okApi = frame and frame.SetMessageTypeEnabled and frame.TryDisplayMessage
				and type(HiddenList()) == "table"
			r:Verdict(okApi and true or false, "UIErrorsFrame has SetMessageTypeEnabled and the hidden list")
			if not okApi then return end
			-- (A rare type with no sound: the probe's own line, then cleared.)
			local id = Plain(_G.LE_GAME_ERR_INV_FULL) or Plain(_G.LE_GAME_ERR_SPELL_FAILED_S)
			if not id then
				r:Verdict(false, "no LE_GAME_ERR_INV_FULL / SPELL_FAILED_S to try")
				return
			end
			local seen = 0
			local listening = true
			hooksecurefunc(frame, "AddMessage", function(_, text)
				if listening and text == "Cinematic probe line" then seen = seen + 1 end
			end)
			local was = HiddenList()[id] and true or false
			r:Log(("type %d hidden by the game before: %s"):format(id, tostring(was)))
			if was then frame:SetMessageTypeEnabled(id, true) end
			frame:TryDisplayMessage(id, "Cinematic probe line", 1, 0.1, 0.1)
			local shownOn = seen
			frame:SetMessageTypeEnabled(id, false)
			frame:TryDisplayMessage(id, "Cinematic probe line", 1, 0.1, 0.1)
			local shownOff = seen - shownOn
			frame:SetMessageTypeEnabled(id, not was) -- (back as it was)
			listening = false
			pcall(frame.Clear, frame)
			r:Verdict(shownOn == 1, "switched on: the line reached AddMessage (" .. shownOn .. ")")
			r:Verdict(shownOff == 0, "switched off: it didn't (" .. shownOff .. ")")
			r:Verdict((HiddenList()[id] and true or false) == was, "put back as it was")
			local secure, by = issecurevariable(HiddenList(), id)
			r:Log(("the key after: secure %s, tainted by %s"):format(tostring(secure), tostring(by)))
			local secureTable, byTable = issecurevariable("BLACK_LISTED_MESSAGE_TYPES")
			r:Log(("the table itself: secure %s, tainted by %s"):format(tostring(secureTable), tostring(byTable)))
		end },
		{ key = "hide", title = "one spell error hidden, the others still shown", handsOff = true, run = function(r)
			PageOn(r)
			local E, frame, id = ns.ErrorText, UIErrorsFrame, Plain(_G.LE_GAME_ERR_SPELL_FAILED_S)
			local moving, other = Plain(_G.SPELL_FAILED_MOVING), Plain(_G.SPELL_FAILED_INTERRUPTED)
			r:Log(("the game's words: moving %q, in front %q, sight %q, interrupted %q"):format(tostring(moving),
				tostring(Plain(_G.SPELL_FAILED_UNIT_NOT_INFRONT)), tostring(Plain(_G.SPELL_FAILED_LINE_OF_SIGHT)), tostring(other)))
			if not (id and moving and other) then return r:Fail("the game's spell error words aren't there to tell them apart") end
			-- (Both frames' own handlers, in both orders: which hears first isn't ours to pick.)
			local count, listening = {}, true
			hooksecurefunc(frame, "AddMessage", function(_, text)
				text = Plain(text)
				if listening and text then count[text] = (count[text] or 0) + 1 end
			end)
			local function Send(text, oursFirst)
				pcall(frame.Clear, frame) -- (a repeat only flashes the line already up)
				count[text] = 0
				if oursFirst then E.OnError(nil, "UI_ERROR_MESSAGE", id, text) end
				frame:GetScript("OnEvent")(frame, "UI_ERROR_MESSAGE", id, text)
				if not oursFirst then E.OnError(nil, "UI_ERROR_MESSAGE", id, text) end
				return count[text]
			end
			r:Verdict(Send(moving) == 1, "nothing hidden: the line comes")
			r:Set("hideErrorTypes", "SPELL_FAILED_MOVING")
			E.Update(ns.IsCineModeOn() and true or false, false)
			for _, first in ipairs({ true, false }) do
				local a, b = Send(moving, first), Send(other, first)
				r:Verdict(a == 0 and b == 1, ("%q hidden: %d lines; %q still comes: %d (%s first)"):format(moving, a, other, b,
					first and "ours" or "the game's"))
			end
			r:Set("hideErrorTypes", "")
			E.Update(ns.IsCineModeOn() and true or false, false)
			r:Verdict(Send(moving) == 1 and not HiddenList()[id], "put back: the line comes again, the game's list as it was")
			-- (One with a blank, filled in: the client's own texts as patterns, each
			-- matched back to itself, and what reading and matching them costs. Which
			-- of them the game sends as this kind isn't known.)
			-- (Read already this session if a hidden one has a blank: near 0 ms then.)
			local t0 = debugprofilestop()
			E.TextOf("a line no text has 1")
			local t1 = debugprofilestop()
			E.TextOf("a line no text has 2")
			r:Log(("the spell texts read: %.2f ms; a line matched against all: %.3f ms"):format(t1 - t0, debugprofilestop() - t1))
			local blanks, wrong, pick, filled = 0, 0, nil, nil
			for name, words in pairs(_G) do
				if type(name) == "string" and name:find("^SPELL_FAILED_") and Plain(words) and words:find("%%s") and not words:find("|")
					and words:gsub("%%s", ""):gsub("%A", ""):len() >= 4 and not words:gsub("%%s", ""):find("%%") then
					blanks = blanks + 1
					local line = words:gsub("%%s", "Foo")
					local found = E.TextOf(line)
					if found ~= words then
						wrong = wrong + 1
						if wrong <= 10 then r:Log(("  %s %q filled in is taken for %q"):format(name, words, tostring(found))) end
					elseif not pick or name < pick then
						pick, filled = name, line
					end
				end
			end
			r:Log(("%d texts with a blank, %d taken for another"):format(blanks, wrong))
			if pick then
				r:Set("hideErrorTypes", pick)
				E.Update(ns.IsCineModeOn() and true or false, false)
				local a, b = Send(filled), Send(other)
				r:Verdict(a == 0 and b == 1, ("%s, %q: hidden (%d lines), another still comes (%d)"):format(pick, filled, a, b))
				r:Set("hideErrorTypes", "")
				E.Update(ns.IsCineModeOn() and true or false, false)
			else
				r:Fail("no spell error text with a blank was matched")
			end
			listening = false
			pcall(frame.Clear, frame)
		end },
		{ key = "row", title = "the Show in row, in CineMode and outside it", handsOff = true, run = function(r)
			PageOn(r)
			if not (_G.Cinematic_ToggleCineMode and ns.IsCineModeOn) then return r:Skip("no CineMode toggle in this build") end
			local was = ns.IsCineModeOn()
			r.cineAllowed = true
			r:Keep("cineMode", was and true or false)
			local function Cine(on)
				if (ns.IsCineModeOn() and true or false) ~= on then _G.Cinematic_ToggleCineMode() end
			end
			local function Row(always)
				local shown = {}
				for key, value in pairs(ns.db.cineShow or {}) do shown[key] = value end
				shown.errors = always
				r:Set("cineShow", shown)
			end
			-- (Whether the frame gets to that alpha within 4 s, by the game's own passes.)
			local function Gets(alpha)
				local t = GetTime()
				local function There() return math.abs(UIErrorsFrame:GetAlpha() - alpha) < 0.01 end
				r:WaitFor(nil, { handsOff = true, check = function() return There() or GetTime() - t > 4 end })
				r:Log(("alpha %.2f after %.1f s; CineMode %s, fight %s"):format(UIErrorsFrame:GetAlpha(), GetTime() - t,
					tostring(ns.IsCineModeOn()), tostring(InCombatLockdown())))
				return There()
			end
			local rules = {}
			for key, value in pairs(ns.db.frameRules or {}) do rules[key] = value end
			rules.errors = "never" -- (nothing else brings it up here: a target, a city)
			r:Set("errorsHideOutside", false)
			Row(true)
			Cine(true)
			r:Verdict(Gets(1), "CineMode, Always ticked: the error text shows")
			r:Set("frameRules", rules)
			Row(false)
			r:Verdict(Gets(0), "Always off: hidden")
			Cine(false)
			r:Verdict(Gets(1), "CineMode off: back")
			r:Set("errorsOutsideInCombat", true) r:Set("errorsOutsideOutOfCombat", true)
			r:Set("errorsHideOutside", true)
			r:Verdict(Gets(0), "Hide all error text outside CineMode ticked: hidden")
			-- (Menus & Info off: its Error Messages tab off with it.)
			r:Set("showInInterface", false)
			r:Verdict(Gets(1), "Menus & Info off: shown outside CineMode")
			Cine(true)
			r:Sleep(1)
			-- (CineMode still on as it's read: the kit had turned it off in q817d,
			-- and this passed outside CineMode.)
			r:Verdict(Gets(1) and ns.IsCineModeOn() and true or false, "and in CineMode")
			Cine(false)
			r:Set("showInInterface", true)
			r:Verdict(Gets(0), "Menus & Info back on: hidden again")
			r:Set("errorsHideOutside", false)
			r:Verdict(Gets(1), "unticked: back")
			Cine(was and true or false)
			r.cineAllowed = nil
		end },
		{ key = "page", title = "the Error Messages page", handsOff = true, run = function(r)
			PageOn(r)
			r:Set("hideErrorTypes", "")
			r:Set("errorsHideOutside", true)
			ns.ErrorText.OnError(nil, "UI_ERROR_MESSAGE", Plain(_G.LE_GAME_ERR_SPELL_FAILED_S), Plain(_G.SPELL_FAILED_INTERRUPTED))
			ns.OpenOptions("Error Messages")
			r:Sleep(1.5)
			local page = ns.ErrorText.page
			if not page or not page.canvas:IsVisible() then return r:Fail("the page didn't open") end
			local function Look(label)
				local shown, hit = 0, 0
				for _, row in ipairs(page.rows) do
					if row:IsShown() then
						shown = shown + 1
						local hits = r:Overlaps(row, page.content)
						if #hits > 0 then
							hit = hit + 1
							r:Log(("%q overlaps: %s"):format(row.entry.text, table.concat(hits, "; ")))
						end
					end
				end
				local hits = r:Overlaps(page.box, page.content)
				if #hits > 0 then r:Log("the search box overlaps: " .. table.concat(hits, "; ")) end
				r:Verdict(shown > 0 and hit == 0 and #hits == 0, ("%s: %d lines, none overlaps"):format(label, shown))
				r:Shot("Error Messages page, " .. label)
			end
			local function Row(text)
				for _, row in ipairs(page.rows) do
					if row:IsShown() and row.entry.text == text then return row end
				end
			end
			Look("as opened")
			r:Verdict(Row(Plain(_G.SPELL_FAILED_INTERRUPTED)) ~= nil, "an error seen is listed under Seen since you logged in")
			local t0 = debugprofilestop()
			-- (Straight: the box's own search comes a frame later, 0.0 ms in qcba2.
			-- The full list is made already: an error seen needed it as the page opened.)
			ns.ErrorText.Find("target")
			r:Log(("a search over the list: %.2f ms"):format(debugprofilestop() - t0))
			t0 = debugprofilestop()
			page.Lay()
			r:Log(("the page's lines laid out: %.2f ms"):format(debugprofilestop() - t0))
			page.box:SetText("targets")
			r:Sleep(0.5)
			Look("searched")
			local found = ns.ErrorText.Find("targets")[1]
			local row = found and Row(found.text)
			local view = page.content:GetParent()
			r:Verdict(row and row:GetBottom() and view:GetBottom() and row:GetBottom() > view:GetBottom(),
				"the first match shows without scrolling")
			local scroll = page.canvas.scroll or page.content:GetParent()
			if scroll and scroll.SetVerticalScroll and scroll.GetVerticalScrollRange then
				r:Sleep(0.2)
				scroll:SetVerticalScroll(scroll:GetVerticalScrollRange())
				r:Sleep(1)
				r:Shot("Error Messages page, scrolled down")
				scroll:SetVerticalScroll(0)
			end
			page.box:SetText("")
			r:Sleep(0.3)
			local line = Row(Plain(_G.ERR_GENERIC_NO_TARGET))
			if line then
				r:Set("hideErrorTypes", "") -- (put back with the run)
				line:Click()
				r:Verdict(ns.db.hideErrorTypes == "ERR_GENERIC_NO_TARGET" and HiddenList()[_G.LE_GAME_ERR_GENERIC_NO_TARGET] == true,
					"a tick hides that error at once")
				line:Click()
				r:Verdict(ns.db.hideErrorTypes == "" and not HiddenList()[_G.LE_GAME_ERR_GENERIC_NO_TARGET], "unticked: back")
			else
				r:Fail("You have no target isn't listed")
			end
			r:Set("handleErrors", false)
			r:Sleep(1)
			r:Shot("Error Messages page, its switch off")
			r:Set("handleErrors", true)
			-- (Where the row is, and where the old boxes were.)
			ns.OpenOptions("HUD:interface")
			r:Sleep(1.5)
			r:Shot("Menus & Info, Show: the Error messages row")
			ns.TestKit.CloseSettings()
		end },
	},
})

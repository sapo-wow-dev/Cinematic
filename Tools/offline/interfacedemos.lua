-- The Interface list's demos (UI/InterfaceDemos.lua), offline, Lua 5.1 via run.py:
--   python -I Tools/offline/many.py --clients interfacedemos
-- Each played from its eye on pretend time, as a card and (where it can) on the real frames, with its page on and off: its
-- moments in turn, each different from the last and as S.Up says, the window all the way out and back, its end by itself,
-- no setting changed; Tooltips' two parts, Cursor's rest, Mouseover's groups; Stop halfway, one over another, a fight.
local client = ... or "forever"

-- luacheck: push ignore 111 112 113 121 122 212
local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc")
local fails = 0
local function Check(ok, name, detail)
	if not ok then fails = fails + 1 end
	print(("%s %s: %s%s"):format(ok and "PASS" or "FAIL", client, name, detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end

local now, timers = 100, {}
GetTime = function() return now end
C_Timer.NewTicker = function(every, fn)
	local t = { next = now + every, every = every, fn = fn, Cancel = function(self) self.cancelled = true end }
	timers[#timers + 1] = t
	return t
end
C_Timer.After = function(after, fn) timers[#timers + 1] = { next = now + after, fn = fn } end
local loops = {}
local SetOnUpdate = ns.SetOnUpdate
ns.SetOnUpdate = function(frame, fn, clear) loops[frame] = fn return SetOnUpdate(frame, fn, clear) end
local function Run(seconds, each)
	for _ = 1, math.floor(seconds / 0.05 + 0.5) do
		now = now + 0.05
		local due = {}
		for frame, fn in pairs(loops) do due[#due + 1] = { frame, fn } end
		for _, d in ipairs(due) do if d[1]:IsShown() then d[2](d[1], 0.05) end end
		for _, t in ipairs(timers) do
			if not t.cancelled and t.next <= now then
				if t.every then t.next = now + t.every else t.cancelled = true end
				t.fn(t)
			end
		end
		if each and each() then return end
	end
end
local db = ns.db
local function Snapshot()
	local out = {}
	for k, v in pairs(db) do if type(v) ~= "table" then out[k] = v end end
	return out
end
local function Changed(a)
	local b = Snapshot()
	for k, v in pairs(a) do if b[k] ~= v then return k end end
	for k in pairs(b) do if a[k] == nil then return k end end
end

local alpha = 1
local window = CreateFrame("Frame")
window.SetAlpha = function(_, a) alpha = a end
window.GetAlpha = function() return alpha end
local function Click(key)
	local eye = ns.MakeDemoEye(CreateFrame("Button"), key, { notice = true, hide = true, fade = function() return window end })
	eye:GetScript("OnClick")(eye)
end

-- What's on the screen: here[row] = where it is.
local fade, here = false, {}
ns.ProfileChosen = function() return true end
ns.AnyFramePageOn = function() return fade end
ns.DemoSpot = function(rows)
	for _, row in ipairs(here) do if rows[row] then return 300, 200, row, row end end
end

-- Plays name's to its end. Gives the names lit, in turn, and what was said and previewed at each.
local function Whole(name, label, real, watch)
	local key = ns.INTERFACE_DEMOS[name]
	Check(key and ns.ShowMeAvailable(key) and ns.ShowMeBlocked(key, true) == nil, label .. ": can play", key and ns.ShowMeBlocked(key, true))
	local title, line = ns.DemoInfo(key)
	Check(title and title ~= "" and line, label .. ": named", title)
	local was, started, last = Snapshot(), now, now
	Click(key)
	local run = ns.DemoPlaying()
	Check(run and ns.ShowMeRunning(key) and alpha == 0 and ns.DemoNotice():IsShown(), label .. ": plays, the notice up, the window out")
	if not run then return {} end
	Check((run.real == true) == real and (run.card ~= nil) == not real, label .. (real and ": on the real frames" or ": as a card"))
	Check(real or run.card:IsShown(), label .. ": its card is up")
	local seen, said, rows, Step = {}, {}, {}, ns.DemoNoticeStep
	ns.DemoNoticeStep = function(i, words) said[i] = words return Step(i, words) end
	Run(45, function()
		if not ns.ShowMeRunning(key) then return true end
		last = now
		local at = run.At()
		if run.steps[at] then
			if seen[#seen] ~= at then seen[#seen + 1] = at end
			rows[at] = ns.previewRows
			if watch then watch(run, at) end
		end
	end)
	ns.DemoNoticeStep = Step
	Check(#seen == #run.steps and #seen >= 2 and #seen <= 8, label .. ": every step in turn", #seen .. " of " .. #run.steps)
	Check(not ns.ShowMeRunning(key) and ns.showMeEndedBy == "itself" and alpha == 1 and not ns.DemoNotice():IsShown()
		and ns.previewRows == nil and not ns.DemoPointer():IsShown(), label .. ": ends by itself, all back", ("%.1f s"):format(last - started))
	Check(last - started < 30, label .. ": not too long")
	Check(not (run.card and run.card:IsShown()), label .. ": its card is gone")
	Check(Changed(was) == nil and db.showMeRestore == nil, label .. ": no setting changed", Changed(was))
	local names = {}
	for i, step in ipairs(run.steps) do
		names[i] = step.name
		Check(type(step.name) == "string" and step.name ~= "", label .. ": step " .. i .. " is named")
	end
	print(("     %s: %s"):format(label, table.concat(names, " > ")))
	return run.steps, said, rows, run
end

local REAL_ONLY = { ["Mouseover groups"] = true, ["HUD:cdm"] = true, ["Advanced Frames"] = true }
local count = 0
for name, key in pairs(ns.INTERFACE_DEMOS) do
	count = count + 1
	Check(key:match("^ui%w+$"), name .. ": its key", key)
	fade, here = false, {}
	if name == "Self Text Style" then
		Check(ns.ShowMeBlocked(key, true) == nil, name .. ": can play") -- (its texts, no card: at the end)
	elseif REAL_ONLY[name] then
		Check(ns.ShowMeBlocked(key, true) ~= nil, name .. ": says why it can't, no level fading your UI")
		fade = true
		Check(ns.ShowMeBlocked(key, true) ~= nil, name .. ": says why it can't, nothing on the screen")
	else
		Whole(name, name .. ", a card", false, function(run)
			if run.page.name == "Cursor Hide" then return end
			for _, f in ipairs(run.page.pic.stage.frames) do
				if f.now < 0 or f.now > 1 then Check(false, name .. ": an alpha out of range", f.now) end
			end
		end)
		-- (The last play's event stayed open, so every later one had it at each moment: Party's Grouped was gone.)
		local first = ns.DemoSteps[key]()
		local a, b = {}, {}
		for i, step in ipairs(first) do a[i] = step.name end
		Click(key)
		local again = ns.DemoPlaying().steps
		for i, step in ipairs(again) do b[i] = step.name end
		ns.StopShowMe()
		Check(table.concat(a, ">") == table.concat(b, ">"), name .. ": played again, the same moments", table.concat(b, ">"))
		local sections = ns.SHOW_PAGES[name][2]
		if sections then
			local was = {}
			for _, section in ipairs(sections) do was[section], db[section] = db[section], false end
			Whole(name, name .. ", its page off", false)
			for _, section in ipairs(sections) do Check(db[section] == false, name .. ": still off after") db[section] = was[section] end
		end
	end
end
Check(count >= 15, "a demo for each of the list's rows", count)

-- On the real frames: the preview is what S.Up says in each moment, then the mouse brings its group.
fade, db.mouseover = true, true
IsInGroup = function() return true end
for name, row in pairs({ ["HUD:units"] = "player", ["HUD:prd"] = "prd", ["HUD:bars"] = "mainbar", ["HUD:buffs"] = "buffs", ["HUD:chat"] = "chat",
	["HUD:minimap"] = "minimap", ["HUD:quests"] = "quests", ["HUD:party"] = "party" }) do
	here = { row }
	local steps, said, rows = Whole(name, name .. ", real", true)
	for i, step in ipairs(steps) do
		if step.hover then
			Check(i == #steps and rows[i] and rows[i][row] and said[i] == ns.L["Shown"], name .. ", real: the mouse brings it back, last")
		else
			Check(rows[i] == step.rows, name .. ", real: step " .. i .. " previews its own rows")
			Check(said[i] == (next(step.rows) and ns.L["Shown"] or ns.L["Hidden"]), name .. ", real: step " .. i .. " says it", said[i])
			local before = steps[i - 1]
			if before and i > 2 and step.moment ~= "event" then
				local same = true
				for each in pairs(step.rows) do same = same and before.rows[each] end
				for each in pairs(before.rows) do same = same and step.rows[each] end
				Check(not same, name .. ", real: step " .. i .. " isn't the last one again")
			end
		end
	end
	Check(steps[#steps] and steps[#steps].hover, name .. ", real: ends on the mouse")
end
-- Frames the game keeps up with nothing in them, the gamepad's legend out of its mode: the picture, not an empty screen
-- called Shown (qef78). In gamepad mode, its real bars.
here = { "micro", "timers", "gamepadbars" }
do
	local Is, Spot, on = ns.IsGamePadOn, ns.DemoSpot, false
	ns.IsGamePadOn = function() return on end
	ns.DemoSpot = function(rows) local row = next(rows) if row then return 300, 200, row, row end end
	Whole("HUD:interface", "Menus & Info, its frames up", false)
	Whole("HUD:combat", "Timers, its frames up", false)
	Whole("Gamepad", "Gamepad Frames, the mode off", false)
	on = true
	Whole("Gamepad", "Gamepad Frames, the mode on", not ns.isRetail) -- (retail has no gamepad frames of its own)
	ns.IsGamePadOn, ns.DemoSpot = Is, Spot
end
-- Only what's on the screen counts: a target's frame with no target up isn't Shown.
here = { "player" }
for _, step in ipairs((Whole("HUD:units", "Unit Frames, your own alone", true))) do
	for row in pairs(step.rows) do Check(row == "player" or step.hover, "Unit Frames, your own alone: no other row", row) end
end
-- Hidden all along, as a card: the mouse brings them back.
do
	local Up = ns.ShowRow.Up
	fade, here = false, {}
	ns.ShowRow.Up = function() return false end
	local steps = Whole("HUD:prd", "Personal Resources, hidden all along", false)
	Check(steps[#steps].hover and next(steps[#steps].rows), "Personal Resources, hidden all along: ends on the mouse")
	ns.ShowRow.Up, fade = Up, true
end
IsInGroup = function() return false end
here = { "party" }
Whole("HUD:party", "Party & Raid, no group", false)
db.mouseover = false
here = { "mainbar" }
local steps = Whole("HUD:bars", "Action Bars, Mouseover off", true)
Check(not steps[#steps].hover, "Action Bars, Mouseover off: no mouse in it")
db.mouseover = nil

-- Mouseover: its groups in turn, its switch on meanwhile.
here = { "mainbar", "minimap", "chat", "buffs" }
db.mouseover = false
steps = Whole("Mouseover groups", "Mouseover, its page off", true, function() if not db.mouseover then Check(false, "Mouseover: on while it plays") end end)
Check(#steps == 3 and steps[1].hover and steps[1].rows.mainbar, "Mouseover: three groups, each pointed at", #steps)
db.mouseover = nil

-- Tooltips: both parts.
fade, here = false, {}
db.tooltipFullAfter = 3
steps = Whole("Tooltips", "Tooltips, After 3 sec", false)
local phases = ""
for _, step in ipairs(steps) do phases = phases .. (step.phase or "-") end
Check(phases:find("FirstLater") ~= nil, "Tooltips: on first hover, then after your seconds", phases)
db.tooltipFullAfter = 0
steps = Whole("Tooltips", "Tooltips, no After", false)
for _, step in ipairs(steps) do Check(step.phase == nil, "Tooltips, no After: whole") end
db.tooltipFullAfter = nil

-- Cursor: there, gone once it rests, back.
do
	local least, back = 1, false
	local _, _, _, run = Whole("Cursor Hide", "Cursor", false, function(run, at)
		if not run.hooked then
			run.hooked = true
			local art = run.cursor.art
			local Set = art.SetAlpha
			art.SetAlpha = function(self, a)
				if at then least = math.min(least, a) back = run.At() == 3 and a == 1 end
				return Set(self, a)
			end
		end
	end)
	Check(run and least == 0 and back, "Cursor: gone at rest, back as it moves", least)
end

-- Stop halfway, one over another, a fight.
fade, here = true, { "mainbar" }
local was = Snapshot()
Click("uiBars")
Run(3)
Check(ns.previewRows ~= nil, "Action Bars: under way")
Click("uiNameplates")
Check(ns.previewRows == nil and ns.ShowMeRunning("uiNameplates"), "Nameplates' over it: the real frames let go")
Run(1)
ns.StopShowMe()
Check(ns.DemoPlaying() == nil and alpha == 1 and ns.previewRows == nil and Changed(was) == nil, "Stop: all gone, no setting changed", Changed(was))

-- Combat Text: bigger over your head from the list, as before in the welcome window.
if ns.ShowMeAvailable("combatText") and ns.ShowCombatTextDemo(true, true) then
	Check(ns.CombatTextDemoState(), "Combat Text: plays, big")
	ns.ShowCombatTextDemo(false)
	Check(ns.ShowCombatTextDemo(true) and ns.CombatTextDemoState(), "Combat Text: plays, as the welcome window has it")
	ns.ShowCombatTextDemo(false)
end

-- Text on You: each of its page's texts once, over your own screen, with its page off too.
if ns.selfTextMenu then
	for _, on in ipairs({ true, false }) do
		db.selfTextStyle = on
		local Sample, n, drawn = ns.SelfTextSample, 0, 0
		ns.SelfTextSample = function(...)
			n = n + 1
			local text = Sample(...)
			if text and text:IsVisible() then drawn = drawn + 1 end
			return text
		end
		was = Snapshot()
		Click("uiSelfText")
		Run(12)
		ns.SelfTextSample = Sample
		Check(n == #ns.SELF_TEXT_MIX and drawn > 0, "Text on You, its page " .. (on and "on" or "off") .. ": all its texts", n .. " asked, " .. drawn .. " seen")
		Check(ns.DemoPlaying() == nil and Changed(was) == nil, "...over by itself, no setting changed", Changed(was))
	end
end

print(fails == 0 and "ALL PASS" or ("FAILED: " .. fails))
os.exit(fails == 0 and 0 or 1)
-- luacheck: pop

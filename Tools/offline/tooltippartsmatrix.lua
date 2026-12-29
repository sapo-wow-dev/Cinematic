-- Tooltips' Parts (UI/ShowMouse.lua's PartsView, 2026-12-29), both clients:
--   python -I Tools/offline/run.py Tools/offline/tooltippartsmatrix.lua [forever|retail]
-- 1. Every part in exactly one row of the list and, where a row holds several, one row of its own; both its settings found.
-- 2. Any of the four states a player's part can be in is said right (now, later, never, only at first), and opening, walking
--    every view, pointing at every row and pick, and closing writes no setting.
-- 3. Each pick writes just its parts' two settings, and gives what it says; a row of several sets them all, else Mixed.
-- 4. The picture: right away at rest, the rest after your seconds pointed at, a pick tried on where it's pointed at; no
--    buttons under it. No wait for quest mobs: the enemy's at once.
-- 5. Off: every part shown, no pick taken. Its switch in the title and the line's the same one.
-- luacheck: ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local Kit = dofile("Tools/offline/checkkit.lua")
local ns = dofile("Tools/offline/load.lua")(client, nil, function()
	InCombatLockdown = function() return false end
end)
local db, L = ns.db, ns.L
local timers = {}
C_Timer.NewTimer = function(secs, fn)
	local t = { secs = secs, fn = fn }
	function t:Cancel() self.gone = true end
	timers[#timers + 1] = t
	return t
end
db.handleTooltips, db.mouseover = true, true
ns.BumpSettings()
for _, entry in ipairs(ns.lazySettingsPages) do if entry.name == "Tooltips" then entry.Make("tooltippartsmatrix") end end
local P = assert(ns.showPages.Tooltips, "the page")
local page = P.page
local function Run(frame, script) local fn = frame:GetScript(script) if fn then fn(frame, "LeftButton") end end
local function Snap()
	local out = {}
	for k, v in pairs(db) do if type(v) ~= "table" then out[k] = v end end
	return out
end
local function Changed(was)
	local out, now = {}, Snap()
	for k, v in pairs(now) do if was[k] ~= v then out[#out + 1] = k end end
	for k in pairs(was) do if now[k] == nil then out[#out + 1] = k end end
	table.sort(out)
	return table.concat(out, " ")
end
local function First(part) return "tooltipShow" .. part .. "First" end
local function Later(part) return "tooltipShow" .. part .. "Later" end
local PARTS = ns.TOOLTIP_PARTS

P.OpenLine("parts")
Kit.Check("its line opens the view", page.view == "parts")

-- 1.
local inList, alone = {}, {}
local list = 0
for _, bar in ipairs(page.bars) do
	local top = bar:GetParent().list.frame:IsShown()
	if top then list = list + 1 end
	for _, part in ipairs(bar.parts) do
		if top then inList[part] = (inList[part] or 0) + 1 end
		if #bar.parts == 1 then alone[part] = (alone[part] or 0) + 1 end
	end
end
Kit.Check("ten rows: " .. list, list == 10)
for _, part in ipairs(PARTS) do
	Kit.Check(part .. " in the list once: " .. tostring(inList[part]), inList[part] == 1)
	Kit.Check(part .. " has a row of its own: " .. tostring(alone[part]), alone[part] == 1)
	Kit.Check(part .. ": both settings found", P.controls[First(part)] ~= nil and P.controls[Later(part)] ~= nil)
end
Kit.Check("the wait's two settings found", P.controls.tooltipNoWaitQuest ~= nil and P.controls.tooltipFullAfter ~= nil)

local function Bar(...)
	local want = table.concat({ ... }, " ")
	for _, bar in ipairs(page.bars) do if table.concat(bar.parts, " ") == want then return bar end end
end
local function Picked(bar) return bar.picked or "none" end

-- 2.
local STATES = { now = { true, true }, later = { false, true }, never = { false, false }, only = { true, false } }
local names = { "now", "later", "never", "only" }
for turn = 0, 3 do
	local want = {}
	for i, part in ipairs(PARTS) do
		local name = names[(i + turn) % 4 + 1]
		want[part] = name
		db[First(part)], db[Later(part)] = STATES[name][1], STATES[name][2]
	end
	page.Go(nil)
	local was = Snap()
	P.OpenLine("parts")
	for _, view in ipairs({ "parts", "level", "type", "faction", "quests" }) do
		page.Go(view)
		Kit.Check(view .. ": the wait's value with its slider", page.head.secs:IsShown() == page.head.secs.title:IsShown() and page.head.secs:IsShown() == (view == "parts" and db.tooltipFullAfter > 0))
		for _, bar in ipairs(page.bars) do
			local row = bar:GetParent()
			if row.list.frame:IsShown() then
				Run(row, "OnEnter")
				for _, button in ipairs(bar.buttons) do Run(button, "OnEnter") Run(button, "OnLeave") end
				Run(row, "OnLeave")
				if #bar.parts == 1 then
					local name = want[bar.parts[1]]
					Kit.Check(("%s, %s: says %s"):format(bar.parts[1], name, Picked(bar)), Picked(bar) == (name == "only" and "none" or name))
					Kit.Check(bar.parts[1] .. ": only at first said", bar.word:IsShown() == (name == "only") and (name ~= "only" or bar.word:GetText() == L["Only at first"]))
				else
					Kit.Check(bar.parts[1] .. "'s row: Mixed", Picked(bar) == "none" and bar.word:IsShown() and bar.word:GetText() == L["Mixed"])
				end
			end
		end
	end
	Run(page.head.back, "OnClick")
	Kit.Check("back from several: the list", page.view == "parts")
	Run(page.head.back, "OnClick")
	Kit.Check("back again: the page", page.view == nil)
	Kit.Check("looking wrote: " .. Changed(was), Changed(was) == "")
end

-- 3.
for _, bar in ipairs(page.bars) do
	for _, button in ipairs(bar.buttons) do
		for _, part in ipairs(PARTS) do db[First(part)], db[Later(part)] = true, false end -- (none of the three)
		page.Go("parts")
		local was, want = Snap(), {}
		Run(button, "OnClick")
		for _, part in ipairs(bar.parts) do
			local state = STATES[button.value]
			Kit.Check(part .. " picked " .. button.value, db[First(part)] == state[1] and db[Later(part)] == state[2])
			if not state[1] then want[#want + 1] = First(part) end
			if state[2] then want[#want + 1] = Later(part) end
		end
		table.sort(want)
		Kit.Check(("%s %s wrote: %s"):format(bar.parts[1], button.value, Changed(was)), Changed(was) == table.concat(want, " "))
		Kit.Check(bar.parts[1] .. ": the pick lit", Picked(bar) == button.value)
	end
end

-- 4.
for _, part in ipairs(PARTS) do db[First(part)], db[Later(part)] = nil, nil end
for _, part in ipairs(PARTS) do db[First(part)], db[Later(part)] = ns.DEFAULTS[First(part)], ns.DEFAULTS[Later(part)] end
db.tooltipFullAfter, db.tooltipNoWaitQuest = 3, false
page.Go("parts")
local stage = P.pic.stage
-- (The stand-in has no real heights: how many of its lines are up.)
local function Lines(f) local n = 0 for _, spot in ipairs(f.spots) do if spot:IsShown() then n = n + 1 end end return n end
local function Tall() local out = {} for i, f in ipairs(stage.frames) do out[i] = Lines(f) end return out end
local rest = Tall()
Kit.Check("no buttons under it", not P.pic.bar:IsShown())
Kit.Check("at rest: names alone, " .. table.concat(rest, " "), math.max(unpack(rest)) == 1)
local gnoll = stage.frames[3]
timers = {}
Run(gnoll, "OnEnter")
Kit.Check("pointed at: your 3 seconds", #timers == 1 and timers[1].secs == 3)
Kit.Check("not before", Lines(gnoll) == 1)
timers[1].fn()
Kit.Check("then its rest, the others as they were", Lines(gnoll) == 7 and Lines(stage.frames[1]) == 1)
Run(gnoll, "OnLeave")
Kit.Check("gone: as it was", Lines(gnoll) == 1)
Run(gnoll, "OnEnter")
Run(gnoll, "OnLeave")
Kit.Check("left early: no timer", timers[2].gone)
db.tooltipNoWaitQuest = true
Run(gnoll, "OnEnter")
Run(stage.frames[1], "OnEnter")
Kit.Check("No wait: the quest mob's at once, no other's", timers[3].secs == 0 and timers[4].secs == 3)
page.Go(nil)
Kit.Check("closed: no timer", timers[4].gone)
page.Go("parts")
local health = Bar("Health")
local by = {}
for _, button in ipairs(health.buttons) do by[button.value] = button end
Run(by.now, "OnEnter")
Kit.Check("Right away pointed at: the bar tried on, " .. Lines(gnoll), Lines(gnoll) == 2)
Run(by.now, "OnLeave")
Run(by.later, "OnEnter")
local full = Lines(gnoll)
Run(by.later, "OnLeave")
Run(by.never, "OnEnter")
Kit.Check("Never pointed at: all but the bar", full == 7 and Lines(gnoll) == 6)
Run(by.never, "OnLeave")
Kit.Check("left: as it was", Lines(gnoll) == 1 and page.tryParts == nil)

-- 5.
local taken
function by.now:SetEnabled(on) taken = on end
Run(page.head.power, "OnClick")
Kit.Check("its switch: off, the line's too", db.tooltipFullAfter == 0 and P.lineOf.parts.switch.On() == false)
Kit.Check("off: every part shown", Lines(gnoll) == full)
Kit.Check("off: no wait to set, no pick taken", not page.head.secs:IsShown() and taken == false)
health:SetEnabled(true) -- (as the page's own refresh does, last)
Kit.Check("off: a refresh doesn't turn the picks on", taken == false)
Kit.Check("off: the seconds it comes back to", health.buttons[2].words:GetText() == L["After %d sec"]:format(ns.DEFAULTS.tooltipFullAfter))
Run(page.head.power, "OnClick")
Kit.Check("on again", db.tooltipFullAfter > 0 and taken and page.head.secs:IsShown())
Run(P.canvas, "OnHide")
Kit.Check("the page left: its list next time", page.view == nil)
Kit.Done()

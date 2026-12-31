-- Undo for the settings pages: every edit made on a page, taken back one by one from the arrow by the page's
-- dots (Options.lua's menu.MakePageBar), Ctrl+Z, or Redo in the dots' menu. 2026-12-29, the user: "build it everywhere".
--
-- How an edit is seen: the settings are copied as a settings page opens and compared after each click, slider
-- drag, typed value or refresh; what's different is one step of the page it was made on. So a new page or control
-- has Undo with nothing to add. The Style pages name their own steps (Studio.Apply, Style/Studio/Editor.lua): the same list.
-- In memory only: gone with a /reload, a logout, or other settings loaded (a profile, a Style demo put back).
--
-- Cost: nothing while the settings are closed (no copy kept, no event heard). Open: one copy, then one compare
-- per edit, never per frame (Tools/offline/undo.lua times both).

local _, ns = ...
local CreateFrame = ns.TimedFile("UI/Undo.lua")
local L = ns.L

local MOST = 200 -- (steps kept, all pages together)
local hist, fut = {}, {}
local listeners = {}
ns.edits = { hist = hist, fut = fut }

-- What's a setting ------------------------------------------------------------------------------------------------

-- Saved beside the settings, not one a page's edit should put back: where a window sits, what's folded, a list seen,
-- what needs a /reload or a key binding of its own (those are steps with their own way back: ns.AddEdit).
local NOT = {
	enabled = true, minimapAngle = true, logDetail = true, language = true, cdmRingCharges = true,
	stylePreviewPos = true, stylePreviewBack = true, stylePreviewFolded = true, stylePreviewOut = true, dockSpots = true,
	ruleEditorOpen = true, ruleEditorCat = true, ruleEditorUnit = true, hubLastTab = true, hubLastLook = true,
	peeksLog = true, graphicsPlusSaved = true, graphicsPlusWritten = true, pinClick = true, pinClickSlot = true, padStash = true, tintPreviewHour = true, weatherPreviewKind = true,
}
-- What you made that has no default to be known by.
local YOURS = {
	extraFrames = true, ignoredFrames = true, joinedFrames = true, customWheels = true, wheelExtras = true, masterWheelOrder = true,
	masterWheelOff = true, frameLinks = true, plateLayoutData = true, cameraScripts = true, craftVisionFilter = true, hiderSets = true, zoneTints = true, zonePresets = true,
	zoneTintStrength = true, timePhaseColors = true, timePhaseStrength = true, myTints = true, myTintNext = true,
}
local known = {} -- [key] = whether it's a setting (asked once a key: MarkRowDefault matches words)
local function IsSetting(key)
	local is = known[key]
	if is == nil then
		is = type(key) == "string" and not NOT[key] and not key:find("^debug") and not key:find("^load%u")
			and (YOURS[key] or key:find("^graphicsPlus") ~= nil -- (a Graphics+ slider: no default till it's moved)
				or ns.DEFAULTS[key] ~= nil or ns.IS_PROFILE_TABLE[key] or ns.MarkRowDefault(key) ~= nil) or false
		known[key] = is
	end
	return is
end
ns.IsUndoSetting = IsSetting

local function Copy(value)
	if type(value) ~= "table" then return value end
	local copy = {}
	for key, each in pairs(value) do copy[key] = Copy(each) end
	return copy
end
local function Equal(a, b)
	if a == b then return true end
	if type(a) ~= "table" or type(b) ~= "table" then return false end
	for key, each in pairs(a) do if not Equal(each, b[key]) then return false end end
	for key in pairs(b) do if a[key] == nil then return false end end
	return true
end

-- The copy and the compare ----------------------------------------------------------------------------------------

local snap -- (the settings as last looked at; nil while no settings page is open)

local function TakeSnap()
	snap = {}
	for key, value in pairs(ns.GetDB()) do
		if IsSetting(key) then snap[key] = Copy(value) end
	end
end

-- What changed since the last look, the copy brought up to date: { { key, sub, before, after } } or nil. A list's
-- entries each on their own (sub), so two pages' rows of one list never take each other back.
local function Changes()
	local db, list = ns.GetDB(), nil
	local function Add(key, sub, before, after)
		list = list or {}
		list[#list + 1] = { key = key, sub = sub, before = before, after = after }
	end
	for key, now in pairs(db) do
		local was = snap[key]
		if was ~= now and IsSetting(key) then
			if type(was) == "table" and type(now) == "table" then
				for sub, each in pairs(now) do
					if not Equal(was[sub], each) then
						local after = Copy(each)
						Add(key, sub, was[sub], after)
						was[sub] = after
					end
				end
				for sub, each in pairs(was) do
					if now[sub] == nil then
						Add(key, sub, each, nil)
						was[sub] = nil
					end
				end
			else
				local after = Copy(now)
				-- (Its default filled in as a page is first made: no edit.)
				if was ~= nil or now ~= ns.DEFAULTS[key] then Add(key, nil, was, after) end
				snap[key] = after
			end
		end
	end
	for key, was in pairs(snap) do
		if db[key] == nil then
			Add(key, nil, was, nil)
			snap[key] = nil
		end
	end
	return list
end

-- A value put back into the settings, tables filled in place: a page may be holding one it drew from.
local function PutInto(owner, key, value)
	local now = owner[key]
	if type(value) == "table" and type(now) == "table" then
		for sub in pairs(now) do if value[sub] == nil then now[sub] = nil end end
		for sub, each in pairs(value) do PutInto(now, sub, each) end
	else
		owner[key] = Copy(value)
	end
end

-- The steps -------------------------------------------------------------------------------------------------------
-- { desc, page, at, f, changes = { { key, before, after } }, more = { what Changes gives }, undo = fn, redo = fn }.
-- changes: a Style page's, its keys put by the editor (ns.edits.Put). undo, redo: a key binding's or a game
-- setting's way back, false when it couldn't (a fight): the step then stays.

function ns.OnEdits(fn) listeners[#listeners + 1] = fn end
-- replayed: undone, redone or cleared, not just made.
local function Notify(step, replayed)
	for _, fn in ipairs(listeners) do ns.Guard(fn, step, replayed) end
end

-- (The page on screen as last pressed; the control pressed on it, kept while a menu or a pop-up it opened is clicked; a
-- press since the last look; the next step's name.)
local page, pressed, clicked, nextName
local added = 0 -- (steps added since the last compare)
local lost -- (a deleted group's keys, unbound as it went: [action] = its keys; the next step's, ns.EditForgets)
-- The page on screen: its English name (Options.lua), nil when none is.
function ns.EditsPage() return ns.UndoPageShown and ns.UndoPageShown() or nil end

local function Push(step)
	step.page = step.page or ns.EditsPage()
	hist[#hist + 1] = step
	if #hist > MOST then table.remove(hist, 1) end
	-- (A new edit: nothing to redo on its page.)
	for i = #fut, 1, -1 do if fut[i].page == step.page then table.remove(fut, i) end end
	return step
end

-- A text as a name: its words without color codes or a colon at the end; not a value alone or a paragraph.
local function Words(text)
	if type(text) ~= "string" or (issecretvalue and issecretvalue(text)) then return nil end
	text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("%s*:%s*$", "")
	text = text:match("^%s*(.-)%s*$")
	return text:find("%a%a") and #text <= 60 and text or text:find("[\128-\255]") and #text <= 90 and text or nil
end
-- The label drawn beside a control with none of its own: the nearest text on its line to its left, else right above.
local function Beside(frame)
	local parent = frame:GetParent()
	local left, top, bottom = frame:GetLeft(), frame:GetTop(), frame:GetBottom()
	if not (parent and left and top and bottom) then return nil end
	local best, gap
	local tick = frame:GetObjectType() == "CheckButton" and frame:GetRight() -- (its label right of it)
	for _, region in ipairs({ parent:GetRegions() }) do
		if region:GetObjectType() == "FontString" and region:IsShown() then
			local x, y = region:GetLeft(), select(2, region:GetCenter())
			local words = x and y and (x < left + 4 or tick) and Words(region:GetText())
			if words then
				local far = tick and x > tick - 4 and y <= top and y >= bottom and x - tick or x < left + 4 and y <= top and y >= bottom and left - x or y > top and y < top + 18 and x > left - 12 and 400 + y - top
				if far and (not gap or far < gap) then best, gap = words, far end
			end
		end
	end
	return best
end
-- What a control calls itself, from the frame pressed up to the first with a name.
local function NameOf(frame)
	local first = frame
	for _ = 1, 8 do
		if not frame or frame == UIParent then break end
		local name = frame.editLabel or frame.searchLabel or (type(frame.row) == "table" and (frame.row.label or frame.row.l)) or nil
		if type(name) == "string" and name ~= "" then return Words(name) or name, frame end
		frame = frame.GetParent and frame:GetParent() or nil
	end
	if not first or first == UIParent or not first.GetRegions then return nil end
	local own = nil
	if first.GetObjectType and first:GetObjectType() == "Button" then
		own = Words(first:GetText())
		for _, region in ipairs(own and {} or { first:GetRegions() }) do
			own = own or region:GetObjectType() == "FontString" and region:IsShown() and Words(region:GetText()) or nil
		end
	end
	own = own or Beside(first)
	return own, own and first or nil
end
ns.EditNameOf = NameOf

-- A Style page's step (Studio.Apply): its settings are written already.
function ns.PushEdit(step)
	added = added + 1
	if pressed then step.at = { frame = pressed, name = (NameOf(pressed)) } end
	Push(step)
	ns.LookForEdits()
	return step
end
-- A step with its own way back: a key binding, a game setting.
function ns.AddEdit(name, undo, redo)
	local at = pressed and { frame = pressed, name = (NameOf(pressed)) } or nil
	Notify(Push({ desc = name, changes = {}, undo = undo, redo = redo, at = at }))
end
-- The next step's name, where the control pressed isn't what was edited (Reset page's Yes).
function ns.NameEdit(name) nextName = name end

-- The compare -----------------------------------------------------------------------------------------------------

-- (A compare waits for the next frame; the next one only looks, makes no step; the player did something since the last:
-- without that, what changed is a page being made, or the addon's own.)
local due, drop, acted = false, false, false

-- (A color being picked: one step, as its window closes.)
local function Picking()
	if ns.ColorPalette and ns.ColorPalette.IsOpen and ns.ColorPalette.IsOpen() then return true end
	return ColorPickerFrame and ColorPickerFrame:IsShown() and true or false
end

local LookNow
local function Look(now)
	due = false
	if not snap then return end
	if not now then
		-- (A slider held: its release looks again.)
		if IsMouseButtonDown and IsMouseButtonDown("LeftButton") then return end
		if Picking() then
			due = true
			C_Timer.After(0.3, LookNow)
			return
		end
	end
	local list, mine = Changes(), added
	local on, at, name, press = page, pressed, nextName, clicked
	local keys = lost
	added, nextName, clicked, lost = 0, nil, false, nil
	local did = acted or mine > 0 or name ~= nil
	acted = false
	if drop or not did or (ns.StyleDemoRunning and ns.StyleDemoRunning()) then
		drop = false
		return
	end
	if mine > 0 then
		local step = hist[#hist]
		-- (One press that wrote several: one step.)
		if press and mine > 1 then
			for _ = 2, math.min(mine, #hist) do
				local before = hist[#hist - 1]
				if before.undo or before.page ~= step.page then break end
				for i, change in ipairs(before.changes) do table.insert(step.changes, i, change) end
				table.remove(hist, #hist - 1)
			end
		end
		-- (What came with the step and isn't in it: another setting its own turned on.)
		local has = {}
		for _, change in ipairs(step.changes) do if type(change.key) == "string" then has[change.key] = true end end
		for _, change in ipairs(list or {}) do
			if not has[change.key] then
				step.more = step.more or {}
				step.more[#step.more + 1] = change
			end
		end
		step.keys = keys
		return Notify(step)
	end
	if not list then return end
	local label, frame = NameOf(at)
	if not label and not name then
		label = ns.SettingNameOf and ns.SettingNameOf(list[1].key)
	end
	Notify(Push({ desc = name or label, page = on or ns.EditsPage(), changes = {}, more = list, keys = keys,
		at = frame and not name and { frame = frame, name = label } or nil }))
end
function LookNow() Look() end

-- Asked after anything that may have changed a setting: looked at the next frame, once. did: the player's own doing (a
-- click, a slider, a typed value), not just a page drawn again.
function ns.LookForEdits(did)
	if not snap then return end
	if did then acted = true end
	if due then return end
	due = true
	C_Timer.After(0, LookNow)
end

-- The settings as they are are the start again (a page made, an undo done): no step of what changed.
local function StartHere()
	drop = true
	ns.LookForEdits()
end

-- (A value typed: Enter and leaving the box are no click. Each box once, as it's first typed in.)
local boxes = setmetatable({}, { __mode = "k" })
local function HearBox()
	local box = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
	if not box or boxes[box] or not box.HookScript then return end
	boxes[box] = true
	box:HookScript("OnEnterPressed", ns.LookForEdits)
	box:HookScript("OnEditFocusLost", ns.LookForEdits)
end

local mouse = CreateFrame("Frame")
mouse:SetScript("OnEvent", function(_, event)
	if event == "GLOBAL_MOUSE_DOWN" then
		local frame = ns.MouseFocus()
		local up = frame
		while up and not ns.shownSettingsCanvases[up] do up = up.GetParent and up:GetParent() or nil end
		if up then pressed = frame end
		page, clicked = ns.EditsPage(), true
		return
	end
	ns.LookForEdits(true)
	C_Timer.After(0, HearBox)
end)

-- A settings page shown or put away (Options.lua's ns.WatchSettingsCanvas).
function ns.WatchEdits(on)
	if on then
		if not ns.GetDB() then return end
		if due then Look(true) end -- (an edit still waiting: the page left's)
		if not snap then
			TakeSnap()
			mouse:RegisterEvent("GLOBAL_MOUSE_DOWN")
			mouse:RegisterEvent("GLOBAL_MOUSE_UP")
		end
		StartHere()
	elseif snap then
		if due then Look(true) end
		snap, page, pressed, drop, acted, added = nil, nil, nil, false, false, 0
		mouse:UnregisterAllEvents()
	end
end
function ns.EditsWatched() return snap ~= nil end

-- Undo and redo ---------------------------------------------------------------------------------------------------

-- The last step of a page (nil: of all), and its place in the list.
local function Last(list, on)
	for i = #list, 1, -1 do
		if on == nil or list[i].page == on then return list[i], i end
	end
end
-- Whether a step made since on another page wrote the same setting: that one stays.
local function Newer(from, step, key, sub)
	for i = from, #hist do
		local each = hist[i]
		if each.page ~= step.page then
			for _, change in ipairs(each.changes) do if change.key == key then return true end end
			for _, change in ipairs(each.more or {}) do
				if change.key == key and (sub == nil or change.sub == nil or change.sub == sub) then return true end
			end
		end
	end
	return false
end

-- A deleted group's keys, bound again as it comes back (one bound to something else since stays that), unbound as it goes again.
-- false: they can't be now, in a fight.
local function PutLost(keys, back)
	local wrong
	for action, list in pairs(keys) do
		if not Equal({ GetBindingKey(action) }, back and list or {}) then wrong = true end
	end
	if not wrong then return true end
	if InCombatLockdown() then
		ns.Print(L["keybinds can't be changed in combat"])
		return false
	end
	for action, list in pairs(keys) do
		for _, key in ipairs({ GetBindingKey(action) }) do SetBinding(key) end
		for _, key in ipairs(back and list or {}) do
			if (GetBindingAction(key) or "") == "" then SetBinding(key, action) end
		end
	end
	SaveBindings(GetCurrentBindingSet())
	return true
end
local function Replay(step, which, from)
	if step.undo then
		local run = which == "before" and step.undo or step.redo
		return run() ~= false
	end
	if step.keys and not PutLost(step.keys, which == "before") then return false end
	local db, count = ns.GetDB(), #step.changes
	local first, last, by = 1, count, 1
	if which == "before" then first, last, by = count, 1, -1 end
	for i = first, last, by do
		local change = step.changes[i]
		if not Newer(from, step, change.key) then ns.edits.Put(change.key, change[which]) end
	end
	local layout
	for _, change in ipairs(step.more or {}) do
		if not Newer(from, step, change.key, change.sub) then
			if change.sub == nil then
				PutInto(db, change.key, change[which])
			else
				if type(db[change.key]) ~= "table" then db[change.key] = {} end
				PutInto(db[change.key], change.sub, change[which])
			end
			layout = layout or change.key:find("[lL]ayout") ~= nil
		end
	end
	if ns.edits.Refresh and count > 0 then ns.edits.Refresh(step) end
	if step.more then
		if ns.ResyncVitalsLook then ns.ResyncVitalsLook() end
		ns.SettingsChanged("edit")
		if layout and ns.SwitchProfileLayout then ns.SwitchProfileLayout() end
	end
	return true
end

local function Go(from, to, which, on)
	if due then Look(true) end -- (an edit still waiting is the last one)
	local step, i = Last(from, on)
	if not step then return nil end
	if not Replay(step, which, which == "before" and i + 1 or #hist + 1) then return nil end
	table.remove(from, i)
	to[#to + 1] = step
	if snap then StartHere() end
	Notify(step, true)
	return step.desc or "", step
end
-- on: that page's last edit; none given, the last of all. Gives its name ("" for one with none), nil for nothing done.
function ns.UndoEdit(on) return Go(hist, fut, "before", on) end
function ns.RedoEdit(on) return Go(fut, hist, "after", on) end
function ns.CanUndoEdit(on) local step = Last(hist, on) return step and (step.desc or "") or nil end
function ns.CanRedoEdit(on) local step = Last(fut, on) return step and (step.desc or "") or nil end

-- Other settings loaded (a profile, a demo put back): the steps were the ones' left.
function ns.ClearEdits()
	if snap then StartHere() end
	added = 0
	if #hist == 0 and #fut == 0 then return end
	for i = #hist, 1, -1 do hist[i] = nil end
	for i = #fut, 1, -1 do fut[i] = nil end
	Notify(nil, true)
end

-- A step's name as the arrow says it: without its page's ("Name Style · Size > Large": "Size > Large").
function ns.EditWords(desc)
	if not desc or desc == "" then return nil end
	desc = desc:match("^.-" .. ns.DOT .. "(.+)$") or desc
	return (desc:gsub("%s*>%s*$", ""))
end

-- Keys heard while a page asks (keys: a frame, up with it): On() and Off(); onKey(key) gives true for a key it took.
-- The rest go on to the game. Never touched in a fight. (Style/RowKit.lua's K.Keys is this, and button 4's.)
function ns.HearKeys(keys, onKey)
	local function Off()
		if InCombatLockdown() then return end
		pcall(keys.SetScript, keys, "OnKeyDown", nil)
		pcall(keys.EnableKeyboard, keys, false)
	end
	local function PassOn()
		if not InCombatLockdown() then keys:SetPropagateKeyboardInput(true) end
	end
	local function OnKey(self, key)
		if InCombatLockdown() then return end
		if onKey(key) then
			self:SetPropagateKeyboardInput(false)
			C_Timer.After(0, PassOn)
		else
			self:SetPropagateKeyboardInput(true)
		end
	end
	local function On()
		if InCombatLockdown() or not keys.SetPropagateKeyboardInput then return end
		keys:SetPropagateKeyboardInput(true)
		keys:SetScript("OnKeyDown", OnKey)
		keys:EnableKeyboard(true)
	end
	return On, Off
end

-- Key bindings ----------------------------------------------------------------------------------------------------

-- What fn() writes is part of a step of its own (a Mouseover group's key id, made for its first key): taken into the copy, no
-- edit by itself. Gives what fn does. Cost: one compare a key set.
function ns.EditsPartOf(fn)
	if due then Look(true) end -- (an edit still waiting is its own)
	local got = fn()
	if snap then Changes() end
	return got
end

-- An action about to lose its keys with what's deleted (a Mouseover group): they go with the step that deletes it.
-- Cost: one GetBindingKey a group deleted on a settings page.
function ns.EditForgets(action)
	if not snap then return end
	local keys = { GetBindingKey(action) }
	if #keys == 0 then return end
	lost = lost or {}
	lost[action] = keys
end

-- fn() binds or clears a key of these actions: a step that puts their keys back. after(): what shows them drawn again.
-- keep(): asked as it's redone, before the keys: what the action needs made sure of (a group's key id).
-- Cost: a key set on a settings page; a few GetBindingKey calls.
function ns.BindingEdit(name, actions, fn, after, keep)
	local function Keys()
		local keys = { click = ns.db.pinClick, slot = ns.db.pinClickSlot }
		for _, action in ipairs(actions) do keys[action] = { GetBindingKey(action) } end
		return keys
	end
	local before = Keys()
	fn()
	local now = Keys()
	if Equal(before, now) then return end
	local function Put(keys)
		if InCombatLockdown() then
			ns.Print(L["keybinds can't be changed in combat"])
			return false
		end
		for _, action in ipairs(actions) do
			for _, key in ipairs({ GetBindingKey(action) }) do SetBinding(key) end
		end
		for _, action in ipairs(actions) do
			for _, key in ipairs(keys[action]) do SetBinding(key, action) end
		end
		SaveBindings(GetCurrentBindingSet())
		if ns.SetPinClick and (ns.db.pinClick ~= keys.click or ns.db.pinClickSlot ~= keys.slot) then
			ns.SetPinClick(keys.click, keys.slot)
		end
		if after then after() end
		return true
	end
	ns.AddEdit(name, function() return Put(before) end, function()
		if keep and not InCombatLockdown() then keep() end
		return Put(now)
	end)
end

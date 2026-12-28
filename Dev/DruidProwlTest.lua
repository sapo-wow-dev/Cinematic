-- /cine debug druidprowl: Quality of life > Druid's one key, Cat Form on key
-- down and Prowl on key up (QoL/Druid.lua). Steps:
--   1 setup  page and setting on; the macros, Cat Form's spot
--            on the stance bar, does the macro know [stealth] (PASS/FAIL)
--   2 page   the Druid page open: the key row shown, nothing over it, a shot
--   3 slot   Action Bar 1's first slot with a key picked: its keys now click
--            the button (borrowed), a shot of the page with it picked
--   4 key    that key; else your own key for it, or a spare one for the run
--   5 press  out of Cat Form, you press as you normally would till stealthed:
--            within two presses, still stealthed 1.5 s on; one press or two,
--            each hold and when the shift landed logged
--   6 fast   out of Cat Form, your fast presses as when it fails: never back out
--            of Cat Form ("!Cat Form"), Prowl at most once; not stealthed: the
--            next press stealths you
--   7 next   Prowl on your next press: key down holds "!Cat Form; Prowl", up nothing
--   8 back   the slot set back to none: its keys are the action bar's again
--   building Prowl outside, walk into a building: still stealthed 3 s in; if
--            not, why it ended (ns.StealthEndWhy) and each spell/emote of the walk
-- Into CinematicDB.druidProwlTestLog. Dev copy only.
local _, ns = ...

local CAT_FORM = 768
local SPARE_KEYS = { "CTRL-F9", "CTRL-F10", "CTRL-F11", "ALT-F9", "ALT-F10" }

local presses = {}  -- { down, at, form, stealth } per click the button got
local errors = {}   -- the game's red errors while the key is pressed
local casts = {}    -- Cat Form / Prowl cast, with when
local formAt        -- last time the shapeshift form changed
local hooked, owner, keyName

local function CatIndex()
	for i = 1, (GetNumShapeshiftForms and GetNumShapeshiftForms() or 0) do
		local _, _, _, spellID = GetShapeshiftFormInfo(i)
		if spellID == CAT_FORM then return i end
	end
end

local function InCat()
	local index = CatIndex()
	return index ~= nil and GetShapeshiftForm() == index
end

local function Stealthed() return IsStealthed and IsStealthed() and true or false end

local watch = CreateFrame("Frame")
watch:SetScript("OnEvent", function(_, event, ...)
	local message = select(2, ...)
	if event == "UPDATE_SHAPESHIFT_FORM" then
		formAt = GetTime()
	elseif event == "UI_ERROR_MESSAGE" then
		errors[#errors + 1] = tostring(message)
	elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
		-- (Which press cast what: the clicks alone can't say whether a key up
		-- was let through or skipped by the secure wrap. Added after q7455.)
		local spellID = select(3, ...)
		if spellID == CAT_FORM or spellID == 5215 then
			casts[#casts + 1] = { at = GetTime(), spell = spellID == CAT_FORM and "Cat Form" or "Prowl" }
		end
	end
end)

local function Hook()
	if hooked or not ns.DruidProwlButton then return end
	hooked = true
	ns.DruidProwlButton:HookScript("OnClick", function(_, mouseButton, down)
		presses[#presses + 1] = { down = down and true or false, button = mouseButton, at = GetTime(),
			form = GetShapeshiftForm(), stealth = Stealthed() }
	end)
end

local function Unbind()
	if owner then ClearOverrideBindings(owner) end
	keyName = nil
end

local function Downs()
	local n = 0
	for _, p in ipairs(presses) do if p.down then n = n + 1 end end
	return n
end

-- Your presses, as you'd press it, till you're stealthed (or three presses),
-- then 1.5 s more: still stealthed? Judged on what it promises (the user,
-- 2026-12-02, after q7455): stealthed within two presses, never taken out.
-- fast (the user, 2026-12-02: "sometimes when i press the button really fast
-- this doesnt work"): your fast presses, as many as you make, till 3 s go by
-- with none; judged on never ending out of Cat Form (a second quick press's
-- Cat Form toggled you back out before "!Cat Form") and Prowl at most once.
local function Presses(r, text, fast)
	wipe(presses)
	wipe(errors)
	wipe(casts)
	formAt = nil
	watch:RegisterEvent("UPDATE_SHAPESHIFT_FORM")
	watch:RegisterEvent("UI_ERROR_MESSAGE")
	watch:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
	local why = r:WaitFor(text, { check = function()
		if fast then
			local last = presses[#presses]
			return last and not last.down and GetTime() - last.at > 3 and "stopped"
		end
		if Stealthed() then return "stealthed" end
		if Downs() >= 3 then return "three presses" end
	end })
	local downsToStealth = Downs()
	r:Sleep(1.5)
	local still = Stealthed()
	watch:UnregisterAllEvents()
	local first = presses[1] and presses[1].at or GetTime()
	local downAt
	for _, p in ipairs(presses) do
		local held = ""
		if p.down then downAt = p.at elseif downAt then held = (", held %.3f s"):format(p.at - downAt) end
		r:Log(("  click %s at +%.3f s, form %s, stealthed %s%s"):format(p.down and "down" or "up",
			p.at - first, tostring(p.form), tostring(p.stealth), held))
	end
	r:Log(("  shift landed %s; red errors: %s"):format(
		formAt and ("%.3f s after the first key down"):format(formAt - first) or "not seen",
		#errors > 0 and table.concat(errors, " | ") or "none"))
	-- Each cast with the click just before it: which half of which press cast it.
	local prowls, cats = 0, 0
	for _, c in ipairs(casts) do
		local by, n = "?", 0
		for _, p in ipairs(presses) do
			if p.down then n = n + 1 end
			if p.at <= c.at then by = ("press %d key %s"):format(n, p.down and "down" or "up") end
		end
		if c.spell == "Prowl" then prowls = prowls + 1 else cats = cats + 1 end
		-- (Run qd5ee: the game says a cast went off ~0.1 s after the press that
		-- made it, so "the last click before" can be a later half. Said as such.)
		r:Log(("  cast %s reported at +%.3f s; last click before it: %s"):format(c.spell, c.at - first, by))
	end
	r:Verdict(cats == 1, "Cat Form cast once, never toggled back out: " .. cats)
	if fast then
		r:Log(("  %d fast press(es); stealthed %s"):format(Downs(), tostring(Stealthed())))
		r:Verdict(InCat(), "still in Cat Form after your fast presses")
		r:Verdict(prowls <= 1, "Prowl cast at most once: " .. prowls)
		return Stealthed()
	end
	r:Log(("  stealthed after %d press(es)%s"):format(downsToStealth,
		downsToStealth == 1 and ": one press" or ""))
	r:Verdict(prowls == 1, "Prowl cast once, never twice: " .. prowls)
	r:Verdict(why == "stealthed" and downsToStealth <= 2, "stealthed within two presses (" .. downsToStealth .. ")")
	r:Verdict(still,
		"still stealthed 1.5 s later" .. (Downs() > downsToStealth and " (pressed again while stealthed)" or ""))
	r:Verdict(InCat(), "in Cat Form")
end

ns.TestKit.Define({
	name = "druidprowl",
	key = "druidProwlTest",
	title = "Druid: Cat Form and Prowl on one key",
	about = "Settings > Quality of Life > Druid: key down Cat Form, key up Prowl",
	needs = "Your druid, out of combat, not mounted; building: next to a building you can walk into",
	gamepad = false,
	settings = { "handleDruid", "druidProwlBar", "druidProwlButton", "druidProwlWhen" },
	context = function()
		local _, class = UnitClass("player")
		return ("class %s, Cat Form at %s, form now %s, stealthed %s"):format(tostring(class),
			tostring(CatIndex()), tostring(GetShapeshiftForm()), tostring(Stealthed()))
	end,
	steps = {
		{ key = "setup", title = "page and setting on, the macros", handsOff = true, run = function(r)
			local _, class = UnitClass("player")
			if class ~= "DRUID" then return r:Fail("not a druid: log in on your druid") end
			r:Set("druidProwlWhen", "up") -- (the press step is the key-up way)
			r:Set("handleDruid", true)
			ns.RefreshDruidProwl()
			local down, up = ns.DruidProwlMacros()
			local ok, parsed = r:Probe("SecureCmdOptionParse([nostealth] a; b)", SecureCmdOptionParse, "[nostealth] a; b")
			r:Verdict(ok and (parsed == "a" or parsed == "b"), "the macro knows [stealth]")
			r:Verdict(CatIndex() ~= nil, "Cat Form on the stance bar at " .. tostring(CatIndex()))
			r:Log("  down macro: " .. down)
			r:Log("  up macro: " .. up)
			-- (Gated fully, 2026-12-02: the class known as Druid.lua loads, so
			-- another class stops at its top and the tab is built only here.)
			r:Verdict(ns.druidClassAtLoad == "DRUID", "the class known as the file loads: " .. tostring(ns.druidClassAtLoad))
			local ownKey = GetBindingKey(ns.DRUID_PROWL_ACTION)
			-- (Run q8d90: you had picked Action Bar 3, Button 1 yourself, so the
			-- button was rightly made already. The no-key check only without one.)
			local slot = ns.DruidProwlSlot()
			if ownKey or slot then
				r:Log(("  you already have a key for it (own key %s, slot %s): the button's made, the no-key check skipped")
					:format(tostring(ownKey), tostring(slot)))
				r:Verdict(ns.DruidProwlButton ~= nil, "a key set: the button made")
			else
				r:Verdict(ns.DruidProwlButton == nil, "page on, no slot, no key: no button made yet")
			end
		end },
		{ key = "page", title = "the Druid line", handsOff = true, run = function(r)
			ns.OpenOptions("Druid")
			r:Sleep(1)
			local canvas = ns.settingsTab and ns.settingsTab.views.qol
			local row = ns.druidProwlKeyRow
			r:Verdict(canvas and canvas:IsVisible(), "the Quality of Life page shows")
			r:Verdict(row and row:IsVisible(), "the key row shows")
			for label, control in pairs({ ["key row"] = row, ["bar picker"] = ns.druidProwlBarRow,
				["slot picker"] = ns.db.druidProwlBar ~= "" and ns.druidProwlSlotRow or nil, ["Prowl picker"] = ns.druidProwlWhenRow }) do
				r:Verdict(control and control:IsVisible(), "the " .. label .. " shows")
				if control and canvas then
					local hits = r:Overlaps(control, canvas)
					r:Verdict(#hits == 0, "nothing over the " .. label .. ": "
						.. (#hits > 0 and table.concat(hits, ", ") or "none"))
				end
			end
			r:Shot("the Druid line", { behind = SettingsPanel })
			ns.TestKit.CloseSettings()
		end },
		-- (2026-12-02: an action bar slot's keys borrowed, the same keys on every
		-- character. The first slot of Action Bar 1 with a key: that key pressed.)
		{ key = "slot", title = "an action bar slot's key borrowed", handsOff = true, run = function(r)
			local slot
			for i = 1, 12 do
				if GetBindingKey("ACTIONBUTTON" .. i) then slot = i break end
			end
			if not slot then return r:Skip("no key on Action Bar 1's slots") end
			r:Set("druidProwlBar", "ACTIONBUTTON")
			r:Set("druidProwlButton", slot)
			ns.RefreshDruidProwl()
			local keys = { GetBindingKey("ACTIONBUTTON" .. slot) }
			local borrowed = ns.DruidProwlBorrowed()
			r:Log(("  slot ACTIONBUTTON%d keys: %s; borrowed: %s"):format(slot, table.concat(keys, ", "),
				table.concat(borrowed, ", ")))
			local b = ns.DruidProwlButton
			r:Verdict(b ~= nil, "a slot picked: the button made")
			if b then
				local down, up = ns.DruidProwlMacros()
				r:Verdict(b:GetAttribute("*macrotext1") == down and down ~= "", "the button holds the down macro")
				r:Verdict(b:GetAttribute("*macrotext2") == up and up ~= "", "the button holds the up macro")
				Hook()
			end
			r:Verdict(#borrowed == #keys, "every key of the slot borrowed")
			for _, key in ipairs(keys) do
				r:Verdict(GetBindingAction(key, true) == ns.DRUID_PROWL_ACTION,
					key .. " now clicks the button: " .. tostring(GetBindingAction(key, true)))
			end
			keyName = keys[1]
			ns.OpenOptions("Druid")
			r:Sleep(1)
			r:Shot("the Druid line, slot picked", { behind = SettingsPanel })
			ns.TestKit.CloseSettings()
		end },
		{ key = "key", title = "a key for it", handsOff = true, run = function(r)
			if keyName then
				r:Log("  the borrowed slot's key: " .. keyName)
				return r:Pass("borrowed from the action bar")
			end
			keyName = GetBindingKey(ns.DRUID_PROWL_ACTION)
			if keyName then
				Hook()
				r:Log("  your key: " .. keyName)
				return r:Pass("bound by you")
			end
			if not ns.DruidProwlButton then return r:Skip("no button: no slot and no key") end
			Hook()
			for _, key in ipairs(SPARE_KEYS) do
				local action = GetBindingAction(key)
				if not action or action == "" then
					owner = owner or CreateFrame("Frame")
					SetOverrideBindingClick(owner, true, key, "CinematicDruidProwlButton", "LeftButton")
					keyName = key
					break
				end
			end
			r:Verdict(keyName ~= nil, "a spare key for the run: " .. tostring(keyName))
		end },
		{ key = "press", title = "your presses: Cat Form, then Prowl", run = function(r)
			if not keyName then return r:Skip("no key") end
			if InCat() or Stealthed() then
				r:WaitFor("Leave Cat Form (right-click its buff)", { check = function()
					return not InCat() and not Stealthed() and "caster form"
				end })
			end
			Presses(r, ("Press %s the way you normally would; again if you're not stealthed yet"):format(keyName))
		end },
		-- Fast presses, as when it fails for you (the user, 2026-12-02). Then,
		-- not stealthed: one more normal press should stealth you.
		{ key = "fast", title = "your fast presses", run = function(r)
			if not keyName then return r:Skip("no key") end
			if InCat() or Stealthed() then
				r:WaitFor("Leave Cat Form (right-click its buff)", { check = function()
					return not InCat() and not Stealthed() and "caster form"
				end })
			end
			local stealthed = Presses(r, ("Double-tap %s really fast, then stop"):format(
				keyName), true)
			if not stealthed and InCat() then
				local why = r:WaitFor(("Press %s once more"):format(keyName), { check = function()
					return Stealthed() and "stealthed"
				end })
				r:Verdict(why == "stealthed", "the next press stealths you")
			end
			Unbind()
		end },
		-- Prowl on your next press (the user, 2026-12-02): all on key down, key up empty.
		{ key = "next", title = "Prowl on your next press", handsOff = true, run = function(r)
			local b = ns.DruidProwlButton
			if not b then return r:Skip("no button") end
			r:Set("druidProwlWhen", "next")
			ns.RefreshDruidProwl()
			local down, up = b:GetAttribute("*macrotext1"), b:GetAttribute("*macrotext2")
			r:Log("  down macro: " .. tostring(down))
			r:Verdict(type(down) == "string" and down:find("Cat Form", 1, true) and down:find(";", 1, true) ~= nil,
				"key down holds Cat Form; Prowl")
			r:Verdict(up == "", "key up holds nothing: " .. tostring(up))
			local ok, picked = r:Probe("SecureCmdOptionParse(down macro now)", SecureCmdOptionParse,
				((down or ""):gsub("^/cast ", "")))
			-- (Run q7455: nil here was right, stealthed in Cat Form after the press
			-- step: no clause fits, so nothing is cast. Judged by the state now.)
			-- (Run q0cc7: "Stealthed() and nil or 'Prowl'" is always "Prowl", the
			-- and/or trap with nil. Spelled out.)
			local want
			if not InCat() then want = "Cat Form" elseif not Stealthed() then want = "Prowl" end
			r:Log(("  in Cat Form %s, stealthed %s: expects %s"):format(tostring(InCat()), tostring(Stealthed()),
				tostring(want)))
			-- ("!Cat Form" since 2026-12-02: the pick without its "!".)
			if type(picked) == "string" then picked = (picked:gsub("^!", "")) end
			r:Verdict(ok and picked == want, "the macro picks what fits now: " .. tostring(picked))
			r:Set("druidProwlWhen", "up")
			ns.RefreshDruidProwl()
		end },
		-- Slot back to none: the key is the action bar's again.
		{ key = "back", title = "the slot let go", handsOff = true, run = function(r)
			local slot = ns.DruidProwlSlot()
			if not slot then return r:Skip("no slot was borrowed") end
			r:Set("druidProwlBar", "")
			ns.RefreshDruidProwl()
			r:Verdict(#ns.DruidProwlBorrowed() == 0, "nothing borrowed")
			local b = ns.DruidProwlButton
			if b and not GetBindingKey(ns.DRUID_PROWL_ACTION) then
				r:Verdict(b:GetAttribute("*macrotext1") == "" and b:GetAttribute("*macrotext2") == "",
					"no key left: the button holds nothing")
			end
			for _, key in ipairs({ GetBindingKey(slot) }) do
				r:Verdict(GetBindingAction(key, true) == slot, key .. " is " .. slot .. " again: "
					.. tostring(GetBindingAction(key, true)))
			end
		end },
		-- Prowl into a building (the user, 2026-12-07: "when i enter this building
		-- i am leaving stealth"; the log had Prowl on, then "not ready", never
		-- why it ended). Stealthed outside, walk in, 3 s inside: still stealthed?
		-- If not, ns.StealthEndWhy as it ended (Diagnostics.lua) and every spell
		-- and emote of the walk name what did it.
		{ key = "building", title = "Prowl into a building", run = function(r)
			if not ns.StealthEndWhy then return r:Fail("no ns.StealthEndWhy: Diagnostics.lua not loaded") end
			if IsIndoors() then
				r:WaitFor("Step outside the building first", { check = function()
					return not IsIndoors() and "outside"
				end })
			end
			local walk, endedWhy, walkStart = {}, nil, GetTime()
			local seen = CreateFrame("Frame")
			seen:RegisterEvent("UPDATE_STEALTH")
			seen:RegisterEvent("ZONE_CHANGED_INDOORS")
			seen:RegisterEvent("ZONE_CHANGED")
			seen:RegisterEvent("UI_ERROR_MESSAGE")
			seen:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
			seen:RegisterUnitEvent("UNIT_AURA", "player")
			local was = Stealthed()
			seen:SetScript("OnEvent", function(_, event, _, b, c)
				local now = Stealthed()
				if event == "UNIT_AURA" then
					if now == was then return end -- (only the aura change that flips stealth)
				end
				local what = event
				if event == "UNIT_SPELLCAST_SUCCEEDED" then
					local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(c)
					what = ("cast %s (%s)"):format(tostring(name), tostring(c))
				elseif event == "UI_ERROR_MESSAGE" then
					what = "red error: " .. tostring(b)
				end
				walk[#walk + 1] = ("  +%.2f s %s | stealthed %s, indoors %s"):format(GetTime() - walkStart, what,
					tostring(now), tostring(IsIndoors()))
				if was and not now and not endedWhy then endedWhy = ns.StealthEndWhy() end
				was = now
			end)
			local function Emote(token)
				walk[#walk + 1] = ("  +%.2f s emote %s | stealthed %s"):format(GetTime() - walkStart, tostring(token),
					tostring(Stealthed()))
			end
			local hooked = true
			hooksecurefunc("DoEmote", function(token) if hooked then Emote(token) end end)
			if C_ChatInfo and C_ChatInfo.PerformEmote then
				hooksecurefunc(C_ChatInfo, "PerformEmote", function(token) if hooked then Emote(token) end end)
			end
			local stealthedOutside = false
			local why = r:WaitFor("Prowl outside (any way), then walk into a building and stop inside", {
				check = function()
					if Stealthed() then
						if not IsIndoors() then stealthedOutside = true end
						if stealthedOutside and IsIndoors() then return "inside" end
					elseif stealthedOutside then
						return "stealth ended before you got inside"
					end
				end })
			if why == "inside" then r:Sleep(3) end
			local still = Stealthed()
			seen:UnregisterAllEvents()
			hooked = false
			for _, line in ipairs(walk) do r:Log(line) end
			r:Log("  stealth ended: " .. tostring(endedWhy or "no"))
			r:Shot("inside the building")
			r:Verdict(why == "inside", "stealthed outside, then indoors while stealthed: " .. tostring(why))
			r:Verdict(still, "still stealthed 3 s inside the building")
		end },
	},
})

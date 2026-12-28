-- Cinematic: Cat Form and Prowl on one key (handleDruid, Settings > Quality of Life >
-- Druid). Key down shifts you into Cat Form, key up casts Prowl.
--
-- Why two halves: a macro can't cast Prowl in the same press as Cat Form (the
-- shift hasn't landed yet, so Prowl is refused); a second press works. Here the
-- key's release is that second press. The game's secure button acts on key
-- down or on key up, never both (SecureActionButton_OnClick, useOnKeyDown), so
-- a secure wrap flips useOnKeyDown to the half that just came in and hands each
-- half its own macro (down: button 1, up: button 2).
-- Released before the shift lands: Prowl isn't cast, press again (the shift
-- took 0.09 to 0.14 s in runs q7072, qef1c, q4fec). Already in Cat Form: down
-- does nothing, up stealths. Already stealthed: nothing (never toggled off).
-- The key: an action bar slot's keys borrowed (below), or a key of its own
-- bound on the Druid page (no Bindings.xml row: it would show on every class).
--
-- Gated fully (the user, 2026-12-02): another class stops here at the top
-- (or at login, if the class isn't known yet as the file loads) and makes
-- nothing; a druid makes the button only once the page is on and there's a
-- key for it (a slot picked or its own key bound).
local _, ns = ...
local CreateFrame = ns.TimedFile("QoL/Druid.lua")
ns.Module("qol", function() -- (Quality of Life, Modules.lua: left out, none of this runs)

local _, classAtLoad = UnitClass("player")
if type(classAtLoad) == "string" and classAtLoad ~= "DRUID" then
	return
end
ns.druidClassAtLoad = classAtLoad or false -- (Dev/DruidProwlTest.lua: known as the file loads?)

local CAT_FORM, PROWL = 768, 5215
local BUTTON = "CinematicDruidProwlButton"
local ACTION = "CLICK " .. BUTTON .. ":LeftButton"
ns.DRUID_PROWL_ACTION = ACTION

local isDruid = classAtLoad == "DRUID" or nil -- (nil till the game says the class)
local function IsDruid()
	if isDruid == nil then
		local _, class = UnitClass("player")
		if type(class) == "string" then isDruid = class == "DRUID" end
	end
	return isDruid == true
end
ns.IsDruidPlayer = IsDruid -- (Options.lua: the Druid tab only on druids)

local function SpellName(id, fallback)
	local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)
		or GetSpellInfo and GetSpellInfo(id)
	return type(name) == "string" and name or fallback
end

-- Cat Form's spot on the stance bar ([form:N]); nil if not learned.
local function CatFormIndex()
	if not GetNumShapeshiftForms or not GetShapeshiftFormInfo then return nil end
	for i = 1, GetNumShapeshiftForms() or 0 do
		local _, _, _, spellID = GetShapeshiftFormInfo(i)
		if spellID == CAT_FORM then return i end
	end
	return nil
end

-- Does this client's macro know [stealth]? (Without it, up casts Prowl in Cat
-- Form whatever: stealthed already, that could take you out of it.)
local function KnowsStealth()
	if not SecureCmdOptionParse then return false end
	local ok, result = pcall(SecureCmdOptionParse, "[nostealth] a; b")
	return ok and (result == "a" or result == "b")
end

-- The two macros, as the setting, the class and the stance bar have them.
function ns.DruidProwlMacros()
	if not IsDruid() or not ns.Setting("handleDruid") then
		return "", ""
	end
	local cat, prowl = SpellName(CAT_FORM, "Cat Form"), SpellName(PROWL, "Prowl")
	local stealth = KnowsStealth() and ",nostealth" or ""
	local index = CatFormIndex()
	if not index then
		return "/cast [nomounted" .. stealth .. "] " .. prowl, ""
	end
	-- Key down, both ways: not in Cat Form, shift; in it, Prowl (the classic
	-- two-press macro, so a press that came too quick is fixed by the next one,
	-- at once). Key up, when you let go (druidProwlWhen "up"): Prowl, if the
	-- shift landed while you held the key. The secure wrap lets key up through
	-- only after a key down that shifted (Create), so a second press can't
	-- cast Prowl twice and take you back out. (The user, 2026-12-02, after
	-- runs q4fec and q7455: a 0.09-0.11 s press beat the 0.10-0.14 s shift.)
	-- ("!": a second quick press while the shift is still on its way also reads
	-- caster form; plain Cat Form then toggled you back out once it landed. The
	-- user, 2026-12-02: "sometimes when i press the button really fast this
	-- doesnt work". "!" never shifts you out.)
	local down = ("/cast [noform:%d] !%s; [form:%d%s] %s"):format(index, cat, index, stealth, prowl)
	if ns.db and ns.db.druidProwlWhen == "next" then
		return down, ""
	end
	return down, ("/cast [form:%d%s] %s"):format(index, stealth, prowl)
end

-- An action bar slot's keys, borrowed (druidProwlBar, druidProwlButton): on a
-- druid the keys bound to that slot click this button instead, so your keys
-- stay the same on every character (the user, 2026-12-02). Out of a fight
-- only (override bindings are locked in one): a change made in a fight lands
-- when it ends. Priority, over a bar addon's own overrides on the same key.
-- The bars, as the game's binding names (Action Bar 1 is ACTIONBUTTON, 2 is
-- MULTIACTIONBAR1BUTTON...); only the ones this client has.
local BARS = { "ACTIONBUTTON", "MULTIACTIONBAR1BUTTON", "MULTIACTIONBAR2BUTTON", "MULTIACTIONBAR3BUTTON",
	"MULTIACTIONBAR4BUTTON", "MULTIACTIONBAR5BUTTON", "MULTIACTIONBAR6BUTTON", "MULTIACTIONBAR7BUTTON" }

function ns.DruidBarChoices()
	local L = ns.L
	local list = { { value = "", text = L["None"] } }
	for i, bar in ipairs(BARS) do
		if _G["BINDING_NAME_" .. bar .. "1"] then
			list[#list + 1] = { value = bar, text = L["Action Bar %d"]:format(i) }
		end
	end
	return list
end

function ns.DruidButtonChoices()
	local list = {}
	for i = 1, 12 do list[i] = { value = i, text = ns.L["Button %d"]:format(i) } end
	return list
end

-- The slot's binding name (ACTIONBUTTON5), or nil for none.
function ns.DruidProwlSlot()
	local db = ns.db
	local bar, slot = db and db.druidProwlBar, db and tonumber(db.druidProwlButton)
	if type(bar) ~= "string" or bar == "" or not slot then return nil end
	return bar .. slot
end

-- On, and a key to press: a slot picked, or its own key bound.
local function Wanted()
	if not IsDruid() or not ns.Setting("handleDruid") then return false end
	return ns.DruidProwlSlot() ~= nil or GetBindingKey(ACTION) ~= nil
end

local button -- (made the first time it's wanted, out of a fight)
local function Create()
	button = CreateFrame("Button", BUTTON, UIParent, "SecureActionButtonTemplate")
	button:RegisterForClicks("AnyDown", "AnyUp")
	button:SetAttribute("type", "macro")
	-- Each half to its own: down acts on key down as button 1, up on key up as 2.
	-- Key up only after a key down that shifted you (cine-shift, the [noform]
	-- check, read as the key went down); else nothing runs on key up.
	local header = CreateFrame("Frame", nil, UIParent, "SecureHandlerBaseTemplate")
	header:WrapScript(button, "OnClick", [[
		if down then
			local check = self:GetAttribute("cine-shift")
			self:SetAttribute("cine-shifted", check and SecureCmdOptionParse(check) == "shift" or false)
			self:SetAttribute("useOnKeyDown", true)
			return "LeftButton"
		end
		if not self:GetAttribute("cine-shifted") then return false end
		self:SetAttribute("cine-shifted", false)
		self:SetAttribute("useOnKeyDown", false)
		return "RightButton"
	]])
	ns.DruidProwlButton = button -- (Dev/DruidProwlTest.lua)
end

local borrowed = {} -- keys sent to the button now
local function BorrowKeys(want)
	local keys = {}
	local slot = want and ns.DruidProwlSlot()
	if slot then
		for _, key in ipairs({ GetBindingKey(slot) }) do keys[#keys + 1] = key end
	end
	-- (Same keys: nothing to do. Setting them fires UPDATE_BINDINGS, which runs this again.)
	if table.concat(keys, " ") == table.concat(borrowed, " ") then return end
	ClearOverrideBindings(button)
	for _, key in ipairs(keys) do
		SetOverrideBindingClick(button, true, key, BUTTON, "LeftButton")
	end
	borrowed = keys
end
function ns.DruidProwlBorrowed() return borrowed end -- (Dev/DruidProwlTest.lua)

local pending = false
local function Apply()
	if not IsDruid() then return end
	if InCombatLockdown() then
		pending = true
		return
	end
	pending = false
	local want = Wanted()
	if want and not button then Create() end
	if not button then return end -- (never wanted yet: nothing made)
	local down, up = "", ""
	if want then down, up = ns.DruidProwlMacros() end
	button:SetAttribute("*macrotext1", down)
	button:SetAttribute("*macrotext2", up)
	local index = CatFormIndex()
	button:SetAttribute("cine-shift", index and ("[noform:%d] shift; none"):format(index) or nil)
	BorrowKeys(want)
end
ns.RefreshDruidProwl = Apply

local watcher = CreateFrame("Frame")
watcher:RegisterEvent("PLAYER_LOGIN")
watcher:SetScript("OnEvent", function(_, event)
	if event == "PLAYER_LOGIN" then
		if not IsDruid() then
			watcher:UnregisterAllEvents()
			ns.RefreshDruidProwl, ns.DRUID_PROWL_ACTION, ns.IsDruidPlayer = nil, nil, nil
			return
		end
		watcher:RegisterEvent("UPDATE_SHAPESHIFT_FORMS") -- (Cat Form learned or moved)
		watcher:RegisterEvent("UPDATE_BINDINGS") -- (a key bound: the slot's, or its own)
		watcher:RegisterEvent("PLAYER_REGEN_ENABLED")
		Apply()
	elseif event == "UPDATE_SHAPESHIFT_FORMS" or event == "UPDATE_BINDINGS"
		or (event == "PLAYER_REGEN_ENABLED" and pending) then
		Apply()
	end
end)
end) -- (ns.Module "qol")

-- Cinematic: Total RP 3, roleplay profiles. Two of its frames are up during
-- play, a row each: its toolbar (status, profile and other buttons) and its
-- target bar (the strip of buttons over your target when it's a roleplayer).
-- Its "at first glance" slots sit on the target bar (its own default parent)
-- and fade with it. Neither sets its own alpha; it only shows and hides them
-- (pet battles, its own visibility options). Its windows, its toast and the
-- icon by the cursor are left alone.
--
-- And the Names grid's TRP3 players row (Effects.lua): in CineMode, names on
-- the players Total RP 3 knows as roleplayers (a profile of their own, not
-- its default one), off by default. Its [OOC] mark is its own, on the
-- nameplate's name: it comes with the name.
local ADDON_NAME, ns = ...
local L = ns.L

for _, known in ipairs({
	{ key = "trp3Toolbar", label = "Total RP 3 toolbar", short = "TRP3 toolbar",
		about = L["its toolbar"], names = { "TRP3_ToolbarFrame" } },
	{ key = "trp3TargetBar", label = "Total RP 3 target bar", short = "TRP3 target bar",
		about = L["its bar over your target"], names = { "TRP3_TargetFrame" } },
}) do
	known.addon, known.suite = "totalRP3", "Total RP 3"
	table.insert(ns.ADDON_FRAMES, known)
end

-- Whether the TRP3 players row is there this session: Total RP 3 on for this
-- character. Asked as our files load, before it does (ns.AddonWillLoad), so
-- the row is made or not with the rest; without it, no row (hidden, not
-- greyed). Asked once: the addon list only changes with a reload.
ns.TRP3_NAMES_ON = ns.AddonWillLoad("totalRP3")
-- (Its Addon Support box: the saved settings aren't in yet as our files load,
-- so that couldn't read it. Read once they are, at our own ADDON_LOADED
-- (before the menu is ever built): unticked, the row is taken out of the
-- Names grid and the unit rows, Effects.lua's, hidden, not greyed. Card
-- Tools/audits/2026-12-10-trp3-row-box-off.md. Once, then let go.)
if ns.TRP3_NAMES_ON then
	local boxCheck = CreateFrame("Frame")
	boxCheck:RegisterEvent("ADDON_LOADED")
	boxCheck:SetScript("OnEvent", function(self, _, addon)
		if addon ~= ADDON_NAME then return end
		self:UnregisterEvent("ADDON_LOADED")
		self:SetScript("OnEvent", nil)
		if not ns.AddonSupportOffAtLoad("totalRP3") then return end
		ns.TRP3_NAMES_ON = false
		for _, list in ipairs({ ns.NAME_GROUPS or {}, ns.UNIT_NAME_ROWS or {} }) do
			for i = #list, 1, -1 do
				local each = list[i]
				if each == "TRP3Players" or (type(each) == "table" and each.key == "TRP3Players") then
					table.remove(list, i)
				end
			end
		end
	end)
end

-- Whether a unit is a player Total RP 3 knows as a roleplayer, kept by GUID
-- ([guid] = true/false), so plate passes ask it once per player (its name
-- lookup builds a string). Forgotten whenever its register gets new data: a
-- profile it was waiting for has come in. nil: TRP3 isn't up, or the game
-- won't say (a secret GUID), not kept.
local rpOf, rpCount = {}, 0
local function Known(value) return not (issecretvalue and issecretvalue(value)) end
local function Ask(unit)
	local api = rawget(_G, "TRP3_API")
	local register = type(api) == "table" and api.register
	local str = type(api) == "table" and api.utils and api.utils.str
	if not (register and str and api.profile) then return nil end
	local ok, id = pcall(str.getUnitID, unit)
	if not (ok and type(id) == "string" and Known(id)) then return nil end
	local okKnown, known = pcall(register.isUnitIDKnown, id)
	if not okKnown then return nil end
	if not known then return false end
	local okProfile, profileID = pcall(register.getUnitIDProfileID, id)
	if not (okProfile and profileID) then return false end
	local okDefault, default = pcall(api.profile.isDefaultProfile, profileID)
	return okDefault and not default or false
end
function ns.IsTRP3Player(unit)
	if not ns.TRP3_NAMES_ON or not ns.AddonUp("totalRP3") then return nil end
	local okGuid, guid = pcall(UnitGUID, unit)
	if not (okGuid and Known(guid) and type(guid) == "string") then return nil end
	local kept = rpOf[guid]
	if kept ~= nil then return kept end
	-- (ns.trp3PlayerStandIn: the in-game test's one roleplayer by GUID, in
	-- place of TRP3's register. Dev/TotalRP3SupportTest.lua.)
	local standIn = ns.trp3PlayerStandIn
	local yes
	if standIn then yes = guid == standIn else yes = Ask(unit) end
	if yes == nil then return nil end
	-- (Every player seen in a session: started afresh past 500.)
	if rpCount >= 500 then wipe(rpOf) rpCount = 0 end
	rpOf[guid], rpCount = yes, rpCount + 1
	return yes
end
function ns.TRP3PlayersChanged()
	wipe(rpOf)
	rpCount = 0
end
-- Whether the row has anyone to show: TRP3 is up. Who's a roleplayer is
-- only learned through their plates (TRP3 asks each player as their plate
-- comes, faded or not: NamePlatesCore.lua's OnNamePlateUnitAdded), so the
-- row keeps friendly players' plates on, unseen, while it's ticked.
function ns.TRP3PlayersHere()
	return ns.TRP3_NAMES_ON and ns.AddonUp("totalRP3") or false
end

-- (What the addon kit sees differ from no addon at all, run qfcfe: its chat
-- links' post-hook on SetItemRef (Modules/ChatLinks/ChatLinks.lua:223), the
-- old one still runs; and the game's target frame up because its ready
-- recipe has you target yourself, for its target bar.)
ns.AddonKitExpect("totalRP3", "hook.SetItemRef", "state", "its chat links' post-hook: the old one still runs")
ns.AddonKitExpect("totalRP3", "touch.SetItemRef", "sameAsLogin", "its chat links' post-hook: the old one still runs")
-- (Written out: Tools/addon-kit/diff.py reads them as plain text.)
ns.AddonKitExpect("totalRP3", "frame.target", "TargetFrame.shown", "you're targeted by its ready recipe (its target bar)")
ns.AddonKitExpect("totalRP3", "frame.target", "TargetFrame.visible", "you're targeted by its ready recipe (its target bar)")
ns.AddonKitExpect("totalRP3", "touch.TargetFrame", "shown", "you're targeted by its ready recipe (its target bar)")
ns.AddonKitExpect("totalRP3", "touch.TargetFrame", "visible", "you're targeted by its ready recipe (its target bar)")

ns.WhenAddonLoads("totalRP3", function()
	if not ns.TRP3_NAMES_ON then return end
	-- (Its register's new data: answers asked again. Through its own
	-- callback call, made once its addon object is there.)
	local api, addon = rawget(_G, "TRP3_API"), rawget(_G, "TRP3_Addon")
	if type(api) == "table" and type(api.RegisterCallback) == "function" and type(addon) == "table" then
		pcall(api.RegisterCallback, addon, "REGISTER_DATA_UPDATED", ns.TRP3PlayersChanged)
	end
end)

-- A plate name we hold faded (ours drawn in its place, or its part hidden)
-- stays so as Total RP 3 colors it. The game repaints every plate's name each
-- time the mouse comes onto someone or your target changes
-- (CompactUnitFrame_UpdateName), and TRP3's hook on that puts its own color
-- back, full alpha with it (Modules/NamePlates/NamePlatesBlizzard.lua's
-- UpdateFontStringWidgetColor): its name blinked over ours till PlateParts'
-- half-second sweep (a player, 2026-12-12). Ours goes back in the same call,
-- so nothing is drawn between. Its own update of a plate colors the name past
-- every hook on it, so that's hooked too. Per repaint of a name, a lookup or
-- two; nothing each frame, nothing without TRP3.
-- (ns.trp3NameHoldOff: as before, for /cine debug trp3support's before half.)
ns.WhenAddonLoads("totalRP3", function()
	local plates = rawget(_G, "TRP3_BlizzardNamePlates")
	if type(plates) ~= "table" or type(plates.InitializeUnitFrame) ~= "function"
		or type(plates.UpdateNamePlateName) ~= "function" then return end
	local FILE = "Support/TotalRP3.lua"
	local held = ns.platePartsKept.held
	local function HoldName(name)
		local wanted = held[name]
		if wanted and not ns.trp3NameHoldOff then name:SetAlpha(wanted) end
	end
	-- (After TRP3's own hook on the name, put on in InitializeUnitFrame, so
	-- ours runs last. Asked each time a plate gets a unit: hooked once.)
	local hooked = setmetatable({}, { __mode = "k" })
	ns.TimedHook(FILE, plates, "InitializeUnitFrame", function(_, unitFrame)
		local name = unitFrame and unitFrame.name
		if not name or hooked[name] then return end
		hooked[name] = true
		ns.TimedHook(FILE, name, "SetVertexColor", HoldName)
	end)
	ns.TimedHook(FILE, plates, "UpdateNamePlateName", function(_, plate)
		local unitFrame = plate and plate.UnitFrame
		if unitFrame and unitFrame.name then HoldName(unitFrame.name) end
	end)
end)

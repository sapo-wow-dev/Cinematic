-- WoW Forever's welcome window (Profiles/Welcome.lua, the revamp 2026-12-07)
-- on the stand-in, each case a fresh load:
--   new      a new install: "My setup" from the defaults, page 1 on but the
--            Shoulder Cam, Auto Cams with every camera on (the chat camera's
--            two scenes too, off and on again), every Vision off but
--            Teleport and Death, Quality of Life left out; those two
--            switched off and closed: Visions left out,
--            no reload asked; the letterbox fades in fights, up through them
--            only with the Cinematic layout
--   qolnew   Quality of Life off for a new install from its first session
--            (never started, saved left out); a player who installed before
--            keeps it, picked or not, the welcome's start too
--   off      Tint off, Auto-hide UI off with the Letterbox on
--            (outsideCineLetterbox ticked), then Letterbox and Auto Cams off:
--            Atmosphere and Cameras off (their cards' titles dimmed), still loaded after the close
--   layout   Cinematic = Retail Inspired; the Shoulder Cam only moves the
--            camera (2026-12-13): the same layout, your portrait in fights, no
--            Frames follow you. Cinema's UI
--            Auto Fade with it (no buffs in fights, its plates and tooltips),
--            kept through Auto-hide
--            UI off and on, off back to Between fights unless you changed them;
--            retail: the row too, Cinema's frames and Cooldown Manager bars
--   cinema   a player on Cinema: the switches read its setup (Cinematic
--            layout, Damage and Vitals Vision on); a change makes "My setup",
--            Cinema's own saved settings left as they were
--   back     Visions left out: their switches read off; one turned on loads
--            them again and asks to reload
--   partback Atmosphere left out, Tint switched on: back, Letterbox off as it
--            read, a reload asked; Cameras (off, untouched) left as it was
--   questkeep Visions decided at the close only once one was switched here;
--            Quest Vision on keeps the part
--   twelve   Quest, Range and Craft Vision (both clients): a row and an eye each,
--            off after a new player's start; a player's own, the only one on,
--            left as it was and keeping Visions loaded; its switch works
--   shoulderclose the close hides the Shoulder Cam's question; a yes after
--            it writes nothing
--   fight    the switches grey as a fight starts, take no clicks, come back
--   pad      the gamepad UI on: handed to the controller on show (once),
--            again on the page switch, given back on close; Shoulder Cam usable
--            (it works there since 231e1733), no line
--   padvalues every state of Cinematic layout x Shoulder Cam x gamepad UI
--            (2026-12-10): with a mouse as before; in the gamepad UI your
--            portrait up in fights and kept up, no personal resource display
--            in fights on our layout, no Frames follow you; the gamepad bars
--            down in fights and with an enemy targeted with the layout. Each
--            mode's own values kept (a switch flipped in the gamepad UI writes
--            the mouse's; your own gamepad change stays), saved in the profile,
--            and Edit Mode never switched while the gamepad UI's on
--   kit      /cine debug welcomewin and welcomepad through the test kit:
--            every verdict, then your profile and Load boxes put back
--   fadeonly a player on Fade only: Auto-hide UI reads on, left as it is;
--            off then on again = Full
--   default  Forever: the new window is /cine welcome's and a new install's; Classic
--            Era keeps the old one, /cine welcome demo opens the new
--   retail   (run with retail) the new window on retail too
--   python -I Tools/offline/run.py Tools/offline/welcomeforever.lua [retail]
-- retail: every case on the retail stand-in (the window every retail player
-- gets too since 2026-12-08). Exit 1 on any problem.
-- luacheck: push ignore 111 112 113 121 122 212
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

-- (The client every case runs on: forever, or retail when asked. era: the
-- Forever stand-in on Classic Era's game 11507.)
local CLIENT = (... == "retail") and "retail" or "forever"
print("== client " .. CLIENT)
-- (A new install that agreed to the game settings before, as an account's
-- other character: no page 0, started at once. A fresh load with the flag
-- set after: a saved table would be an old install, migrations and all.
-- The agree page is "new"'s.)
local AGREED = {}
local function Agreed() return AGREED end
-- (The game's personal resource display setting, kept as the game keeps it.
-- "1": a player who has it on themselves, as the cases about the Shoulder
-- Cam's layout set it; "0", the game's default, a new player's.)
local SHOW_SELF = "0"
local function Load(client, saved, before)
	local agreed = saved == AGREED
	if agreed then saved = nil end
	if client == "forever" then client = CLIENT end
	if client == "era" then
		client = "forever"
		local was = before
		before = function(...)
			rawset(_G, "GetBuildInfo", function() return "1.15.7", "0", "", 11507 end)
			if was then return was(...) end
		end
	end
	local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(stand, addonNs)
		rawset(_G, "CinematicDB", saved) -- (nil: a fresh install; never the case before's)
		rawset(_G, "CinematicCharDB", nil)
		-- (the gamepad UI off unless a case says: the stand-in's gamepad bar reads shown)
		rawset(_G, "InputUtil", { IsGamepadUIEnabled = function() return false end })
		rawset(_G, "GamepadMode", nil)
		local cvar, self = GetCVar, SHOW_SELF
		rawset(_G, "GetCVar", function(name) if name == "nameplateShowSelf" then return self end return cvar(name) end)
		local set = SetCVar
		rawset(_G, "SetCVar", function(name, v)
			if name == "nameplateShowSelf" then self = tostring(v) return end
			return set(name, v)
		end)
		if before then before(stand, addonNs) end
	end)
	if agreed then ns.db.gameSettingsNoticeSeen = true end
	C_EditMode = C_EditMode or {}
	C_EditMode.GetLayouts = function() return { layouts = {}, activeLayout = 1 } end
	-- (The game's plate numbers, Forever's at Large, as the game has them: Cinematic layout's nameplate
	-- theme is worked out from them (Plates/PlateQuickPage.lua's GameDebuffsHang), the kit's platetheme
	-- step too. The layout case sets its own.)
	rawset(_G, "NamePlateSetupOptions", rawget(_G, "NamePlateSetupOptions") or { healthBarHeight = 16.25,
		healthBarFontHeight = 17.5, castBarHeight = 7.5, castIconHeight = 12.5, castBarFontHeight = 12.5,
		useClassicHealthBar = false, verticalScale = 1.25 })
	rawset(_G, "NamePlateConstants", rawget(_G, "NamePlateConstants") or { SELECTED_BORDER_OFFSETS = { topLeftX = -3,
		topLeftY = 2, bottomRightX = 0, bottomRightY = 2 } })
	C_ChatBubbles = C_ChatBubbles or {}
	C_ChatBubbles.GetAllChatBubbles = function() return {} end
	wow.Methods.SetFrameStrata = function(self, strata) rawset(self, "_strata", strata) end
	wow.Methods.GetFrameStrata = function(self) return rawget(self, "_strata") or "MEDIUM" end
	-- (The demo buttons' eye, 2026-12-08: the game's green group finder eye and
	-- its flipbooks on Forever (the kit step checks the atlases there); its
	-- animations played by the stand-in's clock (GetTime), finished when asked.)
	C_Texture = C_Texture or {}
	local EYES = { ["groupfinder-eye-single"] = true, ["groupfinder-eye-flipbook-mouseover"] = true,
		["groupfinder-eye-flipbook-searching"] = true, ["Options_List_Hover"] = true }
	C_Texture.GetAtlasInfo = function(atlas)
		if EYES[atlas] then return { width = 44, height = 44 } end
	end
	wow.Methods.SetAtlas = function(self, atlas) rawset(self, "_atlas", atlas) end
	wow.Methods.GetAtlas = function(self) return rawget(self, "_atlas") end
	wow.Methods.SetDesaturated = function(self, on) rawset(self, "_desat", on and true or false) end
	wow.Methods.IsDesaturated = function(self) return rawget(self, "_desat") == true end
	local makeGroup = wow.Methods.CreateAnimationGroup
	wow.Methods.CreateAnimationGroup = function(owner, ...)
		local g = makeGroup(owner, ...)
		local state = { seconds = 0 }
		rawset(g, "CreateAnimation", function(group, kind)
			local a = wow.NewObject("Animation", nil, group)
			rawset(a, "_kind", kind)
			for _, m in ipairs({ "SetFlipBookRows", "SetFlipBookColumns", "SetFlipBookFrames",
				"SetFlipBookFrameWidth", "SetFlipBookFrameHeight" }) do rawset(a, m, function() end) end
			rawset(a, "SetDuration", function(_, s) state.seconds = s end)
			return a
		end)
		rawset(g, "SetLooping", function(_, how) state.loop = how == "REPEAT" end)
		rawset(g, "Play", function() state.playing, state.at = true, GetTime() end)
		rawset(g, "Stop", function() state.playing = false end)
		rawset(g, "IsPlaying", function(group)
			if state.playing and not state.loop and GetTime() - state.at >= state.seconds then
				state.playing = false
				local fn = group:GetScript("OnFinished")
				if fn then fn(group) end
			end
			return state.playing == true
		end)
		return g
	end
	-- (Alpha kept: the kit's fadeall step reads the window faded while a demo
	-- plays, the user 2026-12-08. The stand-in's GetAlpha is always 1.)
	wow.Methods.SetAlpha = function(self, a) rawset(self, "_alpha", a) end
	wow.Methods.GetAlpha = function(self) return rawget(self, "_alpha") or 1 end
	wow.Methods.SetVertexColor = function(self, r, g, b) rawset(self, "_vertex", { r, g, b }) end
	wow.Methods.GetVertexColor = function(self)
		local c = rawget(self, "_vertex") or { 1, 1, 1 }
		return c[1], c[2], c[3], 1
	end
	wow.Methods.SetBackdropColor = function(self, r, g, b) rawset(self, "_bg", { r, g, b }) end
	wow.Methods.GetBackdropColor = function(self)
		local c = rawget(self, "_bg") or { 0, 0, 0 }
		return c[1], c[2], c[3], 1
	end
	wow.Methods.SetBackdropBorderColor = function(self, r, g, b) rawset(self, "_edge", { r, g, b }) end
	wow.Methods.GetBackdropBorderColor = function(self)
		local c = rawget(self, "_edge") or { 1, 1, 1 }
		return c[1], c[2], c[3], 1
	end
	-- (The backdrop as the game keeps it: nil till one's set. The rounded
	-- window and cards have none, the square look's under their art.)
	wow.Methods.SetBackdrop = function(self, b) rawset(self, "_backdrop", b or false) end
	wow.Methods.GetBackdrop = function(self) return rawget(self, "_backdrop") or nil end
	wow.Methods.Click = function(self, button)
		local fn = self:GetScript("OnClick")
		if fn then fn(self, button or "LeftButton") end
	end
	InCombatLockdown = function() return false end
	local popups = {}
	ns.ShowPopup = function(which) popups[#popups + 1] = which end
	ns.AskModulesReload = function() popups[#popups + 1] = "reload" return true end
	ns.Print = function() end
	return ns, wow, popups
end
local function Has(list, value)
	for _, each in ipairs(list) do if each == value then return true end end
	return false
end
-- (The stand-in's Hide may not run OnHide: run it once by hand.)
local function Closed(ns)
	local window = ns.WelcomeForever.Window()
	local ran = false
	local was = window:GetScript("OnHide")
	window:SetScript("OnHide", function(...) ran = true return was(...) end)
	window:Hide()
	if not ran then was(window) end
	window:SetScript("OnHide", was)
end
local function Row(ns, key) return ns.WelcomeForever.Rows()[key] end
-- (Retail has no Cinematic layout row since 2026-12-25; players who have it on keep it: written as the row did.)
local function Flip(ns, key)
	local row = Row(ns, key)
	if key == "layout" and not row then
		return ns.WelcomeForever.Set("layout", ns.WelcomeForever.State().layout ~= "cine")
	end
	row.control:Click()
end
-- The Icons tab's rows (class and role icons on nameplates) all off, Always
-- and every column, Cinematic layout or not (the user 2026-12-09, a shot of
-- the tab: "i want all rows off"): its Always settings and any *Show list
-- ticking a plateicon: row.
local ICON_PARTS = { "ClassFriendly", "ClassEnemy", "RoleTank", "RoleHealer", "RoleDamager" }
local function IconsOff(ns, name)
	local db, on = ns.db, {}
	for _, part in ipairs(ICON_PARTS) do
		if db["plateIconAlways" .. part] ~= false then on[#on + 1] = "Always " .. part end
		for key, list in pairs(db) do
			if type(key) == "string" and key:find("Show$") and type(list) == "table" and list["plateicon:" .. part] then
				on[#on + 1] = key .. " " .. part
			end
		end
	end
	Check(name .. ": the Icons tab's rows all off", #on == 0, table.concat(on, ", "))
end

-- new
do
	print("== new")
	local ns, _, newPopups = Load("forever")
	local W = ns.WelcomeForever
	Check("new: the Forever window is there", W ~= nil)
	Check("new: no profile picked yet", not ns.ProfileChosen())
	-- (Page 0 first, 2026-12-08: what Cinematic changes in the game, agreed
	-- to before anything is. Not now: closed, nothing changed; Agree: started.)
	local before = ns.ActiveProfile()
	ns.WelcomeForever.Show()
	Check("new: opens on the agree page", W.Page() == 0, W.Page())
	Check("new: nothing picked or switched before Agree", not ns.ProfileChosen() and ns.ActiveProfile() == before
		and not ns.db.gameSettingsNoticeSeen)
	do
		local page, cards, later = W.Agree()
		local primary, back = W.Buttons()
		Check("new: page 0 shown, pages 1 and 2 not", page:IsShown() and not W.Cards(1)[1]:GetParent():IsShown()
			and not W.Cards(2)[1]:GetParent():IsShown())
		local titles = {}
		for _, card in ipairs(cards) do titles[#titles + 1] = card.title:GetText() end
		Check("new: its three cards", table.concat(titles, ",") == "Game settings,Edit Mode layout,Removing it",
			table.concat(titles, ","))
		local words = {}
		for _, card in ipairs(cards) do words[#words + 1] = card.text:GetText() or "" end
		Check("new: they say nameplates, a layout and Reset EVERYTHING",
			words[1]:find("nameplates", 1, true) and words[2]:find("layout", 1, true)
				and words[3]:find("Reset EVERYTHING", 1, true) and true or false, table.concat(words, " | "))
		-- (Short on the card, the details in its tooltip: the user 2026-12-08,
		-- "too long for some". 100 characters: about four lines.)
		for i, card in ipairs(cards) do
			Check("new: card " .. i .. "'s words short (" .. #words[i] .. " characters)", #words[i] <= 100)
			local title, tip = card.Tip()
			Check("new: card " .. i .. " has its details tooltip", title == card.title:GetText() and #(tip or "") > #words[i]
				and card:GetScript("OnEnter") ~= nil, ("%s; title %s; mouse %s; OnEnter %s"):format(tostring(tip),
				tostring(title == card.title:GetText()), tostring(card:IsMouseEnabled()), tostring(card:GetScript("OnEnter"))))
		end
		Check("new: the tooltips say Edit Mode and the Shoulder Cam's setting",
			(select(2, cards[2].Tip())):find("Edit Mode layout", 1, true) ~= nil
				and (select(2, cards[1].Tip())):find("experimental camera settings", 1, true) ~= nil)
		-- (Retail has no Cinematic layout row and its Shoulder Cam keeps your
		-- layout: the card says nothing here makes one. The welcome audit 2026-12-09.)
		if CLIENT == "retail" then
			Check("new: retail's layout card: yours left as they are, no layout of ours promised",
				words[2]:find("leaves your Edit Mode layouts", 1, true) ~= nil
					and (select(2, cards[2].Tip())):find("Cinematic layout and the Shoulder Cam", 1, true) == nil,
				words[2] .. " | " .. (select(2, cards[2].Tip())))
		else
			Check("new: Forever's layout card: a layout of Cinematic's own",
				words[2]:find("layout of Cinematic's own", 1, true) ~= nil, words[2])
		end
		-- (The stand-in keeps no texture: the game's file id checked in the kit step.)
		Check("new: each card has its icon", cards[1].icon ~= nil and cards[2].icon ~= nil and cards[3].icon ~= nil)
		Check("new: Agree and Not now, no Back", primary.text:GetText() == "Agree" and later:IsShown()
			and not back:IsShown(), tostring(primary.text:GetText()))
		Check("new: the title Cinematic, the line under it", W.Title():GetText() == "Cinematic"
			and (W.Sub():GetText() or ""):find("what Cinematic changes", 1, true) ~= nil, W.Sub():GetText())
		local _, tip = W.TitleTip()
		Check("new: the title's tooltip is Cinematic's", (tip()) == "Cinematic")
		-- (A fight's end on page 0: Refresh reads no switches, nothing written.)
		W.Window():GetScript("OnEvent")(W.Window(), "PLAYER_REGEN_ENABLED")
		Check("new: a Refresh on page 0 changes nothing", not ns.ProfileChosen() and W.Page() == 0)
		later:Click()
		Check("new: Not now closes it", not W.Window():IsShown())
		Check("new: Not now: nothing picked, not agreed", not ns.ProfileChosen() and ns.ActiveProfile() == before
			and not ns.db.gameSettingsNoticeSeen)
		Check("new: Not now: no part left out", ns.ModuleWanted("visions") and ns.ModuleWanted("cameras")
			and ns.ModuleWanted("atmosphere"))
		ns.WelcomeForever.Show()
		Check("new: shown again: the agree page again", W.Page() == 0 and W.Window():IsShown())
		primary:Click()
		Check("new: Agree: on to page 1, the window open", W.Page() == 1 and W.Window():IsShown()
			and not page:IsShown() and later:IsShown() == false)
	end
	local db = ns.db
	Check("new: on My setup", ns.ActiveProfile() == "My setup", ns.ActiveProfile())
	Check("new: a profile picked", ns.ProfileChosen())
	Check("new: Cinematic on", db.enabled == true)
	Check("new: no game settings box asked later", db.gameSettingsNoticeSeen == true)
	IconsOff(ns, "new (default layout)")
	-- (Page 0's Agree covers the Shoulder Cam's experimental setting, 2026-12-08:
	-- its card's tooltip says so, and its switch then asks nothing.)
	Check("new: page 0 says the Shoulder Cam's setting", (select(2, select(2, W.Agree())[1].Tip()) or "")
		:find("Shoulder Cam", 1, true) ~= nil)
	Check("new: Agree agreed to the Shoulder Cam too", db.shoulderCamNoticed == true)
	do
		local popups = newPopups
		local asked = #popups
		Flip(ns, "shoulder")
		Check("new: Shoulder Cam on at once, no box", db.shoulderCam == true and Row(ns, "shoulder").control.on
			and #popups == asked, table.concat(popups, ","))
		Flip(ns, "shoulder")
		Check("new: Shoulder Cam off again", db.shoulderCam == false and not Row(ns, "shoulder").control.on)
	end
	local S = W.State()
	Check("new: page 1 on", S.iface and S.cams and S.atmo and S.tint and not S.letterbox and S.auto,
		("iface %s cams %s atmo %s tint %s letterbox %s auto %s"):format(tostring(S.iface), tostring(S.cams),
			tostring(S.atmo), tostring(S.tint), tostring(S.letterbox), tostring(S.auto)))
	Check("new: Shoulder Cam off", S.shoulder == false and db.shoulderCam == false)
	Check("new: Auto-hide UI on, Cinematic layout off", S.iface and S.layout == "default", S.layout)
	-- (The Letterbox starts off, 2026-12-18: switched on for the rows below.)
	Flip(ns, "letterbox")
	Check("new: Letterbox switched on", Row(ns, "letterbox").control.on == true and db.letterbox == true)
	-- (The letterbox in fights goes with the Cinematic layout, the user
	-- 2026-12-09: off = fades in fights (row not Always), on = up through them.)
	Check("new: layout off: the letterbox fades in fights (row not Always)", db.letterboxAlways ~= true,
		tostring(db.letterboxAlways))
	Flip(ns, "layout")
	Check("new: layout on: the letterbox stays up in fights (row Always)", db.letterboxAlways == true,
		tostring(db.letterboxAlways))
	Flip(ns, "letterbox")
	Flip(ns, "letterbox")
	Check("new: layout on, Letterbox off and on: still Always", db.letterboxAlways == true, tostring(db.letterboxAlways))
	Flip(ns, "layout")
	Check("new: layout off again: fades in fights", db.letterboxAlways == false, tostring(db.letterboxAlways))
	Flip(ns, "letterbox")
	Flip(ns, "layout")
	Check("new: Letterbox off: the layout leaves the row alone", db.letterboxAlways == false,
		tostring(db.letterboxAlways))
	Flip(ns, "layout")
	Flip(ns, "letterbox")
	Check("new: layout off, Letterbox on again: not Always", db.letterboxAlways == false, tostring(db.letterboxAlways))
	-- (No card switches since 2026-12-07: a part's rows decide it.)
	for i, card in ipairs(W.Cards(1)) do Check("new: card " .. i .. " has no switch", card.switch == nil) end
	for i, card in ipairs(W.Cards(1)) do
		Check("new: card " .. i .. ": no note under its title, not dimmed (all on)", card.note == nil and not card.off)
	end
	Check("new: Auto-hide UI's switch reads on", W.Rows().fade.control.on == true)
	Check("new: Cinematic layout reads off, its switch too (Forever)", W.State().layout == "default"
		and (CLIENT == "retail" or W.Rows().layout.control.on == false))
	-- (Every camera on, the user 2026-12-10: every built-in scene's row ticked
	-- on, the chat camera's NPC speech too; chatter nearby with them since
	-- 2026-12-12, the user: "by default we should make all scenes on".)
	local function ScenesOff()
		local off = {}
		for _, scene in ipairs(ns.BUILTIN_SCENES or {}) do
			-- (Not Indoors: off to start with, the user 2026-12-28.)
			if scene.key ~= "Indoors" and ns.DEFAULTS[scene.sceneOff] ~= nil and db[scene.sceneOff] ~= false then
				off[#off + 1] = scene.key
			end
		end
		return table.concat(off, " ")
	end
	Check("new: Auto Cams = every camera", ns.SlotPartMatches("camera", "all"))
	Check("new: every camera's scene on", ScenesOff() == "", ScenesOff())
	Check("new: the chat camera's NPC speech on", ns.DEFAULTS.sceneOffChat == nil or db.sceneOffChat == false,
		tostring(db.sceneOffChat))
	Check("new: chatter nearby on", ns.DEFAULTS.sceneOffChatNearby == nil or db.sceneOffChatNearby == false,
		tostring(db.sceneOffChatNearby))
	Check("new: chatter nearby not in capital cities", ns.DEFAULTS.sceneOffChatNearby == nil
		or (db.cityShow or {})["trig:ChatNearby"] ~= true and ns.LIST_DEFAULTS.cityShow["trig:ChatNearby"] == false)
	Flip(ns, "auto")
	Check("new: Auto Cams off: no camera", ns.SlotPartMatches("camera", "off"))
	Check("new: Auto Cams off: both chat scenes off", ns.DEFAULTS.sceneOffChat == nil
		or (db.sceneOffChat == true and db.sceneOffChatNearby == true),
		tostring(db.sceneOffChat) .. " " .. tostring(db.sceneOffChatNearby))
	Flip(ns, "auto")
	Check("new: Auto Cams on again: every camera", ns.SlotPartMatches("camera", "all") and ScenesOff() == "",
		ScenesOff())
	-- (Every Vision off but Teleport and Death Vision, the user 2026-12-10;
	-- Quest Vision, with no row here, off too.)
	local anyOn = {}
	for _, v in ipairs(W.Visions) do if db[v.setting] then anyOn[#anyOn + 1] = v.key end end
	table.sort(anyOn)
	Check("new: every Vision off but Teleport and Death", table.concat(anyOn, ",") == "death,tele",
		table.concat(anyOn, ","))
	Check("new: Quest Vision off", not db.questVision, tostring(db.questVision))
	Check("new: Teleport and Death Vision's switches read on",
		W.Rows().tele.control.on == true and W.Rows().death.control.on == true)
	Check("new: Quality of Life left out", ns.ModuleWanted("qol") == false)
	Check("new: on page 1", W.Page() == 1)
	-- (Page 1's look, 2026-12-07: no line under a row, its words in its
	-- tooltip; one quiet line over the buttons, the game settings one; the
	-- Shoulder Cam's agreement words only till it's agreed to.)
	for _, key in ipairs({ "fade", "layout", "shoulder", "auto", "tint", "letterbox" }) do
		local row = W.Rows()[key]
		if key == "layout" and CLIENT == "retail" then
			Check("new: no Cinematic layout row on retail", row == nil)
		else
			Check("new: " .. key .. " has no line", (row.line:GetText() or "") == "", row.line:GetText())
			local name, words = row.Tip()
			Check("new: " .. key .. "'s tooltip: its name and words", name ~= nil and (words or "") ~= "", name)
		end
	end
	-- (2026-12-08, "as simple as possible": the tagline under the title, no line over the buttons.)
	Check("new: the tagline under the title", W.Sub():GetText() == "Bring Azeroth to life", W.Sub():GetText())
	do -- (Page 1's title: "Cinematic" alone, bigger, with its tooltip: the user 2026-12-08.)
		local hover, tip = W.TitleTip()
		local name, words = tip()
		local title = W.Title()
		Check("new: page 1's title is Cinematic, with its tooltip",
			title:GetText() == "Cinematic" and hover:IsShown() and name == "Cinematic"
				and (words or ""):find("^Fades your UI between fights") ~= nil, tostring(words))
		-- (The stub's GetFont is a fixed 12: the size each page asks for, kept.)
		local asked, setFont = {}, title.SetFont
		title.SetFont = function(self, file, size, flags) asked[W.Page()] = size return setFont(self, file, size, flags) end
		W.ShowPage(2)
		W.ShowPage(1)
		title.SetFont = setFont
		-- (Page 2 keeps the big Cinematic title since 2026-12-08, the user:
		-- "keep the Cinematic text on each page".)
		Check("new: page 2's title as big as page 1's", asked[1] and asked[1] == asked[2] and asked[1] > 12,
			tostring(asked[1]) .. " vs " .. tostring(asked[2]))
	end
	Check("new: no line over the buttons", W.Foot == nil)
	-- (No "both off" line on any row or card, the user 2026-12-08: players don't care.)
	local bothOff = {}
	for key, row in pairs(W.Rows()) do
		if row.Tip and ((select(2, row.Tip())) or ""):find("Both off", 1, true) then bothOff[#bothOff + 1] = key end
	end
	Check("new: no tooltip has a \"Both off\" line", #bothOff == 0, table.concat(bothOff, ", "))
	-- (Where the names sit: in game, welcomewin step 1; the stand-in keeps no points.)
	-- (Its outlines demo since 2026-12-07: the user asked for one with it off.)
	Check("new: Layout has its play button", CLIENT == "retail" or W.Rows().layout.play ~= nil)
	Check("new: Auto-hide UI has its play button", W.Rows().fade.play ~= nil)
	local shoulderRow = W.Rows().shoulder
	-- (Page 0's Agree agreed to it: not agreed = a player who agreed to the old
	-- box before, never to the Shoulder Cam.)
	ns.db.shoulderCamNoticed = nil
	Check("new: Shoulder Cam's words ask to agree as it goes on (not agreed yet)",
		(select(2, shoulderRow.Tip())):find("agree as you turn it on", 1, true) ~= nil, (select(2, shoulderRow.Tip())))
	ns.db.shoulderCamNoticed = true
	Check("new: the Shoulder Cam's words name no personal resource display (only the camera, 2026-12-13)",
		(select(2, shoulderRow.Tip())):find("personal resource display", 1, true) == nil, (select(2, shoulderRow.Tip())))
	Check("new: agreed: no asking", (select(2, shoulderRow.Tip())):find("agree", 1, true) == nil,
		(select(2, shoulderRow.Tip())))
	ns.db.shoulderCamNoticed = nil
	local rows = W.Rows()
	local missing = {}
	for _, key in ipairs({ "fade", "layout", "shoulder", "auto", "tint", "letterbox", "heal", "damage", "card", "duel",
		"emote", "vitals", "tele", "death" }) do
		if not rows[key] and not (key == "layout" and CLIENT == "retail") then missing[#missing + 1] = key end
	end
	Check("new: every row there", #missing == 0, table.concat(missing, ", "))
	Check("new: the three page 1 cards the same height", (function()
		local cards = W.Cards(1)
		return cards[1]:GetHeight() == cards[2]:GetHeight() and cards[2]:GetHeight() == cards[3]:GetHeight()
	end)())
	-- (Next, then the Visions page)
	local primary, _, off = W.Buttons()
	-- (No Turn off button, the user 2026-12-08: players disable the addon.)
	Check("new: no Turn off button", off == nil and not (function()
		for _, child in ipairs({ W.Window():GetChildren() }) do
			local t = child.text and child.text.GetText and child.text:GetText()
			if t == "Turn off" or t == "Turn on" then return true end
		end
	end)())
	primary:Click()
	Check("new: Next shows the Visions page", W.Page() == 2)
	-- (Its pretend duel since 2026-12-08: the user's pick of three.)
	Check("new: Duel has its play button", rows.duel.play ~= nil)
	Check("new: Card Vision has its play button", rows.card.play ~= nil)
	Check("new: Quest, Range and Craft Vision have rows", rows.quest ~= nil and rows.range ~= nil and rows.craft ~= nil)
	-- (The cards are the settings' Visions hub's sections, in its order, the
	-- user 2026-12-08: "the vision categorys dont match".)
	do
		local want, byLabel = {}, {}
		for _, v in ipairs(W.Visions) do byLabel[v.label] = v end
		local pages = ns.HubPageStates and ns.HubPageStates("Visions") or {}
		for _, page in ipairs(pages) do
			if page.section and byLabel[page.name] then
				local last = want[#want]
				if not last or last.title ~= page.section then
					last = { title = page.section, names = {} }
					want[#want + 1] = last
				end
				last.names[#last.names + 1] = page.name
			end
		end
		Check("new: the menu's Visions sections read", #want == 3, #want)
		-- (RP renamed Moments, the user 2026-12-08: Card Vision's cards aren't role-play.)
		Check("new: the Visions sections are Combat, World, Moments",
			(want[1] or {}).title == "Combat" and (want[2] or {}).title == "World" and (want[3] or {}).title == "Moments",
			((want[1] or {}).title or "?") .. "," .. ((want[2] or {}).title or "?") .. "," .. ((want[3] or {}).title or "?"))
		for i, card in ipairs(W.Cards(2)) do
			local got = {}
			for _, row in ipairs(card.rows) do got[#got + 1] = row.def and row.def.label or "?" end
			local expect = want[i] or { title = "?", names = {} }
			Check("new: Visions card " .. i .. " = the menu's " .. expect.title,
				card.title:GetText() == expect.title and table.concat(got, ",") == table.concat(expect.names, ","),
				tostring(card.title:GetText()) .. ": " .. table.concat(got, ",") .. " (menu: " .. table.concat(expect.names, ",") .. ")")
		end
	end
	-- (Hovered, a row shows the settings list's hover band, the user
	-- 2026-12-08; off as the mouse leaves it and its switch.)
	do
		local row = rows.card
		local enter, leave = row:GetScript("OnEnter"), row.control:GetScript("OnLeave")
		if enter then enter(row) end
		local on = row.lit and row.lit:IsShown()
		if leave then leave(row.control) end
		Check("new: a hovered row is lit, the nav's band", on and row.lit:GetAtlas() == "Options_List_Hover"
			and not row.lit:IsShown(), tostring(on) .. " " .. tostring(row.lit and row.lit:GetAtlas()))
	end
	-- (The eye looks round when the mouse comes onto its row anywhere, not just
	-- the eye, the user 2026-12-08; once per coming on, not again moving on to
	-- the switch or the eye.)
	do
		local played, eyeRow = 0, nil
		for _, row in pairs(rows) do
			if row.play and row.play.LookRound then eyeRow = row break end
		end
		if eyeRow then
			local real = eyeRow.play.LookRound
			eyeRow.play.LookRound = function(self) played = played + 1 return real(self) end
			eyeRow.lit:Hide()
			eyeRow:GetScript("OnEnter")(eyeRow)
			eyeRow.control:GetScript("OnEnter")(eyeRow.control)
			eyeRow.play:GetScript("OnEnter")(eyeRow.play)
			eyeRow.play.LookRound = real
			eyeRow.play:GetScript("OnLeave")(eyeRow.play)
			eyeRow:GetScript("OnLeave")(eyeRow)
		end
		Check("new: coming onto a row makes its eye look round once", eyeRow ~= nil and played == 1,
			tostring(eyeRow and eyeRow.def.key) .. ": " .. played .. " looks")
	end
	Check("new: Visions: no lines, words in tooltips", (rows.heal.line:GetText() or "") == ""
		and (select(2, rows.heal.Tip()) or "") ~= "")
	-- (The user 2026-12-08: the tips didn't say why anyone would want one. Each
	-- is a why sentence, then a what sentence, short enough for a glance.
	-- Page 1's too, "some are too long", the same day: each row's own words,
	-- before the agree, play button and part lines go on.)
	do
		local bad, seen = {}, 0
		for key, row in pairs(rows) do
			local words = row.def and row.def.tip or ""
			local _, stops = words:gsub("%. ", "")
			seen = seen + 1
			if stops ~= 1 or #words > 150 then bad[#bad + 1] = key .. " (" .. #words .. ")" end
		end
		Check("new: every tip on both pages says why, then what, in 150 letters or fewer", #bad == 0 and seen >= 14,
			seen .. " rows; " .. table.concat(bad, ", "))
		-- (No word about the eye since 2026-12-08, the user: "players should
		-- understand that".)
		local eyeWords = {}
		for key, row in pairs(rows) do
			if (select(2, row.Tip()) or ""):find("button shows it", 1, true) then eyeWords[#eyeWords + 1] = key end
		end
		Check("new: no tooltip explains the eye", #eyeWords == 0, table.concat(eyeWords, ", "))
		-- (Damage Vision's says it works off the game's meter, hidden till you
		-- point at it: the user 2026-12-08.)
		local damageTip = select(2, rows.damage.Tip()) or ""
		Check("new: Damage Vision's tooltip: over the game's damage meter, hidden till pointed at",
			damageTip:find("over the game's damage meter", 1, true) ~= nil
				and damageTip:find("until you point at it", 1, true) ~= nil, damageTip)
	end
	do -- (Page 2 keeps the big "Cinematic" title; "Visions: See things
		-- differently" under it, Visions in the trailer's gradient: the user
		-- 2026-12-08.)
		local sub = W.Sub():GetText() or ""
		local plain = sub:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
		Check("new: page 2's title is Cinematic", W.Title():GetText() == "Cinematic", W.Title():GetText())
		Check("new: page 2's line: Visions: See things differently", plain == "Visions: See things differently", plain)
		Check("new: Visions in the gradient: magenta first, cyan last, a color per letter",
			sub:find("^|cffff5ac8V|r") ~= nil and sub:find("|cff46dcffs|r: ", 1, true) ~= nil
				and select(2, sub:gsub("|c", "")) == 7, sub)
	end
	do -- (The Visions tooltip, what a Vision is (the user 2026-12-08), over
		-- page 2's Visions line now that the title is Cinematic.)
		local hover, tip = W.TitleTip()
		local name, words = tip()
		-- (The stub keeps no points: the frame each page asks for, kept.)
		local rel, setAll = nil, hover.SetAllPoints
		hover.SetAllPoints = function(self, to) rel = to return setAll(self, to) end
		W.ShowPage(2)
		hover.SetAllPoints = setAll
		Check("new: page 2's Visions line has its tooltip: Visions, what a Vision is", hover:IsShown() and name == "Visions"
			and rel == W.Sub()
			and (words or ""):find("^Each Vision changes what you see when something happens") ~= nil, words)
	end
	-- (Teleport and Death switched off here: no Vision on at the close.)
	Flip(ns, "tele")
	Flip(ns, "death")
	Closed(ns)
	Check("new: closed with no Vision on: Visions left out", ns.ModuleWanted("visions") == false)
	Check("new: Cameras and Atmosphere kept", ns.ModuleWanted("cameras") and ns.ModuleWanted("atmosphere"))
end

-- off
do
	print("== off")
	local ns, _, popups = Load("forever", Agreed())
	ns.WelcomeForever.Show()
	local db = ns.db
	Flip(ns, "letterbox") -- (off to start since 2026-12-18: on for this run)
	db.weatherPage = true -- (the same, since 2026-12-26)
	Flip(ns, "tint")
	Check("off: Tint off", db.tintPage == false)
	Flip(ns, "fade")
	Check("off: Auto-hide UI off", db.fadeUI == false and Row(ns, "fade").control.on == false)
	Check("off: the letterbox ticked outside CineMode", db.outsideCineLetterbox == true)
	Check("off: the tint (off) not ticked", db.outsideCineTint ~= true)
	Check("off: Cinematic layout still usable (its own switch)", not Row(ns, "layout")
		or Row(ns, "layout").control.usable == true)
	-- (Both rows off = the part off, 2026-12-07: no card switch; only with no other page of it on, 2026-12-26.)
	Flip(ns, "letterbox")
	Check("off: Letterbox off too: Atmosphere stays on, Weather and Audio are (B202)", db.visualEffects == true
		and db.weatherPage == true and db.tintPage == false and db.letterboxPage == false
		and not ns.WelcomeForever.State().atmo)
	Check("off: its card's title dimmed", ns.WelcomeForever.Cards(1)[3].off == true)
	Flip(ns, "auto")
	Check("off: Auto Cams off, Shoulder Cam already off: Cameras stays on, Quick Cams and Controls are", db.cameraModes == true
		and db.quickCams == true and ns.SlotPartMatches("camera", "off"))
	Check("off: its card's title dimmed", ns.WelcomeForever.Cards(1)[2].off == true)
	Check("off: Interface never dimmed", not ns.WelcomeForever.Cards(1)[1].off)
	Check("off: profile saved", type(db.profiles["My setup"]) == "table" and db.profiles["My setup"].tintPage == false)
	Closed(ns)
	Check("off: Cameras still loaded (never left out here, B202)", ns.ModuleWanted("cameras") == true)
	Check("off: Atmosphere still loaded", ns.ModuleWanted("atmosphere") == true)
	Check("off: no reload asked", not Has(popups, "reload"), table.concat(popups, ","))
end

local function PortraitUp(db)
	return not (type(db.combatShow) == "table" and db.combatShow.player == false)
		and not (type(db.enemyShow) == "table" and db.enemyShow.player == false)
		and db.prHealthPlayer == 1 and db.prPowerPlayer == 1
end
-- (Cinema's: your portrait in fights, not with an enemy targeted.)
local function CinemaPortrait(db)
	return type(db.combatShow) == "table" and db.combatShow.player == true
		and type(db.enemyShow) == "table" and db.enemyShow.player == false
end
-- (The layout with the Shoulder Cam: as without it, 2026-12-13.)
local function OnlyTheCamera(db)
	return CinemaPortrait(db) and db.prHealthPlayer == 1 and db.prPowerPlayer == 1
		and db.prdOn ~= true and db.shoulderCamFrames == true -- (as it starts: the window never touches it)
end
-- The Cinematic layout's frames, Cinema's UI Auto Fade choice (the user 2026-12-09:
-- "make cinematic layout have a lot of these cinema profile settings, like buffs"):
-- part cinelayout (Almost always without Ultra responsive nameplates), with
-- the Shoulder Cam or not: Smart Style as a new install has it,
-- every row unticked but Default (the user 2026-12-09: "cinematic layout should
-- have the same smart style defaults as a brand new install").
local function CinemaFrames(ns, name, part)
	local db = ns.db
	IconsOff(ns, name)
	Check(name .. " = Cinema's UI Auto Fade, the switch's (" .. part .. ")", ns.SlotPartMatches("frames", part))
	local on = {}
	for id in (db.markOrder or ""):gmatch("[^,]+") do
		if ns.TargetMarkSetting("Show", id) then on[#on + 1] = id end
	end
	Check(name .. ": Smart Style as a new install: its rows, every one unticked but Default",
		db.markOrder == ns.DEFAULTS.markOrder and #on == 0 and ns.TargetMarkSetting("Show", "others") and true or false,
		table.concat(on, ","))
	Check(name .. ": no buffs in fights or with an enemy targeted",
		ns.IsCombatShowOn("buffs") == false and ns.IsEnemyShowOn("buffs") == false)
	Check(name .. ": party and raid buffs hidden in CineMode", ns.IsCineShowOn("raidbuffs") == false)
	Check(name .. ": target and focus in fights, no minimap", ns.IsCombatShowOn("target") and ns.IsCombatShowOn("focus")
		and ns.IsCombatShowOn("minimap") == false)
	Check(name .. ": Cinema's tooltips", db.handleTooltips == true and db.tooltipAlways == true)
	Check(name .. ": Cinema's nameplates (enemies in fights, the target arrow)",
		db.plateCombatEnemies == true and db.plateCinematicEnemies == false)
end
local function CinemaFramesOff(ns, name)
	local db = ns.db
	Check(name .. " = Between fights again", ns.SlotPartMatches("frames", "standard"))
	IconsOff(ns, name)
	Check(name .. ": your buffs back in fights and with an enemy targeted",
		ns.IsCombatShowOn("buffs") == true and ns.IsEnemyShowOn("buffs") == true)
	Check(name .. ": the Tooltips page as it starts", db.handleTooltips == ns.DEFAULTS.handleTooltips)
end
local function Shown(db)
	local c = type(db.combatShow) == "table" and db.combatShow or {}
	local e = type(db.enemyShow) == "table" and db.enemyShow or {}
	return ("fights %s, enemy %s, kept up %s/%s; prdOn %s, prd in fights %s"):format(tostring(c.player),
		tostring(e.player), tostring(db.prHealthPlayer), tostring(db.prPowerPlayer), tostring(db.prdOn), tostring(c.prd))
end
-- (The Shoulder Cam without the Cinematic layout: your own layout, no personal
-- resource display, your portrait as the defaults have it.)
local function NoDisplay(ns, name)
	local db = ns.db
	Check(name .. ": your own layout", (db.editModeLayout or "") == "", db.editModeLayout)
	-- (Its fight row is on by default: nothing to show with the display off.)
	Check(name .. ": the personal resource display not turned on", db.prdOn ~= true, Shown(db))
	Check(name .. ": your portrait", PortraitUp(db), Shown(db))
	-- (Your own personal resource display, on in the game's options, still
	-- shows with your portrait: both, the player's choice, as without the
	-- Shoulder Cam. The user 2026-12-10: "a player could just have both
	-- player frame and prd showing if they want".)
	local c = type(db.combatShow) == "table" and db.combatShow or {}
	local e = type(db.enemyShow) == "table" and db.enemyShow or {}
	Check(name .. ": your own display's rows left up (both, if it's on)", c.prd ~= false and e.prd ~= false, Shown(db))
	-- (Frames follow you on to start with, and only the Follow HUD tab's to change: the user 2026-12-13.)
	Check(name .. ": Frames follow you as it starts, on", db.shoulderCamFrames == true, tostring(db.shoulderCamFrames))
end

-- layout (retail: no Cinematic layout row since 2026-12-25, the user: "doesnt really do anything" there. It
-- showed from 2026-12-09, so the state of a player who has it on is still checked, flipped without the row.)
SHOW_SELF = "1" -- (the player's own display: without it, welcomeprdmatrix.lua)
if CLIENT == "retail" then
	print("== layout (retail)")
	local ns = Load("forever", Agreed())
	ns.WelcomeForever.Show()
	local db = ns.db
	Check("layout: no Cinematic layout row on retail, reads off", Row(ns, "layout") == nil
		and ns.WelcomeForever.State().layout == "default")
	Check("layout: ... the Interface card's Auto-hide UI alone", #ns.WelcomeForever.Cards(1)[1].rows == 1
		and Row(ns, "fade") ~= nil)
	Flip(ns, "layout")
	Check("layout: on = your own Edit Mode layout still", (db.editModeLayout or "") == "", db.editModeLayout)
	CinemaFrames(ns, "layout: on", "cinelayout")
	Check("layout: on = the Cooldown Manager in fights (Cinema's bars)", ns.SlotPartMatches("bars", "pure"))
	Check("layout: ... reads on again", ns.WelcomeForever.State().layout == "cine")
	Flip(ns, "fade")
	Flip(ns, "fade")
	CinemaFrames(ns, "layout: Auto-hide UI off then on", "cinelayout")
	Flip(ns, "layout")
	CinemaFramesOff(ns, "layout: off")
	Check("layout: off = Retail group again", ns.SlotPartMatches("bars", "standard"))
	Flip(ns, "shoulder")
	StaticPopupDialogs.CINEMATIC_WELCOME_SHOULDER.OnAccept()
	Check("layout: Shoulder Cam on: your own layout", db.shoulderCam == true and (db.editModeLayout or "") == "",
		db.editModeLayout)
	-- (No Cinematic layout, no display, 2026-12-09.)
	NoDisplay(ns, "layout: Shoulder Cam alone")
	-- (Cinematic with the Shoulder Cam: what Cinematic gives alone.)
	Flip(ns, "layout")
	Check("layout: + Cinematic = your portrait in fights, the display left alone, no Frames follow you",
		OnlyTheCamera(db), Shown(db))
	Check("layout: ... your own layout", (db.editModeLayout or "") == "", db.editModeLayout)
	Flip(ns, "layout")
	NoDisplay(ns, "layout: Cinematic off again")
	Flip(ns, "shoulder")
	Check("layout: Shoulder Cam off: your own, no display", db.shoulderCam == false and db.prdOn ~= true)
	Check("layout: ... your portrait back", PortraitUp(db), Shown(db))
	Closed(ns)
else
	print("== layout")
	-- (The layout lists only the bars and what hangs on them, the user 2026-12-13: never the cast bar (1),
	-- Cooldown Manager rows (20), PRD (21) or swing timers (29). The timers' width alone, no place: the user the
	-- same day, "Yes, width only".)
	do
		local kit = Load("forever", Agreed())
		local allowed = { [0] = true, [3] = true, [4] = true, [9] = true, [13] = true, [14] = true, [15] = true,
			[25] = true, [26] = true }
		local seen, other, widths = 0, {}, 0
		for _, row in ipairs(kit.EDIT_MODE_LAYOUTS[kit.LAYOUT_NAME].design) do
			seen = seen + 1
			-- (The party frames' row: the stand-in's number for it isn't the game's 3.)
			local width = row[1] == 29 and row[8]
			if width and width[3] and next(width, next(width)) == nil and not (row[3] or row[4] or row[5] or row[6] or row[7]) then
				widths = widths + 1
			elseif not allowed[row[1]] and not row.presetOnly then other[#other + 1] = tostring(row[1]) end
		end
		Check("layout: only the bars, XP, bags, menu and party frames listed, and the swing timers' width",
			seen == 22 and widths == 3 and #other == 0, seen .. " rows, " .. widths .. " widths; also " .. table.concat(other, ", "))
	end
	local ns, _, popups = Load("forever", Agreed())
	ns.WelcomeForever.Show()
	local db = ns.db
	Check("layout: there on Forever", Row(ns, "layout") ~= nil)
	Flip(ns, "layout")
	Check("layout: on = Retail Inspired", db.editModeLayout == "Retail Inspired", db.editModeLayout)
	Check("layout: ... your portrait in fights (Cinema's: not with an enemy targeted)", CinemaPortrait(db), Shown(db))
	CinemaFrames(ns, "layout: on", "cinelayout")
	-- (Auto-hide UI off then on resets the Tooltips page: Cinema's written again.)
	Flip(ns, "fade")
	Flip(ns, "fade")
	CinemaFrames(ns, "layout: Auto-hide UI off then on", "cinelayout")
	Flip(ns, "layout")
	CinemaFramesOff(ns, "layout: off")
	-- (Off after your own change to them: yours stay.)
	Flip(ns, "layout")
	db.combatShow.buffs = true
	Flip(ns, "layout")
	Check("layout: off after your own change = your frames left as they are",
		db.combatShow.buffs == true and not ns.SlotPartMatches("frames", "standard")
		and db.handleTooltips == true, tostring(db.combatShow.buffs))
	ns.ApplyPart("frames", "standard")
	Flip(ns, "layout")
	-- (Its hover groups go with it, 2026-12-08: Retail group on, Classic off.)
	local function MenuGroup()
		for _, group in ipairs(type(db.hoverGroups) == "table" and db.hoverGroups or {}) do
			local m = group.members or {}
			if #m == 2 and m[1] == "micro" and m[2] == "bags" then return true end
		end
		return false
	end
	Check("layout: on = Retail group (menus a hover group of their own)", MenuGroup() and ns.SlotPartMatches("bars", "split"))
	Check("layout: on = no micro menu, bags or XP bars in fights", db.combatShow.micro == false and db.combatShow.bags == false
		and db.combatShow.xp == false and db.combatShow.rep == false)
	Check("layout: on = action bars 1-3 still up in fights",
		db.combatShow.mainbar ~= false and db.combatShow.bottomleft ~= false and db.combatShow.bottomright ~= false)
	Flip(ns, "layout")
	Check("layout: off = Classic group again", not MenuGroup() and ns.SlotPartMatches("bars", "grouped"))
	-- (Off once left an empty list, no hover groups at all: the player's
	-- report 2026-12-08, "this isnt working at all".)
	Check("layout: off = the default hover groups, not none", db.hoverGroups == nil
		and #ns.GetHoverGroups() == #ns.HOVER_GROUPS_DEFAULT and #ns.GetHoverGroups() > 0,
		tostring(db.hoverGroups and #db.hoverGroups) .. " " .. #ns.GetHoverGroups())
	Check("layout: off = micro menu, bags and XP bars back up in fights",
		db.combatShow.micro ~= false and db.combatShow.bags ~= false and db.combatShow.xp ~= false)
	-- (The nameplates' look isn't the window's, the user 2026-12-13: on and off leave the game's theme and
	-- the Nameplates page as they were, and a Cinematic theme of your own too. An old version's, marked:
	-- welcomestylepagesmatrix.lua. The game's plate numbers: Forever's at Large.)
	do
		rawset(_G, "NamePlateSetupOptions", { healthBarHeight = 16.25, healthBarFontHeight = 17.5, castBarHeight = 7.5,
			castIconHeight = 12.5, castBarFontHeight = 12.5, useClassicHealthBar = false, verticalScale = 1.25 })
		rawset(_G, "NamePlateConstants", { SELECTED_BORDER_OFFSETS = { topLeftX = -3, topLeftY = 2, bottomRightX = 0,
			bottomRightY = 2 } })
		local function Plates()
			local key, edited = ns.PlateQuickThemeNow()
			return ("page %s, %s%s"):format(tostring(db.handlePlateStyle), key, edited and ", edited" or "")
		end
		local at = Plates()
		Check("layout: the nameplates at the game's look to start", at == "page false, game", at)
		Flip(ns, "layout")
		Check("layout: on = the nameplates' look left alone", Plates() == "page false, game", Plates())
		Flip(ns, "layout")
		Check("layout: off = still left alone", Plates() == "page false, game", Plates())
		db.handlePlateStyle = true
		ns.PlateQuickPickTheme("cinematic")
		Flip(ns, "layout")
		Check("layout: on, your own Cinematic theme kept", Plates() == "page true, cinematic", Plates())
		Flip(ns, "layout")
		Check("layout: off, your own Cinematic theme kept", Plates() == "page true, cinematic", Plates())
		ns.PlateQuickPickTheme("game")
		db.handlePlateStyle = false
		rawset(_G, "NamePlateSetupOptions", nil)
		rawset(_G, "NamePlateConstants", nil)
	end
	-- (Nor your cast bar's, the user 2026-12-13, "Yes, stop it too": its theme and the Unit Frames page
	-- as they were, yours too.)
	do
		local function Cast()
			local key, edited = ns.CastQuickThemeNow()
			return ("page %s, %s%s, name %s"):format(tostring(db.ufStyle), key, edited and ", edited" or "",
				tostring(db.playerCastName))
		end
		local GAME = "page false, game, name game"
		Check("layout: your cast bar at the game's look to start", Cast() == GAME, Cast())
		Flip(ns, "layout")
		Check("layout: on = your cast bar's look left alone", Cast() == GAME, Cast())
		Flip(ns, "layout")
		Check("layout: off = still left alone, no mark", Cast() == GAME and db.welcomeStyleOn == nil, Cast())
		db.ufStyle = true
		ns.CastQuickPickTheme("cinematic")
		Flip(ns, "layout")
		Flip(ns, "layout")
		Check("layout: on and off, your own Cinematic cast bar kept", Cast() == "page true, cinematic, name inbar", Cast())
		ns.CastQuickPickTheme("game")
		db.ufStyle = false
	end
	ns.ApplyPart("bars", "always")
	Flip(ns, "layout")
	Check("layout: on keeps Always show", ns.SlotPartMatches("bars", "always") and not MenuGroup())
	ns.ApplyPart("bars", "grouped")
	Flip(ns, "layout")
	Flip(ns, "layout")
	Check("layout: on again = Retail group", MenuGroup() and db.editModeLayout == "Retail Inspired")
	Check("layout: on = the default groups with the bars' split three ways (+2)",
		#ns.GetHoverGroups() == #ns.HOVER_GROUPS_DEFAULT + 2, #ns.GetHoverGroups())
	-- (Groups of the player's own, more than Retail group has: written whole,
	-- none of theirs left over.)
	Flip(ns, "layout")
	db.hoverGroups = {}
	for i = 1, #ns.HOVER_GROUPS_DEFAULT + 5 do db.hoverGroups[i] = { name = "mine " .. i, members = { "mainbar" } } end
	Flip(ns, "layout")
	local mine = 0
	for _, g in ipairs(ns.GetHoverGroups()) do if (g.name or ""):find("^mine") then mine = mine + 1 end end
	Check("layout: on over groups of your own = just Retail group's", mine == 0 and MenuGroup()
		and #ns.GetHoverGroups() == #ns.HOVER_GROUPS_DEFAULT + 2, mine .. " " .. #ns.GetHoverGroups())
	local first = db.hoverGroups[1].name
	db.hoverGroups[1].name = "renamed"
	Flip(ns, "layout")
	Flip(ns, "layout")
	Check("layout: the kept Retail group not changed by an edit to yours (a copy)", db.hoverGroups[1].name == first,
		tostring(db.hoverGroups[1].name))
	-- (Not agreed yet: its question the moment the switch goes on, not at the
	-- close (the user 2026-12-08: "turned on shoulder cam and it's not doing
	-- anything"). Cancel: off; Agree: on at once, the switch with it.)
	Flip(ns, "shoulder")
	Check("layout: Shoulder Cam asks at once", Has(popups, "CINEMATIC_WELCOME_SHOULDER"), table.concat(popups, ","))
	Check("layout: ... nothing written, its switch off till the yes",
		db.shoulderCam == false and not Row(ns, "shoulder").control.on)
	StaticPopupDialogs.CINEMATIC_WELCOME_SHOULDER.OnCancel()
	Check("layout: cancelled: stays off, not agreed", db.shoulderCam == false and not db.shoulderCamNoticed)
	Flip(ns, "shoulder")
	StaticPopupDialogs.CINEMATIC_WELCOME_SHOULDER.OnAccept()
	Check("layout: agreed: on at once, window still open", db.shoulderCam == true and db.shoulderCamNoticed == true
		and Row(ns, "shoulder").control.on and ns.WelcomeForever.Window():IsShown())
	local asked = #popups
	Closed(ns)
	Check("layout: nothing asked at the close", #popups == asked, table.concat(popups, ","))
	Check("layout: Cinematic + Shoulder Cam = the Cinematic layout still", db.editModeLayout == "Retail Inspired",
		db.editModeLayout)
	Check("layout: ... your portrait in fights, the display left alone, no Frames follow you", OnlyTheCamera(db), Shown(db))
	-- (Text on You isn't the window's to turn on, the user 2026-12-13; an old
	-- version's, still on and marked: welcomeselftextmatrix.lua.)
	Check("layout: ... Text on You left off", db.selfTextStyle == false and db.welcomeSelfTextOn == nil,
		tostring(db.selfTextStyle))
	CinemaFrames(ns, "layout: + Shoulder Cam", "cinelayout")
	ns.WelcomeForever.Show()
	Flip(ns, "layout")
	Check("layout: off + Shoulder Cam: Text on You still off", db.selfTextStyle == false and db.welcomeSelfTextOn == nil,
		tostring(db.selfTextStyle))
	Check("layout: off + Shoulder Cam = your own", (db.editModeLayout or "") == "", db.editModeLayout)
	Check("layout: ... your buffs back in fights", ns.IsCombatShowOn("buffs") == true and db.handleTooltips
		== ns.DEFAULTS.handleTooltips)
	-- (No Cinematic layout, no display: your portrait, Shoulder Cam or not.
	-- The user's shot 2026-12-09: "with no cinematic layout we should not turn on PRD".)
	NoDisplay(ns, "layout: off + Shoulder Cam")
	Flip(ns, "layout")
	Check("layout: on again + Shoulder Cam: the same", db.editModeLayout == "Retail Inspired"
		and OnlyTheCamera(db), Shown(db))
	Check("layout: ... Text on You still off", db.selfTextStyle == false, tostring(db.selfTextStyle))
	CinemaFrames(ns, "layout: on again + Shoulder Cam", "cinelayout")
	Flip(ns, "layout")
	NoDisplay(ns, "layout: off again + Shoulder Cam")
	Flip(ns, "shoulder")
	Check("layout: Shoulder Cam off: your own, no display", db.shoulderCam == false and db.prdOn ~= true)
	Check("layout: ... your portrait back", PortraitUp(db), Shown(db))
	-- (Text on You turned on by you, not the window: the pair going off leaves it on.)
	db.selfTextStyle = true
	Flip(ns, "layout")
	Flip(ns, "shoulder")
	Check("layout: Text on You yours: the pair on marks nothing", db.welcomeSelfTextOn == nil, tostring(db.welcomeSelfTextOn))
	Flip(ns, "layout")
	Check("layout: ... the pair off: yours stays on", db.selfTextStyle == true, tostring(db.selfTextStyle))
	db.selfTextStyle = false
	Flip(ns, "shoulder") -- (both off again, as before this block)
	-- (The Shoulder Cam switched on with the layout off: still no display.)
	Flip(ns, "shoulder")
	NoDisplay(ns, "layout: off, Shoulder Cam on again")
	Flip(ns, "shoulder")
	Flip(ns, "layout")
	Check("layout: Cinematic alone again: your portrait (Cinema's)", db.editModeLayout == "Retail Inspired"
		and CinemaPortrait(db), Shown(db))
	CinemaFrames(ns, "layout: Cinematic alone again", "cinelayout")
	Closed(ns)
	-- Cinema's own Almost always, picked before: the switch on keeps it, its
	-- Smart Style rows still ticked.
	local picked = Load("forever", Agreed())
	-- (After the window's open: a new install's start is written then.)
	picked.WelcomeForever.Show()
	picked.ApplyPart("frames", "pure")
	Check("layout: Cinema's Almost always picked", picked.SlotPartMatches("frames", "pure"))
	-- (Forever: the switch reads Edit Mode's layout, off here.)
	Flip(picked, "layout")
	Check("layout: Cinema's picked before, switched on", picked.WelcomeForever.State().layout == "cine")
	Check("layout: ... on keeps Cinema's, its Smart Style rows ticked", picked.SlotPartMatches("frames", "pure")
		and picked.db.targetArrowShow == true and picked.db.npcMarkShow == true)
	Closed(picked)
end

-- fadeonly: Auto-hide UI is Full or nothing (2026-12-07). A player on Fade
-- only reads on and is left so; off then on again gives Full.
do
	print("== fadeonly")
	local ns = Load("forever", { profileChosen = true, gameSettingsNoticeSeen = true })
	-- (The stand-in starts on Blank Slate, its UI not fading: fading on first.)
	ns.db.fadeUI, ns.db.handleFrames = true, true
	ns.ApplyModulesLive({ "advanced-pages-off" })
	local keys = {}
	local module = ns.GetModule("advanced-pages-off")
	if module and module.apply then
		module.apply(function(key, value) if type(value) ~= "table" then keys[#keys + 1] = key end end, ns.CLIENT)
	elseif module and module.settings then
		for key in pairs(module.settings) do keys[#keys + 1] = key end
	end
	local key = keys[1]
	Check("fadeonly: a Fade only key to watch", key ~= nil and ns.db[key] == false, key)
	ns.WelcomeForever.Show()
	Check("fadeonly: Auto-hide UI reads on", Row(ns, "fade").control.on == true)
	Check("fadeonly: shown, Fade only left as it was", key and ns.db[key] == false)
	Flip(ns, "fade")
	Check("fadeonly: off", ns.db.fadeUI == false)
	Flip(ns, "fade")
	Check("fadeonly: on again = Full", ns.db.fadeUI == true and key and ns.db[key] == ns.DEFAULTS[key],
		key and tostring(ns.db[key]))
	Closed(ns)
end

-- cinema
do
	print("== cinema")
	local ns = Load("forever")
	ns.db.profileChosen = true
	ns.db.gameSettingsNoticeSeen = true
	ns.SetProfile("Cinema")
	local cinemaBefore = ns.db.profiles.Cinema
	ns.WelcomeForever.Show()
	local S = ns.WelcomeForever.State()
	Check("cinema: still on Cinema", ns.ActiveProfile() == "Cinema")
	-- (Retail: no layout of ours, Cinema's frames read it on, 2026-12-09.)
	local cineLayout = "cine"
	Check("cinema: Layout reads " .. cineLayout, S.layout == cineLayout, S.layout)
	Check("cinema: Damage and Vitals read on", S.vis.damage and S.vis.vitals)
	Check("cinema: Auto Cams read on", S.auto)
	Flip(ns, "heal")
	Check("cinema: a change makes a profile of your own", ns.ActiveProfile() ~= "Cinema", ns.ActiveProfile())
	Check("cinema: ... with Cinema's setup", ns.db.damageVision == true
		and (CLIENT == "retail" or ns.db.editModeLayout == "Retail Inspired"), ns.db.editModeLayout)
	Check("cinema: Cinema's saved changes as they were", ns.db.profiles.Cinema == cinemaBefore
		or ns.db.profiles.Cinema.handleHealVision == (cinemaBefore or {}).handleHealVision)
	Closed(ns)
	Check("cinema: Visions kept (some on)", ns.ModuleWanted("visions") == true)
end

-- back
do
	print("== back")
	local ns, _, popups = Load("forever", { loadVisions = false, profileChosen = true, gameSettingsNoticeSeen = true })
	Check("back: Visions left out", not ns.ModuleLoaded("visions"))
	ns.WelcomeForever.Show()
	local S = ns.WelcomeForever.State()
	local on
	for key, value in pairs(S.vis) do if value then on = key end end
	Check("back: every Vision reads off", on == nil, on)
	-- (Heal Vision's demo is ShowMe's own party: it plays with Visions out too.)
	Check("back: no Damage Vision play button with Visions out", Row(ns, "damage").play == nil)
	Check("back: Duel Vision's pretend duel plays with Visions out (ShowMe's own)", Row(ns, "duel").play ~= nil)
	Flip(ns, "heal")
	Closed(ns)
	Check("back: Visions wanted again", ns.ModuleWanted("visions") == true)
	Check("back: asked to reload", Has(popups, "reload"), table.concat(popups, ","))
end

-- partback: a part left out, one of its rows switched on: the part comes
-- back, its other row stays off as it read, and closing asks to reload. A
-- part with both rows off that nothing here touched is left as it was.
do
	print("== partback")
	local ns, _, popups = Load("forever", { loadAtmosphere = false, profileChosen = true, gameSettingsNoticeSeen = true })
	Check("partback: Atmosphere left out", not ns.ModuleWanted("atmosphere"))
	ns.db.cameraModes = false
	ns.WelcomeForever.Show()
	local S = ns.WelcomeForever.State()
	Check("partback: Tint and Letterbox read off", not S.tint and not S.letterbox)
	Check("partback: Atmosphere's card title dimmed", ns.WelcomeForever.Cards(1)[3].off == true)
	Check("partback: Cameras (its master off) reads off too", not S.shoulder and not S.auto and not S.cams)
	Flip(ns, "tint")
	Check("partback: Tint on: Atmosphere on", ns.db.visualEffects == true and ns.db.tintPage == true and S.atmo)
	Check("partback: Letterbox stays off as it read", ns.db.letterboxPage == false and not S.letterbox)
	Check("partback: the card's title lit again", not ns.WelcomeForever.Cards(1)[3].off)
	ns.db.letterboxAlways = true
	Flip(ns, "letterbox")
	Check("partback: Letterbox on, layout off: fades in fights (row not Always)", ns.db.letterboxPage == true
		and ns.db.letterboxAlways == false, tostring(ns.db.letterboxAlways))
	Closed(ns)
	Check("partback: Atmosphere wanted again", ns.ModuleWanted("atmosphere") == true)
	Check("partback: asked to reload", Has(popups, "reload"), table.concat(popups, ","))
	Check("partback: Cameras untouched: still wanted", ns.ModuleWanted("cameras") == true)
	Check("partback: ... its master as it was", ns.db.cameraModes == false)
end

-- partkeep: B202 (a player, 2026-12-26): a row tried on and off again left the
-- whole part out at the next login and its other pages off. Each page with no row here
-- keeps its part's master on; with none on, or the master off before, it goes off;
-- the part stays loaded every time, and one left out stays left out.
for _, client in ipairs({ "forever", "retail" }) do
	print("== partkeep " .. client)
	local SPEC = {
		{ part = "atmosphere", master = "visualEffects", rows = { "tint", "letterbox" },
			pages = { "weatherPage", "screenEffectsPage", "graphicsPlus", "musicInCinematic" } },
		{ part = "cameras", master = "cameraModes", rows = { "auto" },
			pages = { "quickCams", "cameraControls", "skyrideCam" } },
	}
	for _, spec in ipairs(SPEC) do
		local ns, _, popups = Load(client, { profileChosen = true, gameSettingsNoticeSeen = true })
		local W, db = ns.WelcomeForever, ns.db
		local function Try(only, master, name, want)
			for _, page in ipairs(spec.pages) do db[page] = page == only end
			db.shoulderCam = false
			db[spec.master] = true
			W.Show()
			for _, key in ipairs(spec.rows) do if Row(ns, key).control.on then Flip(ns, key) end end
			Closed(ns)
			for _, page in ipairs(spec.pages) do db[page] = page == only end
			db[spec.master] = master
			for _, key in ipairs(spec.rows) do
				W.Show()
				Flip(ns, key)
				Check(("partkeep: %s, %s on: the master on"):format(name, key), db[spec.master] == true)
				Flip(ns, key)
				Closed(ns)
				Check(("partkeep: %s, %s on and off: the master %s"):format(name, key, want and "on" or "off"),
					db[spec.master] == want, tostring(db[spec.master]))
				Check(("partkeep: %s, %s: %s still loaded"):format(name, key, spec.part), ns.ModuleWanted(spec.part) == true)
				if only then Check(("partkeep: %s, %s: its page as it was"):format(name, key), db[only] == true) end
			end
		end
		for _, page in ipairs(spec.pages) do
			-- (Skyriding Cam: retail's only, saved on in Forever too, where it does nothing.)
			Try(page, true, page .. " on", page ~= "skyrideCam" or client == "retail")
			Try(page, false, page .. " on, master off before", false)
		end
		Try(nil, true, "no other page", false)
		Check("partkeep: no reload asked", not Has(popups, "reload"), table.concat(popups, ","))
		ns.SetModuleWanted(spec.part, false) -- (the Unload button)
		W.Show()
		Flip(ns, spec.rows[1])
		Flip(ns, spec.rows[1])
		Closed(ns)
		Check("partkeep: " .. spec.part .. " unloaded by its button: stays so", ns.ModuleWanted(spec.part) == false)
	end
end

-- qolnew: Quality of Life off by default for new installs only (the user
-- 2026-12-09, "i want QoL off by default from now on", then "new installs
-- only"). A new install never starts it, even its first session, and saves
-- it left out; a player with saved settings keeps it, and the welcome's start
-- for one who never picked (QoL ran for them all along) leaves it alone.
do
	print("== qolnew")
	-- (Its saved key, Modules.lua's PARTS: loadQoL, capital L.)
	local KEY = "loadQoL"
	local ns = Load("forever")
	Check("qolnew: a new install: Quality of Life not started this session", not ns.ModuleLoaded("qol"))
	Check("qolnew: ... and saved left out", ns.db[KEY] == false and not ns.ModuleWanted("qol"), tostring(ns.db[KEY]))
	local old = Load("forever", { profileChosen = true, gameSettingsNoticeSeen = true })
	Check("qolnew: a player with saved settings: Quality of Life wanted and started", old.ModuleWanted("qol")
		and old.ModuleLoaded("qol") and old.db[KEY] == nil, tostring(old.db[KEY]))
	local unpicked = Load("forever", { profileChosen = false, gameSettingsNoticeSeen = true })
	unpicked.WelcomeForever.Show()
	Check("qolnew: never picked, started by the welcome: on My setup", unpicked.ActiveProfile() == "My setup",
		unpicked.ActiveProfile())
	Closed(unpicked)
	Check("qolnew: ... Quality of Life kept", unpicked.ModuleWanted("qol") and unpicked.db[KEY] ~= false,
		tostring(unpicked.db[KEY]))
	-- Reset addon: its reload keeps your profiles (resetKept), still a new
	-- install: QoL not started even that session (it used to start, and go
	-- out only from the next login), saved left out.
	local reset = Load("forever", { resetKept = true, profiles = { Mine = { tint = false } } })
	Check("qolnew: after Reset addon: Quality of Life not started this session", not reset.ModuleLoaded("qol"))
	Check("qolnew: ... and saved left out", reset.db[KEY] == false and not reset.ModuleWanted("qol"), tostring(reset.db[KEY]))
	local resetOn = Load("forever", { resetKept = true, [KEY] = true })
	Check("qolnew: resetKept with Load Quality of Life ticked: started", resetOn.ModuleLoaded("qol"))
	local unticked = Load("forever", { profileChosen = true, [KEY] = false })
	Check("qolnew: left out by the player: stays out", not unticked.ModuleWanted("qol") and not unticked.ModuleLoaded("qol"))
end

-- questkeep: the welcome audit 2026-12-09. Visions are decided at the close
-- only when one was switched here (or a new player's start set them off), and
-- a Vision with no row here (Quest Vision) on keeps the part: the X alone
-- left Quest Vision out from the next login.
do
	print("== questkeep")
	local saved = { profileChosen = true, gameSettingsNoticeSeen = true }
	local ns = Load("forever", saved)
	local W = ns.WelcomeForever
	for _, v in ipairs(W.Visions) do ns.db[v.setting] = false end
	ns.db.questVision = true
	W.Show()
	Closed(ns)
	Check("questkeep: opened and closed, nothing switched: Visions kept", ns.ModuleWanted("visions") == true)
	W.Show()
	Flip(ns, "heal")
	Flip(ns, "heal")
	Closed(ns)
	Check("questkeep: a Vision switched on and off, Quest Vision on: Visions kept", ns.ModuleWanted("visions") == true)
	ns.db.questVision = false
	W.Show()
	Closed(ns)
	Check("questkeep: Quest Vision off, nothing switched: still kept", ns.ModuleWanted("visions") == true)
	W.Show()
	Flip(ns, "heal")
	Flip(ns, "heal")
	Closed(ns)
	Check("questkeep: no Vision on at all, one switched here: Visions left out", ns.ModuleWanted("visions") == false)
	Check("questkeep: Quest Vision's setting left as it was", ns.db.questVision == false)
end

-- twelve: Quest, Range and Craft Vision have rows too since 2026-12-26 (the user: "add all three"), off for a new
-- player. One of them a player's only Vision: another switched on and off here keeps it, and Visions loaded (Craft
-- Vision, on no list the close read, went with the part from the next login).
for _, client in ipairs({ "forever", "retail" }) do
	print("== twelve " .. client)
	local THREE = { quest = "questVision", range = "handleRangeHint", craft = "craftVision" }
	local new = Load(client, Agreed())
	new.WelcomeForever.Show()
	for key, setting in pairs(THREE) do
		local row = Row(new, key)
		Check("twelve: " .. key .. " has a row, its eye too", row ~= nil and row.play ~= nil)
		Check("twelve: a new player's " .. key .. " is off", new.db[setting] == false and row and not row.control.on,
			tostring(new.db[setting]))
	end
	Closed(new)
	for key, setting in pairs(THREE) do
		local ns = Load(client, { profileChosen = true, gameSettingsNoticeSeen = true })
		for _, page in ipairs(ns.WelcomeForever.Visions) do ns.db[page.setting] = false end
		for _, each in pairs(THREE) do ns.db[each] = false end
		ns.db[setting] = true
		ns.WelcomeForever.Show()
		Flip(ns, "heal")
		Flip(ns, "heal")
		Closed(ns)
		Check("twelve: only " .. key .. " on, Heal on and off: left on, Visions kept",
			ns.db[setting] == true and ns.ModuleWanted("visions") == true)
		if Row(ns, key) then
			ns.WelcomeForever.Show()
			Flip(ns, key)
			Check("twelve: " .. key .. "'s switch turns it off", ns.db[setting] == false)
			Flip(ns, key)
			Check("twelve: ... and on", ns.db[setting] == true)
			Closed(ns)
		end
	end
end

-- shoulderclose: the welcome audit 2026-12-09. The Shoulder Cam's question
-- goes with the window, and a yes after the close writes nothing (the close
-- decided Cameras: on with Cameras left out).
do
	print("== shoulderclose")
	local ns, _, popups = Load("forever", { profileChosen = true, gameSettingsNoticeSeen = true })
	local hidden = {}
	-- (Through ns.HidePopup, as every popup of ours: QoL/Reload.lua, the gamepad UI's own box too.)
	ns.HidePopup = function(which) hidden[#hidden + 1] = which end
	ns.db.shoulderCamNoticed = nil
	ns.WelcomeForever.Show()
	-- (Auto Cams on, then off: the part touched here, both rows off.)
	if not Row(ns, "auto").control.on then Flip(ns, "auto") end
	Flip(ns, "auto")
	Check("shoulderclose: Auto Cams off, Shoulder Cam off: Cameras off", ns.db.cameraModes == false
		and not Row(ns, "auto").control.on)
	Flip(ns, "shoulder")
	Check("shoulderclose: Shoulder Cam asks", Has(popups, "CINEMATIC_WELCOME_SHOULDER"), table.concat(popups, ","))
	Closed(ns)
	Check("shoulderclose: the close hides its question", Has(hidden, "CINEMATIC_WELCOME_SHOULDER"), table.concat(hidden, ","))
	Check("shoulderclose: Cameras still loaded", ns.ModuleWanted("cameras") == true)
	StaticPopupDialogs.CINEMATIC_WELCOME_SHOULDER.OnAccept()
	Check("shoulderclose: a yes after the close writes nothing", ns.db.shoulderCam ~= true
		and not ns.db.shoulderCamNoticed, tostring(ns.db.shoulderCam))
end

-- fight: the welcome audit 2026-12-09. The switches grey as a fight starts
-- (from the event: InCombatLockdown is still false then), take no clicks,
-- and come back as it ends.
do
	print("== fight")
	local ns = Load("forever", { profileChosen = true, gameSettingsNoticeSeen = true })
	local W = ns.WelcomeForever
	W.Show()
	local window = W.Window()
	local was = ns.db.tintPage
	window:GetScript("OnEvent")(window, "PLAYER_REGEN_DISABLED")
	local greyed = {}
	for key, row in pairs(W.Rows()) do if row.control.usable then greyed[#greyed + 1] = key end end
	Check("fight: every switch greyed as the fight starts", #greyed == 0, "still usable: " .. table.concat(greyed, ", "))
	InCombatLockdown = function() return true end
	Flip(ns, "tint")
	Check("fight: a click in the fight changes nothing", ns.db.tintPage == was)
	InCombatLockdown = function() return false end
	window:GetScript("OnEvent")(window, "PLAYER_REGEN_ENABLED")
	Check("fight: usable again after it", Row(ns, "tint").control.usable == true and Row(ns, "heal").control.usable == true)
	Flip(ns, "tint")
	Check("fight: a click after it works", ns.db.tintPage ~= was)
	Closed(ns)
end

-- pad
do
	print("== pad")
	local calls = {}
	local ns = Load("forever", Agreed(), function()
		rawset(_G, "InputUtil", { IsGamepadUIEnabled = function() return true end })
		rawset(_G, "GamepadMode", { FrameControlsManager = {
			FrameShown = function(_, frame) calls[#calls + 1] = "shown " .. tostring(frame:GetName()) end,
			FrameHidden = function(_, frame) calls[#calls + 1] = "hidden " .. tostring(frame:GetName()) end } })
	end)
	ns.WelcomeForever.Show()
	Check("pad: handed to the controller once on show", #calls == 1 and calls[1] == "shown CinematicWelcomeNew",
		table.concat(calls, ", "))
	-- (Usable since 231e1733: the Shoulder Cam works in the gamepad UI.)
	Check("pad: Shoulder Cam usable", Row(ns, "shoulder").control.usable == true)
	Check("pad: no line under it", (Row(ns, "shoulder").line:GetText() or "") == "")
	ns.WelcomeForever.ShowPage(2)
	Check("pad: handed again on the page switch", calls[2] == "hidden CinematicWelcomeNew" and
		calls[3] == "shown CinematicWelcomeNew", table.concat(calls, ", "))
	Closed(ns)
	Check("pad: given back on close", calls[#calls] == "hidden CinematicWelcomeNew", table.concat(calls, ", "))
	rawset(_G, "InputUtil", nil)
	rawset(_G, "GamepadMode", nil)
end

-- padvalues: the welcome's Cinematic layout and Shoulder Cam, with the gamepad UI on and off (the user
-- 2026-12-10: "with gamepad on we want player frame for both with and without shoulder cam", "the action
-- bars are also showing with gamepad mode on"). Forever only: retail has no gamepad UI of its own.
if CLIENT ~= "retail" then
	print("== padvalues")
	local pad = false
	local ns = Load("forever", Agreed(), function()
		rawset(_G, "InputUtil", { IsGamepadUIEnabled = function() return pad end })
	end)
	local db = ns.db
	db.shoulderCamNoticed = true -- (agreed: its switch writes at once)
	local switched = 0
	C_EditMode.SetActiveLayout = function() switched = switched + 1 end
	ns.WelcomeForever.Show()
	-- (The gamepad UI switched: Frames.lua calls this as its bar shows or hides.)
	local function Mode(on)
		pad = on
		ns.OnGamepadUIChecked()
	end
	local function Switches(layout, shoulder)
		if (ns.WelcomeForever.State().layout == "cine") ~= layout then Flip(ns, "layout") end
		if (db.shoulderCam == true) ~= shoulder then Flip(ns, "shoulder") end
	end
	local function Now()
		return ("fights %s, enemy %s, kept up %s/%s, prd in fights %s, follow %s, pad bars %s/%s; %s"):format(
			tostring(ns.IsCombatShowOn("player")), tostring(ns.IsEnemyShowOn("player")), tostring(db.prHealthPlayer),
			tostring(db.prPowerPlayer), tostring(ns.IsCombatShowOn("prd")), tostring(db.shoulderCamFrames),
			tostring(ns.IsCombatShowOn("gamepadbars")), tostring(ns.IsEnemyShowOn("gamepadbars")),
			tostring(db.padValuesMode))
	end
	-- The live settings as the state wants them.
	local function Expect(name, layout, shoulder, onPad)
		-- (Your portrait in every one since 2026-12-13: the Shoulder Cam's only the camera.)
		local fights = ns.IsCombatShowOn("player") == true
		local kept = db.prHealthPlayer == 1 and db.prPowerPlayer == 1
		-- (With an enemy targeted: Cinema's (the layout's) leaves the portrait down, the defaults' up.)
		local enemy = ns.IsEnemyShowOn("player") == (not layout)
		Check(name .. ": your portrait up in fights, kept up; the Shoulder Cam " .. tostring(shoulder), fights and kept, Now())
		Check(name .. ": with an enemy targeted as Cinema's" .. (layout and "" or " not"), enemy, Now())
		-- (On to start with; the gamepad UI's copy has it off.)
		Check(name .. ": Frames follow you " .. (onPad and "off" or "on"), db.shoulderCamFrames == not onPad, Now())
		if onPad and layout then
			Check(name .. ": no personal resource display in fights (no layout of ours here)",
				ns.IsCombatShowOn("prd") == false and ns.IsEnemyShowOn("prd") == false, Now())
		end
		Check(name .. ": gamepad bars " .. (layout and "down" or "up") .. " in fights and with an enemy targeted",
			ns.IsCombatShowOn("gamepadbars") == not layout and ns.IsEnemyShowOn("gamepadbars") == not layout, Now())
		Check(name .. ": the values are the " .. (onPad and "gamepad's" or "mouse's"),
			db.padValuesMode == (onPad and "pad" or "mouse"), db.padValuesMode)
	end
	Mode(false)
	for _, layout in ipairs({ false, true }) do
		for _, shoulder in ipairs({ false, true }) do
			local name = ("padvalues: layout %s, Shoulder Cam %s"):format(tostring(layout), tostring(shoulder))
			-- (Set with a mouse, then into the gamepad UI and back.)
			Switches(layout, shoulder)
			Expect(name .. ", mouse", layout, shoulder, false)
			local mouse = Now()
			Mode(true)
			Expect(name .. ", gamepad", layout, shoulder, true)
			Mode(false)
			Check(name .. ": back to the mouse, its values as they were", Now() == mouse, Now() .. " | " .. mouse)
		end
	end
	-- (Switches flipped in the gamepad UI write the mouse's; the gamepad's portrait stays up.)
	Switches(false, false)
	Mode(true)
	Switches(true, true)
	Expect("padvalues: both switched on in the gamepad UI, gamepad", true, true, true)
	Check("padvalues: ... the mouse's portrait up in its copy too, Frames follow you still on there", type(db.padStash) == "table"
		and type(db.padStash.mouse) == "table" and db.padStash.mouse.rows.combatShow.player == true
		and db.padStash.mouse.keys.prHealthPlayer == 1 and db.padStash.mouse.keys.shoulderCamFrames == true)
	Mode(false)
	Expect("padvalues: ... then with a mouse", true, true, false)
	-- (Your own change in the gamepad UI stays the gamepad's.)
	Mode(true)
	db.prHealthPlayer = 0.5
	Mode(false)
	Check("padvalues: your gamepad change not on the mouse's", db.prHealthPlayer == 1, tostring(db.prHealthPlayer))
	Mode(true)
	Check("padvalues: ... and back in the gamepad UI", db.prHealthPlayer == 0.5, tostring(db.prHealthPlayer))
	-- (Frames follow you ticked with a mouse: the gamepad UI hasn't it, the mouse keeps it, and a
	-- welcome switch flipped in between doesn't undo it, 2026-12-13.)
	Mode(false)
	db.shoulderCamFrames = true
	local hud = Now()
	Mode(true)
	Check("padvalues: Frames follow you on with a mouse, in the gamepad UI: your portrait, no Frames follow you",
		db.shoulderCamFrames == false and ns.IsCombatShowOn("player") and not ns.IsCombatShowOn("prd"), Now())
	Flip(ns, "shoulder")
	Flip(ns, "shoulder")
	Flip(ns, "layout")
	Flip(ns, "layout")
	Mode(false)
	Check("padvalues: ... with a mouse again: as it was", Now() == hud and db.shoulderCamFrames == true, Now() .. " | " .. hud)
	db.shoulderCamFrames = false
	Mode(true)
	-- (Saved with the profile: the mode and the other's copy.)
	ns.SaveProfile()
	local saved = db.profiles[ns.ActiveProfile()] or {}
	Check("padvalues: saved in the profile (the gamepad's live, the mouse's kept)", saved.padValuesMode == "pad"
		and type(saved.padStash) == "table" and type(saved.padStash.mouse) == "table", tostring(saved.padValuesMode))
	-- (Edit Mode in the gamepad UI, the Gamepad Frames page's dropdown (padEditModeLayout, the user
	-- 2026-12-10: "will default to the games"). The game keeps the layout on as its gamepad UI goes on
	-- (q0832), so Cinematic puts the picked one on; the profile's back with a mouse. A stand-in Edit
	-- Mode: the game's three presets, ours, and one of your own.)
	local PAD, MKB = 2, 1
	rawset(_G, "Enum", rawget(_G, "Enum") or {})
	Enum.InputDeviceInterfaceType = { Mkb = MKB, Gamepad = PAD }
	local presets = { { layoutName = "Modern", interfaceStyle = MKB }, { layoutName = "Classic", interfaceStyle = MKB },
		{ layoutName = "Gamepad", interfaceStyle = PAD } }
	rawset(_G, "EditModePresetLayoutManager", { GetCopyOfPresetLayouts = function() return presets end })
	local info = { layouts = { { layoutName = "Retail Inspired" }, { layoutName = "My pad", interfaceStyle = PAD } },
		activeLayout = 4 }
	local function Name(i) return i <= 3 and presets[i].layoutName or info.layouts[i - 3].layoutName end
	C_EditMode.GetLayouts = function() return info end
	C_EditMode.SetActiveLayout = function(i) info.activeLayout = i end
	C_EditMode.SaveLayouts = function() end
	ns.chardb.layoutPending = "Retail Inspired"
	db.editModeLayout = "Retail Inspired"
	Check("padvalues: the setting's default is the game's Gamepad layout", db.padEditModeLayout == "*gamepad",
		tostring(db.padEditModeLayout))
	ns.ApplyProfileLayout()
	Check("padvalues: gamepad UI on: Edit Mode on the game's Gamepad layout", Name(info.activeLayout) == "Gamepad",
		Name(info.activeLayout))
	Check("padvalues: ... the layout waiting kept for after", ns.chardb.layoutPending == "Retail Inspired")
	Check("padvalues: ... the profile's layout kept (not adopted)", db.editModeLayout == "Retail Inspired")
	Check("padvalues: ... no layout of ours made in it (says why)", select(2, ns.MakeLayout("Retail Inspired")) ~= nil)
	-- (Don't switch: the one on stays.)
	info.activeLayout = 4
	db.padEditModeLayout = ""
	ns.ApplyProfileLayout()
	Check("padvalues: Don't switch: the layout on stays", Name(info.activeLayout) == "Retail Inspired", Name(info.activeLayout))
	-- (One of your own.)
	db.padEditModeLayout = "My pad"
	ns.ApplyProfileLayout()
	Check("padvalues: your own picked: Edit Mode on it", Name(info.activeLayout) == "My pad", Name(info.activeLayout))
	local own = ns.PadLayoutChoices()
	Check("padvalues: the dropdown lists your layouts, not ours", #own == 1 and own[1] == "My pad", table.concat(own, ","))
	-- (The page off: as every row on it, nothing done.)
	db.padEditModeLayout = "*gamepad"
	info.activeLayout = 4
	db.handleGamepad = false
	ns.ApplyProfileLayout()
	Check("padvalues: the Gamepad Frames page off: nothing switched", Name(info.activeLayout) == "Retail Inspired",
		Name(info.activeLayout))
	db.handleGamepad = true
	-- (The welcome window's Cinematic layout row: usable, its line saying the gamepad's layout.)
	ns.ApplyProfileLayout()
	ns.WelcomeForever.Show()
	local row = Row(ns, "layout")
	Check("padvalues: the Cinematic layout row usable in the gamepad UI", row.control.usable == true)
	Check("padvalues: ... its line says the game's Gamepad layout",
		(row.line:GetText() or ""):find("Gamepad layout", 1, true) ~= nil, row.line:GetText())
	Check("padvalues: ... its tooltip says the layout comes back with mouse and keyboard",
		(select(2, row.Tip()) or ""):find("mouse and keyboard", 1, true) ~= nil)
	-- (Back to a mouse: the game's Modern, then the profile's layout put back.)
	Mode(false)
	info.activeLayout = 1
	ns.ApplyProfileLayout()
	Check("padvalues: with a mouse again: the profile's layout back", Name(info.activeLayout) == "Retail Inspired",
		Name(info.activeLayout))
	ns.WelcomeForever.Show()
	Check("padvalues: ... the row's line gone", (Row(ns, "layout").line:GetText() or "") == "")
	Closed(ns)
	rawset(_G, "InputUtil", nil)
	rawset(_G, "EditModePresetLayoutManager", nil)
end

-- kit: /cine debug welcomewin and welcomepad through the test kit, with
-- pretend time (the stand-in has no layout: Overlaps isn't judged, no
-- letterbox bars rise). Every FAIL line listed; your profile, the profile the
-- window made and the Load boxes put back.
local function KitRun(name, key, pad, prep, label, args)
	print("== kit " .. name .. (label and (" " .. label) or ""))
	local nav = { activePanels = {} }
	local manager = { shownFrames = {} }
	local function Off(list, frame)
		for i = #list, 1, -1 do
			if list[i] == frame or list[i].frame == frame then table.remove(list, i) end
		end
	end
	local function Buttons(frame, out)
		for _, child in ipairs({ frame:GetChildren() }) do
			if child:GetObjectType() == "Button" then out[#out + 1] = child end
			Buttons(child, out)
		end
		return out
	end
	function nav:GetCurrentButton()
		local info = self.activePanels[#self.activePanels]
		for _, b in ipairs(info and info.buttonGroups.mainGroup.buttons or {}) do
			if b:IsVisible() then return b end
		end
	end
	function manager:FrameShown(frame)
		Off(self.shownFrames, frame)
		Off(nav.activePanels, frame)
		self.shownFrames[#self.shownFrames + 1] = frame
		nav.activePanels[#nav.activePanels + 1] = { frame = frame,
			buttonGroups = { mainGroup = { buttons = Buttons(frame, {}), scrollFrames = {} } } }
	end
	function manager:FrameHidden(frame)
		Off(self.shownFrames, frame)
		Off(nav.activePanels, frame)
	end
	-- (No prep: a new install. welcomewin's agree step opens on page 0 and
	-- clicks Agree; the pad run starts as one who agreed before, its steps
	-- page 1's and 2's.)
	local saved = prep and { profileChosen = true, gameSettingsNoticeSeen = true } or (pad and Agreed()) or nil
	local ns, wow = Load("forever", saved, function()
		rawset(_G, "InputUtil", { IsGamepadUIEnabled = function() return pad end })
		if pad then
			rawset(_G, "GamepadMode", { FrameControlsManager = manager })
			rawset(_G, "SmartNavigation", nav)
			rawset(_G, "GamepadSharedUtility", { InputBindingManager = {
				IsOnlyCoreBindingSetActive = function() return #manager.shownFrames == 0 end } })
		end
	end)
	ns.noRealLayout = true -- (the stand-in places every frame alike: r:Overlaps can't judge them)
	-- (Edit Mode closed, as the game's: the stand-in's stub answered a table,
	-- so welcomewin's gryphons step, f618fe05, read Edit Mode as open.)
	local editMode = wow.CreateFrame("Frame", "EditModeManagerFrame")
	editMode.IsEditModeActive = function() return false end
	rawset(_G, "EditModeManagerFrame", editMode)
	-- (Bar 1's gryphons as Forever's MainMenuBarEndCapMixin: set to show, fitting
	-- beside the bar, shown by UpdateVisibility. The stub's answered tables.)
	local bar = wow.CreateFrame("Frame", "MainActionBar", UIParent)
	-- (Boxes: the stand-in's frames have no GetRect, and Rect reads them.)
	local function Box() return 0, 0, 512, 48 end
	bar.GetRect = Box
	bar.EndCaps = wow.CreateFrame("Frame", nil, bar)
	bar.EndCaps.GetRect = Box
	for _, key in ipairs({ "LeftEndCap", "RightEndCap" }) do
		local cap = wow.CreateFrame("Frame", nil, bar.EndCaps)
		cap.isVisible, cap.GetRect = true, Box
		cap.DoesFitOnScreen = function() return true end
		cap.UpdateVisibility = function(self) self:SetShown(self.isVisible and self:DoesFitOnScreen()) end
		cap:Show()
		bar.EndCaps[key] = cap
	end
	rawset(_G, "MainActionBar", bar)
	-- (No bars drawn here: up as the game would have them, Show outside
	-- CineMode with Auto-hide UI off.)
	ns.LetterboxUp = function() return ns.db.outsideCineLetterbox == true and ns.db.fadeUI == false end
	-- (The stand-in's Hide doesn't run OnHide; the game's does.)
	local hide = wow.Methods.Hide
	wow.Methods.Hide = function(self)
		local was = self:IsShown()
		hide(self)
		local fn = was and self:GetScript("OnHide")
		if fn then fn(self) end
	end
	if prep then prep(ns) end
	local started = ns.ActiveProfile()
	local now = 100
	local timers = {}
	GetTime = function() return now end
	C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
	C_Timer.NewTicker = function(every, fn)
		local t = { Cancel = function() end }
		timers[#timers + 1] = { at = now + every, fn = function() fn(t) end }
		return t
	end
	local function Advance(seconds)
		local stop = now + seconds
		while now < stop do
			now = now + 0.1
			local due = {}
			for i = #timers, 1, -1 do
				if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
			end
			for i = #due, 1, -1 do due[i].fn() end
		end
	end
	Screenshot = function() end
	local cine = false
	ns.IsCineModeOn = function() return cine end
	Cinematic_ToggleCineMode = function() cine = not cine end
	StaticPopup_Visible = function() return nil end
	StaticPopup_Hide = function() end
	-- (Your UI Auto Fade settings as they start: a Cinematic layout click writes Cinema's over them, and
	-- run q8650 left them so. Checked put back whole after a run that reaches its put back.)
	local function FramesNow()
		local out = {}
		for _, setting in ipairs({ "combatShow", "enemyShow", "friendlyShow", "cineShow", "instanceShow",
			"handleTooltips", "plateCombatEnemies", "targetArrowAlways", "prHealthPlayer" }) do
			local v = ns.db[setting]
			if type(v) == "table" then
				local rows = {}
				for row, x in pairs(v) do rows[#rows + 1] = tostring(row) .. "=" .. tostring(x) end
				table.sort(rows)
				v = "{" .. table.concat(rows, ",") .. "}"
			end
			out[setting] = tostring(v)
		end
		return out
	end
	local framesStart = FramesNow()
	ns.HandleSlash("debug " .. name .. (args and (" " .. args) or ""))
	-- (Pretend time: 90 s ran out mid-run once the steps grew (cineframes, 2026-12-09), so no put back was
	-- ever checked.)
	Advance(240)
	local log = CinematicDB[key .. "Log"] or {}
	local done, putBack, verdicts = false, nil, 0
	for _, line in ipairs(log) do
		if line:find("DONE") or line:find("summary") then done = true end
		if line:find("put back:") then putBack = line end
		if line:find("verdict PASS") then verdicts = verdicts + 1 end
		if line:find("verdict FAIL") or line:find("needed, not so") then Check(name .. ": " .. line, false) end
		if line:find("verdict SKIP") then print("  " .. line) end
	end
	Check(name .. ": ran to its end", done, #log .. " lines")
	Check(name .. ": verdicts passed", verdicts > 10, verdicts)
	Check(name .. ": put back", putBack ~= nil, putBack)
	-- (Only where the run started on a profile of yours: a new install's window profile is deleted.)
	if prep and putBack then
		local framesEnd, off = FramesNow(), {}
		for setting, was in pairs(framesStart) do
			if framesEnd[setting] ~= was then off[#off + 1] = setting .. ": " .. was .. " -> " .. framesEnd[setting] end
		end
		table.sort(off)
		Check(name .. ": your UI Auto Fade settings put back as they were", #off == 0, table.concat(off, "; "))
	end
	if pad then
		Check(name .. ": off the controller's lists", #manager.shownFrames == 0 and #nav.activePanels == 0)
	else
		Check(name .. ": back on the profile it started on", ns.ActiveProfile() == started, ns.ActiveProfile())
		Check(name .. ": the window's profile deleted", not ns.ProfileExists("My setup"))
	end
	Check(name .. ": Load boxes back", ns.ModuleWanted("visions") and ns.ModuleWanted("cameras")
		and ns.ModuleWanted("atmosphere"))
	if fails > 0 then
		for _, line in ipairs(log) do print("    | " .. line) end
	end
	wow.Methods.Hide = hide
	for _, g in ipairs({ "InputUtil", "GamepadMode", "SmartNavigation", "GamepadSharedUtility" }) do rawset(_G, g, nil) end
end
KitRun("welcomewin", "welcomeWinTest", false, nil, nil, "full") -- (every step, the proven ones too)
KitRun("welcomepad", "welcomePadTest", true)
-- (Run qd7ec's player: the Shoulder Cam profile, agreed, its layout.)
KitRun("welcomewin", "welcomeWinTest", false, function(ns)
	ns.db.shoulderCamNoticed = true
	ns.SetProfile("Shoulder Cam")
	ns.db.editModeLayout = "Shoulder Cam" -- (the stand-in's Edit Mode keeps no layout of ours)
	ns.ActiveLayoutName = function() return ns.db.editModeLayout end
	-- (A change of your own to its frames, as run q8650's player had: not Cinema's as picked.)
	ns.db.combatShow.castbar = true
end, "on Shoulder Cam", "full")

-- default: WoW Forever's welcome window since 2026-12-08 (the user: "make
-- the new welcome screen the default in wow forever. i will roll out to
-- other versions later"): /cine welcome, a new install's login and the
-- minimap button open it, the old one never built; ns.AfterWelcome waits for
-- its close. Classic Era (also not retail) keeps the old window, /cine
-- welcome demo opening the new one there, the old one closing for it.
do
	print("== default")
	local ns = Load("forever", { profileChosen = true, gameSettingsNoticeSeen = true })
	Check("default: " .. CLIENT .. ": the new one is the default", ns.WelcomeForever.Default == true
		and ns.ShowWelcome == ns.ShowWelcomeNew and #ns.WelcomeCards() == 0)
	ns.HandleSlash("welcome")
	local new = ns.WelcomeForever.Window()
	Check("default: " .. CLIENT .. ": /cine welcome opens the new one", new ~= nil and new:IsShown(), new and new:GetName())
	Check("default: " .. CLIENT .. ": the old one never built", rawget(_G, "CinematicWelcome") == nil)
	local waited = false
	Check("default: " .. CLIENT .. ": ns.AfterWelcome waits for it", ns.AfterWelcome(function() waited = true end) == true)
	-- (The stand-in's C_Timer.After does nothing: run what the close queues.)
	local after = C_Timer.After
	C_Timer.After = function(_, fn) fn() end
	Closed(ns)
	C_Timer.After = after
	Check("default: " .. CLIENT .. ": ... and runs once it closes", waited)
	-- (A new install's login: what it queues a second on is the new one.)
	local queued = {}
	local fresh, freshWow = Load("forever", nil, function()
		C_Timer.After = function(_, fn) queued[#queued + 1] = fn end
	end)
	freshWow.Fire("PLAYER_ENTERING_WORLD", true, false)
	Check("default: " .. CLIENT .. ": a new install's login opens the new one", Has(queued, fresh.ShowWelcomeNew), #queued)
	-- (Classic Era: game 11509, below Core.lua's 16000.)
	local era = Load("era", { profileChosen = true, gameSettingsNoticeSeen = true })
	Check("default: Classic Era: the old one stays the default", era.isClassicEra == true
		and era.WelcomeForever.Default == false and era.ShowWelcome ~= era.ShowWelcomeNew)
	era.HandleSlash("welcome")
	local old = rawget(_G, "CinematicWelcome")
	Check("default: Classic Era: /cine welcome opens the old window", old ~= nil and old:IsShown() and #era.WelcomeCards() > 0,
		#era.WelcomeCards())
	Check("default: Classic Era: the new one not built", era.WelcomeForever.Window() == nil)
	era.HandleSlash("welcome demo")
	local demo = era.WelcomeForever.Window()
	Check("default: Classic Era: /cine welcome demo opens the new one", demo ~= nil and demo:IsShown()
		and demo:GetName() == "CinematicWelcomeNew", demo and demo:GetName())
	Check("default: Classic Era: the old one closed for it", not old:IsShown())
	Check("default: Classic Era: ns.AfterWelcome is the old window's", era.AfterWelcome(function() end) == false)
end

-- plays: every demo does something with its setting on and off (the user
-- 2026-12-07): the Letterbox with its bars up starts them out (then back in
-- by a timer), down starts them in; Auto-hide UI in CineMode starts with the
-- UI shown, out of it faded; Layout's play button outlines its five spots;
-- the Tint demo's notice has its readout.
do
	print("== plays")
	local ns = Load("forever", { profileChosen = true, gameSettingsNoticeSeen = true })
	ns.ShowWelcomeNew()
	local window = ns.WelcomeForever.Window()
	ns.LetterboxUp = function() return true end
	ns.ShowMe("bars", window, true)
	Check("plays: bars up: the demo starts them out", ns.effectsDemo and ns.effectsDemo.letterbox == false)
	ns.StopShowMe()
	Check("plays: ... and stopped, no demo effects", ns.effectsDemo == nil)
	ns.LetterboxUp = function() return false end
	ns.ShowMe("bars", window, true)
	Check("plays: bars down: the demo brings them in", ns.effectsDemo and ns.effectsDemo.letterbox == true)
	ns.AnyFramePageOn = function() return true end
	ns.lastCinematic = false
	ns.StopShowMe()
	ns.ShowMe("bars", window, true)
	Check("plays: the Letterbox demo fades the UI meanwhile", ns.fadeDemo == true, ns.fadeDemo)
	ns.StopShowMe()
	Check("plays: ... and it's back at its stop", ns.fadeDemo == nil)
	ns.AnyFramePageOn = function() return true end
	ns.lastCinematic = true
	ns.ShowMe("fadeUI", window, true)
	Check("plays: CineMode on: Auto-hide UI's demo shows the UI first", ns.fadeDemo == "show", ns.fadeDemo)
	ns.StopShowMe()
	Check("plays: ... cleared at its stop", ns.fadeDemo == nil)
	ns.lastCinematic = false
	ns.ShowMe("fadeUI", window, true)
	Check("plays: CineMode off: it fades the UI", ns.fadeDemo == true, ns.fadeDemo)
	ns.StopShowMe()
	-- Auto Cams' demo turns the camera all the way round you (the user,
	-- 2026-12-08), the camera look's half: the orbit's frames stepped at
	-- 60 fps on a stand-in clock, the turn added up from the speed sent
	-- while the move's on (the game turns at the setting, a second).
	do
		local clock, sent, moving, step, orbitFrame, claimed = 0, nil, false, nil, nil, false
		local was = { GetTime = GetTime, ClaimCamera = ns.ClaimCamera, CameraCall = ns.CameraCall,
			SetHeldSpeed = ns.SetHeldSpeed, ReleaseSpeed = ns.ReleaseSpeed, SetOnUpdate = ns.SetOnUpdate,
			CallCameraFunction = ns.CallCameraFunction }
		GetTime = function() return clock end
		ns.ClaimCamera = function() claimed = true return true end
		ns.CameraCall = function(_, fn, share)
			if fn == "MoveViewRightStart" then moving = share == 1 end
			return true
		end
		ns.CallCameraFunction = function(fn) if fn == "MoveViewRightStop" then moving = false end end
		ns.SetHeldSpeed = function(_, _, v) sent = v end
		ns.ReleaseSpeed = function() end
		ns.SetOnUpdate = function(frame, fn)
			-- (the orbit's: the first set after the camera's claimed, stepped by hand)
			if claimed and fn then orbitFrame, step, claimed = frame, fn, false
			elseif frame == orbitFrame and not fn then step = nil end
		end
		local function Turn(key)
			clock, sent, moving, step, orbitFrame, claimed = 1000, nil, false, nil, nil, false
			local started = ns.ShowMe(key, window, true)
			local degrees, frames = 0, 0
			while step and frames < 60 * 20 do
				clock = clock + 1 / 60
				frames = frames + 1
				step()
				if moving and sent then degrees = degrees + sent / 60 end
			end
			ns.StopShowMe()
			return started, degrees, frames / 60
		end
		local ok, deg, secs = Turn("camera")
		Check("plays: Auto Cams' demo turns the camera all the way round", ok and math.abs(deg - 360) < 18,
			("%.0f degrees in %.1f s"):format(deg, secs))
		ok, deg, secs = Turn("cameraLook")
		Check("plays: ... the camera look's still half way", ok and math.abs(deg - 180) < 9,
			("%.0f degrees in %.1f s"):format(deg, secs))
		GetTime, ns.ClaimCamera, ns.CameraCall = was.GetTime, was.ClaimCamera, was.CameraCall
		ns.SetHeldSpeed, ns.ReleaseSpeed, ns.SetOnUpdate = was.SetHeldSpeed, was.ReleaseSpeed, was.SetOnUpdate
		ns.CallCameraFunction = was.CallCameraFunction
	end
	local layout = ns.WelcomeForever.Rows().layout
	Check("plays: Layout has its play button (retail: no row)", (layout ~= nil and layout.play ~= nil)
		== (CLIENT ~= "retail"))
	if layout and layout.play then
		layout.play:Click()
		local g = ns.LayoutGhost and ns.LayoutGhost()
		Check("plays: Layout's demo: its outlines shown", ns.ShowMeRunning("layout") and g and g:IsShown()
			and g.bar1 and g.bar3 and g.menu and g.bags)
		Check("plays: Layout's bars named Action bar 1, 2, 3", g and g.bar1.text:GetText() == ns.L["Action bar 1"]
			and g.bar2.text:GetText() == ns.L["Action bar 2"] and g.bar3.text:GetText() == ns.L["Action bar 3"])
		-- (Since 2026-12-13 the layout leaves the PRD and the cast bar alone: not outlined.)
		Check("plays: Layout's demo: no PRD or cast bar outlined", g and g.prd == nil and g.cast == nil)
		ns.StopShowMe()
		Check("plays: ... gone at its stop", g and not g:IsShown())
		-- (A left click on the row, not just its eye, plays the demo, the user
		-- 2026-12-08; a right click doesn't.)
		local up = layout:GetScript("OnMouseUp")
		rawset(layout, "IsMouseOver", function() return true end)
		if up then up(layout, "RightButton") end
		local right = ns.ShowMeRunning("layout")
		if up then up(layout, "LeftButton") end
		rawset(layout, "IsMouseOver", nil)
		Check("plays: a left click on the row plays its demo", up ~= nil and not right
			and ns.ShowMeRunning("layout"), tostring(up ~= nil) .. " " .. tostring(right))
		ns.StopShowMe()
	end
	-- Duel Vision's pretend duel (2026-12-08), each moment of it as drawn:
	-- class badges, both hit, the Warrior polymorphed with its time left,
	-- instants with a name over the newest, then Won and Lost, and gone at its stop.
	local duel = ns.WelcomeForever.Rows().duel
	Check("plays: Duel Vision has its play button", duel and duel.play ~= nil)
	if duel and duel.play then
		-- (The game's spell names, as the plates read them on the first play.)
		C_Spell = C_Spell or {}
		C_Spell.GetSpellName = function(id) return ({ [100] = "Charge", [1715] = "Hamstring" })[id] end
		duel.play:Click()
		local at = ns.DuelDemoState
		local s = at and at(0)
		Check("plays: duel: playing, two plates", ns.ShowMeRunning("duel") and s and #s == 2)
		if s and #s == 2 then
			Check("plays: duel: class badges, full health, no result at the start",
				s[1].badge == "class" and s[2].badge == "class" and s[1].health == 1 and s[2].health == 1
				and s[1].result == nil and s[1].cc == nil) -- (an empty font string reads nil)
			s = at(2.0)
			Check("plays: duel: the Warrior's Charge shows, its name over it", s[1].instants == 1 and s[1].spell ~= nil,
				tostring(s[1].instants) .. " " .. tostring(s[1].spell))
			s = at(5.0)
			Check("plays: duel: both hurt", s[1].health < 1 and s[2].health < 1, s[1].health .. " " .. s[2].health)
			Check("plays: duel: the Warrior polymorphed, 2 s left", s[1].cc and math.abs(s[1].cc - 2) < 0.01
				and s[2].cc == nil, tostring(s[1].cc))
			Check("plays: duel: up to three instants each", s[1].instants <= 3 and s[2].instants <= 3
				and s[2].instants >= 1, s[1].instants .. " " .. s[2].instants)
			s = at(7.5)
			Check("plays: duel: the polymorph over", s[1].cc == nil)
			s = at(9)
			Check("plays: duel: over: Won and Lost, no instants or crowd control",
				s[1].badge == "won" and s[2].badge == "lost" and s[1].result == "Won" and s[2].result == "Lost"
				and s[1].instants == 0 and s[2].instants == 0 and s[1].cc == nil and s[2].health < 0.1)
			s = at(0.5)
			Check("plays: duel: back to the class badges if asked earlier", s[1].badge == "class" and s[1].result == nil)
			s = at(3.1)
			Check("plays: duel: the newest's name over the row (Hamstring)", s[1].spell == "Hamstring"
				and s[1].instants == 2, tostring(s[1].spell))
			s = at(7.4)
			Check("plays: duel: no name where the game gives none (Mortal Strike's), its icon still",
				s[1].spell == nil and s[1].instants >= 1, tostring(s[1].spell))
		end
		local _, frame = at(1)
		ns.StopShowMe()
		Check("plays: duel: gone at its stop", ns.DuelDemoState() == nil and frame and not frame:IsShown())
	end
	-- (Its look is Duel Vision's own: one table, Effects.lua's ns.DuelLook.)
	Check("plays: duel: Duel Vision's look shared", type(ns.DuelLook) == "table" and ns.DuelLook.colors
		and ns.DuelLook.ccSize == 28 and ns.DuelLook.instant == 24)
	-- Heal Vision's demo party (2026-12-08): the tank (1) takes the big hits;
	-- one or two of the damage dealers (3-5), picked at random each play, a
	-- smaller one each, shown while hurt; the healer (2) never hit; everyone
	-- full and faded before the end. Forty plays, each checked across its time.
	local heal = ns.WelcomeForever.Rows().heal
	Check("plays: Heal Vision has its play button", heal and heal.play ~= nil)
	if heal and heal.play then
		local counts, struck, bad = {}, {}, {}
		for play = 1, 40 do
			heal.play:Click()
			local _, tank, _, hits = ns.HealDemoState(0)
			local n = 0
			for i, hit in pairs(hits or {}) do
				n = n + 1
				struck[i] = true
				if i < 3 or i > 5 then bad[#bad + 1] = play .. ": member " .. i .. " hit" end
				local mid = ns.HealDemoState(hit[1] + 0.6)
				if not (mid[i][2] < 0.9 and mid[i][1] == 1) then
					bad[#bad + 1] = ("%d: member %d at its hit: health %.2f alpha %.2f"):format(play, i, mid[i][2], mid[i][1])
				end
			end
			counts[n] = true
			if n < 1 or n > 2 then bad[#bad + 1] = play .. ": " .. n .. " damage dealers hit" end
			local start, middle, finish = ns.HealDemoState(0), ns.HealDemoState(5), ns.HealDemoState(9.5)
			if tank ~= 1 or not (middle[1][2] < 0.5 and middle[1][1] == 1) then bad[#bad + 1] = play .. ": the tank not hurt" end
			for t = 0, 10, 0.25 do
				if ns.HealDemoState(t)[2][2] < 1 then bad[#bad + 1] = play .. ": the healer hit at " .. t break end
			end
			for i = 1, 5 do
				if start[i][2] < 1 or finish[i][2] < 1 or finish[i][1] >= 0.5 then
					bad[#bad + 1] = ("%d: member %d not full at the start or not full and faded at the end"):format(play, i)
				end
			end
			ns.StopShowMe()
		end
		Check("plays: heal: the tank and 1-2 damage dealers hurt, shown while hurt, all full and faded at the end",
			#bad == 0, table.concat(bad, "; ", 1, math.min(#bad, 4)))
		Check("plays: heal: over forty plays, one and two hit, each damage dealer at least once",
			counts[1] and counts[2] and struck[3] and struck[4] and struck[5])
	end
	local tint = ns.WelcomeForever.Rows().tint
	tint.play:Click()
	local notice = ns.WelcomeForever.Notice()
	Check("plays: the Tint demo's notice has its readout", notice and notice.tint and notice.tint:IsShown())
	ns.StopShowMe()
end

do
	-- (Retail's since 2026-12-08: the new window too, the old one never built.)
	print("== retail")
	-- (Hooks on the reload run here, as the game's: the stand-in's do nothing.)
	local ns = Load("retail", { profileChosen = true, gameSettingsNoticeSeen = true }, function()
		local hook = rawget(_G, "hooksecurefunc")
		rawset(_G, "hooksecurefunc", function(a, b, c)
			if a == "ReloadUI" and type(b) == "function" then
				local was = rawget(_G, "ReloadUI") or function() end
				rawset(_G, "ReloadUI", function(...) was(...) b(...) end)
				return
			end
			if hook then return hook(a, b, c) end
		end)
	end)
	Check("retail: the new window is the default", ns.WelcomeForever ~= nil and ns.WelcomeForever.Default == true
		and ns.ShowWelcome == ns.ShowWelcomeNew and #ns.WelcomeCards() == 0)
	ns.HandleSlash("welcome")
	local w, old = ns.WelcomeForever.Window(), rawget(_G, "CinematicWelcome")
	Check("retail: /cine welcome opens it, not the old one", w ~= nil and w:IsShown() and not (old and old:IsShown()))
	-- (q5047: open at a reload, it didn't come back. Marked at ReloadUI now,
	-- the login watcher's mark; closed first, no mark.)
	CinematicDB.welcomeAfterReload = nil
	if ReloadUI then ReloadUI() end
	local mark = CinematicDB.welcomeAfterReload
	Check("retail: open at a reload, marked to come back after it", type(mark) == "table" and type(mark.at) == "number",
		"ReloadUI " .. tostring(ReloadUI ~= nil))
	CinematicDB.welcomeAfterReload = nil
	w:Hide()
	if ReloadUI then ReloadUI() end
	Check("retail: closed before the reload, no mark", CinematicDB.welcomeAfterReload == nil)
end

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
-- luacheck: pop

-- Reload paths (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/reload.lua <forever|retail>
-- QoL/Reload.lua on the stand-in. Forever (ReloadUI blocked from our code):
-- a popup of ours that reloads (cineReload) gets the secure /reload button laid
-- over the right button, whose PreClick runs the popup's own work without our
-- ReloadUI; ns.Reload with no secure click says "type /reload" instead; the
-- Reload key clicks a secure /reload button. Retail: ns.Reload calls
-- ReloadUI and nothing is covered. Says PASS or FAIL per check.
local client = arg and arg[1] or "forever"
local reloads, printed = 0, {}
local popups = {}
local anchored, placed -- (the cover's anchors and size)
local inFight, opened = false, {} -- (the restore after a reload: what it opened)
local keyOwner, reloadKey, overrides = nil, nil, {} -- (the key bound to Reload the UI, and what each key of ours clicks)
-- luacheck: push ignore 111 112 113 121 122 212
local ns, wow = dofile("Tools/offline/load.lua")(client, nil, function()
	-- (A real hooksecurefunc for the popup hook only: the stand-in's does nothing.)
	hooksecurefunc = function(a, b, c)
		local t, name, fn = _G, a, b
		if type(a) == "table" then t, name, fn = a, b, c end
		if t ~= _G or name ~= "StaticPopup_Show" then return end
		local orig = t[name]
		t[name] = function(...)
			local r = { orig(...) }
			fn(...)
			return unpack(r)
		end
	end
	ReloadUI = function() reloads = reloads + 1 end
	StaticPopupDialogs = {}
	StaticPopup_Show = function(which)
		local dialog = popups[which]
		if not dialog then
			dialog = CreateFrame("Frame", nil, UIParent)
			dialog.button1 = CreateFrame("Button", nil, dialog)
			dialog.button2 = CreateFrame("Button", nil, dialog)
			dialog.button3 = CreateFrame("Button", nil, dialog)
			-- (Button 1 at a spot of its own, half scale: the cover goes there.)
			local b = dialog.button1
			b.GetLeft = function() return 300 end
			b.GetBottom = function() return 200 end
			b.GetWidth = function() return 120 end
			b.GetHeight = function() return 30 end
			b.GetEffectiveScale = function() return 0.5 end
			popups[which] = dialog
		end
		dialog.which = which
		dialog:Show()
		return dialog
	end
	StaticPopup_FindVisible = function(which)
		local d = popups[which]
		return d and d:IsShown() and d or nil
	end
	InCombatLockdown = function() return inFight end
	-- (Timers at once: the restore after a reload runs on PLAYER_ENTERING_WORLD.)
	C_Timer.After = function(_, fn) fn() end
	OpenAllBags = function() opened[#opened + 1] = "bags" end
	ToggleFriendsFrame = function() opened[#opened + 1] = "FriendsFrame" end
	-- (The combat restriction: the stand-in's missing names are truthy stubs.)
	C_RestrictedActions = { IsAddOnRestrictionActive = function(kind) return kind == 0 and inFight end }
	Enum = Enum or {}
	Enum.AddOnRestrictionType = { Combat = 0 }
	GetBindingKey = function(action) if action == "CINEMATIC_RELOAD" then return reloadKey end end
	SetOverrideBindingClick = function(owner, _, key, button)
		if button == "CinematicReloadKey" then keyOwner, overrides[key] = owner, button end
	end
	ClearOverrideBindings = function(owner) -- (the owner's alone, as the game does)
		if owner ~= keyOwner then return end
		for key in pairs(overrides) do overrides[key] = nil end
	end
	-- (The cover's anchoring, watched: Forever refuses a secure frame anchored
	-- to the popup's own button, "Cannot anchor protected frames to regions".)
	local create = CreateFrame
	CreateFrame = function(kind, name, ...)
		local frame = create(kind, name, ...)
		if name == "CinematicReloadCover" then
			anchored = {}
			local setPoint, setAll, setSize = frame.SetPoint, frame.SetAllPoints, frame.SetSize
			frame.SetPoint = function(self, point, rel, ...)
				anchored[#anchored + 1] = rel
				return setPoint(self, point, rel, ...)
			end
			frame.SetAllPoints = function(self, rel, ...)
				anchored[#anchored + 1] = rel or self:GetParent()
				return setAll(self, rel, ...)
			end
			frame.SetSize = function(self, w, h) placed = { w = w, h = h } return setSize(self, w, h) end
		end
		return frame
	end
end)
-- luacheck: pop
local origPrint = ns.Print
ns.Print = function(text, ...) printed[#printed + 1] = tostring(text) return origPrint(text, ...) end

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. client .. " " .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local blocked = client ~= "retail"
Check("reloadBlocked as the client", ns.reloadBlocked == blocked, tostring(ns.reloadBlocked))

-- A popup that reloads from button 1, and one from button 3 (Reset Settings).
local ran = {}
StaticPopupDialogs.TEST_ONE = { OnAccept = function() ran.one = true ns.Reload() end, cineReload = 1 }
StaticPopupDialogs.TEST_ALT = { OnAccept = function() ran.wrong = true end,
	OnAlt = function() ran.alt = true ns.Reload() end, cineReload = 3 }
StaticPopupDialogs.TEST_PLAIN = { OnAccept = function() end }

reloads = 0
local one = StaticPopup_Show("TEST_ONE")
local cover = ns.ReloadCover()
if blocked then
	Check("popup covered", cover and cover:IsShown())
	local onButton = false
	for _, rel in ipairs(anchored or {}) do
		if rel ~= UIParent then onButton = true end
	end
	Check("cover anchored only to UIParent (not the popup's button)", anchored and #anchored > 0 and not onButton)
	Check("cover sized as the button (scaled)", placed and placed.w == 60 and placed.h == 15,
		placed and (placed.w .. "x" .. placed.h))
	local pre = cover and cover:GetScript("PreClick")
	if pre then pre(cover, "LeftButton", false) end
	Check("cover click ran OnAccept", ran.one)
	Check("cover click: no ReloadUI from our code (the macro does it)", reloads == 0, reloads)
	Check("cover click hid the popup", not one:IsShown())

	ran = {}
	StaticPopup_Show("TEST_ALT")
	cover = ns.ReloadCover()
	pre = cover:GetScript("PreClick")
	pre(cover, "LeftButton", false)
	Check("button 3 cover ran OnAlt, not OnAccept", ran.alt and not ran.wrong)

	-- No secure click (Enter, gamepad, in a fight): the message, no ReloadUI.
	local before = #printed
	reloads = 0
	ns.Reload()
	Check("ns.Reload alone: no ReloadUI", reloads == 0, reloads)
	Check("ns.Reload alone: says type /reload", #printed > before and printed[#printed]:find("/reload") ~= nil,
		printed[#printed])

	-- A plain popup isn't covered.
	ns.ReloadCover():Hide()
	StaticPopup_Show("TEST_PLAIN")
	Check("a popup without cineReload isn't covered", not ns.ReloadCover():IsShown())

	Check("Reload key button made", rawget(_G, "CinematicReloadKey") ~= nil)
	Check("Reload key button keeps the windows first (PreClick)", _G.CinematicReloadKey:GetScript("PreClick") ~= nil)

	-- ns.ReloadOrAsk: a covered popup, no ReloadUI.
	reloads = 0
	ns.ReloadOrAsk("x")
	Check("ReloadOrAsk shows a covered popup", popups.CINEMATIC_RELOAD_NOW and popups.CINEMATIC_RELOAD_NOW:IsShown()
		and ns.ReloadCover().which == "CINEMATIC_RELOAD_NOW" and reloads == 0)
else
	Check("retail: nothing covered", cover == nil)
	reloads = 0
	local accept = StaticPopupDialogs.TEST_ONE.OnAccept
	accept(one)
	Check("retail: OnAccept reloads with ReloadUI", reloads == 1, reloads)
	reloads = 0
	ns.ReloadOrAsk("x")
	Check("retail: ReloadOrAsk reloads straight away", reloads == 1, reloads)
	Check("retail: Reload key button not made", rawget(_G, "CinematicReloadKey") == nil)
	reloads = 0
	Cinematic_Reload()
	Check("retail: the Reload key's own code reloads", reloads == 1, reloads)
end
Check("no Reload button on the screen (gone since 2026-12-28)", rawget(_G, "CinematicReloadButton") == nil)

-- The key bound, rebound in a fight, unbound: ours follows (Forever); in a fight once it's over. Retail: the game's binding.
do
	local want = blocked and "CinematicReloadKey" or nil
	reloadKey = "F5"
	wow.Fire("UPDATE_BINDINGS")
	Check("a key bound: clicks the secure one on Forever", overrides.F5 == want, overrides.F5)
	inFight, reloadKey = true, "F6"
	wow.Fire("UPDATE_BINDINGS")
	Check("rebound in a fight: waits", overrides.F5 == want and overrides.F6 == nil)
	inFight = false
	wow.Fire("PLAYER_REGEN_ENABLED")
	Check("the fight over: the new key, not the old", overrides.F6 == want and overrides.F5 == nil, overrides.F6)
	reloadKey = nil
	wow.Fire("UPDATE_BINDINGS")
	Check("unbound: let go", next(overrides) == nil)
end

-- A reload in a fight: bags and windows wait for its end (pasted 2026-11-23:
-- OpenAllBags from the restore in a fight, the gamepad helper's blocked line;
-- known.lua reload-restore-in-fight).
local setting = ns.Setting -- (its page may be off on the stand-in: this one on)
ns.Setting = function(key) if key == "reloadKeepWindows" then return true end return setting(key) end
local function Reloaded(fight)
	opened = {}
	ns.db.reloadState = { at = time(), windows = { "FriendsFrame" }, bags = true }
	inFight = fight
	wow.Fire("PLAYER_ENTERING_WORLD", false, true)
end
Reloaded(false)
Check("restore out of a fight opens bags + window", #opened == 2, table.concat(opened, ","))
Reloaded(true)
Check("restore in a fight opens nothing yet", #opened == 0, table.concat(opened, ","))
wow.Fire("PLAYER_REGEN_ENABLED")
Check("still in the fight at REGEN_ENABLED: still nothing", #opened == 0, table.concat(opened, ","))
inFight = false
wow.Fire("PLAYER_REGEN_ENABLED")
Check("fight over: bags + window open", #opened == 2, table.concat(opened, ","))
wow.Fire("PLAYER_REGEN_ENABLED")
Check("opened once only", #opened == 2, table.concat(opened, ","))

-- The character window is not restored on Forever (B115, q4ce5 2026-12-21): opened from our
-- code it leaves the window's status bars tainted until a /reload, and the player's own
-- character key then errors at TextStatusBar.lua:110. Retail and Classic Era restore it (B117).
do
	local calls = 0
	_G.ToggleCharacter = function() calls = calls + 1 opened[#opened + 1] = "ToggleCharacter" end -- luacheck: ignore 121
	opened = {}
	ns.db.reloadState = { at = time(), windows = { "CharacterFrame", "FriendsFrame" } }
	inFight = false
	wow.Fire("PLAYER_ENTERING_WORLD", false, true)
	local want = client == "retail" and 1 or 0
	Check("restore calls ToggleCharacter only off Forever (a saved CharacterFrame)", calls == want, tostring(calls))
	Check("restore opens the other window", #opened == want + 1, table.concat(opened, ","))
	_G.ToggleCharacter = nil -- luacheck: ignore 121
end

-- The dev test's hook (bartaint winscan): the restore's own opener, by window name.
do
	opened = {}
	Check("the test hook exists", type(ns.ReloadOpenWindows) == "function" and type(ns.ReloadWindows) == "table")
	ns.ReloadOpenWindows({ windows = { "FriendsFrame" } })
	Check("the hook opens a window by name through the restore's code", #opened == 1, table.concat(opened, ","))
	Check("the list has a character window only off Forever", (function()
		for _, window in ipairs(ns.ReloadWindows) do if window[1] == "CharacterFrame" then return client == "retail" end end
		return client ~= "retail"
	end)())
end

-- ns.ShowPopup (padclose popup, run q97e3: a StaticPopup of ours closed with
-- WoW Forever's gamepad UI on got SetPreferredGamepadInteractTarget()
-- forbidden). Gamepad UI on: our own window, the game's popup never shown;
-- its buttons run OnAccept / OnCancel / OnAlt with (self, data), OnAccept true
-- keeps it up; the edit box, Enter and Escape as the game's; Hide / Visible;
-- a reload popup covered. Gamepad UI off: the game's popup, as before.
do
	inFight = false
	local pad = true
	_G.InputUtil = { IsGamepadUIEnabled = function() return pad end }
	local function Press(f, i) local b = f["button" .. i] return b:GetScript("OnClick")(b) end
	local got = {}
	StaticPopupDialogs.TEST_PAD = {
		text = "%s and %s", button1 = "A", button2 = "B", button3 = "C",
		OnAccept = function(self, data) got.accept = data return got.keep end,
		OnCancel = function(self, data) got.cancel = data end,
		OnAlt = function(self, data) got.alt = data end,
		OnShow = function(self, data) got.shown = data end,
		OnHide = function(self, data) got.hidden = data end,
		hideOnEscape = true, timeout = 0,
	}
	for k in pairs(popups) do popups[k]:Hide() end
	-- (As the game's: the dialog's name, then the frame.)
	StaticPopup_Visible = function(which) local d = StaticPopup_FindVisible(which) if d then return which, d end end -- luacheck: ignore 121
	StaticPopup_Hide = function(which) local d = popups[which] if d then d:Hide() end end -- luacheck: ignore 121
	local f = ns.ShowPopup("TEST_PAD", "x", "y", 7)
	-- (Hide runs OnHide, as the game's does; the stand-in's doesn't.)
	local hide = f.Hide
	f.Hide = function(self)
		local was = self:IsShown()
		hide(self)
		local onHide = self:GetScript("OnHide")
		if was and onHide then onHide(self) end
	end
	Check("pad UI: our own window", f ~= nil and f == _G.CinematicPadPopup and f:IsShown())
	Check("pad UI: no game popup", not (popups.TEST_PAD and popups.TEST_PAD:IsShown()))
	Check("pad UI: text formatted", f.text:GetText() == "x and y", f.text:GetText())
	Check("pad UI: OnShow with data", got.shown == 7)
	Check("pad UI: three buttons", f.button1:IsShown() and f.button2:IsShown() and f.button3:IsShown())
	Check("pad UI: Visible finds it", ns.PopupVisible("TEST_PAD") == f)
	got.keep = true
	Press(f, 1)
	Check("pad UI: OnAccept true keeps it up", got.accept == 7 and f:IsShown())
	got.keep = nil
	Press(f, 1)
	Check("pad UI: OnAccept then gone, OnHide with data", not f:IsShown() and got.hidden == 7)
	ns.ShowPopup("TEST_PAD", "x", "y", 8)
	Press(f, 2)
	Check("pad UI: button 2 runs OnCancel", got.cancel == 8 and not f:IsShown())
	ns.ShowPopup("TEST_PAD", "x", "y", 9)
	Press(f, 3)
	Check("pad UI: button 3 runs OnAlt", got.alt == 9 and not f:IsShown())
	got.cancel = nil
	ns.ShowPopup("TEST_PAD", "x", "y", 10)
	f:GetScript("OnKeyDown")(f, "ESCAPE")
	Check("pad UI: Escape cancels (hideOnEscape)", got.cancel == 10 and not f:IsShown())
	ns.ShowPopup("TEST_PAD", "x", "y", 11)
	ns.HidePopup("TEST_PAD")
	Check("pad UI: HidePopup hides it", not f:IsShown() and ns.PopupVisible("TEST_PAD") == nil)
	-- An edit box popup, as the rename ones: OnShow fills the box, Enter keeps it.
	local typed
	StaticPopupDialogs.TEST_PAD_BOX = {
		text = "name", button1 = "OK", button2 = "Cancel", hasEditBox = true, maxLetters = 12,
		OnShow = function(self) self.editBox:SetText("hello") end,
		EditBoxOnEnterPressed = function(box)
			local p = box:GetParent()
			typed = p.data .. ":" .. box:GetText()
			p:Hide()
		end,
		timeout = 0,
	}
	ns.ShowPopup("TEST_PAD_BOX", nil, nil, "d")
	Check("pad UI: edit box shown", f.editBox:IsShown() and f:GetEditBox() == f.editBox)
	f.editBox:GetScript("OnEnterPressed")(f.editBox)
	Check("pad UI: Enter runs EditBoxOnEnterPressed (box, its popup's data)", typed == "d:hello" and not f:IsShown(), typed)
	if blocked then
		ns.ShowPopup("TEST_ONE")
		Check("pad UI: a reload popup's button covered", ns.ReloadCover():IsShown() and ns.ReloadCover().dialog == f)
		Press(f, 2)
		Check("pad UI: the cover goes with it", not ns.ReloadCover():IsShown())
	end
	pad = false
	local game = ns.ShowPopup("TEST_PAD", "x", "y", 12)
	Check("pad UI off: the game's popup", game ~= nil and game == popups.TEST_PAD and game:IsShown() and not f:IsShown())
	game:Hide()
	_G.InputUtil = nil
end

-- Every popup of ours whose button reloads is marked.
for _, which in ipairs({ "CINEMATIC_LANGUAGE_RELOAD", "CINEMATIC_DISTANCE_RELOAD", "CINEMATIC_SUPPORT_RELOAD", "CINEMATIC_LAYOUT_RELOAD",
	"CINEMATIC_BARS_RELOAD", "CINEMATIC_ADDON_RESET", "CINEMATIC_ADDON_RESET_ALL" }) do
	local info = StaticPopupDialogs[which]
	if info then
		Check(which .. " marked cineReload", info.cineReload ~= nil)
		Check(which .. " no bare ReloadUI", info.OnAccept ~= ReloadUI)
	else
		print("SKIP " .. which .. " (not made in the stand-in)")
	end
end

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)

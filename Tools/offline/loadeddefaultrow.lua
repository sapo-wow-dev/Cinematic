-- Advanced Frames > Loaded: the Default row's start (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/loadeddefaultrow.lua [forever|retail] < /dev/null
-- A new install's Default row starts In combat and Enemy target ticked, Always
-- off (Core.lua, after ns.EnsureTables). A player from before keeps their row
-- as it was: Always on to start with, nothing ticked.
-- PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212 431 432
local client = arg and arg[1] or "forever"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end

local function Rows(ns)
	local key = ns.EXTRA_DEFAULT_KEY
	return key, ns.IsCombatShowOn(key), ns.IsEnemyShowOn(key), ns.IsFriendlyShowOn(key), ns.db.addonDefaultAlways
end

-- 1: a new install (no saved settings).
CinematicDB = nil
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local key, combat, enemy, friendly, always = Rows(ns)
Check("taken for a new install", ns.newInstall == true, tostring(ns.newInstall))
Check("the Default row's key is there", key == "extradefault", tostring(key))
Check("new install: In combat ticked", combat == true, tostring(combat))
Check("new install: Enemy target ticked", enemy == true, tostring(enemy))
Check("new install: Friendly target not ticked", not friendly, tostring(friendly))
Check("new install: Always off", always == false, tostring(always))

-- 2: a player from before (settings saved, Default row never touched).
CinematicDB = { profile = "Mine", liveProfile = "Mine", plateNameFriendsV2 = true, cardsV1 = true,
	profiles = { Mine = { tintStrength = 0.5 } } }
local old = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local key2, combat2, enemy2, friendly2, always2 = Rows(old)
Check("player from before: not a new install", old.newInstall ~= true, tostring(old.newInstall))
Check("player from before: In combat as it was", not combat2, tostring(combat2))
Check("player from before: Enemy target as it was", not enemy2, tostring(enemy2))
Check("player from before: Friendly target as it was", not friendly2, tostring(friendly2))
Check("player from before: Always on as it was", always2 == true, tostring(always2))
Check("player from before: row not written", old.db.combatShow[key2] == nil and (old.db.enemyShow or {})[key2] == nil)

-- 3: Reset addon (what it leaves: resetKept), then the welcome window's Agree, which
-- starts "My setup" from the defaults. The row must survive it (it was lost: the seed
-- went into the profile live at first load, and My setup, made from the defaults, had
-- none). Then the row as saved and reloaded: switched away from and back.
do
	local ns3, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
		rawset(_G, "CinematicDB", { resetKept = true })
		rawset(_G, "CinematicCharDB", nil)
		rawset(_G, "InputUtil", { IsGamepadUIEnabled = function() return false end })
		rawset(_G, "GamepadMode", nil)
	end)
	C_EditMode = C_EditMode or {}
	C_EditMode.GetLayouts = function() return { layouts = {}, activeLayout = 1 } end
	C_ChatBubbles = C_ChatBubbles or {}
	C_ChatBubbles.GetAllChatBubbles = function() return {} end
	C_Texture = C_Texture or {}
	C_Texture.GetAtlasInfo = function() return { width = 44, height = 44 } end
	for _, m in ipairs({ "SetFrameStrata", "SetAtlas", "SetDesaturated", "SetAlpha", "SetVertexColor",
		"SetBackdropColor", "SetBackdropBorderColor", "SetBackdrop" }) do
		local was = wow.Methods[m]
		wow.Methods[m] = function(self, ...) if was then pcall(was, self, ...) end end
	end
	wow.Methods.Click = function(self, button)
		local fn = self:GetScript("OnClick")
		if fn then fn(self, button or "LeftButton") end
	end
	InCombatLockdown = function() return false end
	ns3.ShowPopup = function() end
	ns3.AskModulesReload = function() return true end
	ns3.Print = function() end
	local k3 = ns3.EXTRA_DEFAULT_KEY
	Check("reset: taken for a new install", ns3.newInstall == true, tostring(ns3.newInstall))
	local W = ns3.WelcomeForever
	W.Show()
	if W.Page() == 0 then (W.Buttons()):Click() end -- (Agree)
	Check("reset: the welcome window agreed, on page 1", W.Page() == 1, tostring(W.Page()))
	Check("reset: the player's own profile is live", ns3.ActiveProfile() ~= "Blank Slate", tostring(ns3.ActiveProfile()))
	Check("reset, after Agree: In combat ticked", ns3.IsCombatShowOn(k3) == true, tostring(ns3.IsCombatShowOn(k3)))
	Check("reset, after Agree: Enemy target ticked", ns3.IsEnemyShowOn(k3) == true, tostring(ns3.IsEnemyShowOn(k3)))
	Check("reset, after Agree: Always off", ns3.db.addonDefaultAlways == false, tostring(ns3.db.addonDefaultAlways))
	-- Saved with the profile, then loaded back (a switch away and back, as a login does).
	local mine = ns3.ActiveProfile()
	ns3.SaveProfile()
	ns3.SetProfile("Blank Slate")
	ns3.SetProfile(mine)
	Check("reset, profile loaded back: In combat ticked", ns3.IsCombatShowOn(k3) == true, tostring(ns3.IsCombatShowOn(k3)))
	Check("reset, profile loaded back: Enemy target ticked", ns3.IsEnemyShowOn(k3) == true, tostring(ns3.IsEnemyShowOn(k3)))
	Check("reset, profile loaded back: Always off", ns3.db.addonDefaultAlways == false, tostring(ns3.db.addonDefaultAlways))
end

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
-- luacheck: pop

-- The confirm before the Respect boxes' Your game options and the NPC names dropdown change the
-- game's own settings (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/gamesettingask.lua <forever|retail>
-- 2026-12-17, the user: "we need these warnings for the game settings toggles we have in nameplates and
-- names" (as Game class color's "Change your game setting?"). ns.AskGameSetting(text, apply): the
-- popup says the words, apply runs on Accept only. Then every Your game options box on the page: a
-- click asks, the box and the game's setting stay as they were till Accept, Accept writes it, and
-- no Accept (Cancel) leaves it. Says PASS or FAIL per check; exit 1 on any FAIL.
-- luacheck: push ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
-- (The game's settings as plain values: every one reads 1 till written.)
local cvars = setmetatable({}, { __index = function() return "1" end })
local ns = dofile("Tools/offline/load.lua")(client, nil, function()
	rawset(_G, "CinematicDB", { loadQoL = true, resetKept = true })
	C_CVar = {
		SetCVar = function(name, value) cvars[name] = tostring(value) end,
		GetCVar = function(name) return cvars[name] end,
		GetCVarDefault = function() return "1" end,
	}
	SetCVar = function(name, value) return C_CVar.SetCVar(name, value) end
	GetCVar = function(name) return cvars[name] end
	InCombatLockdown = function() return false end
end)
local failed = 0
local function Check(ok, text, detail)
	print((ok and "PASS " or "FAIL ") .. text .. ((not ok and detail) and (" [" .. detail .. "]") or ""))
	if not ok then failed = failed + 1 end
end
if ns.MakeLazyPages then ns.MakeLazyPages("game setting ask test") end

local keptPopup = ns.ShowPopup
local which, shown, apply
ns.ShowPopup = function(name, text, _, data) which, shown, apply = name, text, data end
local function Reset() which, shown, apply = nil, nil, nil end

-- 1. The helper.
Check(type(ns.AskGameSetting) == "function", "ns.AskGameSetting exists")
local ran = false
ns.AskGameSetting("Words here.", function() ran = true end)
Check(which == "CINEMATIC_GAME_SETTING", "it shows the one game-setting dialog (" .. tostring(which) .. ")")
Check(shown and shown:find("Change your game setting?", 1, true) and shown:find("Words here.", 1, true) and true or false,
	"the popup has the title and the words")
Check(ran == false, "nothing applied before Accept")
local info = StaticPopupDialogs.CINEMATIC_GAME_SETTING
Check(info and info.text == "%s" and info.button1 and info.button2 and true or false, "the dialog has Accept and Cancel")
info.OnAccept(nil, apply)
Check(ran == true, "Accept applies")

-- 2. The page's boxes: Nameplates and Names tabs have Your game options.
ns.OpenOptions("Nameplates")
local follow = ns.follow
-- (The boxes are laid out while their Respect box is ticked.)
for _, items in pairs(follow.edits or {}) do if items.layout then items.layout(true) end end
local clicked = 0
for key, items in pairs(follow and follow.edits or {}) do
	for _, item in ipairs(items) do
		if item.check and item.cvar and item.check:IsShown() and item.check:IsEnabled() then
			Reset()
			local cvar = item.cvar
			local was = follow.IsOn(cvar)
			local liveWas = GetCVar(cvar)
			item.check:SetChecked(not was) -- (the click's own flip)
			local onClick = item.check:GetScript("OnClick")
			onClick(item.check)
			clicked = clicked + 1
			local name = ("%s / %s"):format(key, item.spec.label)
			Check(which == "CINEMATIC_GAME_SETTING" and shown and shown:find(item.spec.label, 1, true) and true or false,
				name .. ": the click asks, naming it")
			Check(item.check:GetChecked() == was and GetCVar(cvar) == liveWas, name .. ": box and setting unchanged before Accept")
			-- Cancel: apply never called, still as it was.
			Reset()
			item.check:SetChecked(not was)
			onClick(item.check)
			Check(item.check:GetChecked() == was and follow.IsOn(cvar) == was, name .. ": Cancel leaves it as it was")
			Reset()
			item.check:SetChecked(not was)
			onClick(item.check)
			apply()
			Check(follow.IsOn(cvar) == (not was) and item.check:GetChecked() == (not was), name .. ": Accept writes it",
				("%s was %s, now live %s, reads %s, box %s"):format(cvar, tostring(was), tostring(GetCVar(cvar)),
				tostring(follow.IsOn(cvar)), tostring(item.check:GetChecked())))
			follow.SetGame(cvar, was)
		end
	end
end
Check(clicked > 0, "at least one Your game options box found and clicked (" .. clicked .. ")")

ns.ShowPopup = keptPopup
print(("gamesettingask %s: %d fail"):format(client, failed))
print(failed == 0 and "ALL PASS" or "FAILED")
os.exit(failed == 0 and 0 or 1)
-- luacheck: pop

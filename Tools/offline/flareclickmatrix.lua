-- Support/FlareUI.lua's health bar click button at a fight's start (offline,
-- Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/flareclickmatrix.lua < /dev/null
-- Says PASS or FAIL per check.

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local show = "combat"
local ns, wow = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function()
	rawset(_G, "FlareUI", { Visibility = { GetShow = function() return show end } })
end)
wow.Fire("ADDON_LOADED", "FlareUI")

local alpha, shown, placed = 0, false, nil
local bar = {
	IsVisible = function() return true end,
	GetRect = function() return 100, 50, 220, 16 end,
	GetEffectiveScale = function() return UIParent:GetEffectiveScale() end,
	GetEffectiveAlpha = function() return alpha end,
	GetFrameLevel = function() return 20 end,
}
local button = {
	SetFrameLevel = function() end,
	ClearAllPoints = function() placed = nil end,
	SetPoint = function(_, _, _, _, x, y) placed = { x, y } end,
	SetSize = function(_, w, h) placed[3], placed[4] = w, h end,
	Show = function() shown = true end,
	Hide = function() shown = false end,
}
rawset(_G, "FlareUI_Resource_health", bar)
rawset(_G, "FlareUI_ResourceHealthClick", button)

-- (The bar as the frames pass has it: a row's key is looked up by its entry.)
ns.managed = { { frame = bar, name = "FlareUI_Resource_health", group = "prd" } }
local function Key(state) -- (the row's own key, as the game saves it: "hide", "show" or none)
	ns.db.frameForce.prd = state
	ns.RefreshFrameForce()
end

local faded, cine, stays, ticked, keptUp, lockdown = true, true, true, true, false, false
ns.IsFaded = function() return faded end
ns.IsCineModeOn = function() return cine end
ns.StaysInCombat = function() return stays end
ns.IsCombatShowOn = function() return ticked end
ns.KeepYourFrameUp = function() return keptUp end
rawset(_G, "InCombatLockdown", function() return lockdown end)

local function Pull(setup)
	alpha, shown, placed, show = 0, false, nil, "combat"
	faded, cine, stays, ticked, keptUp, lockdown = true, true, true, true, false, false
	Key(nil)
	if setup then setup() end
	wow.Fire("PLAYER_REGEN_DISABLED")
end

Pull()
Check("1 faded bar that comes up in fights: button shown", shown)
Check("1b over the bar", placed and placed[1] == 100 and placed[2] == 50 and placed[3] == 220 and placed[4] == 16)
Pull(function() ticked = false end)
Check("2 row not shown in fights: button stays off", not shown)
Pull(function() ticked, keptUp = false, true end)
Check("3 kept up by your health in fights: shown", shown)
Pull(function() ticked, stays = false, false end)
Check("4 CineMode left in fights: shown", shown)
Pull(function() ticked, cine = false, false end)
Check("5 CineMode off: shown", shown)
Pull(function() Key("hide") end)
Check("6 row hidden by you: stays off", not shown)
Pull(function() Key("hide") shown = true end)
Check("6b row hidden by its key, button left on over the faded bar: hidden", not shown)
Pull(function() Key("show") ticked = false end)
Check("6c row shown by its key, though not shown in fights: shown", shown)
Pull(function() Key("hide") cine = false end)
Check("6d hidden by its key with CineMode off: stays off", not shown)
Pull(function() show = "never" end)
Check("7 FlareUI's own Never: stays off", not shown)
Pull(function() faded = false end)
Check("8 bar not ours to fade: left alone", not shown)
Pull(function() lockdown = true end)
Check("9 already locked: nothing done", not shown)
Pull(function() ticked, shown = false, true end)
Check("10 not coming up, button left on over a faded bar: hidden", not shown)
Pull(function() ticked, shown, alpha = false, true, 1 end)
Check("11 not coming up, bar in view: button left as FlareUI had it", shown)

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)

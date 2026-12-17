-- Support/FlareUI.lua's plate support (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/flareuiplatesupport.lua < /dev/null
-- A stand-in FlareUI with its Nameplates module (byUnit, Claim, standDown) and a
-- game plate whose only unit field is unitToken (WoW Forever: q8167, namePlateUnitToken is nil there):
--   1 the holder gets Cinematic's alpha from the plate hook and is counted hidden
--   2 an alpha of 1 gives it back (no fade of ours)
--   3 a plate FlareUI doesn't hold: nothing set, not hidden
--   4 FlareUI standing down: nothing set, not hidden
--   5 NP.Claim run later (the retry, reclaim pass, queued claims) refreshes that plate's alpha
--   6 a secret or non-string unit: no error, nothing set
-- Says PASS or FAIL per check.

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local ns, wow = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function()
	rawset(_G, "FlareUI", { Nameplates = { byUnit = {}, Claim = function() end } })
end)
local np = _G.FlareUI.Nameplates

local plates = {}
local function NewPlate(unit)
	local plate = CreateFrame("Frame")
	plate.unitToken = unit
	local holder = CreateFrame("Frame", nil, plate)
	plates[unit] = plate
	return plate, holder
end
rawset(C_NamePlate, "GetNamePlateForUnit", function(unit) return plates[unit] end)

local plate, holder = NewPlate("nameplate1")
np.byUnit.nameplate1 = { gamePlate = plate, holder = holder }
local other = NewPlate("nameplate2") -- (a plate FlareUI doesn't hold)

local refreshed = {}
local realRefresh = ns.RefreshPlateAlpha
ns.RefreshPlateAlpha = function(p) refreshed[#refreshed + 1] = p end
ns.db.enabled = true

-- (The stand-in's hooksecurefunc only notes a hook: this one runs it after the original, as the game's does.)
rawset(_G, "hooksecurefunc", function(target, name, hook)
	local orig = target[name]
	target[name] = function(...)
		local out = orig(...)
		hook(...)
		return out
	end
end)
wow.Fire("ADDON_LOADED", "FlareUI")
Check("0 the plate hook is set", type(ns.addonPlateAlpha) == "function" and type(ns.addonPlateHidden) == "function")

ns.addonPlateAlpha(plate, 0.3)
Check("1 the holder carries Cinematic's alpha", holder.cinematicPlateAlpha == 0.3, tostring(holder.cinematicPlateAlpha))
Check("1b counted hidden under FlareUI's", ns.addonPlateHidden(plate) == true)

ns.addonPlateAlpha(plate, 1)
Check("2 alpha 1: no fade of ours", holder.cinematicPlateAlpha == nil, tostring(holder.cinematicPlateAlpha))

ns.addonPlateAlpha(other, 0.2)
Check("3 a plate FlareUI doesn't hold: not hidden", not ns.addonPlateHidden(other))

np.standDown = true
holder.cinematicPlateAlpha = nil
ns.addonPlateAlpha(plate, 0.3)
Check("4 FlareUI standing down: nothing set, not hidden", holder.cinematicPlateAlpha == nil and not ns.addonPlateHidden(plate))
np.standDown = nil

np.Claim("nameplate1")
Check("5 NP.Claim run later refreshes that plate's alpha", #refreshed == 1 and refreshed[1] == plate, #refreshed)

local ok = pcall(ns.addonPlateAlpha, { unitToken = 5 }, 0.3)
Check("6 a non-string unit: no error", ok)

ns.RefreshPlateAlpha = realRefresh
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)

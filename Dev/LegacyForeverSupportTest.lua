-- Legacy Forever's ready recipe (Tools/addon-kit/addons/LegacyForever.md):
-- its "Legacy" tracker section up in the column ForeverTrackerCompanion with
-- one challenge tracked. The addon kit's stages call r:AddonReady first.
-- Dev copy only.
local _, ns = ...

local ADDON = "LegacyForever"

local function Api()
	local holder = _G.LegacyForever
	return type(holder) == "table" and type(holder.API) == "table" and holder.API or nil
end

local function Column() return _G.ForeverTrackerCompanion end

-- The first unfinished target in the zone you stand in (its public API).
local function FirstTarget()
	local api = Api()
	if not api then return nil end
	local ok, list = pcall(api.Targets)
	local first = ok and type(list) == "table" and list[1]
	return first and first.key or nil
end

local function IsTracked(key)
	local ok, tracked = pcall(Api().IsTracked, key)
	return ok and tracked == true
end

ns.TestKit.DefineAddonReady(ADDON, {
	about = "Legacy Forever's Legacy section shown in its tracker column, with a challenge tracked",
	ready = function()
		if not Api() then return false, "Legacy Forever isn't loaded (Forever only)" end
		local column = Column()
		if not column then return false, "its tracker column (ForeverTrackerCompanion) isn't made yet" end
		if not ns.Flag(column:IsShown()) then
			return false, "its tracker column is hidden: nothing is tracked, or Settings > AddOns > Legacy Forever > Objective tracker is off"
		end
		return true
	end,
	make = function(r)
		local db = _G.LegacyForeverDB
		if type(db) == "table" and db.showTracker == false then
			r:Keep("lfShowTracker", false)
			db.showTracker = true
			r:Log("turned its Objective tracker setting on for the run")
		end
		local key = FirstTarget()
		if not key then
			r:Log("no unfinished Legacy target in this zone to track: stand in a zone that has one")
			return
		end
		if not IsTracked(key) then
			r:Keep("lfTracked", key)
			pcall(Api().SetTracked, key, true)
			r:Log("tracked Legacy target " .. key .. " for the run")
			r:Sleep(1)
		end
	end,
	putBack = function(extra)
		local said = {}
		if extra.lfTracked and Api() then
			pcall(Api().SetTracked, extra.lfTracked, false)
			said[#said + 1] = "its tracked challenge untracked again"
		end
		if extra.lfShowTracker == false and type(_G.LegacyForeverDB) == "table" then
			_G.LegacyForeverDB.showTracker = false
			said[#said + 1] = "its Objective tracker setting put back off"
		end
		return #said > 0 and table.concat(said, "; ") or nil
	end,
	guide = {
		"Stand in a zone with unfinished Legacy challenges (Dun Morogh worked; Ironforge has none). Leave the world map closed.",
	},
})

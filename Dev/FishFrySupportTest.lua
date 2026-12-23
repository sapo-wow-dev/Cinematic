-- FishFry's ready recipe (Support/FishFry.lua): no test of its own yet.
-- Its bar (FishFryActionBar) shows with a pole equipped or in the Forced On
-- visibility mode; its Guide opens through FishFry.UI:ShowGuide. Loot lines and
-- the cast timer need a real cast or loot (Tools/addon-kit/addons/FishFry.md).
-- Dev copy only.
local _, ns = ...

local function UI()
	local ff = rawget(_G, "FishFry")
	return type(ff) == "table" and type(ff.UI) == "table" and ff.UI or nil, ff
end

-- Ready: its bar made and shown (a pole, or Forced On).
ns.TestKit.DefineAddonReady("FishFry", {
	about = "its action bar forced on and its Guide window open (loot lines and the cast timer come with a real cast)",
	ready = function()
		local ui, ff = UI()
		if not (ui and type(ff.db) == "table") then return false, "it hasn't set up yet (after login)" end
		local bar = _G.FishFryActionBar
		if not (bar and bar:IsShown()) then return false, "its action bar isn't shown" end
		if not (ui.guide and ui.guide:IsShown()) then return false, "its Guide window is closed" end
		return true
	end,
	make = function(r)
		local ui, ff = UI()
		if not (ui and type(ff.db) == "table") then return end
		if InCombatLockdown() then return end -- (it refuses visibility changes in combat)
		ff.db.bar = ff.db.bar or {}
		r:Keep("fishFryMode", ff.db.bar.visibilityMode or false)
		if ui.SetBarVisibilityMode then ui:SetBarVisibilityMode("FORCED_ON") end
		if not ui.bar and ui.CreateActionBar then pcall(ui.CreateActionBar, ui) end
		if ui.RefreshBar then pcall(ui.RefreshBar, ui, "ADDON_TEST") end
		r:Log("FishFry's bar forced on (Forced On mode)")
		if not (ui.guide and ui.guide:IsShown()) then
			r:Keep("fishFryGuideWasShut", true)
			if ui.ShowGuide and pcall(ui.ShowGuide, ui, "guide") then r:Log("FishFry's Guide window opened") end
		end
	end,
	putBack = function(extra)
		local ui, ff = UI()
		if not (ui and type(ff.db) == "table") then return end
		local said = {}
		if extra.fishFryMode ~= nil and not InCombatLockdown() then
			ui:SetBarVisibilityMode(extra.fishFryMode or "AUTO_COLLAPSE")
			if ui.RefreshBar then pcall(ui.RefreshBar, ui, "ADDON_TEST") end
			said[#said + 1] = "FishFry's bar mode put back"
		end
		if extra.fishFryGuideWasShut and ui.guide then
			ui.guide:Hide()
			said[#said + 1] = "FishFry's Guide window closed again"
		end
		if #said > 0 then return table.concat(said, ", ") end
	end,
	guide = {
		"Equip a fishing pole, or cast near water, to see the cast timer and loot lines",
	},
})

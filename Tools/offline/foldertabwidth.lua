-- A picked folder tab with a switch of its own keeps its switch's room (Options.lua ns.FolderTabs),
-- also with a warning's "!" on it (ns.FolderTabs reads tab.warnExtra; the Cooldown Manager's
-- TabWarning used to set the width itself and drop the picked tab back under its switch: its
-- name read "U" under the toggle, 2026-12-16).
-- Run: python -I Tools/offline/run.py Tools/offline/foldertabwidth.lua forever
-- luacheck: ignore 111 112 113 121 122 212 431
local client = ... or "forever"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(wow)
	-- (the stand-in's GetWidth is always 100: this check keeps the widths it is given)
	wow.Methods.SetWidth = function(self, w) self._w = w end
	wow.Methods.SetSize = function(self, w) self._w = w end
	wow.Methods.GetWidth = function(self) return self._w or 100 end
end)
local parent = CreateFrame("Frame", nil, UIParent)
parent:SetSize(700, 400)
-- (FolderTabs returns panel, tabs, ShowTab)
local _, groupTabs, ShowTab = ns.FolderTabs(parent, { { "Essentials" }, { "Utility" }, { "Buffs" } }, function() end, nil, 628)
local utility = groupTabs[2]
utility:SetFlip("tabOn:test:utility")
ShowTab(2)
local picked = utility:GetWidth()
local text = math.ceil(utility.label:GetStringWidth())
Check("the picked tab has its switch's room", picked >= text + 40, picked .. " vs text " .. text)
utility.warnExtra, utility.warnShift = 10, -4
groupTabs.relayout()
Check("a warning adds its room, keeps the switch's", utility:GetWidth() >= picked + 10, utility:GetWidth())
groupTabs.relayout()
local again = utility:GetWidth()
groupTabs.relayout()
Check("laid out again, the width stays", utility:GetWidth() == again, utility:GetWidth() .. " vs " .. again)
-- A squeezed row (maxWidth too small for the padding): the switch still clears the name by 4.
local _, tight, ShowTight = ns.FolderTabs(parent, { { "Essentials" }, { "Utility" }, { "Buffs" } }, function() end, nil, 160)
local u = tight[2]
u:SetFlip("tabOn:test:tight")
ShowTight(2)
Check("squeezed row: the switch clears the name", u:GetWidth() >= math.ceil(u.label:GetStringWidth()) + 49, u:GetWidth() .. " vs text " .. math.ceil(u.label:GetStringWidth()))
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))

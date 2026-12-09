-- The tooltip's After look when No wait for says yes, on its first fill or a
-- later one (UI/TooltipParts.lua's OnUnitTooltip), every state (the audit
-- kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-09-tooltip-later-fill-fade.md):
--   python -I Tools/offline/run.py Tools/offline/tooltiplaterfillmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/tooltiplaterfillmatrix.lua forever --base <ref>
-- A quest mob (on Quest objective mobs) hovered: as a new unit (its first
-- fill), or right after a mob of its name that waits (a corpse), its quest
-- lines on a later fill. Fade in/out on (0.4 s) or off. Each cell, right
-- after the fill: "at once" (the After look now), "fades" (on its way: faded
-- out, then the After look, then in) or "waits" (the countdown).
-- The rule (the checkup 2026-12-09): a new unit's first look is the After
-- look at once; a later fill that turns it on goes there as the countdown's
-- end does, faded with Fade in/out on.
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local postCalls = {}
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	Enum = Enum or {}
	rawset(Enum, "TooltipDataType", { Item = 0, Spell = 1, Unit = 2 })
	TooltipDataProcessor = { AllTypes = "ALL", AddTooltipPostCall = function(kind, fn) postCalls[kind] = fn end }
end)
local db = ns.db
local onUnit = postCalls[Enum.TooltipDataType.Unit]
local left1 = UIParent:CreateFontString("GameTooltipTextLeft1")
_G.GameTooltipTextLeft1 = left1
local tip, lines = GameTooltip, 2
local quest = false
rawset(tip, "NumLines", function() return lines end)
rawset(tip, "GetUnit", function() return left1:GetText(), "mouseover" end)
rawset(tip, "GetTooltipData", function() return { type = Enum.TooltipDataType.Unit } end)
UnitExists = function(unit) return unit == "mouseover" end
ns.IsQuestMob = function() return quest end
db.enabled, db.handleTooltips, db.tooltipNoWaitQuest, db.tooltipFullAfter = true, true, true, 2
db.mouseover = true
db.tooltipShowLevelFirst, db.tooltipShowLevelLater = false, true -- (the columns differ: a countdown)
db.tooltipShowBorderFirst, db.tooltipShowBorderLater = false, true -- (and the look changes: a fade has something to do)

local function Fill(name, count, isQuest)
	quest = isQuest and true or false
	left1:SetText(name)
	lines = count
	onUnit(tip, { type = Enum.TooltipDataType.Unit })
end
local function Hover(name, count, isQuest)
	tip:Hide()
	local onHide = tip:GetScript("OnHide")
	if onHide then onHide(tip) end
	tip:SetOwner(UIParent)
	Fill(name, count, isQuest)
	tip:Show()
	local onShow = tip:GetScript("OnShow")
	if onShow then onShow(tip) end
end

local names = 0
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "tooltip-later-fill",
	fixed = { client = client },
	dims = {
		{ "fade", { "on", "off" } },
		{ "fill", { "first", "later", "carried" } },
	},
	cell = function(c)
		if ns.TooltipFadeCancel then ns.TooltipFadeCancel() end
		db.tooltipFadeTime = c.fade == "on" and 0.4 or 0
		names = names + 1
		local name = "Lashtail Raptor " .. names -- (a name of its own per cell: a new unit)
		if c.fill == "first" then
			Hover(name, 4, true)
		else
			Hover(name, 2, false) -- (a corpse of the name: waits)
			local after, _, countdown = ns.TooltipWaitState()
			if after or not countdown then return "the corpse didn't wait" end
			if c.fill == "later" then
				Fill(name, 4, true) -- (its quest lines on a later fill)
			else
				-- (Hidden and shown again at once by its owner, filled while
				-- hidden: the game carrying it on, tooltipnowait.lua's 12c.)
				tip:GetScript("OnHide")(tip)
				tip:Hide()
				tip:SetOwner(UIParent)
				Fill(name, 4, true)
				tip:Show()
				tip:GetScript("OnShow")(tip)
			end
		end
		local after, noWait, countdown = ns.TooltipWaitState()
		if after then return "at once" end
		if noWait and not countdown then return "fades" end
		return "waits"
	end,
	pins = {
		{ "fill=first", "at once" },
		{ "fill=later fade=off", "at once" },
		{ "fill=later fade=on", "fades" },
		{ "fill=carried", "at once" }, -- (hidden as it's filled: no fade to run)
	},
})
-- luacheck: pop

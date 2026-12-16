-- A later fill's No wait yes (UI/TooltipParts.lua's OnUnitTooltip) and the
-- tooltip's refills: the game's fill post-call must not refill the tooltip
-- again inside itself (the audit kit's matrix, Tools/offline/matrix.lua; fix
-- card Tools/audits/2026-12-09-tooltip-later-fill-refill.md):
--   python -I Tools/offline/run.py Tools/offline/tooltiprefillmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/tooltiprefillmatrix.lua forever --base <ref>
-- A quest mob hovered right after a corpse of its name (it waits; its Level
-- line taken out as it shows, or none taken out), then its quest lines on a
-- later fill: No wait says yes. Fade in/out on (0.4 s, run to its end) or
-- off. Each cell: the look right after the fill ("at once", "fades"), the
-- refills made inside the game's fill ("nested N": a refill inside the
-- post-call runs every addon's post-call again, Questie's lines twice; the
-- game just filled it, so none is needed), the refills after (from the
-- fade's end, "after N") and the Level line once it's all done ("level
-- shown" / "level cut": the After column shows it).
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local postCalls = {}
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	Enum = Enum or {}
	LEVEL = "Level"
	rawset(Enum, "TooltipDataType", { Item = 0, Spell = 1, Unit = 2 })
	TooltipDataProcessor = { AllTypes = "ALL", AddTooltipPostCall = function(kind, fn) postCalls[kind] = fn end }
	-- (The tooltip's hooks run, as the game's: its Show hook runs the cut
	-- waiting for the show. The stand-in's hooksecurefunc runs none.)
	local hook = hooksecurefunc
	hooksecurefunc = function(t, name, fn)
		if t ~= GameTooltip then return hook(t, name, fn) end
		local old = t[name]
		rawset(t, name, function(...)
			old(...)
			fn(...)
		end)
	end
end)
local db = ns.db
local onUnit = postCalls[Enum.TooltipDataType.Unit]
local MAX = 6
local left = {}
for i = 1, MAX do
	left[i] = UIParent:CreateFontString("GameTooltipTextLeft" .. i)
	_G["GameTooltipTextLeft" .. i] = left[i]
	local right = UIParent:CreateFontString("GameTooltipTextRight" .. i)
	_G["GameTooltipTextRight" .. i] = right
end
local tip = GameTooltip
local texts, quest = {}, false
local now, alpha = 0, 1
GetTime = function() return now end
rawset(tip, "NumLines", function() return #texts end)
rawset(tip, "GetUnit", function() return left[1]:GetText(), "mouseover" end)
rawset(tip, "GetTooltipData", function() return { type = Enum.TooltipDataType.Unit } end)
rawset(tip, "SetAlpha", function(_, a) alpha = a end)
rawset(tip, "GetAlpha", function() return alpha end)
UnitExists = function(unit) return unit == "mouseover" end
UnitCanAttack = function() return false end
UnitIsPlayer = function() return false end
UnitGUID = function() return "Creature-0-1-2-3-4-555" end -- (a friendly NPC: its level is Level's)
ns.IsQuestMob = function() return quest end
db.enabled, db.handleTooltips, db.tooltipNoWaitQuest, db.tooltipFullAfter = true, true, true, 2
db.mouseover = true
db.tooltipShowBorderFirst, db.tooltipShowBorderLater = false, true -- (the columns differ: a countdown)
db.tooltipShowLevelLater = true

-- The game's fill: the lines set from scratch, then the post-call.
local depth, nested, after = 0, 0, 0
local function Fill()
	for i = 1, MAX do
		left[i]:SetText(texts[i])
		if texts[i] then left[i]:Show() else left[i]:Hide() end
	end
	depth = depth + 1
	onUnit(tip, { type = Enum.TooltipDataType.Unit })
	depth = depth - 1
end
rawset(tip, "RefreshData", function()
	if depth > 0 then nested = nested + 1 else after = after + 1 end
	Fill()
end)
local function Set(name, isQuest)
	quest = isQuest and true or false
	texts = { name, "Level 10 Beast" }
	if isQuest then
		texts[3], texts[4] = "Lashtail Hunt", " - Lashtail Raptor slain: 0/8"
	end
end
local function Show()
	tip:Show()
	local onShow = tip:GetScript("OnShow")
	if onShow then onShow(tip) end
end

-- The fader runs to its end: the frames shown with an OnUpdate, but for
-- those shown so from the load (none of the tooltip's).
local idle = {}
for _, frame in ipairs(wow.frames) do
	if frame:IsShown() and frame:GetScript("OnUpdate") then idle[frame] = true end
end
local function RunFades()
	for _ = 1, 4 do
		now = now + 1
		for _, frame in ipairs(wow.frames) do
			local fn = not idle[frame] and frame:IsShown() and frame:GetScript("OnUpdate")
			if fn then fn(frame, 1) end
		end
	end
end

local names = 0
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "tooltip-later-fill-refill",
	fixed = { client = client },
	dims = {
		{ "fade", { "on", "off" } },
		{ "level", { "cut", "shown" } }, -- (the On first hover column's Level row)
	},
	cell = function(c)
		if ns.TooltipFadeCancel then ns.TooltipFadeCancel() end
		db.tooltipFadeTime = c.fade == "on" and 0.4 or 0
		db.tooltipShowLevelFirst = c.level == "shown"
		names = names + 1
		local name = "Lashtail Raptor " .. names -- (a name of its own per cell: a new unit)
		now = now + 10
		tip:Hide()
		local onHide = tip:GetScript("OnHide")
		if onHide then onHide(tip) end
		tip:SetOwner(UIParent)
		Set(name, false) -- (a corpse of the name: waits)
		Fill()
		Show()
		local revealed, _, countdown = ns.TooltipWaitState()
		if revealed or not countdown then return "the corpse didn't wait" end
		nested, after = 0, 0
		Set(name, true)
		Fill() -- (its quest lines on a later fill)
		local look
		revealed, _, countdown = ns.TooltipWaitState()
		look = revealed and "at once" or (not countdown and "fades") or "waits"
		RunFades()
		local level = left[2]:GetText() == "Level 10 Beast" and left[2]:IsShown() and "level shown" or "level cut"
		return ("%s nested %d after %d %s"):format(look, nested, after, level)
	end,
	pins = {
		{ "fade=off", "at once nested 0 after 0 level shown" },
		{ "fade=on level=cut", "fades nested 0 after 1 level shown" },
		{ "fade=on level=shown", "fades nested 0 after 0 level shown" },
	},
})
-- luacheck: pop

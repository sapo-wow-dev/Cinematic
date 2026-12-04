-- The quest stand-in's rebuilds (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/queststandinrebuild.lua
-- "Show just that quest" draws a stand-in for a shown quest the tracker had
-- no room for (UI/QuestStandIn.lua). It rebuilt every 0.2 s with nothing
-- changed: with the frames pass at ~5 a second, nearly every pass, each one
-- reading the quest log's objectives (new tables) and building strings and
-- closures (quest tracker focus 0.8 -> 7.6 KB/s, /perf 2026-12-03). Now
-- only on a change, and every 2 s anyway. Checked here, on a stand-in
-- tracker with one drawn quest and one not drawn, 100 passes 0.18 s apart
-- (18 s): how many rebuilds and how much garbage with nothing changing;
-- that each change still rebuilds at once (the quest log, the quests, where
-- it goes, the model block moved, the scale); the same copies drawn; and a
-- failed build tried again next pass, as before. PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 142 143
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end

-- The game, as little as the stand-in reads.
local now = 100
GetTime = function() return now end
issecretvalue = nil
wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
local handlers = {}
local function Noop() end
local Frame = {}
Frame.__index = function(self, key)
	-- (Methods are capitalized: any other missing one does nothing; a missing
	-- field, like scale, is nil.)
	return Frame[key] or (type(key) == "string" and key:find("^%u") and Noop) or nil
end
function Frame.New(fields)
	local f = setmetatable(fields or {}, Frame)
	f.rect = f.rect or { 0, 0, 100, 20 }
	return f
end
function Frame:GetRect() return self.rect[1], self.rect[2], self.rect[3], self.rect[4] end
function Frame:GetEffectiveScale() return self.scale or 1 end
function Frame:GetEffectiveAlpha() return 1 end
function Frame:IsVisible() return self.shown ~= false end
function Frame:IsShown() return self.shown ~= false end
function Frame:Show() self.shown = true end
function Frame:Hide() self.shown = false end
function Frame:GetFrameStrata() return "MEDIUM" end
function Frame:GetFrameLevel() return 5 end
function Frame:GetRegions() return end
function Frame:GetObjectType() return "Texture" end
function Frame:GetFont() return "font", 12, "" end
function Frame:GetText() return self.text end
function Frame:SetText(t) self.text = t end
function Frame:GetJustifyH() return "LEFT" end
function Frame:CanWordWrap() return true end
function Frame:GetShadowColor() return 0, 0, 0, 1 end
function Frame:GetShadowOffset() return 1, -1 end
function Frame:GetDrawLayer() return "ARTWORK" end
function Frame:GetTextColor() return 1, 1, 1, 1 end
function Frame:GetAlpha() return 1 end
function Frame:GetStringHeight() return 12 end
local made = { textures = 0, texts = 0 }
function Frame:CreateTexture() made.textures = made.textures + 1 return Frame.New() end
function Frame:CreateFontString() made.texts = made.texts + 1 return Frame.New() end
function Frame:RegisterEvent(event) handlers[event] = self end
function Frame:SetScript(kind, fn) if kind == "OnEvent" then self.onEvent = fn end end
CreateFrame = function() return Frame.New() end
UIParent = Frame.New()
local function Fire(event)
	local f = handlers[event]
	if f and f.onEvent then f.onEvent(f, event) end
end

local objectiveReads = 0
C_QuestLog = {
	GetTitleForQuestID = function(id) return "Quest " .. id end,
	IsComplete = function() return false end,
	GetQuestObjectives = function()
		objectiveReads = objectiveReads + 1
		return { { text = "0/8 Wolves slain", finished = false }, { text = "Find the cave", finished = true } }
	end,
}
local block = Frame.New({ rect = { 10, 500, 200, 40 } })
block.HeaderText = Frame.New({ rect = { 10, 525, 200, 15 }, text = "Quest 1" })
block.usedLines = { Frame.New({ rect = { 10, 505, 200, 14 } }) }
block.usedLines[1].Text = Frame.New({ rect = { 20, 505, 190, 14 } })
local usedQuests = { [1] = block }
QuestObjectiveTracker = { usedBlocks = { quests = usedQuests } }
local tracker = Frame.New()

local ns = { profiling = false }
ns.Reachable = function() return true end
ns.Flag = function(v) return v end
ns.ProfileCount = Noop
assert(loadfile("Tools/offline/timedstubs.lua"))(ns)
local chunk = assert(loadfile("UI/QuestStandIn.lua"))
chunk("Cinematic", ns)
-- luacheck: pop

local quests = { 2 }
local function Pass(below)
	now = now + 0.18
	return ns.QuestStandIn(tracker, quests, below)
end

-- Nothing changing: 100 passes.
Check(Pass(400) == true, "a stand-in drawn for the quest the tracker didn't draw")
local textsAfterFirst = made.texts
objectiveReads = 0
collectgarbage("collect")
collectgarbage("stop")
local kb0 = collectgarbage("count")
for _ = 1, 100 do Pass(400) end
local kb = collectgarbage("count") - kb0
collectgarbage("restart")
Check(objectiveReads <= 10, ("100 passes over 18 s, nothing changing: %d rebuilds (the old code: 50, 87 KB), 10 at most"):format(
	objectiveReads))
Check(kb < 15, ("their garbage: %.1f KB (under 15)"):format(kb))
Check(made.texts == textsAfterFirst, ("no new copies made (%d texts)"):format(made.texts))

-- Each change: rebuilt on the next pass.
local function RebuildsOn(what, change, below)
	Pass(below or 400) Pass(below or 400) -- (settled)
	objectiveReads = 0
	change()
	Pass(below or 400)
	-- (A rebuild reads each shown quest's objectives once.)
	Check(objectiveReads == #quests, ("%s: rebuilt at once (%d reads, %d quests)"):format(what, objectiveReads,
		#quests))
end
RebuildsOn("the quest log changed (QUEST_LOG_UPDATE)", function() Fire("QUEST_LOG_UPDATE") end)
RebuildsOn("the watch list changed (QUEST_WATCH_LIST_CHANGED)", function() Fire("QUEST_WATCH_LIST_CHANGED") end)
RebuildsOn("another quest shown", function() quests[1] = 3 end)
RebuildsOn("a second quest shown", function() quests[2] = 4 end)
RebuildsOn("the model block moved", function() block.rect = { 10, 480, 200, 40 } end)
RebuildsOn("the tracker's scale changed", function() tracker.scale = 0.9 end)
Pass(400) Pass(400)
objectiveReads = 0
Pass(380)
Check(objectiveReads == 2, ("where it goes moved (below): rebuilt at once (%d, two quests)"):format(objectiveReads))

-- The model block back in the game's pool (out of usedBlocks, hidden): a
-- build then fails, is tried again next pass (as before), and hides it.
usedQuests[1] = nil
block.shown = false
Check(Pass(380) == false and ns.questStandInProblem == "no drawn quest to copy",
	"no model: not drawn, the reason kept (" .. tostring(ns.questStandInProblem) .. ")")
usedQuests[1] = block
block.shown = true
objectiveReads = 0
Check(Pass(380) == true and objectiveReads == 2, "the model back: drawn again on the next pass")

print(failed == 0 and "ALL PASSED" or (failed .. " FAILED"))

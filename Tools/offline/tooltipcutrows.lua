-- /cine debug tooltipcut's row reading (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/tooltipcutrows.lua < /dev/null
-- The labels step's first version joined the rows with " / " and split them
-- again on "/": a quest objective's "4/15" broke the split, and its pattern
-- read every other row (audit 2026-12-04). Now the rows stay apart. Checks the
-- rows read, the blank count (shown rows with no text or spaces only; a hidden
-- row isn't one), and the same-rows compare. Says PASS or FAIL per check.
local ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc")

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local T = ns.TooltipCutTestRows
Check("the test's row helpers are there", type(T) == "table" and type(T.Rows) == "function")
if type(T) ~= "table" then
	print("1 FAILED")
	return
end

local lines = {}
for i = 1, 8 do
	-- (Made here: the stand-in game answers a stub for a name it doesn't know.)
	lines[i] = UIParent:CreateFontString("GameTooltipTextLeft" .. i)
	_G["GameTooltipTextLeft" .. i] = lines[i]
end
local count = 0
local tip = CreateFrame("GameTooltip", "CineTestCutTip", UIParent)
tip.NumLines = function() return count end
-- texts: a string, "" (blank), " " (spaces), false = hidden
local function Fill(texts)
	count = #texts
	for i = 1, 8 do
		local t = texts[i]
		if t == false then
			lines[i]:SetText(nil)
			lines[i]:Hide()
		else
			lines[i]:SetText(t ~= "" and t or nil)
			lines[i]:Show()
			if t == " " then lines[i]:SetText(" ") end
		end
	end
	return T.Rows(tip)
end

local quest = Fill({ "Defias Smuggler", "Level 12", "Humanoid", "The People's Militia", "4/15 Defias Smuggler slain",
	"Red Leather Bandanas", "0/15 Red Leather Bandana" })
Check("7 rows read, the 4/15 objective whole", #quest == 7 and quest[5].text == "4/15 Defias Smuggler slain",
	T.Joined(quest))
Check("no blank rows", T.Blanks(quest) == 0, T.Blanks(quest))

local gap = Fill({ "Defias Smuggler", "Level 12", "", "Humanoid", " ", "4/15 Defias Smuggler slain" })
Check("a blank row and a spaces-only row: 2 blanks", T.Blanks(gap) == 2, T.Blanks(gap))
local hidden = Fill({ "Defias Smuggler", "Level 12", false, "Humanoid" })
Check("a hidden emptied row isn't a blank one", T.Blanks(hidden) == 0, T.Blanks(hidden))
Check("a hidden row isn't shown: 3 shown", select(2, T.Joined(hidden):gsub(" | ", "")) == 2, T.Joined(hidden))

local a = Fill({ "Defias Smuggler", "Level 12", "4/15 Defias Smuggler slain" })
local b = Fill({ "Defias Smuggler", "Level 12", "4/15 Defias Smuggler slain" })
local c = Fill({ "Defias Smuggler", "Level 12", "5/15 Defias Smuggler slain" })
local d = Fill({ "Defias Smuggler", "Level 12" })
Check("same rows: same", T.Same(a, b))
Check("one row's text changed: not the same", not T.Same(a, c))
Check("one row fewer: not the same", not T.Same(a, d))
Check("a hidden row doesn't count: same as without it", T.Same(Fill({ "A", false, "B" }), Fill({ "A", "B" })))

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))

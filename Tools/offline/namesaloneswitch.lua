-- The Names page's switch lifts the mark that holds names back with the
-- Nameplates page off (namesAlone, Migrations.lua's ns.NamesAloneKeep), by
-- the page's real control; turning it off leaves the mark:
--   python -I Tools/offline/run.py Tools/offline/namesaloneswitch.lua [forever|retail] < /dev/null
local ns = dofile("Tools/offline/load.lua")(arg and arg[1] or "forever", "Cinematic.toc")
local db, fails = ns.db, 0
local function Check(text, ok)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. text)
end
db.handlePlates, db.handleNames, db.namesAlone = false, true, false
ns.BumpSettings()
Check("marked: names held back", not ns.NamesAlone())
-- (Names' switch and line are on the Nameplates & Names page since bda94b27, a page made as it's first shown:
-- made here, the stand-in runs no OnShow. 2026-12-26.)
for _, page in ipairs(ns.lazySettingsPages or {}) do
	if page.name == "Nameplates" and not page.made then page.Make("namesaloneswitch") end
end
-- The page's line and its Show names button: up only while held back, the first
-- time the page opens too (2026-12-12: the line was missing till the icon was
-- picked a second time).
local note = ns.namesHeldNote
Check("the page has its line", note ~= nil)
-- (Up: the line, its row and its card, as the stand-in's IsVisible doesn't look at the parents.)
local row = note and note.button:GetParent()
if row then
	rawset(row, "IsVisible", function(self)
		local up = self
		for _ = 1, 3 do
			if not up then break end
			if not up:IsShown() then return false end
			up = up:GetParent()
		end
		return true
	end)
end
Check("up the first time the page opens", note and note:IsShown())
ns.FlipSettingKey("handleNames")
Check("the switch off: still marked", db.handleNames == false and db.namesAlone == false)
Check("the switch off: no line", note and not note:IsShown())
ns.FlipSettingKey("handleNames")
Check("the switch on: the mark lifted", db.handleNames == true and db.namesAlone == true)
Check("the switch on: no line", note and not note:IsShown())
if note then
	-- (Set, then the page laid out again, as a switch on it does.)
	local function Up(plates, alone)
		db.handlePlates, db.handleNames, db.namesAlone = plates, true, alone
		ns.showPages.Nameplates.Layout()
		ns.RefreshOptions()
		return note:IsShown() and true or false
	end
	Check("Nameplates on: no line", not Up(true, false))
	ns.FlipSettingKey("handlePlates")
	Check("its switch off, names held back: the line shows", db.handlePlates == false and note:IsShown())
	Check("not held back: no line", not Up(false, true))
	Check("held back again: the line shows", Up(false, false))
	note.button:GetScript("OnClick")(note.button)
	ns.BumpSettings()
	Check("Show names: the mark lifted, the line gone, names on their own", db.namesAlone == true
		and not note:IsShown() and ns.NamesAlone() and db.handlePlates == false and db.handleNames == true)
end
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1) -- luacheck: ignore 122

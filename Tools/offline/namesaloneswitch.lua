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
ns.FlipSettingKey("handleNames")
Check("the switch off: still marked", db.handleNames == false and db.namesAlone == false)
ns.FlipSettingKey("handleNames")
Check("the switch on: the mark lifted", db.handleNames == true and db.namesAlone == true)
-- The page's line and its Show names button: up only while held back. First
-- the page as a player opens it, made there and then (2026-12-12: the line
-- was missing till the icon was picked a second time).
db.namesAlone = false
ns.OpenOptions("Nameplate Names")
local note = ns.namesHeldNote
Check("the page has its line", note ~= nil)
Check("up the first time the page opens", note and note:IsVisible())
ns.ShowHubPage("Nameplates")
-- (Its box's own: the stand-in's IsVisible doesn't look at the parents.)
Check("not on the Nameplates icon", note and not note:GetParent():IsShown())
ns.ShowHubPage("Nameplate Names")
Check("back on the Names icon", note and note:IsShown() and note:GetParent():IsShown())
if note then
	local function Up(plates, alone)
		db.handlePlates, db.handleNames, db.namesAlone = plates, true, alone
		note:Refresh()
		return note:IsShown() and true or false
	end
	Check("held back: the line shows", Up(false, false))
	Check("Nameplates on: no line", not Up(true, false))
	Check("not held back: no line", not Up(false, true))
	Check("held back again: the line shows", Up(false, false))
	note.button:GetScript("OnClick")(note.button)
	note:Refresh()
	ns.BumpSettings()
	Check("Show names: the mark lifted, the line gone, names on their own", db.namesAlone == true
		and not note:IsShown() and ns.NamesAlone() and db.handlePlates == false and db.handleNames == true)
end
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1) -- luacheck: ignore 122

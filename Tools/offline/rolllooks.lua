-- Roll Vision's card looks (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/rolllooks.lua [forever|retail] < /dev/null
-- Classic (rollLook "classic", the default): the drop popup's border, pitted iron in it, behind
-- the card, boxes round the name and rows, the game's loot-roll icons, winner's check
-- and quality border, the game's cast bar as its timer; Plain as the card was. Who had Cinematic
-- before keeps Plain: live, profiles, backups, a page that's off, an old share
-- code. A client without the art shows Plain. PASS or FAIL.
local client = arg and arg[1] or "forever"
-- (The stand-in's Enum has no roll states: every one read the same.)
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	Enum.EncounterLootDropRollState = { NeedMainSpec = 0, NeedOffSpec = 1, Transmog = 2, Greed = 3, NoRoll = 4, Pass = 5 } -- luacheck: ignore 122
end)
local db = ns.db
db.enabled, db.visions, db.rollWindow = true, true, true
-- (Enable Style on, the page's look as saved; every quality's picks shown.)
db.styleGeneral, db.rollStyle = true, true
for _, row in ipairs({ "Uncommon", "Rare", "Epic", "Legendary" }) do
	db["rollShowParty" .. row] = "all"
end

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end

if not ns.hasRollWindow then
	print("PASS no Roll Vision on this client")
	return
end

-- (The atlases the card asks about; the stand-in has none of its own.)
C_Texture = C_Texture or {} -- luacheck: ignore 121
local artGone = false
C_Texture.GetAtlasInfo = function(name) -- luacheck: ignore 122
	if artGone then return nil end
	return { width = name == "lootroll-icon-need" and 22 or 20, height = 18, file = 1,
		leftTexCoord = 0, rightTexCoord = 1, topTexCoord = 0, bottomTexCoord = 1 }
end

local function Art(card)
	return card.loot and card.loot[1]:IsShown() and true or false
end
local function Boxed(card)
	return card.listBox and card.listBox.pieces[5]:IsShown() and true or false
end

local function Draw()
	ns.BumpSettings()
	ns.RefreshRollStyle()
	ns.TestRollWindow(true)
	return ns.RollCards()
end

Check("the default look is Classic", ns.DEFAULTS.rollLook == "classic", ns.DEFAULTS.rollLook)

-- The first Try it after a reload makes the window and hides it: the game runs
-- OnHide on that Hide (the stand-in doesn't, so it's done here). Run q4fdc.
do
	local make = CreateFrame
	CreateFrame = function(kind, name, ...) -- luacheck: ignore 121
		local frame = make(kind, name, ...)
		if name == "CinematicRolls" then
			local hide = frame.Hide
			frame.Hide = function(self)
				hide(self)
				local run = self:GetScript("OnHide")
				if run then run(self) end
			end
		end
		return frame
	end
	ns.BumpSettings()
	ns.RollTry()
	Check("the first try it, window just made: held", ns.RollHeld() == "try", ns.RollHeld())
	ns.CloseRollWindow()
	CreateFrame = make -- luacheck: ignore 121
end

db.rollLook = "classic"
local cards = Draw()
local card = cards[1]
Check("classic: a card is made", card ~= nil)
if card then
	Check("classic: the popup's inside and border", Art(card) and #card.loot == 10, card.loot and #card.loot)
	Check("classic: a box round the rows", Boxed(card))
	Check("classic: dressed as the popup's", card.classic == true)
	Check("classic: the plain panel is off", not (card.bg:IsShown() or card.border:IsShown() or card.outer:IsShown()
		or card.flat:IsShown() or card.wash:IsShown()))
	-- (You've yet to pick: the icon and name all the same.)
	Check("classic: the icon while you choose", card.icon:IsShown() and card.item:IsShown()
		and card.qborder and card.qborder:IsShown() and not card.itemSmall:IsShown())
end

-- A whole card (the Vision page's preview draws them): a won drop's.
local preview = ns.MakeRollPreview(UIParent, 480)
preview:Refresh()
local whole, won
for _, child in ipairs({ preview:GetChildren() }) do
	if child.qborder and child.qborder:IsShown() then
		whole = child
		for _, row in ipairs(child.rows) do
			if row.crown:IsShown() then won = child end
		end
	end
end
Check("classic: a whole card has the quality border", whole ~= nil)
if won then
	local icons = 0
	for _, row in ipairs(won.rows) do
		if row.icon.classic and row.icon.state then icons = icons + 1 end
	end
	Check("classic: the game's loot roll icons", icons > 0, icons)
end
Check("classic: a winner's row has its check", won ~= nil)
-- The timer: the cast bar, its fill cut to what's left, red for the last quarter.
-- (The Style preview is one won card now, 2026-12-21: the Vision page's picture has the timer.)
local scene = ns.MakeRollScene(UIParent)
local timed = scene.card
scene.Draw("Party", 2, 1, true)
Check("classic: no bar while your own choice is open (the game's roll frame has one)", not timed.bar:IsShown())
scene.Draw("Party", 2, 3, true)
Check("classic: a card with a timer", timed.bar:IsShown() and timed.castOn)
do
	Check("classic: the cast bar, its frame and spark", timed.castOn and timed.castFrame:IsShown()
		and timed.castPip:IsShown())
	local cut
	timed.bar.SetTexCoord = function(_, _, right) cut = right end
	ns.RollDrain(timed, 0.5)
	Check("classic: the fill cut at half", cut == 0.5 and timed.castFill == "fill", cut)
	ns.RollDrain(timed, 0.2)
	Check("classic: red near the end", cut == 0.2 and timed.castFill == "red", timed.castFill)
	timed.bar.SetTexCoord = nil
end

db.rollLook = "plain"
cards = Draw()
card = cards[1]
if card then
	Check("plain: no art, no boxes, no quality border", not Art(card) and not Boxed(card)
		and not (card.qborder and card.qborder:IsShown()))
	Check("plain: the game's frame back", card.border:IsShown() and card.bg:IsShown())
	Check("plain: not dressed as the popup's", card.classic == false)
	Check("plain: no cast bar left over", not card.castOn and not (card.castFrame and card.castFrame:IsShown()))
	Check("plain: still the small card while you choose", card.itemSmall:IsShown() and not card.icon:IsShown())
end

-- Under the popup (Popup location Under, one roll on): the whole card still.
local popup = CreateFrame("Frame", nil, UIParent)
popup:SetSize(277, 67)
popup:Show()
db.rollLook, db.rollPlace, db.rollMaxPanels = "classic", "down", 1
ns.rollFramesStandIn = popup
ns.CloseRollWindow()
card = Draw()[1]
Check("under the popup: the icon and name", card.icon:IsShown() and card.item:IsShown() and card.status:IsShown()
	and card.close:IsShown())
ns.rollFramesStandIn = nil
db.rollPlace, db.rollMaxPanels = "down", nil
ns.CloseRollWindow()

db.rollLook = "classic"
artGone = true
ns.RollArtForget()
cards = Draw()
Check("without the art: plain", cards[1] and not Art(cards[1]))
artGone = false
ns.RollArtForget()

-- The settings page draws its preview again before RefreshRollStyle: cards
-- made in one look, filled under the other, are dressed again (2026-12-21,
-- "attempt to index field 'qborder'" on ticking Classic).
db.rollLook = "plain"
ns.BumpSettings()
ns.RefreshRollStyle()
local live = ns.MakeRollPreview(UIParent, 480)
live:Refresh()
local function Switched(look, classic)
	db.rollLook = look
	ns.BumpSettings()
	local ok, err = pcall(live.Refresh, live)
	Check("switched to " .. look .. " live: no error", ok, err)
	local made, right = 0, true
	for _, child in ipairs({ live:GetChildren() }) do
		if child.rows then
			made = made + 1
			right = right and Art(child) == classic
				and child.rows[1].styled == child.styled
		end
	end
	Check("switched to " .. look .. " live: cards and rows dressed for it", ok and made == 1 and right, made)
end
Switched("classic", true)
Switched("plain", false)
Switched("classic", true)

-- Who had Cinematic before keeps Plain.
local old = { profiles = { One = {}, Two = { settings = { rollLook = "classic" } } },
	profileBackups = { One = { { settings = {} } } }, deletedProfiles = { { backups = { { settings = {} } } } } }
ns.RollLookPlainForOld(old)
Check("update: live settings", old.rollLook == "plain")
Check("update: a saved profile", old.profiles.One.rollLook == "plain")
Check("update: a picked look stays", old.profiles.Two.settings.rollLook == "classic")
Check("update: backups", old.profileBackups.One[1].settings.rollLook == "plain")
Check("update: a deleted profile's backups", old.deletedProfiles[1].backups[1].settings.rollLook == "plain")

local function Update(new)
	local was = ns.newInstall
	ns.newInstall = new
	db.rollLook, db.rollLookKeptV1, db.rollLookOldDefault = nil, nil, nil
	ns.RunMigrations()
	ns.newInstall = was
end
db.rollPlace = nil
Update(true)
Check("a new install is left alone", db.rollLook == nil and not db.rollLookOldDefault and db.rollPlace == nil,
	db.rollLook)
Update(false)
Check("an update writes Popup location Right where none is saved", db.rollPlace == "right", db.rollPlace)
local picked = { rollPlace = "left" }
ns.RollLookPlainForOld(picked)
Check("update: a saved place stays", picked.rollPlace == "left")
Check("an update writes Plain", db.rollLook == "plain" and db.rollLookOldDefault == true, db.rollLook)

-- The Party and Raid tabs lost their switches: a group that was off has its four qualities Off.
local off = { ["tabOn:Roll Vision:2"] = false, rollShowRaidRare = "all", rollShowPartyRare = "all" }
ns.RollGroupSwitchesToOff(off)
Check("group switch off: its qualities Off, the switch on", off.rollShowRaidRare == "off"
	and off.rollShowRaidLegendary == "off" and off["tabOn:Roll Vision:2"] == true, off.rollShowRaidRare)
Check("group switch on: its qualities stay", off.rollShowPartyRare == "all" and off["tabOn:Roll Vision:1"] == nil)
local kept = { profiles = { One = { settings = { ["tabOn:Roll Vision:1"] = false } } } }
ns.RollGroupSwitchesToOff(kept.profiles.One.settings)
Check("group switch off in a profile", kept.profiles.One.settings.rollShowPartyEpic == "off")

-- (Its Style page off goes by the defaults: an old player's stays plain.)
db.rollStyle = false
cards = Draw()
Check("page off, updated player: plain", cards[1] and not Art(cards[1]))
db.rollLookOldDefault = nil
cards = Draw()
Check("page off, new player: classic", cards[1] and Art(cards[1]))
db.rollStyle = true

-- One page since 2026-12-25: a tab turned off since then converted everywhere it's saved, once.
do
	local function Off() return { ["tabOn:Roll Vision:1"] = false } end
	local was = { db.profiles, db.profileResetPoints, db.profileBackups, db.deletedProfiles, db.rollShowRaidRare }
	db.profiles, db.profileResetPoints = { One = { settings = Off() } }, { One = Off() }
	db.profileBackups, db.deletedProfiles = { One = { { settings = Off() } } }, { { backups = { { settings = Off() } } } }
	db.rollPageV1, db["tabOn:Roll Vision:2"], db.rollShowRaidRare = nil, false, "all"
	ns.RunMigrations()
	Check("one page: live settings", db.rollShowRaidRare == "off" and db["tabOn:Roll Vision:2"] == true and db.rollPageV1 == true)
	Check("one page: a profile, its reset point, backups, a deleted one's", db.profiles.One.settings.rollShowPartyRare == "off"
		and db.profileResetPoints.One.rollShowPartyRare == "off" and db.profileBackups.One[1].settings.rollShowPartyRare == "off"
		and db.deletedProfiles[1].backups[1].settings.rollShowPartyRare == "off")
	db.rollShowRaidRare = "all"
	ns.RunMigrations()
	Check("one page: only once", db.rollShowRaidRare == "all")
	db.profiles, db.profileResetPoints, db.profileBackups, db.deletedProfiles, db.rollShowRaidRare = unpack(was, 1, 5)
end

-- Try it and Move: sample cards held on screen till stopped.
db.rollLook = "classic"
ns.CloseRollWindow()
ns.RollTry()
Check("try it: cards up and held", ns.RollHeld() == "try" and #ns.RollCards() > 0 and ns.RollCards()[1]:IsShown())
ns.RollTry()
Check("try it again: stopped", ns.RollHeld() == nil and not (_G.CinematicRolls and _G.CinematicRolls:IsShown()))
-- (The stand-in keeps no strata: what's asked of the window, noted.)
local strata
local CinematicRolls = _G.CinematicRolls
CinematicRolls.SetFrameStrata = function(_, value) strata = value end
ns.RollMove()
local bar = _G.CinematicRollsMove
Check("move: held, its bar up", ns.RollHeld() == "move" and bar and bar:IsShown() and bar.done:IsShown())
Check("move: over the settings", strata == "FULLSCREEN_DIALOG", strata)
for _, side in ipairs(bar.sides) do
	side:GetScript("OnClick")(side)
	Check("move: " .. side.value .. " picked", db.rollPlace == side.value, db.rollPlace)
end
bar.done:GetScript("OnClick")(bar.done)
Check("done: all gone", ns.RollHeld() == nil and not bar:IsShown() and not CinematicRolls:IsShown()
	and strata == "MEDIUM", strata)
ns.RollMove()
ns.RollTry()
Check("move then try it: the bar goes", ns.RollHeld() == "try" and not bar:IsShown())
ns.ToggleRollWindow()
Check("/cine rolls over a held sample: no longer held", ns.RollHeld() == nil)
ns.CloseRollWindow()
db.rollWindow = false
ns.BumpSettings()
ns.RollTry()
Check("Roll Vision off: nothing held", ns.RollHeld() == nil)
db.rollWindow = true

-- The settings page, by both its names (all of it: rollpage.lua).
ns.BumpSettings()
local ok, err = pcall(function()
	ns.OpenOptions("Roll Vision")
	ns.OpenOptions("Roll Style")
end)
Check("the page opens without an error, by its old tab's name too", ok, err)

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)

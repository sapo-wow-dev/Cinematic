-- Roll Vision's card looks (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/rolllooks.lua [forever|retail] < /dev/null
-- Classic (rollLook "classic", the default): the parchment and worn rim behind
-- the card, a tray behind the rows, the game's loot-roll icons, winner's check
-- and quality border, the cast bar; Plain as the card was. Who had Cinematic
-- before keeps Plain: live, profiles, backups, a page that's off, an old share
-- code. A client without the art shows Plain. PASS or FAIL.
local client = arg and arg[1] or "forever"
-- (The stand-in's Enum has no roll states: every one read the same.)
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	Enum.EncounterLootDropRollState = { NeedMainSpec = 0, NeedOffSpec = 1, Transmog = 2, Greed = 3, NoRoll = 4, Pass = 5 }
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
C_Texture = C_Texture or {}
local artGone = false
C_Texture.GetAtlasInfo = function(name)
	if artGone then return nil end
	return { width = name == "lootroll-icon-need" and 22 or 20, height = 18, file = 1,
		leftTexCoord = 0, rightTexCoord = 1, topTexCoord = 0, bottomTexCoord = 1 }
end

local function Draw()
	ns.BumpSettings()
	ns.RefreshRollStyle()
	ns.TestRollWindow(true)
	return ns.RollCards()
end

Check("the default look is Classic", ns.DEFAULTS.rollLook == "classic", ns.DEFAULTS.rollLook)

db.rollLook = "classic"
local cards = Draw()
local card = cards[1]
Check("classic: a card is made", card ~= nil)
if card then
	Check("classic: parchment behind the card", card.art and card.art:IsShown() and card.art.backKind == "parchment")
	Check("classic: the worn rim", card.art and card.art.wornEdge ~= nil)
	Check("classic: a tray behind the rows", card.tray and card.tray:IsShown() and card.tray.backKind == "trayRoll")
	Check("classic: the plain panel is off", not (card.bg:IsShown() or card.border:IsShown() or card.outer:IsShown()
		or card.flat:IsShown() or card.wash:IsShown()))
	-- (You've yet to pick: the compact card, under the game's roll frame.)
	Check("classic: compact has no icon border", card.itemSmall:IsShown() and card.qborder
		and not card.qborder:IsShown())
	Check("classic: the cast bar", card.cast and card.cast.barFill ~= nil)
	-- (the small card's words stay above the tray as the text grows: the
	-- rows start 10 lower at 140%, run q336e)
	local function RowsAt(size)
		db.rollTextSize = size
		ns.CloseRollWindow()
		local row, at = Draw()[1].rows[1], nil
		ns.CloseRollWindow()
		local plain = row.SetPoint
		row.SetPoint = function(self, point, x, y, ...)
			if point == "TOPLEFT" then at = y end
			return plain(self, point, x, y, ...)
		end
		Draw()
		row.SetPoint = plain
		return at
	end
	local usual, large = RowsAt(1), RowsAt(1.4)
	Check("classic: compact rows lower at text 140%", usual == -44 and large == -54,
		tostring(usual) .. " / " .. tostring(large))
	db.rollTextSize = 1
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

db.rollLook = "plain"
cards = Draw()
card = cards[1]
if card then
	Check("plain: no art, no tray, no quality border", not (card.art and card.art:IsShown())
		and not (card.tray and card.tray:IsShown()) and not (card.qborder and card.qborder:IsShown()))
	Check("plain: the game's frame back", card.border:IsShown() and card.bg:IsShown())
	Check("plain: the thin bar back", not (card.cast and card.cast.barFill))
end

db.rollLook = "classic"
artGone = true
ns.RollArtForget()
cards = Draw()
Check("without the art: plain", cards[1] and not (cards[1].art and cards[1].art:IsShown()))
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
			right = right and (child.art and child.art:IsShown() and true or false) == classic
				and child.rows[1].styled == child.styled
		end
	end
	Check("switched to " .. look .. " live: cards and rows dressed for it", ok and made == 2 and right, made)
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
Update(true)
Check("a new install is left alone", db.rollLook == nil and not db.rollLookOldDefault, db.rollLook)
Update(false)
Check("an update writes Plain", db.rollLook == "plain" and db.rollLookOldDefault == true, db.rollLook)

-- (Its Style page off goes by the defaults: an old player's stays plain.)
db.rollStyle = false
cards = Draw()
Check("page off, updated player: plain", cards[1] and not (cards[1].art and cards[1].art:IsShown()))
db.rollLookOldDefault = nil
cards = Draw()
Check("page off, new player: classic", cards[1] and cards[1].art and cards[1].art:IsShown())
db.rollStyle = true

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)

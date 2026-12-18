-- Emote Vision's card looks (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/emotelooks.lua [forever|retail] < /dev/null
-- Every look laid out through the real Test card: no errors, each look's own
-- parts shown (the six game-art looks, 2026-12-18: their piece of art, the
-- frame over the face where it has one, the emotes on tabs or in a column),
-- the card the size its art says, and the old six unchanged by them: no art
-- shown. A client without a look's sheet shows Classic instead. PASS or FAIL.
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local db = ns.db
db.enabled, db.visions, db.emoteVision = true, true, true
-- (The page's own switches are not the question here: its Style tab on.)
ns.PageOn = function() return true end
ns.BumpSettings()

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end

local OLD = { "classic", "parchment", "bubble", "subtitle", "banner", "wheel" }
-- (Each art look: the card's width it must have, and whether it has a frame over the face.)
local ART = {
	lootgold = { w = 303, framed = true }, lootsilver = { w = 307, framed = true }, recipe = { w = 309 },
	scroll = { w = 310, framed = true }, lootwin = { w = 189, column = true }, cosmetic = { w = 300 },
}

local function Shown(list)
	local n = 0
	for _, each in ipairs(list) do if each:IsShown() then n = n + 1 end end
	return n
end
-- (The stand-in has no geometry: the size the card was last given is written down.)
local function LayOut(look)
	db.emoteVisionLook = look
	ns.BumpSettings()
	local ok, err = pcall(ns.TestEmoteVision)
	local card = ns.EmoteVisionCard()
	if card and not card.sized then
		card.sized = true
		local set = card.SetSize
		card.SetSize = function(self, w, h) self.given = { w, h } return set(self, w, h) end
		ok, err = pcall(ns.TestEmoteVision)
	end
	return ok, err, card
end

for _, look in ipairs(OLD) do
	local ok, err, card = LayOut(look)
	Check(look .. ": lays out", ok and card ~= nil, err)
	if card then
		Check(look .. ": no game art shown", not card.art:IsShown() and not card.artFrame:IsShown())
	end
end
for look, want in pairs(ART) do
	local ok, err, card = LayOut(look)
	Check(look .. ": lays out", ok and card ~= nil, err)
	if card then
		local w, h = card.given and card.given[1], card.given and card.given[2]
		Check(look .. ": its art shown", card.art:IsShown())
		Check(look .. ": frame over the face " .. (want.framed and "shown" or "not shown"),
			card.artFrame:IsShown() == (want.framed or false))
		Check(look .. ": card as wide as its art (" .. want.w .. ")", w == want.w, w)
		Check(look .. ": card has a height", h and h > 40, h)
		Check(look .. ": its emotes shown", Shown(card.words) > 0 and Shown(card.buttons) == 0,
			Shown(card.words) .. " words, " .. Shown(card.buttons) .. " panel buttons")
		Check(look .. ": no ring round the face", not card.ring:IsShown())
		if want.column then
			local x1, x2 = nil, nil
			for _, word in ipairs(card.words) do
				if word:IsShown() then
					local _, _, _, x = word:GetPoint(1)
					x1, x2 = x1 or x, x
				end
			end
			Check(look .. ": emotes in one column", x1 == x2, tostring(x1) .. " " .. tostring(x2))
		end
	end
	-- (A look after an old one, and an old one after it: nothing left over.)
	local _, _, again = LayOut("classic")
	Check(look .. ": then Classic shows no art", again and not again.art:IsShown() and not again.artFrame:IsShown())
end

-- A client without the sheet: Classic.
-- luacheck: push ignore 111 112 121 122 142
local style = ns.EmoteArtOk and true
Check("a check for a look's sheet exists", style == true)
C_Texture = C_Texture or {}
local was = C_Texture.GetFileIDFromPath
C_Texture.GetFileIDFromPath = function() return nil end
-- (Asked once and kept: a fresh answer for the one under test.)
local bare = { art = { file = "Interface\\Nothing\\Here" } }
Check("no sheet on the client: not ok", ns.EmoteArtOk(bare) == false)
C_Texture.GetFileIDFromPath = function() return 12345 end
local there = { art = { file = "Interface\\LootFrame\\LootToast" } }
Check("sheet on the client: ok", ns.EmoteArtOk(there) == true)
C_Texture.GetFileIDFromPath = was
-- luacheck: pop

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)

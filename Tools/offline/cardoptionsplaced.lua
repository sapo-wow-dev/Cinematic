-- A card's own Options on the Card Vision page (dev tool, offline, Lua 5.1
-- via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/cardoptionsplaced.lua [forever|retail] < /dev/null
-- Run q41da, 2026-12-26: no card's Options showed in game. The page places
-- them only once they measure tall enough, and a frame with no point has no
-- top in the game; the plain stand-in's always has one. Here on the style
-- lab's real layout (Tools/style-lab/frames.lua), which has none, as the game. PASS or FAIL per check.
local client = arg and arg[1] or "forever"
local F = dofile("Tools/style-lab/frames.lua")
local queue = {}
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(w)
	F.Install(w)
	-- (What a scroll frame scrolls sits at its top left, as in the game.)
	w.Methods.SetScrollChild = function(self, child)
		child:SetParent(self)
		child:ClearAllPoints()
		child:SetPoint("TOPLEFT", self, "TOPLEFT", 0, 0)
		self._scrollChild = child
	end
	C_Timer.After = function(_, fn) queue[#queue + 1] = fn end -- luacheck: ignore 122
end)
GetClockTime = function() return 12, 0 end -- luacheck: ignore 111

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end

ns.db.cards = true
ns.MakeLazyPages("cardoptionsplaced")
ns.OpenOptions("Card Vision")
local page = ns.cardPages["Card Vision"]
-- (On the screen, as the game's settings window has it: the stand-in leaves the window with no place.)
do
	local canvas = ns.PageCanvas("Card Vision")
	local at, top = canvas, nil
	while at and at ~= UIParent do
		at:Show()
		top, at = at, at:GetParent()
	end
	top:ClearAllPoints()
	top:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
	top:SetSize(900, 700)
	canvas:ClearAllPoints()
	canvas:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
	canvas:SetSize(660, 560)
end
local function Pick(id)
	page.Go("card", id)
	local now = queue
	queue = {}
	for _, fn in ipairs(now) do pcall(fn) end
end
Pick("zone")
Check("the page itself has a place", ns.PageCanvas("Card Vision"):GetTop() ~= nil and page.mine.frame:GetTop() ~= nil)
local ids = { zone = "storyZoneTerritory", duel = "cardDuelAsk", cleared = "cardSouls_cleared", login = "storyRecapHeading" }
if client == "forever" then ids.petAbility = "cardPetAbilityYou" end
for id, key in pairs(ids) do
	Pick(id)
	local row = page.options[key]
	local top, bottom = row:GetTop(), row:GetBottom()
	Check(id .. ": its own settings are there, inside their box", row:IsShown() and top and top <= page.mine.frame:GetTop() + 1
		and bottom >= page.mine.frame:GetBottom() - 1 and page.mine.frame:GetHeight() > 40, page.mine.frame:GetHeight())
	Check(id .. ": another card's aren't", not page.options[id == "zone" and "cardDuelAsk" or "storyZoneTerritory"]:IsShown())
end
-- (Run q17b6, 2026-12-26: Zone's "10 s" ran past the card and was cut to "1(".)
for key, id in pairs({ storyZoneGap = "zone", combatMinFight = "combatOut", cardDepartureLineEdges = "departure" }) do
	Pick(id)
	local slider = page.controls[key]
	local value = slider and slider.title
	local right, edge = value and value:GetRight(), page.mine.frame:GetRight()
	Check(key .. ": its value inside the card", right and edge and right <= edge - 2 and slider:GetWidth() >= 100,
		("ends %s, the card %s, track %s"):format(tostring(right), tostring(edge), tostring(slider and slider:GetWidth())))
end
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)

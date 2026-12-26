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
local page = ns.cardEventsPage
-- (On the screen, as the game's settings window has it: the stand-in leaves the window with no place.)
do
	local at, top = page.canvas, nil
	while at and at ~= UIParent do
		at:Show()
		top, at = at, at:GetParent()
	end
	top:ClearAllPoints()
	top:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
	top:SetSize(900, 700)
	page.canvas:ClearAllPoints()
	page.canvas:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
	page.canvas:SetSize(660, 560)
end
page.Pick("zone")
Check("the page itself has a place", page.canvas:GetTop() ~= nil and page.shows:GetParent():GetTop() ~= nil)
local ids = { "zone", "duel", "profession" }
if client == "forever" then ids[#ids + 1] = "petAbility" end
for _, id in ipairs(ids) do
	page.Pick(id)
	local now = queue
	queue = {}
	for _, fn in ipairs(now) do pcall(fn) end
	Check(id .. ": its Options are shown, at their height", page.options:IsShown() and page.optionsBox:IsShown()
		and page.optionsBox:GetHeight() > 40, page.optionsBox:IsShown() and page.optionsBox:GetHeight() or "hidden")
end
-- (Run q17b6, 2026-12-26: Zone's "10 s" ran past the card and was cut to "1(".)
for key, id in pairs({ storyZoneGap = "zone", combatMinFight = "combatOut", cardDepartureLineEdges = "departure" }) do
	page.Pick(id)
	local entry = ns.FindEntryOf(key)
	local slider = entry and entry.edges and entry.edges.bottom
	local value = slider and slider.title
	local right, edge = value and value:GetRight(), page.optionsBox:GetRight()
	Check(key .. ": its value inside the card", right and edge and right <= edge - 2 and slider:GetWidth() >= 100,
		("ends %s, the card %s, track %s"):format(tostring(right), tostring(edge), tostring(slider and slider:GetWidth())))
end
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)

-- Every card drawn in every style and place (the audit kit's matrix,
-- Tools/offline/matrix.lua):
--   python -I Tools/offline/run.py Tools/offline/carddrawmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/carddrawmatrix.lua forever --base <ref>
-- Each card type's sample (the Test button's: ns.CardSample) drawn through
-- CombatVision.lua's ns.PlayCard in each style (ns.CARD_STYLES) at each
-- place (top bar, bottom bar, middle of the screen, lower third), on the
-- style lab's real-layout stand-in (Tools/style-lab/frames.lua). Each cell
-- names what's wrong, else "ok":
--   twice    the same words over the name and under it
--   lost     the card's small words over the name (meta) shown nowhere
--   noname   the card's name not shown (a picture card has none)
--   overlap  two of its lines drawn over each other
--   offscreen a line past the screen's edge
--   iconleft, iconright  in a bar on that side, its icon past the edge
-- (2026-12-10: Rested twice off the bar; Discovered, Rare, New mount lost in
-- a bar. This draws all of them so the next such slip shows offline.)

local F = dofile("Tools/style-lab/frames.lua")
local Matrix = dofile("Tools/offline/matrix.lua")
local client = arg and arg[1] or "forever"

-- luacheck: push ignore 111 112 113 121 122 212
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(w)
	F.Install(w)
	rawset(_G, "CreateFontFamily", false)
	C_Timer.After = function() end
	GetGameTime = function() return 14, 30 end -- (the Time of day card's sample reads the clock)
end)
-- luacheck: pop

local W, H = UIParent:GetWidth(), UIParent:GetHeight()
local PLACES = { "top", "bottom", "screen", "third" }

local events, styles = {}, {}
for _, event in ipairs(ns.CARD_EVENTS) do
	if ns.CardSamples[event.id] then events[#events + 1] = event.id end
end
for _, style in ipairs(ns.CARD_STYLES) do styles[#styles + 1] = style.id end

-- A sample made once per event (some read the game's state: the same each time).
local samples = {}
local function Sample(id)
	if samples[id] == nil then
		local ok, card = pcall(ns.CardSample, id)
		samples[id] = ok and card or false
	end
	return samples[id] or nil
end

local function Shown(part)
	if not part or not part:IsShown() then return nil end
	local text = part.GetText and part:GetText()
	if text == nil or text == "" then return nil end
	local l, b, w, h = F.Rect(part)
	return { text = text, l = l, b = b, w = w, h = h }
end

local function Overlap(a, b)
	if not (a and b and a.l and b.l) then return false end
	return a.l < b.l + b.w - 0.5 and b.l < a.l + a.w - 0.5 and a.b < b.b + b.h - 0.5 and b.b < a.b + a.h - 0.5
end

local function Off(part)
	return part and part.l and (part.l < -0.5 or part.b < -0.5 or part.l + part.w > W + 0.5
		or part.b + part.h > H + 0.5)
end

local frames = {}
local function Draw(id, style, place)
	local card = Sample(id)
	if not card then return "nosample" end
	-- (The card's own look (a mount's Level up look, a result's top bar)
	-- isn't the cell's: drawn in the cell's style and place instead.)
	local base = ns.CardStyleCardLook(style, id)
	local look = setmetatable({ combatPlace = place, combatBarFallback = "bar" }, { __index = base })
	local copy = {}
	for k, v in pairs(card) do copy[k] = v end
	copy.look = nil
	local key = id .. ":" .. style .. ":" .. place
	local frame = frames[key] or CreateFrame("Frame", nil, UIParent)
	frames[key] = frame
	frame:SetAllPoints(UIParent)
	ns.PlayCard(frame, look, W, H, 1, copy)
	local cue = frame.cue
	local name, over, under = Shown(cue.text), Shown(cue.meta), Shown(cue.sub)
	local wrong = {}
	if over and under and over.text == under.text then wrong[#wrong + 1] = "twice" end
	local meta = copy.meta
	if type(meta) == "string" and meta ~= "" and not (over and over.text == meta) and not (under and under.text == meta)
		and not copy.picture then
		-- (In a bar one small line fits, beside the name: the one under
		-- wins there (barmeta); with nothing at all shown, it's lost.)
		wrong[#wrong + 1] = (cue.barSide and under) and "barmeta" or "lost"
	end
	if not name and not copy.picture then wrong[#wrong + 1] = "noname" end
	if Overlap(name, over) or Overlap(name, under) or Overlap(over, under) then wrong[#wrong + 1] = "overlap" end
	if Off(name) or Off(over) or Off(under) then wrong[#wrong + 1] = "offscreen" end
	-- (Its icon, on both sides of a bar: half off the left edge in run q41da, 2026-12-26.)
	if cue.barSide then
		for _, align in ipairs({ "left", "right" }) do
			local iconLook = setmetatable({ combatAlign = align, combatIconShowIn = true }, { __index = look })
			ns.PlayCard(frame, iconLook, W, H, 1, copy)
			local l, b, w, h = F.Rect(cue.icon)
			if not l or Off({ l = l, b = b, w = w, h = h }) then wrong[#wrong + 1] = "icon" .. align end
		end
	end
	-- (In a bar: the name taller than the bar it sits in.)
	if cue.barSide and name and cue.barShare and name.h > cue.barShare * H + 0.5 then wrong[#wrong + 1] = "tallbar" end
	return #wrong == 0 and "ok" or table.concat(wrong, ",")
end

-- What each cell must give (2026-12-10, the user's call):
--   barmeta, by design: a card with words both over and under shows only
--     the one under in a bar, beside the name (one small line fits there):
--     Achievement in a bar shows its points, not "Achievement".
--   Headline (a word to a line) in a bar: one line, it fits (was two lines
--     over the bar's edge: tallbar, offscreen).
local BARMETA = { "achievement", "almost", "arrival", "boss", "cleared", "departure", "discover", "explore", "levelUp", "login",
	"profession", "quest", "reputation", "step", "streak" }
if client == "forever" then -- (the boat cards, words over and under like the flight ones)
	BARMETA[#BARMETA + 1], BARMETA[#BARMETA + 2] = "boatArrival", "boatDeparture"
	BARMETA[#BARMETA + 1] = "boatDock"
end
local pins = { { "", "ok" } }
for _, id in ipairs(BARMETA) do
	pins[#pins + 1] = { "card=" .. id .. " place=top", "barmeta" }
	pins[#pins + 1] = { "card=" .. id .. " place=bottom", "barmeta" }
end
-- (A banner style (Death, Victory) always draws across the middle: no bar.)
pins[#pins + 1] = { "style=death", "ok" }
pins[#pins + 1] = { "style=victory", "ok" }

local result = Matrix.Run({
	name = "card-draw",
	fixed = { client = client },
	dims = { { "card", events }, { "style", styles }, { "place", PLACES } },
	cell = function(c) return Draw(c.card, c.style, c.place) end,
	pins = pins,
})
os.exit(result and result.fails and result.fails > 0 and 1 or 0)

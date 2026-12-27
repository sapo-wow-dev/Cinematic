-- A card moved by its own Move up (cardOffsetY), in a bar and out of one (the audit kit's matrix):
--   python -I Tools/offline/run.py Tools/offline/cardbaroffsetmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/cardbaroffsetmatrix.lua forever --base <ref>
-- 2026-12-26: Revived comes 15% of the screen higher; put in the Top bar (or on a type that sits there) its words
-- were above the screen's edge. Each cell: where the words' middle is, from the bar's own edge of the screen, in
-- hundredths of its height ("gone": all of the words past the screen's edge). carddrawmatrix.lua draws each card in
-- its type's look, without its own offsets.
local F = dofile("Tools/style-lab/frames.lua")
local Matrix = dofile("Tools/offline/matrix.lua")
local client = arg and arg[1] or "forever"
-- luacheck: push ignore 111 112 113 121 122 212
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(w)
	F.Install(w)
	rawset(_G, "CreateFontFamily", false)
	C_Timer.After = function() end
	GetGameTime = function() return 14, 30 end
end)
-- luacheck: pop
local db, W, H = ns.db, UIParent:GetWidth(), UIParent:GetHeight()
db.cards, db.styleGeneral = true, true
local frame = CreateFrame("Frame", nil, UIParent)
frame:SetAllPoints(UIParent)

local function Draw(c)
	local place, up = ns.CardKey("Place", c.card), ns.CardKey("OffsetY", c.card)
	local wasPlace, wasUp = db[place], db[up]
	db[place] = c.place
	if c.up ~= "ships" then db[up] = tonumber(c.up) / 100 end
	local look = setmetatable({ combatBarFallback = "bar", combatStyle = c.layout }, { __index = ns.CardLook(c.card) })
	ns.PlayCard(frame, look, W, H, 1, ns.CardSample(c.card))
	db[place], db[up] = wasPlace, wasUp
	local _, bottom, _, height = F.Rect(frame.cue.text)
	if bottom >= H or bottom + height <= 0 then return "gone" end
	return ("%.0f"):format((bottom + height / 2) / H * 100)
end

local result = Matrix.Run({
	name = "card-bar-offset",
	fixed = { client = client },
	dims = { { "card", { "revived", "levelUp" } }, { "place", { "top", "bottom", "screen" } },
		{ "layout", { "title", "chapter" } }, { "up", { "ships", "-15", "-2", "0", "2", "15" } } },
	cell = Draw,
	-- (Moved past the edge: in the bar as if not moved. The rest where Move up puts it.)
	expect = function(c)
		local up = c.up == "ships" and "0" or c.up -- (Vitality restored too since 2026-12-26: it came 15% higher)
		if c.place == "screen" then return tostring((c.layout == "title" and 62 or 64) + tonumber(up)) end
		return (c.place == "top" and { ["-15"] = "84", ["-2"] = "97", ["0"] = "98", ["2"] = "101", ["15"] = "98" }
			or { ["-15"] = "2", ["-2"] = "-1", ["0"] = "2", ["2"] = "3", ["15"] = "16" })[up]
	end,
})
os.exit(result and result.fails and result.fails > 0 and 1 or 0)

-- Range Vision's Distance text (a place's rangeYards<Place>Text): how each step is written, each place its own, the words on the
-- screen after a step and after the setting changes (Visions/RangeYards.lua's Words, Visions/RangeMarks.lua):
--   python -I Tools/offline/run.py Tools/offline/rangetextmatrix.lua [forever|retail]
-- luacheck: ignore 111 112 113 121 122
RANGE_ENV_RECORD = true
local client = arg and arg[1] or "forever"
local env = dofile("Tools/offline/rangevisionenv.lua")
local Matrix = dofile("Tools/offline/matrix.lua")
local ns, Run, db = env.ns, env.Run, env.ns.db
local Y = ns.RangeYards
env.EventMode()
ns.IsCineModeOn = function() return false end
db.handleRangeHint = true
local away = 12
Y.Bracket = function()
	local near, far
	for _, stop in ipairs(Y.STOPS) do if away > stop then near = stop elseif not far then far = stop end end
	return near, far, true
end
local STEPS = { "3", "6", "9", "12", "18", "22", "28", "33", "38", "42", "50" }
local function Said(family)
	local box = ns.rangeMarkBoxes[family]
	return box and box.words[1] and rawget(box.words[1].text, "_text") or "nothing"
end
Matrix.Run({
	name = "range-distance-text", fixed = { client = client },
	dims = { { "away", STEPS }, { "text", { "default", "range", "over", "bare" } }, { "place", { "You", "Plate" } }, { "how", { "target", "walk", "set" } } },
	cell = function(c)
		local other = c.place == "You" and "Plate" or "You"
		env.Target(false)
		Run(0.3)
		env.Only()
		env.Answer(116, false)
		for _, slot in ipairs({ "You", "Plate" }) do
			db["rangeLook" .. slot], db["rangePlaceWhen" .. slot], db["rangeYards" .. slot .. "Text"] = "yards", "always", nil
		end
		local function Set() if c.text ~= "default" then db["rangeYards" .. c.place .. "Text"] = c.text end end
		if c.how ~= "set" then Set() end
		away = c.how == "walk" and (tonumber(c.away) == 3 and 50 or 3) or tonumber(c.away)
		ns.RangeHintRefresh() ns.RangeLooksRefresh() ns.RangeMarksRefresh()
		env.Target(true)
		Run(0.5)
		if c.how == "walk" then away = tonumber(c.away) Run(1) end
		if c.how == "set" then Set() ns.RangeHintRefresh() ns.RangeLooksRefresh() ns.RangeMarksRefresh() Run(0.3) end
		return Said(c.place) .. " | " .. Said(other)
	end,
	expect = function(c)
		local at, near, far = tonumber(c.away), nil, nil
		local steps = client == "retail" and { 5, 8, 10, 15, 20, 25, 30, 35, 40, 45 } or { 5, 10, 15, 20, 25, 30, 35, 40 }
		for _, stop in ipairs(steps) do if at > stop then near = stop elseif not far then far = stop end end
		local range = not near and "< 5 yd" or not far and "> " .. near .. " yd" or near .. "–" .. far .. " yd"
		local past = near == 8 and 5 or near
		local over = past and "> " .. past or "< 5"
		return (c.text == "over" and over .. " yd" or c.text == "bare" and over or range) .. " | " .. range
	end,
})

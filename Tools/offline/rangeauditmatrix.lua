-- Range Vision, three faults of the 2026-12-29 audit (the audit kit's matrix; cards Tools/audits/2026-12-29-range-*.md):
--   python -I Tools/offline/run.py Tools/offline/rangeauditmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/rangeauditmatrix.lua forever --base <ref>
-- range-set-yards: a spell with a range you set yourself, only a Click or a press row on (nothing else asking): the answer is
--   that moment's. was, now: where your target stood at the last click or press, and where it stands at this one.
-- range-icon-here: Under you's Spell icon on its first row or the second, each row's own Show in here or not.
-- range-keep-rows: Show for at least on each Screen edge and Camera row, another enemy targeted.
-- luacheck: ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local env = dofile("Tools/offline/rangevisionenv.lua")
local Matrix = dofile("Tools/offline/matrix.lua")
local ns, RH, Run, Answer, db = env.ns, env.RH, env.Run, env.Answer, env.ns.db
env.EventMode()
C_Texture.GetAtlasInfo = function(atlas)
	return { file = 1000 + #atlas, leftTexCoord = 0.1, rightTexCoord = 0.3, topTexCoord = 0.5, bottomTexCoord = 0.7, width = 40, height = 60 }
end
local fails = 0
local function Matrixed(spec)
	spec.fixed = { client = client }
	fails = fails + (Matrix.Run(spec).fails or 0)
end
local function Refresh() ns.RangeHintRefresh() ns.RangeLooksRefresh() end

local says = {}
ns.IsCineModeOn = function() return true end
ns.RowOnNow = function(row) return says[row] ~= false end
Matrixed({
	name = "range-icon-here",
	dims = { { "icon", { "first", "second" } }, { "first", { "here", "not" } }, { "second", { "here", "not" } } },
	cell = function(c)
		env.Target(false)
		env.Only()
		db.rangeLookYou = c.icon == "first" and "spell" or "trail:dots"
		db.rangeCopyYou2, db.rangeLookYou2 = true, c.icon == "first" and "trail:dots" or "spell"
		for _, each in ipairs({ "You", "You2" }) do
			db["rangePlaceWhen" .. each], db["rangePlaceKeep" .. each] = "out", 0
			ns.RangeHintPickSpell(116, each)
		end
		says[ns.RANGE_PLACE_ROW.You], says[ns.RANGE_PLACE_ROW.You2] = c.first == "here", c.second == "here"
		Refresh()
		Run(2)
		Answer(116, false, true)
		env.Target(true)
		Run(2)
		return (RH.mark:GetAlpha() or 0) > 0.05 and "icon up" or "no icon"
	end,
	pins = { { "", "no icon" }, { "icon=first first=here", "icon up" }, { "icon=second second=here", "icon up" } },
})
ns.IsCineModeOn = function() return false end
says = {}
db.rangeCopyYou2, db.rangeLookYou2 = nil, nil

Matrixed({
	name = "range-keep-rows",
	dims = { { "row", { "Camera", "Camera2", "Edge", "Edge2", "Plate", "Plate2" } }, { "keep", { "0", "3" } } },
	cell = function(c)
		env.Target(false)
		env.Only()
		for _, each in ipairs({ "Camera2", "Edge2", "Plate2" }) do db["rangeCopy" .. each] = c.row == each and true or nil end
		db["rangeLook" .. c.row] = c.row:find("Camera") and "breathe" or c.row:find("Edge") and "letterbox" or "brackets"
		db["rangePlaceKeep" .. c.row], db["rangePlaceWhen" .. c.row] = tonumber(c.keep), "out"
		ns.RangeHintPickSpell(116, c.row)
		Refresh()
		Run(4)
		Answer(116, false, true)
		env.Target(true)
		Run(0.4)
		local up = RH.Places()[c.row].show
		Answer(116, true, true)
		env.Target(true) -- (another enemy, in range)
		Run(0.3)
		local still = RH.Places()[c.row].show
		Run(4)
		local later = RH.Places()[c.row].show
		db["rangeLook" .. c.row] = "none"
		return (up and "up" or "not up") .. (still and ", stays" or ", gone") .. (later and ", never ends" or "")
	end,
	-- (The camera's and the screen edge's finish their time; the rest are about the target itself.)
	pins = { { "", "up, gone" }, { "row=Camera keep=3", "up, stays" }, { "row=Camera2 keep=3", "up, stays" },
		{ "row=Edge keep=3", "up, stays" }, { "row=Edge2 keep=3", "up, stays" } },
})

local item = nil
local Y = ns.RangeYards
for _, name in ipairs({ "Within", "Of", "Can" }) do
	for i = 1, 20 do
		local n = debug.getupvalue(Y[name], i)
		if not n then break end
		if n == "ask" then debug.setupvalue(Y[name], i, function() return item end) end
	end
end
local SIDE = { ["in"] = true, out = false }
Matrixed({
	name = "range-set-yards",
	dims = { { "row", { "click", "press too far" } }, { "range", { "set", "its own" } }, { "was", { "in", "out" } }, { "now", { "in", "out" } } },
	cell = function(c)
		env.Target(false)
		local click = c.row == "click"
		if click then env.Only("rangeLookClickLine") else env.Only("rangeLookReticle") end
		db.rangePlaceWhenYou, db.rangePlaceKeepYou = click and "out" or "pressout", 1
		db.rangeSpellYards = c.range == "set" and "116:20" or ""
		ns.RangeHintPickSpell(116, click and "Click" or "You")
		Refresh()
		local function Stand(side)
			item = SIDE[side]
			Answer(116, SIDE[side], true)
		end
		local function Ask()
			if click then return (ns.RangeClickAnswer("Click")) and "in" or "out" end
			env.wow.Fire("UNIT_SPELLCAST_FAILED", "player", "x", 116)
			Run(0.1)
			return RH.Places().You.show and "shows" or "nothing"
		end
		Stand(c.was)
		env.Target(true)
		Run(3)
		Ask()
		Run(5)
		Stand(c.now)
		return Ask()
	end,
	expect = function(c)
		if c.row == "click" then return c.now end
		return c.now == "out" and "shows" or "nothing"
	end,
})
os.exit(fails > 0 and 1 or 0)

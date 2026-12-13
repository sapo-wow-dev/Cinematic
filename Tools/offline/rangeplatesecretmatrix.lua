-- Range Vision's nameplate looks as nameplates come and go, the game saying
-- whose each is, or hiding it (the audit kit's matrix, Tools/offline/matrix.lua;
-- fix card Tools/audits/2026-12-12-range-plate-secret.md):
--   python -I Tools/offline/run.py Tools/offline/rangeplatesecretmatrix.lua [forever|retail] < /dev/null
-- (A trail: no nameplate look on, so plates aren't heard at all.)
-- A secret answer here errors when it's tested, as the game's does. Each cell:
-- whether the event errored, and whether the mark was drawn again for it.
local client = arg and arg[1] or "forever"
local env = dofile("Tools/offline/rangevisionenv.lua")
local Matrix = dofile("Tools/offline/matrix.lua")
local ns, Run = env.ns, env.Run
ns.IsCineModeOn = function() return false end
env.EventMode()
-- (Lua 5.1 can't make testing a value fail: the stand-in is nil where the
-- code tested it before asking issecretvalue.)
-- luacheck: push ignore 111 113 121 122
local SECRET = setmetatable({}, { __tostring = function() return "secret" end })
-- (Who's asking: only Range Vision's looks count, other parts hear plates too.)
local asked, bare, answer = false, false, nil
local function Looks(level)
	local info = debug.getinfo(level + 1, "S")
	return info ~= nil and info.source:find("RangeLooks.lua", 1, true) ~= nil
end
issecretvalue = function(value)
	if not rawequal(value, SECRET) then return false end
	if Looks(2) then asked = true end
	return true
end
UnitIsUnit = function(a, b)
	if b ~= "target" then return a == b end
	if Looks(2) then bare = true end -- (straight from the looks, not through pcall)
	if answer == "error" then error("can't be asked") end
	return answer
end
-- luacheck: pop
Matrix.Run({
	name = "range-plate-secret", fixed = { client = client },
	dims = { { "look", { "rangeLookBrackets", "rangeLookTrail" } },
		{ "event", { "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED" } },
		{ "answer", { "target", "other", "secret", "error" } } },
	cell = function(c)
		env.Target(false)
		env.Only(c.look)
		ns.RangeHintPickSpell(116)
		ns.RangeHintRefresh()
		env.Answer(116, false, true)
		env.Target(true)
		Run(4)
		answer = c.answer == "target" or c.answer == "secret" and SECRET or c.answer == "error" and "error" or false
		asked, bare = false, false
		env.RL.driver:Hide()
		env.wow.Fire(c.event, "nameplate3")
		local drawn = env.RL.driver:IsShown()
		if c.answer == "secret" and bare and not asked then return "tested a secret" end
		return (bare and c.answer == "error" and "errored" or "fine") .. (drawn and ", drawn again" or ", left")
	end,
	expect = function(c)
		if c.look == "rangeLookTrail" then return "fine, left" end -- (not on a nameplate: plates not heard)
		return (c.answer == "target" or c.answer == "secret") and "fine, drawn again" or "fine, left"
	end,
})

-- Where the Addons page is scrolled to as you go between its views (fix card
-- Tools/audits/2026-12-26-addons-scroll.md):
--   python -I Tools/offline/run.py Tools/offline/addonsscrollmatrix.lua [forever|retail] < /dev/null
-- A page opened starts at its top; a back button returns to where you were; a redraw moves nothing.
-- The scroll frame is a stand-in that holds its offset and, like the game's bar, keeps it in its range.
local client = arg and arg[1] or "forever"
local stage = dofile("Tools/offline/addonspagestage.lua")(client)
local AP = stage.AP
local timers = {}
stage.Open()
local scroll = AP.Panel():GetParent()
while scroll and scroll:GetObjectType() ~= "ScrollFrame" do scroll = scroll:GetParent() end
assert(scroll, "the page has no scroll frame")
local at, range = 0, 1000
rawset(scroll, "GetVerticalScroll", function() return at end)
rawset(scroll, "GetVerticalScrollRange", function() return range end)
rawset(scroll, "SetVerticalScroll", function(_, y) at = math.max(0, math.min(range, y)) end)
local afterWas = C_Timer.After
local function NextFrame()
	local due = timers
	timers = {}
	for _, fn in ipairs(due) do fn() end
end
local function Module() -- (the suite page's first module card)
	stage.Click(AP.detailView.cards[1])
end
local function Back() stage.Click(AP.detailView.back) end
local PATHS = {
	addon = function() AP.Home() at = 400 AP.Open("Sue") end,
	module = function() AP.Open("Sue") at = 400 Module() end,
	modulesuite = function() AP.Open("Sue") at = 400 Module() at = 50 Back() end,
	home = function() AP.Home() at = 400 AP.Open("Solo") at = 50 Back() end,
	homefrommodule = function() AP.Home() at = 400 AP.Open("Sue") at = 300 Module() at = 50 Back() Back() end,
	find = function() AP.Home() at = 400 AP.OpenFind() end,
	findhome = function() AP.Home() at = 400 AP.OpenFind() at = 50 stage.Click(AP.findView.back) end,
	redraw = function() AP.Open("Sue") at = 400 AP.Redraw() end,
	homeredraw = function() AP.Home() at = 400 AP.Redraw() end,
	filtered = function() AP.Home() at = 400 AP.Open("Solo") AP.SetFilter("all", "conflicts", "") AP.Home() end,
	again = function() AP.Open("Sue") at = 400 Module() Back() AP.Home() AP.Open("Sue") end, -- (opened anew: its top)
}
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "addons-scroll",
	fixed = { client = client },
	dims = {
		{ "path", { "addon", "module", "modulesuite", "home", "homefrommodule", "find", "findhome", "redraw", "homeredraw", "filtered", "again" } },
		{ "bar", { "long", "short", "late" } }, -- (short: the page ends at 120; late: the range is the last page's till the next frame)
	},
	cell = function(c)
		C_Timer.After = function(_, fn) timers[#timers + 1] = fn end -- luacheck: ignore 122
		range = 1000
		AP.SetFilter("all", "all", "")
		AP.Open("Unread")
		AP.Home()
		NextFrame()
		range = c.bar == "late" and 100 or 1000
		PATHS[c.path]()
		range = c.bar == "short" and 120 or 1000
		at = math.min(at, range)
		NextFrame()
		C_Timer.After = afterWas -- luacheck: ignore 122
		return at
	end,
	expect = function(c)
		local back = c.path == "modulesuite" or c.path == "home" or c.path == "homefrommodule" or c.path == "findhome"
		local stay = c.path == "redraw" or c.path == "homeredraw"
		if not (back or stay) then return "0" end
		return c.bar == "short" and "120" or "400"
	end,
})

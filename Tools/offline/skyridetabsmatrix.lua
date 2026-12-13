-- Skyriding Cam's page: each tab shows its own sliders' names, and no other
-- tab's (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-13-skyride-tab-names.md):
--   python -I Tools/offline/run.py Tools/offline/skyridetabsmatrix.lua retail < /dev/null
--   python -I Tools/audit.py diff Tools/offline/skyridetabsmatrix.lua retail --base <ref>
-- A slider's name sits on a row of its own beside it (Options.lua's
-- stack:InlineRow), made on the frame the slider is on as it's added: added
-- before it was put on its tab, every tab's names showed at once. (Found by
-- the prerelease sweep's "text over text", 2026-12-13.)

local client = arg and arg[1] or "retail" -- (skyriding is retail only)
local ns = dofile("Tools/offline/load.lua")(client)
ns.MakeLazyPages("skyridetabs")
local keyed = ns.FindableIds()

-- Each tab: a setting on it, and how many sliders it has.
local TABS = {
	takeoff = { "skyrideCamZoomOut", 3 }, surge = { "skyrideSurge", 4 }, ascent = { "skyrideAscent", 3 },
	whirl = { "skyrideWhirl", 4 }, halt = { "skyrideHalt", 4 }, wind = { "skyrideWind", 2 },
	climb = { "skyrideClimb", 2 }, dive = { "skyrideDive", 2 }, turn = { "skyrideFollow", 4 },
	land = { "skyrideCamZoomBack", 2 }, blend = { "skyrideMaxTurn", 4 }, cine = { "skyrideCine", 0 },
}
local names = {}
for name in pairs(TABS) do names[#names + 1] = name end
table.sort(names)

-- (Up to the page: the page itself isn't open here.)
local content = keyed.skyrideSurge and keyed.skyrideSurge.page.canvas.content
local function Shown(frame)
	while frame and frame ~= content do
		if rawget(frame, "_shown") == false then return false end
		frame = rawget(frame, "_parent")
	end
	return true
end
-- The tab a control is on: the first frame over it that opens as one.
local function Body(control)
	local frame = control
	while frame do
		if rawget(frame, "openSection") then return frame end
		frame = rawget(frame, "_parent")
	end
end
local sliders = {}
for id, entry in pairs(keyed) do
	local edges = id:find("^skyride") and entry.edges
	local control = edges and edges.top
	if control and rawget(control, "rowName") then sliders[#sliders + 1] = control end
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "skyride-tabs",
	fixed = { client = client },
	dims = { { "tab", names } },
	cell = function(c)
		local entry = keyed[TABS[c.tab][1]]
		local body = entry and entry.edges and Body(entry.edges.top)
		if not body then return "no tab" end
		body.openSection()
		local own, other, lost = 0, 0, 0
		for _, slider in ipairs(sliders) do
			local mine = Body(slider) == body
			local up = Shown(slider.rowName)
			if up and mine then own = own + 1 elseif up then other = other + 1 elseif mine then lost = lost + 1 end
		end
		return ("%d names, %d missing, %d of other tabs"):format(own, lost, other)
	end,
	expect = function(c) return ("%d names, 0 missing, 0 of other tabs"):format(TABS[c.tab][2]) end,
})

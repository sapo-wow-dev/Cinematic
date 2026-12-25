-- Quick Cams' names in the player's language, everywhere they're shown (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-25-quick-cam-names.md):
--   python -I Tools/offline/run.py Tools/offline/quickcamnamesmatrix.lua [forever|retail] < /dev/null
-- The names were shown as written in the code, English in every language. Each cell: a language, a cam whose name
-- German has, a place it's shown: the name there. A macro's name stays English: one on a bar is found by it.
local client = arg and arg[1] or "forever"
local locale, made, clock = "enUS", nil, 100
-- luacheck: push ignore 111 112 113 121 122
local function Install()
	GetLocale = function() return locale end
	GetCameraZoom = function() return 10 end
	UnitAffectingCombat = function() return false end
	InCombatLockdown = function() return false end
	IsIndoors = function() return false end
	GetTime = function() return clock end
	GetCursorPosition = function() return 500, 400 end
	hooksecurefunc = function() end
end
local copies, names, wheels = {}, {}, {}
for _, each in ipairs({ "enUS", "deDE" }) do
	locale = each
	local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
	ns.db.enabled, ns.db.cameraModes, ns.db.quickCams = true, true, true
	pcall(ns.OpenOptions, "Quick Cams")
	if ns.MakeLazyPages then ns.MakeLazyPages("quick cam names matrix") end
	names[each] = {}
	for _, move in ipairs(ns.QUICK_CAMS) do names[each][move.id] = _G["BINDING_NAME_" .. move.action] end
	-- (Opened once, for this copy's own frame: the next copy's has the same name.)
	ns.QuickWheel(true)
	clock = clock + 0.1
	ns.QuickWheel(false)
	wheels[each] = _G.CinematicQuickWheelFrame
	ns.QuickWheel(true)
	copies[each] = ns
end
GetMacroIndexByName = function() return 0 end
CreateMacro = function(name) made = name return 1 end
-- luacheck: pop
local ENGLISH = { spin = "Spin", out = "Zoom out", reveal = "Reveal", portrait = "Portrait" }
local GERMAN = { spin = "Drehen", out = "Herauszoomen", reveal = "Zeigen", portrait = "Porträt" }
-- Every text showing on a frame.
local function Texts(frame, list)
	list = list or {}
	for _, region in ipairs({ frame:GetRegions() }) do
		if region.GetText and region:IsShown() then list[#list + 1] = tostring(region:GetText()) end
	end
	for _, child in ipairs({ frame:GetChildren() }) do if child:IsShown() then Texts(child, list) end end
	return list
end
local function Named(seen, id)
	for _, text in ipairs(seen) do if text:find(GERMAN[id], 1, true) then return "German" end end
	for _, text in ipairs(seen) do if text:find(ENGLISH[id], 1, true) then return "English" end end
	return "not shown"
end
local PLACES = {
	page = function(ns) ns.quickCamsUI.draw() return Texts(ns.quickCamsUI.face) end,
	heading = function(ns, id) ns.quickCamsUI.select(id) return Texts(ns.quickCamsUI.panel) end,
	wheel = function(ns, _, lang)
		ns.QuickWheel(true)
		clock = clock + 0.1
		ns.QuickWheel(false)
		local seen = Texts(wheels[lang])
		ns.QuickWheel(true)
		return seen
	end,
	keybinding = function(_, id, lang) return { names[lang][id] } end,
	running = function(ns, id)
		ns.QuickCam(id, true)
		local name = ns.QuickCamRunning()
		ns.StopCameraScript()
		return { tostring(name) }
	end,
	macro = function(ns, id)
		made = nil
		ns.MakeQuickMacro(id)
		return { tostring(made) }
	end,
}
dofile("Tools/offline/matrix.lua").Run({
	name = "quick-cam-names",
	fixed = { client = client },
	dims = { { "language", { "enUS", "deDE" } }, { "cam", { "spin", "out", "reveal", "portrait" } },
		{ "place", { "page", "heading", "wheel", "keybinding", "running", "macro" } } },
	cell = function(c) return Named(PLACES[c.place](copies[c.language], c.cam, c.language), c.cam) end,
	pins = { { "language=enUS", "English" }, { "language=deDE", "German" }, { "place=macro", "English" } },
})

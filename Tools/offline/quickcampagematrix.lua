-- The Quick Cams page in another language: no text left in English (the audit kit's matrix, Tools/offline/matrix.lua;
-- fix card Tools/audits/2026-12-25-quick-cam-page.md):
--   python -I Tools/offline/run.py Tools/offline/quickcampagematrix.lua [forever|retail] [list] < /dev/null
-- B166. A made-up language: every text looked up comes back with a ~ before it. Each cell: what's picked on the page
-- (a cam, the wheel, adding one, a cam's emotes, moving one), a cam taken off or not, the wheel on your screen or not:
-- whether every text showing went through the lookup. (list: the ones that didn't.)
local client, list = arg and arg[1] or "forever", arg and arg[2] == "list"
-- luacheck: push ignore 111 112 113 121 122
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(_, addon)
	-- (The language from the start: the page is made as the files load here.)
	setmetatable(addon, { __newindex = function(t, key, value)
		rawset(t, key, value)
		if key == "L" then setmetatable(value, { __index = function(_, text) return "~" .. tostring(text) end }) end
	end })
	GetCameraZoom = function() return 10 end
	InCombatLockdown = function() return false end
	-- (A frame's SetText hooked as the game does it, for the page's key words.)
	hooksecurefunc = function(of, name, hook)
		if name ~= "SetText" or type(of) ~= "table" then return end
		local old = of.SetText
		of.SetText = function(self, text) old(self, text) hook(self, text) end
	end
end)
-- luacheck: pop
ns.db.enabled, ns.db.cameraModes, ns.db.quickCams = true, true, true
ns.OpenOptions("Quick Cams")
local ui = ns.quickCamsUI
if not ui then error("the page wasn't made") end
local page = ui.under:GetParent()
-- Ours to leave: numbers, a sign, an emote by its own command, the key a binding shows.
local EMOTES = {}
for _, pill in ipairs(ui.emotes) do if pill.token ~= "" then EMOTES[pill.token:lower()] = true end end
local function Fine(text)
	local bare = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
	return bare:find("~", 1, true) or not bare:find("%a") or EMOTES[bare:lower():match("%a+")]
end
local function English(frame, found)
	for _, region in ipairs({ frame:GetRegions() }) do
		local text = region.GetText and region:IsShown() and region:GetText()
		if type(text) == "string" and not Fine(text) then found[text] = true end
	end
	for _, child in ipairs({ frame:GetChildren() }) do
		if child:IsShown() and (not child.GetAlpha or child:GetAlpha() ~= 0) then English(child, found) end
	end
	return found
end
local PICKS = { "spin", "back", "flyby", "out", "hero", "reveal", "side", "portrait", "wheel", "add", "emotes", "moving" }
local function Click(want)
	local function Find(frame)
		for _, child in ipairs({ frame:GetChildren() }) do
			if child:IsShown() then
				if child.text and child.text.GetText and tostring(child.text:GetText()):gsub("~", "") == want then return child end
				local got = Find(child)
				if got then return got end
			end
		end
	end
	local button = Find(ui.panel)
	if button then button:GetScript("OnClick")(button) end
	return button
end
dofile("Tools/offline/matrix.lua").Run({
	name = "quick-cam-page",
	fixed = { client = client },
	dims = { { "picked", PICKS }, { "removed", { "no", "yes" } }, { "onscreen", { "no", "yes" } } },
	cell = function(c)
		ns.ResetQuickCams()
		if c.removed == "yes" then ns.RemoveQuickCam("flyby") end
		ns.db.quickHud = c.onscreen == "yes"
		ns.db.quickEmote_back = ""
		local id = c.picked
		if id == "emotes" or id == "moving" then id = "back" end
		ui.select(id)
		if c.picked == "emotes" and not Click("None") then return "no emote button" end
		if c.picked == "moving" and not Click("Move") then return "no Move button" end
		local found = English(page, {})
		if list then for text in pairs(found) do print("ENGLISH", c.picked, text) end end
		ui.select("wheel")
		return next(found) and "English left" or "all in your language"
	end,
	pins = { { "", "all in your language" } },
})

-- The /cine why window on the stand-in game, every frame's row with a stand-in frame, for the matrices of its list
-- (whypartsmatrix.lua, whyfightsmatrix.lua, whyrecentmatrix.lua): not a test of its own.
local client = arg and arg[1] or "forever"
-- luacheck: push ignore 111 112 113 121 122 212
local K = { now = 1000, client = client }
local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function()
	rawset(_G, "CinematicDB", { resetKept = true })
end)
InCombatLockdown = function() return false end
GetTime = function() return K.now end
UIParent.GetWidth, UIParent.GetHeight = function() return 1000 end, function() return 700 end
UIParent.GetEffectiveScale = function() return 1 end
-- luacheck: pop
ns.db.handleFrames, ns.db.handleAddonFrames = true, true
ns.EditModeActive = function() return false end
ns.lastCinematic = true
local entries, byKey = {}, {}
for _, item in ipairs(ns.COMBAT_SHOW) do
	if not item.key:find("^addon:") then
		local frame = CreateFrame("Frame", nil, UIParent)
		frame.SetAlpha, frame.GetAlpha = function() end, function() return 1 end
		frame.GetRect = function() return 10, 10, 60, 40 end
		frame.GetEffectiveScale = function() return 1 end
		frame.IsVisible, frame.IsShown = function() return true end, function() return true end
		local entry = { frame = frame, name = item.frames and item.frames[1] or "WhyView_" .. item.key,
			group = item.groups and item.groups[1] or item.key }
		entries[#entries + 1] = entry
		byKey[item.key] = byKey[item.key] or entry
		table.insert(ns.managed, 1, entry)
	end
end
local function Note()
	for _, entry in ipairs(entries) do
		ns.WhyNote(entry, 0, ns.why.RowKey(entry), true, {}, {}, nil, nil, nil, nil, nil, false, nil, false, nil, {},
			nil, nil, nil, {}, nil, {})
	end
end
Note()
ns.WhyWindowTab("interface")
local view = ns.WhyWindowView()
local function Refill()
	Note()
	ns.WhyFill(view, true)
end
local function LineOf(what)
	for _, line in ipairs(view.lines) do if line:IsShown() and (line.key == what or line.group == what) then return line end end
end
local function Click(button) button:GetScript("OnClick")(button, "LeftButton") end

K.ns, K.view, K.byKey, K.Refill, K.LineOf, K.Click = ns, view, byKey, Refill, LineOf, Click
return K

-- The frames scan's walk over UIParent's top-level frames (the audit kit's matrix, Tools/offline/matrix.lua;
-- fix card Tools/audits/2026-12-18-scan-top-list.md):
--   python -I Tools/offline/run.py Tools/offline/scantopmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/scantopmatrix.lua forever --base <ref>
-- Frames.lua's ScanTopLevelFrames looks over every top-level frame for the game's damage meter and swing
-- timer (found by their names) and for added frames by name, only while the Damage meter or Swing timer
-- page is on. It made a new ~570-slot table of UIParent's children each scan round (8.2 KB, 0.87 ms in
-- /cine debug perf partsplit q18bb, Forever, 2026-12-18). Now a kept list, filled each call, as
-- ScanAddonFrames' (cfbce2d2).
-- Each cell: the group a probe frame ended in, and how many times UIParent's children were asked for in
-- one whole scan. Nothing may change in any cell: the garbage is its own check below the matrix.
-- kind: a frame named DamageMeter... (meters), SwingTimer... (swing), one a supported addon's row names
-- (left to its row), an added frame (extra), an added frame that is a window (never faded), an unnamed one.
-- pages: the Damage meter and Swing timer pages' rows on or off (off: no walk at all).
local client = arg and arg[1] or "forever"
-- luacheck: push ignore 111 112 113 121 122
local ns, wow = dofile("Tools/offline/load.lua")(client)
-- luacheck: pop

rawset(_G, "UIPanelWindows", {}) -- (the stand-in answers "stub" for any name: a window)
for _ = 1, 560 do wow.CreateFrame("Frame", nil, UIParent) end
local cell = 0
local walks = 0
local GetChildren = UIParent.GetChildren
rawset(UIParent, "GetChildren", function(...) walks = walks + 1 return GetChildren(...) end)
ns.db.handleFrames, ns.db.handleAddonFrames = true, true
ns.db.extraFrames = ns.db.extraFrames or {}
ns.ADDON_FRAMES = {}
local handled = true
ns.ShowInSectionOn = function() return handled end

local function GroupOf(frame)
	for _, entry in ipairs(ns.managed or {}) do
		if entry.frame == frame then return (entry.group:gsub("^extra:.*", "extra")) end
	end
	return "-"
end

local Matrix = dofile("Tools/offline/matrix.lua")
local cells = Matrix.Run({
	name = "scan-top",
	fixed = { client = client },
	dims = {
		{ "kind", { "meter", "swing", "rowClaimed", "extra", "extraWindow", "unnamed" } },
		{ "pages", { "on", "off" } },
	},
	cell = function(c)
		cell = cell + 1
		handled = c.pages == "on"
		local name
		if c.kind == "meter" then name = "DamageMeterSl" .. cell
		elseif c.kind == "swing" then name = "SwingTimerSl" .. cell
		elseif c.kind == "rowClaimed" then name = "DamageMeterRow" .. cell
		elseif c.kind == "extra" then name = "SlAdded" .. cell
		elseif c.kind == "extraWindow" then name = "SlWindow" .. cell end
		local frame = wow.CreateFrame("Frame", name, UIParent)
		rawset(frame, "GetFrameStrata", function() return "MEDIUM" end)
		if name then rawset(_G, name, frame) end
		if c.kind == "rowClaimed" then
			ns.addonRowNames = ns.addonRowNames or {}
			ns.addonRowNames[name] = true
		end
		if c.kind == "extra" or c.kind == "extraWindow" then ns.db.extraFrames[name] = true end
		if c.kind == "extraWindow" then ns.WINDOWS[name] = true end
		ns.managed = ns.managed or {}
		walks = 0
		ns.BuildManagedList()
		return ("%s walks=%d"):format(GroupOf(frame), walks)
	end,
	pins = {
		{ "", "- walks=0" },
		{ "kind=meter pages=on", "meters walks=1" },
		{ "kind=swing pages=on", "swing walks=1" },
		{ "kind=rowClaimed pages=on", "- walks=1" },
		{ "kind=extra pages=on", "extra walks=1" },
		{ "kind=extraWindow pages=on", "- walks=1" },
		{ "kind=unnamed pages=on", "- walks=1" },
		-- (An added frame is found by its name below the walk too: the pages off, it is still added.)
		{ "kind=extra pages=off", "extra walks=0" },
	},
})

-- The garbage: one whole scan with the pages on, the new way against the old (ns.perfOld.scanKids: a fresh
-- table). The stand-in's own GetChildren makes a ~9 KB table each call and the game's makes none: these are
-- the stand-in's numbers; the real figure is /cine debug perf partsplit's "top level frames" part.
if os.getenv("MATRIX_NOPINS") ~= "1" then
	local failed = (cells and cells.fails or 0) > 0
	local function Check(ok, text)
		print((ok and "PASS " or "FAIL ") .. "scan-top | client=" .. client .. ": " .. text)
		if not ok then failed = true end
	end
	handled = true
	local function KB()
		collectgarbage("stop") -- (no full collect first: it shrinks the stack, and a 570-value call grows it again)
		local before = collectgarbage("count")
		ns.BuildManagedList()
		local used = collectgarbage("count") - before
		collectgarbage("restart")
		return used
	end
	KB()
	ns.perfOld = { scanKids = true }
	local oldKB = KB()
	ns.perfOld = nil
	KB()
	local newKB = KB()
	handled = false
	KB()
	local offKB = KB()
	print(("a whole scan, the pages on: %.1f KB, old way %.1f KB, pages off %.1f KB"):format(newKB, oldKB, offKB))
	Check(oldKB - offKB > 8, ("old way: the walk made over 8 KB (%.1f)"):format(oldKB - offKB))
	Check(newKB - offKB < (oldKB - offKB) * 0.75,
		("the new walk makes well under the old way's (%.1f against %.1f)"):format(newKB - offKB, oldKB - offKB))
	if failed then os.exit(1) end
end

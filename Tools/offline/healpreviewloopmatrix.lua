-- Heal Vision's page preview tick when reading a setting fails (the audit
-- kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-11-heal-preview-loop.md):
--   python -I Tools/offline/run.py Tools/offline/healpreviewloopmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/healpreviewloopmatrix.lua --base <ref>
-- The preview (ns.MakeHealVisionPreview) ticked for 3 seconds at 0.05 s a
-- frame, its settings read fine or every read throwing (a bad value). Each
-- cell: "ran" (no error), or how the errors went: "thrown" (each tick's
-- error out of the frame's script, on and on, while the page is open) or
-- "stopped" (caught, reported, the loop shut after the game's repeat limit).
-- The rule: a page preview's loop never throws out of its script; a stuck
-- one stops (ns.SetOnUpdate, Diagnostics.lua).

local client = arg and arg[1] or "forever"
local now = 100
local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	GetTime = function() return now end
	-- luacheck: pop
end
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
ns.ReportError = function() end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "heal-preview-loop",
	fixed = { client = client },
	dims = {
		{ "read", { "fine", "throws" } },
	},
	cell = function(c)
		local get = function(key)
			if c.read == "throws" then error("bad setting " .. tostring(key)) end
			return ns.DEFAULTS[key]
		end
		local preview = ns.MakeHealVisionPreview(UIParent, 600, get)
		local thrown, ticks = 0, 0
		for _ = 1, 60 do
			now = now + 0.05
			local script = preview:GetScript("OnUpdate")
			if not script then break end
			ticks = ticks + 1
			if not pcall(script, preview, 0.05) then thrown = thrown + 1 end
		end
		if thrown > 0 then return "thrown" end
		if c.read == "throws" then return ticks < 60 and "stopped" or "caught, still running" end
		return "ran"
	end,
	pins = {
		{ "read=fine", "ran" },
		{ "read=throws", "stopped" },
	},
})

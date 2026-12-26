-- Heal Vision's preview works when its page is the first Vision page opened (CoveredRow made at load, not by another preview)
-- The audit of 2026-12-19 found ns.VisionPreviewCoveredRow set only when another page's preview was made, while the
-- Heal plates preview's loop (ns.MakeHealVisionPreview) calls it ten times a second: opened first, with the
-- mouse on a watched row, every tick threw a nil call and the loop was stopped. Now made at file load.
--   python -I Tools/offline/run.py Tools/offline/healfirstpreview.lua [forever|retail] < /dev/null

local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
ns.ReportError = function() end

local failed = 0
local function Check(ok, text)
	if ok then print("PASS " .. text) else failed = failed + 1 print("FAIL " .. text) end
end

-- Nothing has built a page preview yet in this fresh load.
Check(type(ns.VisionPreviewCoveredRow) == "function", "ns.VisionPreviewCoveredRow exists before any Vision preview is made")
Check(type(ns.MakeHealVisionPreview) == "function", "the Heal plates preview is there")

-- Called with nothing under the mouse: false, no error.
ns.MouseFocus = function() return nil end
local ok, covered = pcall(ns.VisionPreviewCoveredRow, { GetFrameStrata = function() return "MEDIUM" end })
Check(ok and covered == false, "no frame under the mouse: not covered (" .. tostring(ok) .. ", " .. tostring(covered) .. ")")

-- A higher-strata frame that is not the row or in it covers it.
local row = { GetFrameStrata = function() return "MEDIUM" end, GetFrameLevel = function() return 5 end }
local popup = { GetFrameStrata = function() return "DIALOG" end, GetFrameLevel = function() return 1 end,
	GetParent = function() return nil end }
ns.MouseFocus = function() return popup end
ok, covered = pcall(ns.VisionPreviewCoveredRow, row)
Check(ok and covered == true, "a DIALOG popup over a MEDIUM row covers it (" .. tostring(ok) .. ", " .. tostring(covered) .. ")")

-- The row itself under the mouse: not covered.
ns.MouseFocus = function() return row end
row.GetParent = function() return nil end
ok, covered = pcall(ns.VisionPreviewCoveredRow, row)
Check(ok and covered == false, "the row itself under the mouse is not covered")

if failed > 0 then os.exit(1) end

-- /cine debug previewloop: the theme preview's "Cannot anchor to a region
-- dependent on it" (UnitStyle.lua DressUnit, the health bar pinned to the
-- portrait), seen as its Visions tab opened (2026-11-20, the Favorites test).
-- A test kit test (Dev/TestKit.lua), nothing to do. Steps:
--   1 open        Your themes opened, its preview there (PASS/FAIL)
--   2-5 pages     Style, Your themes, Style, Your themes (Style > General's Pages
--                 and General tabs till 2026-12-26): per page, the units whose
--                 portrait hangs on their own health bar with the chain of
--                 anchors (ns.PreviewAnchorCheck), the addon log's preview lines;
--                 PASS when no loop was seen; on Style the preview hidden (or
--                 popped out), on Your themes shown; a screenshot of each
-- Into CinematicDB.previewLoopTestLog. Dev copy only.
local _, ns = ...

-- The addon log's lines since mark that matter here.
local function NewLines(mark)
	local log = CinematicDB and CinematicDB.log or {}
	local out = {}
	for i = mark + 1, #log do
		local line = tostring(log[i])
		if line:find("preview anchors", 1, true) or line:find("UnitStyle.lua", 1, true) then out[#out + 1] = line end
	end
	return out
end

local PAGES = { Style = "Style General", ["Your themes"] = "Style Themes" }
local function Click(number, label)
	return { key = "click" .. number, title = label .. " opened", seconds = 3, run = function(r)
		local mark, loops = #(CinematicDB.log or {}), ns.previewLoops or 0
		local ok, err = pcall(ns.OpenOptions, PAGES[label])
		r:Verdict(ok, ("opened %s%s"):format(label, ok and "" or (": " .. tostring(err))))
		r:Sleep(1)
		r:Shot(label .. " " .. number, { behind = ns.generalStylePreview })
		-- (The preview on Your themes only, unless popped out: its window kept.)
		local preview = ns.generalStylePreview
		local popped = preview and ns.StylePreviewIsPopped and ns.StylePreviewIsPopped(preview)
		local shown = preview and preview:IsVisible()
		r:Verdict(popped or shown == (label == "Your themes"), ("preview %s on %s%s"):format(shown and "shown" or "hidden",
			label, popped and " (popped out)" or ""))
		local lines = NewLines(mark)
		for _, line in ipairs(lines) do r:Log("log: " .. line) end
		local seen = (ns.previewLoops or 0) - loops
		r:Verdict(seen == 0, ("%d anchor loop(s), %d preview log line(s)"):format(seen, #lines))
	end }
end

ns.TestKit.Define({
	name = "previewloop",
	key = "previewLoopTest",
	title = "Preview loop test",
	about = "The Style page and Your themes opened in turn: no portrait/health anchor loop, nothing to do",
	settings = { "styleTheme", "ufShape", "styleGeneral" },
	gamepad = false, -- (the settings' tabs are clicked as with the mouse)
	context = function()
		return ("preview check %s, loops so far %s"):format(tostring(ns.PreviewAnchorCheck ~= nil),
			tostring(ns.previewLoops or 0))
	end,
	steps = {
		{ key = "open", title = "Your themes opened", seconds = 2, run = function(r)
			-- (Style left out: none of its pages or checks are made, q49ef 2026-12-06.)
			if ns.ModuleLoaded and not ns.ModuleLoaded("style") then
				r:Fail("Style is left out on this login: Load Style (its General page's top line), /reload, run again")
				return
			end
			if not (ns.OpenOptions and ns.PreviewAnchorCheck) then
				r:Fail("the settings or the preview check aren't there")
				return
			end
			local mark = #(CinematicDB.log or {})
			local ok, err = pcall(ns.OpenOptions, "Style Themes")
			r:Sleep(1)
			for _, line in ipairs(NewLines(mark)) do r:Log("log: " .. line) end
			r:Verdict(ok and ns.generalStylePreview ~= nil, ("opened %s, preview %s"):format(
				ok and "ok" or tostring(err), tostring(ns.generalStylePreview ~= nil)))
		end },
		Click(1, "Style"),
		Click(2, "Your themes"),
		Click(3, "Style"),
		Click(4, "Your themes"),
	},
})

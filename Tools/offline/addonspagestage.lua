-- The Addons page (UI/AddonsPage.lua) up as a player has it, with addons made up for a test: used by the
-- addons*matrix.lua state matrices. Not a test itself.
--   local stage = dofile("Tools/offline/addonspagestage.lua")(client)
--   stage.ns, stage.AP, stage.db; stage.info[name] = { loaded =, reason = } (GetAddOnInfo's), read as asked
-- Installed: Solo (supported), Unread (no support), Sue (a suite, supported) with SueA (supported) and SueB.
-- (One list for the whole run: the page reads which addon is whose module once.)
-- luacheck: ignore 111 112 113 121 122
return function(client, names, deps)
	local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc")
	local stage = { ns = ns, AP = ns.AddonsPage, db = ns.db, info = {} }
	names = names or { "Solo", "Unread", "Sue", "SueA", "SueB" }
	deps = deps or { SueA = "Sue", SueB = "Sue" }
	for _, name in ipairs({ "Solo", "Sue", "SueA" }) do
		table.insert(ns.ADDON_FRAMES, { addon = name, key = "stage" .. name, label = name .. " frame", short = name .. " frame",
			about = "made up for a test", names = { name .. "Frame" } })
	end
	local loadedWas = ns.AddOnLoaded
	ns.AddOnLoaded = function(name)
		local info = stage.info[name]
		if info then return info.loaded end
		for _, n in ipairs(names) do if n == name then return true end end
		return loadedWas(name)
	end
	C_AddOns = C_AddOns or {}
	C_AddOns.GetNumAddOns = function() return #names end
	C_AddOns.GetAddOnInfo = function(i)
		local name = type(i) == "number" and names[i] or i
		local info = stage.info[name] or { loaded = true }
		return name, name, "", info.reason == nil, info.reason, "INSECURE"
	end
	C_AddOns.GetAddOnDependencies = function(name) return deps[name] end
	function stage.Open()
		ns.MakeLazyPages("addonspage")
		local canvas = ns.PageCanvas("Advanced Frames")
		canvas:Show()
		local onShow = canvas:GetScript("OnShow")
		if onShow then onShow(canvas) end
		ns.ShowHubPage("Advanced Frames")
		stage.AP.Redraw()
	end
	function stage.Click(b) b:GetScript("OnClick")(b, "LeftButton") end
	-- The home list's row of an addon, or nil.
	function stage.Row(name)
		for _, row in ipairs(stage.AP.homeView.rows) do
			if row:IsShown() and row.addon == name then return row end
		end
	end
	-- Found frames listed on the addon's page that is up (each has an X).
	function stage.FoundOnPage()
		local n = 0
		for _, item in ipairs(stage.AP.detailView.pool) do
			if item.kind == "row" and item.frame:IsShown() and item.dismiss:IsShown() then n = n + 1 end
		end
		return n
	end
	return stage
end

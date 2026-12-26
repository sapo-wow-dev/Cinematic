-- A page is as long as what's on it, however often it's opened or refreshed (the user 2026-12-26: "Fix the scrollbar", one
-- with nothing to scroll on Time of day). A cover hanging from the page's own bottom was counted in its length, so each
-- time made the page longer: the tint pages' while off (tintswitcheskit.lua), the Cursor page's Experimental warning here.
-- Every page, opened four times, in the Menu Lab's window.
--   python -I Tools/offline/run.py Tools/offline/pagecoverlength.lua [client]
-- luacheck: ignore 111 112 113
local client = arg and arg[1] or ...
client = client and client ~= "" and client or "forever"
local fails = 0
_G.MENU_DUMP_AFTER = function(ns, _, _, Flush)
	local looked = 0
	for page, canvas in pairs(ns.settingsCanvases) do
		local content = canvas.content
		if content then
			local heights = {}
			if pcall(ns.OpenOptions, page) then
				for i = 1, 4 do
					canvas:Hide()
					canvas:Show()
					ns.lowHealthKit.Refresh()
					Flush(SettingsPanel, 0.05)
					heights[i] = content:GetHeight()
				end
				looked = looked + 1
				if heights[4] - heights[2] > 1 then
					fails = fails + 1
					print(("FAIL %s grows: %.0f, %.0f, %.0f, %.0f"):format(page, unpack(heights)))
				end
			end
		end
	end
	-- (2026-12-26: the warning is over the window's page since bda94b27, not on the scrolled content: UI/ShowMouse.lua.)
	local gate, canvas = nil, ns.settingsCanvases["Cursor Hide"]
	CinematicDB.cursorHideAccepted = nil -- (the lab accepts it, to see the page under it)
	canvas:Hide()
	canvas:Show()
	ns.OpenOptions("Cursor Hide")
	Flush(SettingsPanel, 0.05)
	for _, kid in ipairs({ canvas:GetChildren() }) do if kid.layoutCover then gate = kid end end
	local lowest = gate and gate:IsShown() and gate:GetTop()
	for _, parts in ipairs(lowest and { { gate:GetChildren() }, { gate:GetRegions() } } or {}) do
		for _, part in ipairs(parts) do
			if part:IsShown() and part:GetBottom() then lowest = math.min(lowest, part:GetBottom()) end
		end
	end
	local fits = lowest and canvas:GetBottom() and lowest < gate:GetTop() and lowest >= canvas:GetBottom() - 1
	if not fits then fails = fails + 1 end
	print((fits and "PASS" or "FAIL") .. " the Cursor page's warning fits on it: " .. tostring(lowest) .. " above " .. tostring(canvas:GetBottom()))
	if looked < 5 then fails = fails + 1 end
	print((fails == 0 and "PASS " or "FAIL ") .. looked .. " pages keep their length " .. client)
end
local out = "Tools/style-lab/out/pagecoverlength-" .. client .. ".json"
assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, out)
os.remove(out)
if fails > 0 then os.exit(1) end

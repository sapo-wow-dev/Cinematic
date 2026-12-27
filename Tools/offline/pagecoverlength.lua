-- A page is as long as what's on it, however often it's opened or refreshed (the user 2026-12-26: "Fix the scrollbar", one
-- with nothing to scroll on Time of day). A cover hanging from the page's own bottom was counted in its length, so each
-- time made the page longer: the tint pages' while off (tintswitcheskit.lua), the Cursor page's Experimental warning (gone
-- since: cursorpage.lua).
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
	if looked < 5 then fails = fails + 1 end
	print((fails == 0 and "PASS " or "FAIL ") .. looked .. " pages keep their length " .. client)
end
local out = "Tools/style-lab/out/pagecoverlength-" .. client .. ".json"
assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, out)
os.remove(out)
if fails > 0 then os.exit(1) end

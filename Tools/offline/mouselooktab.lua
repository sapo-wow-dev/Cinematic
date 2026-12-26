-- The Mouse Look tab with Load Style off (B144: it was left empty): built, with its rows and flat boxes.
--   python -I Tools/offline/run.py Tools/offline/mouselooktab.lua [forever|retail] < /dev/null
local client = arg and arg[1] or "forever"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end
for _, style in ipairs({ true, false }) do
	local ns, wow = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function()
		CinematicDB = { loadStyle = style } -- luacheck: ignore 111 112
	end)
	local with = style and "Style on" or "Style off"
	Check(with .. ": as asked", (ns.LOOK_C ~= nil) == style)
	ns.MakeLazyPages("mouselooktab")
	local tab = ns.mouseLookTab
	Check(with .. ": the tab is built", tab ~= nil and tab.picture ~= nil and tab.first ~= nil and tab.second ~= nil)
	for _, text in ipairs(wow.warnings) do
		if text:find("MouseLook", 1, true) or text:find("ShoulderCam", 1, true)
			or text:find("ControlsPage", 1, true) or text:find("CardKit", 1, true) then Check(with .. ": no Lua error", false, text) end
	end
end
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)

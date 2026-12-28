-- Settings' views (Profile, Keybinds, Quality of Life, the Keyboard Map, Wheels) as each first opens by a click: every
-- switch in sight drawn as it's set, nothing refreshed first. Each is made by that click, long after the page's own
-- OnShow: Quality of Life's stayed plain white (2026-12-28). Made ahead, out of sight, then opened: the same.
--   python -I Tools/offline/many.py --clients viewfirstopen
-- luacheck: ignore 111 112 113 121 122 143
local client, ahead = arg and arg[1] or "forever", arg and arg[2] == "ahead"
if not ahead then
	local pipe = io.popen(("%s Tools/offline/viewfirstopen.lua %s ahead 2>&1"):format(os.getenv("CINE_LUA") or "lua5.1", client))
	local said = pipe:read("*a")
	pipe:close()
	io.write(said:match("[^\n]*viewfirstopen ahead[^\n]*") or said:sub(-600), "\n")
	if not said:find("PASS viewfirstopen ahead", 1, true) then io.write((said:gsub("[^\n]*warning[^\n]*\n", "")):sub(-1500)) os.exit(1) end
end
local out = ("Tools/style-lab/out/viewfirstopen-%s-%s.json"):format(client, ahead and "ahead" or "click")
local fails, tried = 0, 0
local function Check(ok, text)
	tried = tried + 1
	if not ok then fails = fails + 1 print("FAIL " .. text) end
end
_G.MENU_DUMP_AFTER = function(ns, _, _, Flush)
	ns.OpenCineModeSettings()
	Flush(SettingsPanel, 0.6)
	local tab = ns.settingsTab
	local function Look(name)
		local view, n, wrong = tab.views[name], 0, {}
		Check(view:IsVisible() and view.P, name .. ": open")
		local function Walk(frame)
			if not frame:IsVisible() then return end
			if rawget(frame, "knob") and rawget(frame, "track") and rawget(frame, "On") then
				n = n + 1
				if frame.on ~= frame.On() then wrong[#wrong + 1] = tostring(frame.searchLabel or frame.settingKey) end
			end
			for _, child in ipairs({ frame:GetChildren() }) do Walk(child) end
		end
		Walk(view)
		Check(#wrong == 0, ("%s: %d of %d switches not drawn as set: %s"):format(name, #wrong, n, table.concat(wrong, ", ")))
		return n
	end
	if ahead then
		for _, entry in ipairs(ns.lazySettingsPages) do
			for _, view in pairs(tab.views) do
				if entry.canvas == view then
					Check(not entry.made, entry.name .. ": not made yet")
					entry.Make("offline")
				end
			end
		end
	end
	local home = tab.views.home.P
	Check((tab.views.qol.P and true or false) == ahead, "Quality of Life made only by the click")
	home.helpers:GetScript("OnClick")(home.helpers, "LeftButton")
	Check(Look("qol") >= 2, "Quality of Life has switches in sight")
	for _, name in ipairs({ "map", "wheels", "profile", "keys" }) do
		tab.Show(name)
		Look(name)
	end
end
assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, out, "only=cinematic")
os.remove(out)
local label = ahead and "viewfirstopen ahead" or "viewfirstopen"
print(fails == 0 and ("PASS %s: %d checks"):format(label, tried) or ("FAIL %s: %d of %d"):format(label, fails, tried))
if fails > 0 then os.exit(1) end

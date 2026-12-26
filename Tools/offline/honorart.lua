-- /cine debug honorart (Dev/HonorArtTest.lua), offline: every step runs to DONE on both clients, no FAIL, four
-- screenshots, every texture's cut inside its file (or a repeat along one side), and no setting of yours changed.
--   python -I Tools/offline/run.py Tools/offline/honorart.lua < /dev/null
-- luacheck: push ignore 111 112 113 121 122 212 431
local fails = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then fails = fails + 1 end
end
for _, client in ipairs({ "forever", "retail" }) do
	print("== " .. client)
	local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
	local now, timers = 100, {}
	GetTime = function() return now end
	C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
	C_Timer.NewTicker = function() return { Cancel = function() end } end
	local shots = 0
	Screenshot = function() shots = shots + 1 end
	ns.IsCineModeOn = function() return false end
	ns.PadTestBox, ns.PadTestBoxHide = function() end, function() end
	SetPortraitTexture = function() end
	-- (Every file known but the made-up one; one atlas in the laurel ring's place, one elsewhere in the same file.)
	local ids, count = {}, 0
	GetFileIDFromPath = function(path)
		if path:find("NoSuchFile") then return nil end
		if not ids[path] then count = count + 1; ids[path] = 1000 + count end
		return ids[path]
	end
	local honor = GetFileIDFromPath("Interface\\PVPFrame\\PvPHonorSystem")
	C_Texture.GetAtlasElements = function() return { "ring-atlas", "other-atlas", "gone" } end
	C_Texture.GetAtlasInfo = function(name)
		if name == "gone" then return end
		local l = name == "ring-atlas" and 650 or 900
		return { file = honor, width = 238, height = 198, leftTexCoord = l / 1024, rightTexCoord = (l + 100 + (l == 650 and 138 or 0)) / 1024,
			topTexCoord = 10 / 1024, bottomTexCoord = 208 / 1024, tilesHorizontally = false, tilesVertically = false }
	end
	-- Every cut the boards make, watched.
	local cuts, outside = 0, 0
	local Create = CreateFrame
	CreateFrame = function(...)
		local frame = Create(...)
		local Make = frame.CreateTexture
		frame.CreateTexture = function(...)
			local tex = Make(...)
			tex.SetTexCoord = function(_, l, r, t, b)
				cuts = cuts + 1
				if not (l >= 0 and t >= 0 and l < r and t < b and (r <= 1 or b <= 1)) then outside = outside + 1 end
			end
			return tex
		end
		return frame
	end
	CinematicDB.honorArtTestLog = nil
	ns.HandleSlash("debug honorart full")
	for _ = 1, 1200 do
		now = now + 0.1
		local due = {}
		for i = #timers, 1, -1 do if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end end
		for i = #due, 1, -1 do due[i].fn() end
	end
	CreateFrame = Create
	local log = CinematicDB.honorArtTestLog or {}
	local done, bad, ring
	for _, line in ipairs(log) do
		if line:find("DONE: ") then done = line end
		if line:find("FAIL ") or line:find("error:") then bad = bad or line end
		if line:find("laurel ring: ring%-atlas, same place 100%%") then ring = line end
	end
	Check(done ~= nil, "it runs to the end: " .. tostring(done))
	Check(bad == nil, "no FAIL, no error: " .. tostring(bad or "none"))
	Check(ring ~= nil, "the ring's atlas found by its place: " .. tostring(ring))
	Check(shots == 4, shots .. " screenshots")
	Check(cuts > 100 and outside == 0, ("%d cuts seen, %d outside their file"):format(cuts, outside))
	Check(CinematicDB.honorArtTestUndo == nil, "nothing left to put back")
end
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
if fails > 0 then os.exit(1) end
-- luacheck: pop

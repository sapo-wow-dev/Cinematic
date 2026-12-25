-- A settings page asks for its saved switch (ns.PageSetting), never ns.Setting, for a feature held to CineMode
-- (Core.lua's OUTSIDE_CINE): that one's off while CineMode is, and greyed all of Heal Vision's new page (run q54d8).
--   python -I Tools/offline/run.py Tools/offline/pagesettinglint.lua < /dev/null
-- Reads every *Page*.lua the two .toc files list. PASS or FAIL with each line.
-- luacheck: ignore 111 112 113
local function Read(path)
	local file = io.open(path, "rb")
	local text = file and file:read("*a")
	if file then file:close() end
	return text
end
local held = {}
local block = assert(Read("Core.lua"):match("local OUTSIDE_CINE = (%b{})"), "no OUTSIDE_CINE in Core.lua")
for key in block:gsub("%-%-[^\n]*", ""):gmatch("([%w_]+)%s*=") do held[key] = true end
assert(held.handleHealVision, "OUTSIDE_CINE read wrong")
local function Lint(text)
	local out, n = {}, 0
	for line in (text .. "\n"):gmatch("(.-)\r?\n") do
		n = n + 1
		for key in line:gsub("%-%-.*", ""):gmatch("ns%.Setting%(\"([%w_]+)\"") do
			if held[key] then out[#out + 1] = n .. ": ns.Setting(\"" .. key .. "\")" end
		end
	end
	return out
end
assert(#Lint('return ns.Setting("handleHealVision") and true') == 1, "misses the line it's for")
assert(#Lint('return ns.PageSetting("handleHealVision") -- not ns.Setting("handleHealVision")') == 0, "takes a right line")
local files, seen, fails = 0, {}, 0
for _, toc in ipairs({ "Cinematic.toc", "CinematicDev.toc" }) do
	for line in Read(toc):gmatch("[^\r\n]+") do
		local path = line:gsub("\\", "/")
		if path:match("Page[%w]*%.lua$") and not path:match("^Dev/") and not seen[path] then
			seen[path], files = true, files + 1
			for _, bad in ipairs(Lint(Read(path) or "")) do
				fails = fails + 1
				print("FAIL " .. path .. ":" .. bad .. ": ns.PageSetting on a settings page")
			end
		end
	end
end
print((fails == 0 and "PASS" or "FAIL") .. (" pagesettinglint: %d pages, %d found"):format(files, fails))
os.exit(fails == 0 and 0 or 1)

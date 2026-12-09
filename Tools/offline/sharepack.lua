-- Profile codes, both forms (Profiles/Share.lua): the short CINE2 (packed with
-- C_EncodingUtil) and the older CINE1, on a stand-in codec (reversible, not real
-- Deflate: the sizes are the in-game profileshare test's):
--   python -I Tools/offline/run.py Tools/offline/sharepack.lua [forever|retail] < /dev/null
-- Checks: each built-in profile exports as CINE2 and reads back to the same
-- settings as its CINE1 form; CINE1 still reads; with no codec, Export writes
-- CINE1 and a CINE2 paste says "unpack"; a cut, changed or too-long CINE2
-- paste is "broken"; CINE3 is "newer". Exits 1 on any failure.

local client = arg and arg[1] or "forever"

-- The stand-in codec: "Z" + the text backwards, written as hex (base64 letters only).
local function Hex(s) return (s:gsub(".", function(c) return ("%02x"):format(c:byte()) end)) end
local CODEC = {
	CompressString = function(s) return "Z" .. s:reverse() end,
	DecompressString = function(s)
		if s:sub(1, 1) ~= "Z" then error("not packed") end
		return s:sub(2):reverse()
	end,
	EncodeBase64 = Hex,
	DecodeBase64 = function(s)
		if #s % 2 == 1 or s:find("[^%x]") then error("not base64") end
		return (s:gsub("%x%x", function(h) return string.char(tonumber(h, 16)) end))
	end,
}

local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	_G.C_EncodingUtil = CODEC
end)
ns.SwitchProfileLayout = function() end

local fails, passes = 0, 0
local function Check(ok, what)
	if ok then passes = passes + 1 else fails = fails + 1 print("FAIL " .. what) end
end

local function Same(a, b)
	if type(a) ~= type(b) then return false end
	if type(a) ~= "table" then return a == b end
	for k, v in pairs(a) do if not Same(v, b[k]) then return false end end
	for k in pairs(b) do if a[k] == nil then return false end end
	return true
end

local anyShort
for _, p in ipairs(ns.ALL_BUILTIN_PROFILES or ns.BUILTIN_PROFILES) do
	local name = p.name
	local short = ns.ExportProfile(name)
	local long = ns.ExportProfile(name, true)
	anyShort = anyShort or short
	Check(short:find("^CINE2:") ~= nil, name .. ": export is CINE2 (" .. short:sub(1, 8) .. ")")
	Check(long:find("^CINE1:") ~= nil, name .. ": long form is CINE1")
	local a, whyA = ns.ReadSharedProfile(short)
	local b, whyB = ns.ReadSharedProfile(long)
	Check(a ~= nil, name .. ": CINE2 reads back (" .. tostring(whyA) .. ")")
	Check(b ~= nil, name .. ": CINE1 reads back (" .. tostring(whyB) .. ")")
	if a and b then
		Check(Same(a.settings, b.settings) and a.count == b.count and a.name == b.name,
			name .. ": both forms read to the same settings")
		Check(a.count > 0, name .. ": settings came through (" .. a.count .. ")")
	end
	-- (Line breaks from a paste are ignored, as in CINE1.)
	Check(ns.ReadSharedProfile(short:sub(1, 40) .. "\n  " .. short:sub(41)) ~= nil, name .. ": CINE2 with a line break reads")
end

local body = anyShort:sub(7)
local function Why(text) return select(2, ns.ReadSharedProfile(text)) end
Check(Why("CINE2:" .. body:sub(1, -3)) == "broken", "a cut CINE2 is broken")
Check(Why("CINE2:" .. body:sub(1, 60) .. "00" .. body:sub(63)) == "broken", "a changed CINE2 is broken")
Check(Why("CINE2:" .. ("00"):rep(40000)) == "broken", "a CINE2 past 65536 letters is broken")
Check(Why("CINE2:not!hex") == "broken", "a CINE2 that won't decode is broken")
Check(Why("CINE3:" .. body) == "newer", "CINE3 asks for a newer version")

_G.C_EncodingUtil = false -- (nil would be the stand-in's stub: false is "not in this client")
local fallback = ns.ExportProfile("Cinema")
Check(fallback:find("^CINE1:") ~= nil, "no codec: Export writes CINE1")
Check(ns.ReadSharedProfile(fallback) ~= nil, "no codec: its CINE1 reads back")
Check(Why(anyShort) == "unpack", "no codec: a CINE2 paste says unpack")
_G.C_EncodingUtil = CODEC

print(("sharepack %s: %d passed, %d failed"):format(client, passes, fails))
-- (Tools/prerelease.py's judge: no PASS lines, so an all-passed end.)
if fails == 0 then print("sharepack: all passed") end
if fails > 0 then os.exit(1) end

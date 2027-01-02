-- Cinematic: frame maps. An addon's frames as plain data, the shape a Support
-- file's rows already have, made by Tools/census/census.py from a census (see
-- FrameCensus.lua) and reviewed by a person. Two sources:
--   * shipped maps (Support/Maps/<Addon>.lua call ns.AddFrameMap): become rows of
--     ns.ADDON_FRAMES exactly as a hand-written Support file's. A line marked
--     sure = false is a guess: kept on the map, never turned on by it.
--   * your own (the Scan frames tab): the frames you ticked, saved account-wide
--     in db.frameMaps[addon][frame name]. They fade as any added frame does
--     (ns.AdoptFoundFrame); the shipped lists always win over them.
-- And the out-of-date check: how many of a map's named frames are still there
-- while its addon is loaded (an addon update renames frames).
--
-- Cost: a map is read once, at load, into rows; the check is a few _G reads per
-- named frame, once at login after a delay and when the page opens. Nothing
-- per frame or per tick.
local _, ns = ...
local CreateFrame, _, C_Timer = ns.TimedFile("FrameMaps.lua")
local L = ns.L

local STALE_SHARE = 0.25 -- more than this share of the names missing: out of date
local STALE_MIN = 4 -- a map with fewer names isn't judged

ns.FRAME_MAPS = {}

local function Short(addon)
	return (addon:gsub("_?%u?%l*UI$", ""))
end

-- A shipped map: { addon =, version = (the addon's, when the census was made),
-- frames = { { name = or match =, row =, label =, hookAlpha =, sure = } } }.
function ns.AddFrameMap(map)
	if type(map) ~= "table" or type(map.addon) ~= "string" or type(map.frames) ~= "table" then return end
	table.insert(ns.FRAME_MAPS, map)
	for i, line in ipairs(map.frames) do
		if line.sure ~= false and (line.name or line.match) then
			local known = {
				key = "map" .. map.addon .. i,
				label = line.label or line.name or line.match,
				about = L["a frame found by a scan"],
				names = line.name and { line.name } or nil,
				patterns = line.match and { line.match } or nil,
				follows = line.row,
				hookAlpha = line.hookAlpha or false,
				addon = map.addon, suite = map.addon, short = line.label or Short(map.addon),
			}
			table.insert(ns.ADDON_FRAMES, known)
		end
	end
end

-- The named frames a map, shipped or yours, expects for an addon.
local function Expected(addon)
	local names, seen = {}, {}
	for _, map in ipairs(ns.FRAME_MAPS) do
		if map.addon == addon then
			for _, line in ipairs(map.frames) do
				if line.name and line.sure ~= false and not seen[line.name] then
					seen[line.name] = true
					names[#names + 1] = line.name
				end
			end
		end
	end
	local mine = ns.db and type(ns.db.frameMaps) == "table" and ns.db.frameMaps[addon]
	if type(mine) == "table" then
		for name in pairs(mine) do
			if not seen[name] then
				seen[name] = true
				names[#names + 1] = name
			end
		end
	end
	table.sort(names)
	return names
end

local function VersionOf(addon)
	local get = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
	local ok, version = pcall(get, addon, "Version")
	return ok and type(version) == "string" and version or nil
end

-- { expected =, missing = {names}, stale =, version = installed, madeFor = the map's } or nil
-- (no map for this addon, or it isn't loaded).
function ns.FrameMapStatus(addon)
	if not ns.AddOnLoaded(addon) then return nil end
	local names = Expected(addon)
	if #names == 0 then return nil end
	local missing = {}
	for _, name in ipairs(names) do
		if type(_G[name]) ~= "table" then missing[#missing + 1] = name end
	end
	local madeFor
	for _, map in ipairs(ns.FRAME_MAPS) do
		if map.addon == addon then madeFor = map.version end
	end
	return { expected = #names, missing = missing, version = VersionOf(addon), madeFor = madeFor,
		stale = #names >= STALE_MIN and #missing / #names > STALE_SHARE }
end

-- Every addon with a map, shipped or yours.
function ns.FrameMapAddons()
	local list, seen = {}, {}
	for _, map in ipairs(ns.FRAME_MAPS) do
		if not seen[map.addon] then seen[map.addon] = true list[#list + 1] = map.addon end
	end
	for addon in pairs(ns.db and type(ns.db.frameMaps) == "table" and ns.db.frameMaps or {}) do
		if not seen[addon] then seen[addon] = true list[#list + 1] = addon end
	end
	table.sort(list)
	return list
end

-- Yours: turn a scanned frame on. Named ones only (an unnamed frame has no name
-- to save). Fades as an added frame, following the row the scan guessed, or the
-- one you picked. Returns true, or false and why.
function ns.FrameMapAccept(addon, name, row)
	if type(name) ~= "string" or name == "" then return false, L["no name"] end
	local db = ns.db
	if db.extraFrames[name] or ns.JoinedRow(name) then return true end
	if not ns.NoteFoundFrame(name) then return false, L["can't be faded"] end
	if row and ns.RowLabel(row) then
		db.foundFrames[name].follow = row
		ns.ROW_FALLBACK["extra:" .. name] = row
	end
	ns.AdoptFoundFrame(name)
	-- (A box joins the row of what's inside it, whatever was guessed: ns.AdoptFoundFrame.)
	local joined = ns.JoinedRow(name)
	if not db.extraFrames[name] and not joined then return false, "held by a row" end
	db.frameMaps[addon] = db.frameMaps[addon] or {}
	db.frameMaps[addon][name] = joined or row or true
	return true
end

function ns.FrameMapRemove(addon, name)
	local db = ns.db
	if db.frameMaps[addon] then db.frameMaps[addon][name] = nil end
	if db.frameMaps[addon] and not next(db.frameMaps[addon]) then db.frameMaps[addon] = nil end
	ns.LeaveRow(name)
	ns.ForgetExtraFrame(name)
	ns.BuildManagedList()
end

function ns.FrameMapAccepted(addon, name)
	local mine = ns.db and type(ns.db.frameMaps) == "table" and ns.db.frameMaps[addon]
	return type(mine) == "table" and mine[name] ~= nil
end

-- One log line per addon whose map is out of date, once, a while after login
-- (addons load late; a name read is a _G lookup).
do
	local done = false
	local frame = CreateFrame("Frame")
	frame:RegisterEvent("PLAYER_LOGIN")
	frame:SetScript("OnEvent", function(self)
		self:UnregisterEvent("PLAYER_LOGIN")
		C_Timer.After(20, function()
			if done then return end
			done = true
			for _, addon in ipairs(ns.FrameMapAddons()) do
				local status = ns.FrameMapStatus(addon)
				if status and status.stale then
					ns.Log("support", ("Frame map out of date: %s, %d of %d frames gone (map made for %s, installed %s)")
						:format(addon, #status.missing, status.expected, tostring(status.madeFor), tostring(status.version)))
				end
			end
		end)
	end)
end

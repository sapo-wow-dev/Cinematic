-- The old tests (written before the test kit) on the kit's log rules, with
-- their steps left exactly as tested (dev copy only). At login each one's
-- start function (ns.<fn>, which Slash.lua calls) gets a thin wrapper:
--   * a test with its own log (CinematicDB.<x>Log): on a fresh start (its
--     log made again or emptied) the run before is kept in <x>PrevLog and
--     the kit's context lines (client, build, zone, combat, group, addons,
--     UI scale) go on the new log;
--   * a test writing into the main log (ns.Log("<category>", ...)): its
--     lines are copied into CinematicDB.<cmd>KitLog as well, which keeps them
--     whole (the main log is trimmed) and gives it a previous run and an
--     archive like the rest; the context lines start it, once a session;
--   * at /reload or logout, every old test started that session gets one
--     closing line: the dev errors and blocked actions since it started.
-- /cine debug kit lists them under the kit's own tests. A test is rewritten
-- onto the kit (Dev/TestKit.lua) the next time it needs real work; then its
-- line here goes.
local _, ns = ...

-- cmd: what follows /cine debug; fn: ns.<fn>, its start; log or category:
-- where it writes (none: listed only).
local OLD = {
	-- (Empty since 2026-11-29: every test is on the kit. A test brought in
	-- from elsewhere could go here till it's rewritten.)
}
ns.TestKitOld = OLD -- (Tools/offline/testkitwrap.lua)

local Kit = ns.TestKit
local started = {} -- [entry] = { at, errors, blocked }: started this session
local mirrored = {} -- [category] = entry
local wrapped = 0

local function Pack(...) return { n = select("#", ...), ... } end
local function Stamp(text) return date("%H:%M:%S") .. " " .. text end
local function PrevKey(key) return (key:gsub("Log$", "PrevLog")) end
local function MirrorKey(entry) return entry.cmd .. "KitLog" end

local function Context(log, entry)
	if type(log) ~= "table" then return end
	log[#log + 1] = Stamp(("kit: /cine debug %s (%s, an old test wrapped by Dev/TestKitWrap.lua)"):format(
		entry.cmd, entry.file))
	for _, line in ipairs(Kit.ContextLines({})) do log[#log + 1] = Stamp("kit " .. line) end
end

local function Started(entry)
	if not started[entry] then
		local errors, blocked = Kit.Counts()
		started[entry] = { at = date("%H:%M:%S"), errors = errors, blocked = blocked }
	end
end

-- A test with its own log: started fresh when its list is new or emptied.
local function OwnLog(entry, orig)
	return function(...)
		local before = CinematicDB and CinematicDB[entry.log]
		local count = type(before) == "table" and #before or 0
		local call = {}
		entry.call = call
		local function Check()
			if entry.call ~= call or call.done or not CinematicDB then return end
			local now = CinematicDB[entry.log]
			if type(now) ~= "table" then return end
			-- (A stop typed mid-run adds to the same list: not a start.)
			if now == before and #now >= count then return end
			call.done = true
			if now ~= before and type(before) == "table" and count > 0 then CinematicDB[PrevKey(entry.log)] = before end
			Context(now, entry)
			started[entry] = nil
			Started(entry)
		end
		local results = Pack(orig(...))
		Check()
		C_Timer.After(0.5, Check)
		C_Timer.After(2, Check)
		return unpack(results, 1, results.n)
	end
end

-- A test writing into the main log: copied into <cmd>KitLog, fresh each session.
local function MainLog(entry, orig)
	return function(...)
		if CinematicDB then
			local key = MirrorKey(entry)
			if not started[entry] then
				if type(CinematicDB[key]) == "table" and #CinematicDB[key] > 0 then
					CinematicDB[key:gsub("KitLog$", "KitPrevLog")] = CinematicDB[key]
				end
				CinematicDB[key] = {}
				Context(CinematicDB[key], entry)
				Started(entry)
			else
				local log = CinematicDB[key]
				if log then log[#log + 1] = Stamp(("kit: /cine debug %s typed again"):format(entry.cmd)) end
			end
		end
		return orig(...)
	end
end

-- One old test wrapped (Tools/offline/testkitwrap.lua drives stand-ins
-- through it). Returns true when it was.
function Kit.WrapOld(entry)
	local orig = ns[entry.fn]
	if type(orig) ~= "function" or not (entry.log or entry.category) then return false end
	ns[entry.fn] = entry.log and OwnLog(entry, orig) or MainLog(entry, orig)
	wrapped = wrapped + 1
	if entry.category then mirrored[entry.category] = mirrored[entry.category] or entry end
	return true
end

local function Wrap()
	for _, entry in ipairs(OLD) do Kit.WrapOld(entry) end
	-- The main log's lines of a started category copied into its KitLog.
	local base = ns.Log
	if type(base) == "function" then
		ns.Log = function(category, text, ...)
			local entry = mirrored[category]
			if entry and started[entry] and CinematicDB then
				local log = CinematicDB[MirrorKey(entry)]
				if log then pcall(function() log[#log + 1] = Stamp(category .. ": " .. tostring(text)) end) end
			end
			return base(category, text, ...)
		end
	end
end

-- One closing line per old test started this session, as the game saves.
local function Close()
	if not CinematicDB then return end
	local errors, blocked = Kit.Counts()
	for entry, at in pairs(started) do
		local log = CinematicDB[entry.log or MirrorKey(entry)]
		if type(log) == "table" then
			log[#log + 1] = Stamp(("kit at /reload: errors +%d, blocked +%d since /cine debug %s at %s"):format(
				errors - at.errors, blocked - at.blocked, entry.cmd, at.at))
		end
	end
end

-- How many were wrapped at login, and the listed ones with a log whose start
-- function wasn't there (renamed or removed: fix the list).
function Kit.WrapState()
	local missing = {}
	for _, entry in ipairs(OLD) do
		if (entry.log or entry.category) and type(ns[entry.fn]) ~= "function" then missing[#missing + 1] = entry.cmd end
	end
	return wrapped, missing
end

Kit.CloseOld = Close -- (Tools/offline/testkit.lua: a /reload's closing lines)

-- The older tests for the test queue (Dev/TestQueue.lua): cmd, file and the
-- log their lines end up in. Kit.extraOld: stand-ins the offline check adds.
Kit.extraOld = {}
function Kit.OldTests()
	local out = {}
	for _, list in ipairs({ OLD, Kit.extraOld }) do
		for _, entry in ipairs(list) do
			out[#out + 1] = { cmd = entry.cmd, file = entry.file,
				logKey = entry.log or (entry.category and MirrorKey(entry)) or nil }
		end
	end
	return out
end
function Kit.OldTest(cmd)
	for _, entry in ipairs(Kit.OldTests()) do if entry.cmd == cmd then return entry end end
end

function Kit.ListWrapped()
	if #OLD == 0 then return end -- (every test on the kit since 2026-11-29)
	print(("old tests (%d wrapped: context lines, the run before kept, totals at /reload; rewritten onto the kit when next worked on):"):format(wrapped))
	for _, entry in ipairs(OLD) do
		print(("  %s - %s, log %s"):format(entry.cmd, entry.file,
			entry.log or (entry.category and (MirrorKey(entry) .. " (copied from the main log's " .. entry.category .. " lines)"))
			or "none of its own"))
	end
end

do
	local frame = CreateFrame("Frame")
	frame:RegisterEvent("PLAYER_LOGIN")
	frame:RegisterEvent("PLAYER_LOGOUT")
	frame:SetScript("OnEvent", function(_, event)
		if event == "PLAYER_LOGIN" then Wrap() else Close() end
	end)
end

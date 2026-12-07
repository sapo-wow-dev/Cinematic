-- /cine debug emoteguild: Emote Vision's "is in your guild" card counts a
-- player only when the game's UnitIsInMyGuild says so AND they are on your
-- guild list (Forever, 2026-12-07: the game said yes to Lilith Hexenveil, a
-- Horde player near an Alliance one; the list's only Lilith was Lilith Landon).
-- Offline: Tools/offline/emoteguild.lua. Hands off, one step, needs a guild:
--   1 list   your guild list as the game gives it: members, how many come
--            with a GUID (GetGuildRosterInfo's 17th), how names are written;
--            you found on it by GUID or by "First Last" (PASS/FAIL); the
--            check says yes for you (PASS/FAIL); every player on a nameplate
--            the game calls your guild's but the list doesn't (the Lilith
--            case), with their faction, logged
-- Into CinematicDB.emoteGuildTestLog. Dev copy only.
local _, ns = ...

local function Plain(value)
	if value == nil or (issecretvalue and issecretvalue(value)) then return nil end
	return value
end

ns.TestKit.Define({
	name = "emoteguild",
	key = "emoteGuildTest",
	title = "Emote Vision guild card: on your guild list too",
	about = "the guild card needs the guild list too: your list read, you found on it, plates the game wrongly calls guild",
	gamepad = false,
	settings = { "emoteVision", "emoteVisionGuild" },
	needs = "in a guild",
	context = function()
		local db = ns.db or {}
		return ("emoteVision %s, Guild moment %s, in a guild %s, faction %s"):format(tostring(db.emoteVision),
			tostring(db.emoteVisionGuild), tostring(IsInGuild()), tostring((UnitFactionGroup("player"))))
	end,
	steps = {
		{ key = "list", title = "your guild list and the guild check", handsOff = true, seconds = 6, run = function(r)
			if not IsInGuild() then r:Fail("not in a guild: the test needs one") return end
			if (Plain(GetNumGuildMembers()) or 0) == 0 and C_GuildInfo and C_GuildInfo.GuildRoster then
				C_GuildInfo.GuildRoster()
				r:Sleep(3)
			end
			local total = Plain(GetNumGuildMembers()) or 0
			local myGuid = Plain(UnitGUID("player"))
			local first, last = UnitName("player")
			first, last = Plain(first), Plain(last)
			local withGuid, byGuid, byName, samples = 0, nil, nil, {}
			for i = 1, total do
				local name, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, id = GetGuildRosterInfo(i)
				name, id = Plain(name), Plain(id)
				if type(id) == "string" and id:find("^Player%-") then withGuid = withGuid + 1 end
				if id and id == myGuid then byGuid = name end
				if name and first and (name == first .. " " .. tostring(last) or name == first) then byName = name end
				if #samples < 3 and name then samples[#samples + 1] = ("%q guid %s"):format(name, tostring(id)) end
			end
			r:Log(("list: %d members, %d with a GUID; first names as given: %s"):format(total, withGuid,
				table.concat(samples, "; ")))
			r:Log(("you: UnitName %q, %q; on the list by GUID %s, by name %s"):format(tostring(first),
				tostring(last), tostring(byGuid), tostring(byName)))
			r:Verdict(byGuid ~= nil or byName ~= nil, "you are on your own guild list (by GUID or name)")
			r:Probe("UnitIsInMyGuild(player)", function() return UnitIsInMyGuild("player") end)
			r:Verdict(ns.EmoteVisionInGuild("player") == true, "the guild check says yes for you")
			-- (The Lilith case: the game says guild, the list doesn't.)
			local seen, wrong = 0, 0
			for i = 1, 40 do
				local unit = "nameplate" .. i
				if ns.Flag(UnitExists(unit)) and ns.Flag(UnitIsPlayer(unit)) then
					seen = seen + 1
					if ns.Flag(UnitIsInMyGuild(unit)) and not ns.EmoteVisionInGuild(unit) then
						wrong = wrong + 1
						local n1, n2 = UnitName(unit)
						r:Log(("game says guild, not on the list: %s %s, %s"):format(tostring(Plain(n1)),
							tostring(Plain(n2)), tostring((UnitFactionGroup(unit)))))
					end
				end
			end
			r:Log(("player plates: %d; game says guild but not on the list: %d"):format(seen, wrong))
		end },
	},
})

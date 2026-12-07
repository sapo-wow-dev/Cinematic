-- /cine debug emoteguild: Emote Vision's "is in your guild" card counts a
-- player only when the game's UnitIsInMyGuild says so AND they are on your
-- guild list (Forever, 2026-12-07: the game said yes to Lilith Hexenveil, a
-- Horde player near an Alliance one; the list's only Lilith was Lilith Landon).
-- Offline: Tools/offline/emoteguild.lua, forevernames.lua. Hands off, two steps, needs a guild:
--   1 list   your guild list as the game gives it: members, how many come
--            with a GUID (GetGuildRosterInfo's 17th), how names are written;
--            you found on it by GUID or by "First Last" (PASS/FAIL); the
--            check says yes for you (PASS/FAIL); every player on a nameplate
--            the game calls your guild's but the list doesn't (the Lilith
--            case), with their faction, logged
--   2 names  your name as the game writes it: UnitName's two returns, your
--            own wave's emote line author (it's you by the whole name:
--            PASS/FAIL), the friend list's first name, the minimap's group
--            list (you by "First Last", not a stranger sharing your first
--            name: PASS/FAIL)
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
		-- (2026-12-07: players known by the whole name, ns.NameKey. How the
		-- game writes your name where it's compared: your own emote line's
		-- author (Chat's own-line check, Emote Vision), the friend list, the
		-- minimap's group list.)
		{ key = "names", title = "your name as the game writes it", handsOff = true, seconds = 6, run = function(r)
			local first, last = UnitName("player")
			first, last = Plain(first), Plain(last)
			local key = ns.UnitNameKey("player")
			r:Log(("UnitName(player): %q, %q; key %q; SURNAMES %s"):format(tostring(first), tostring(last),
				tostring(key), tostring(ns.SURNAMES)))
			-- Your own emote at no one: its line's author, as chat gives it.
			local heard
			local ear = CreateFrame("Frame")
			ear:RegisterEvent("CHAT_MSG_TEXT_EMOTE")
			ear:SetScript("OnEvent", function(_, _, text, author, ...)
				if not heard then heard = { text = Plain(text), author = Plain(author), guid = Plain((select(10, ...))) } end
			end)
			local ok, err = pcall(DoEmote, "WAVE", "none")
			r:Log("DoEmote(WAVE, none): " .. (ok and "ok" or tostring(err)))
			r:Sleep(2)
			ear:UnregisterAllEvents()
			if heard then
				r:Log(("own emote line: %q by author %q, guid %s"):format(tostring(heard.text), tostring(heard.author),
					tostring(heard.guid)))
				r:Verdict(ns.NameKey(heard.author) == key, ("own emote author %q is you by the whole name (%q)"):format(
					tostring(heard.author), tostring(key)))
			else
				r:Fail("no CHAT_MSG_TEXT_EMOTE for your own wave in 2 s")
			end
			-- The friend list's names.
			local n = C_FriendList and C_FriendList.GetNumFriends and C_FriendList.GetNumFriends() or 0
			local info = n > 0 and C_FriendList.GetFriendInfoByIndex and C_FriendList.GetFriendInfoByIndex(1)
			r:Log(("friends: %d; first as given: %q"):format(n, tostring(info and Plain(info.name))))
			-- The minimap's group list: you by your whole name.
			if ns.NodeKind and key then
				r:Verdict(ns.NodeKind(key) == "group", ("minimap: a dot named %q is your group (%s)"):format(key,
					tostring(ns.NodeKind(key))))
				if first and last then
					local stranger = first .. " Zzyzx"
					r:Verdict(ns.NodeKind(stranger) ~= "group", ("minimap: %q isn't (%s)"):format(stranger,
						tostring(ns.NodeKind(stranger))))
				end
			end
		end },
	},
})

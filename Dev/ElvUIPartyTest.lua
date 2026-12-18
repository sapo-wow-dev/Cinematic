-- /cine debug elvuiparty: ElvUI's party frame (ElvUF_Party) and the Party
-- frames row in CineMode. A player's report 2026-12-18: "How do I get my
-- ElvUI party frame to fade out? It's not doing that." Settles both halves:
-- that the row, as it comes (not in CINE_SHOW_DEFAULT: unticked), fades the frame
-- in CineMode, that ticked it stays up, and that it comes back with CineMode off.
-- Needs ElvUI with its party frames on and a party with another player in it.
-- Steps:
--   1 setup    ElvUI's party frame there, Cinematic knows it as a party-row frame, in a party
--   2 off      CineMode off: the frame and a member button up
--   3 default  CineMode on, the row as it comes (unticked): frame and member button gone (alpha 0)
--   4 ticked   CineMode on, the row ticked (Always): the frame stays up
--   5 back     CineMode off again: they come back
-- Into CinematicDB.elvuiPartyTestLog. Dev copy only.
local _, ns = ...
local Steps = ns.TestSteps

local forced = false -- ElvUI's sample frames are on because we're solo (putBack turns them off)
local function Elv()
	local engine = _G.ElvUI
	return type(engine) == "table" and type(engine[1]) == "table" and engine[1] or nil
end
local function Clean()
	if not forced then return "no sample frames to put back" end
	forced = false
	local E = Elv()
	local UF = E and E.GetModule and E:GetModule("UnitFrames", true)
	local header = UF and UF.headers and UF.headers.party
	if InCombatLockdown() then return "in a fight: ElvUI undoes its sample frames itself" end
	if UF and header and UF.HeaderConfig then UF:HeaderConfig(header) end
	return "ElvUI's sample party frames turned off"
end
local function Header() return _G.ElvUF_Party end
local function Member()
	return _G.ElvUF_PartyGroup1UnitButton1
end
local function Seen(frame)
	if type(frame) ~= "table" or not frame.GetEffectiveAlpha then return "none" end
	return ("shown %s, own %.2f, on screen %.2f"):format(tostring(ns.Flag(frame:IsShown())),
		frame:GetAlpha() or -1, frame:GetEffectiveAlpha() or -1)
end
local function Up(frame)
	return type(frame) == "table" and ns.Flag(frame:IsShown()) and (frame:GetEffectiveAlpha() or 0) > 0.9
end
local function Gone(frame)
	return type(frame) == "table" and (not ns.Flag(frame:IsShown()) or (frame:GetEffectiveAlpha() or 1) < 0.05)
end
local function Row(on)
	local show = {}
	for key, value in pairs(ns.db.cineShow or {}) do show[key] = value end
	show.party = on
	return show
end
local function Fields(r, label)
	r:Fields(label, {
		header = function() return Seen(Header()) end,
		member = function() return Seen(Member()) end,
		row = function() return tostring(ns.IsCineShowOn("party")) end,
		cine = function() return tostring(ns.lastCinematic) end,
		group = function() return ("%d in group, raid %s"):format(GetNumGroupMembers(), tostring(IsInRaid())) end,
	})
end
local function Managed()
	for _, entry in ipairs(ns.managed or {}) do
		if entry.frame == Header() then return entry end
	end
end

ns.TestKit.Define({
	name = "elvuiparty",
	key = "elvuiPartyTest",
	title = "ElvUI party frame and the Party frames row",
	about = "ElvUI's party frame fades in CineMode with the row as it comes, stays up with it ticked, comes back",
	needs = "ElvUI on with its party frames (in a party for real frames; solo uses ElvUI's sample frames)",
	gamepad = false,
	putBack = Clean,
	-- (The kit turns them on and asks for a Reload if off. ElvUI.toc has RequiredDeps:
	-- ElvUI_Libraries, off here too: q2fd3 enabled ElvUI alone and it never loaded.)
	addons = { "ElvUI_Libraries", "ElvUI" },
	cineMode = true, -- (the test switches CineMode itself, and puts it back)
	settings = { "handleFrames", "showInParty", "cineShow", "offInParty", "offInRaidGroup" },
	context = function()
		return ("ElvUI up: %s, ElvUF_Party: %s, group %d, CineMode %s"):format(tostring(ns.AddonUp("ElvUI")),
			tostring(Header() ~= nil), GetNumGroupMembers(), tostring(ns.lastCinematic))
	end,
	steps = {
		{ key = "setup", title = "ElvUI party frame, in a party", handsOff = true, run = function(r)
			if not ns.AddonUp("ElvUI") then r:Fail("ElvUI isn't loaded: turn it on and run again") return end
			r:AddonReady("ElvUI") -- (its recipe: install window skipped, the rest of its parts set up)
			-- In a party: the real frames. Solo: ElvUI's own sample mode (what its options
			-- use: UF:HeaderConfig(header, true) shows the header and every member button
			-- as you), undone by putBack, and by ElvUI itself when a fight starts.
			local E = Elv()
			local UF = E and E.GetModule and E:GetModule("UnitFrames", true)
			local header = UF and UF.headers and UF.headers.party
			if not (IsInGroup() and GetNumGroupMembers() > 1) then
				if not (UF and header and UF.HeaderConfig) then
					r:Fail("solo, and ElvUI has no party header to show as a sample (UF.headers.party)")
					return
				end
				if InCombatLockdown() then r:Fail("in a fight: ElvUI's sample frames can't be shown") return end
				forced = true
				UF:HeaderConfig(header, true)
				r:Sleep(1)
				r:Log("solo: ElvUI's own sample frames forced on (its HeaderConfig), not real party members")
			else
				r:Log("in a party: the real frames")
			end
			if not Header() then
				r:Fail("no ElvUF_Party: ElvUI's party frames are off (its UnitFrames, Party group, Enable)")
				return
			end
			r:Set("handleFrames", true)
			r:Set("showInParty", true)
			-- (Else CineMode stays off while grouped: the test names that one.)
			r:Set("offInParty", false)
			r:Set("offInRaidGroup", false)
			r:Set("cineShow", Row(nil))
			r:Log(("ElvUF_Party: %s; member button: %s"):format(Seen(Header()), Seen(Member())))
			local entry = Managed()
			r:Verdict(entry ~= nil, "Cinematic manages ElvUF_Party")
			r:Verdict(entry and entry.group == "party" or false,
				"its group is party: " .. tostring(entry and entry.group))
		end },
		{ key = "off", title = "CineMode off: the frame is up", handsOff = true, run = function(r)
			if not Header() then r:Skip("no ElvUF_Party") return end
			if not Steps.Cine(r, false, { keep = "elvuiparty:cine" }) then return end
			Fields(r, "CineMode off")
			r:Verdict(Up(Header()), "ElvUF_Party is up with CineMode off: " .. Seen(Header()))
			r:Verdict(Up(Member()), "a member button is up with CineMode off: " .. Seen(Member()))
		end },
		{ key = "default", title = "CineMode on, row as it comes (unticked): gone", proven = "qd582 2026-12-18, solo sample frames",
			handsOff = true, run = function(r)
			if not Header() then r:Skip("no ElvUF_Party") return end
			r:Set("cineShow", Row(nil))
			if not Steps.Cine(r, true) then return end
			Fields(r, "CineMode on, Party frames row at its default")
			r:Verdict(ns.IsCineShowOn("party") == false, "the Party frames row reads unticked as it comes")
			r:Verdict(Gone(Header()), "ElvUF_Party is gone with the row at its default: " .. Seen(Header()))
			r:Verdict(Gone(Member()), "a member button is gone with the row at its default: " .. Seen(Member()))
			r:Shot("Row at its default: no party frame should show", { behind = Header() })
		end },
		{ key = "ticked", title = "CineMode on, row ticked (Always): stays up", handsOff = true, run = function(r)
			if not Header() then r:Skip("no ElvUF_Party") return end
			r:Set("cineShow", Row(true))
			-- (On by itself: step 3 does it too, but a plain run skips step 3 as proven: q77ce
			-- ran this step with CineMode off, so "stays up" proved nothing.)
			if not Steps.Cine(r, true) then return end
			r:Verdict(ns.lastCinematic == true, "CineMode is on for this step")
			Fields(r, "CineMode on, Party frames row ticked")
			r:Verdict(ns.IsCineShowOn("party") == true, "the Party frames row reads ticked")
			r:Verdict(Up(Header()), "ElvUF_Party stays up with the row ticked: " .. Seen(Header()))
			r:Verdict(Up(Member()), "a member button stays up with the row ticked: " .. Seen(Member()))
			r:Shot("Row ticked: the party frame should show", { behind = Header() })
		end },
		{ key = "back", title = "CineMode off: it comes back", handsOff = true, run = function(r)
			if not Header() then r:Skip("no ElvUF_Party") return end
			if not Steps.Cine(r, false) then return end
			Fields(r, "CineMode off again")
			r:Verdict(Up(Header()), "ElvUF_Party is back with CineMode off: " .. Seen(Header()))
			r:Verdict(Up(Member()), "a member button is back: " .. Seen(Member()))
		end },
	},
})

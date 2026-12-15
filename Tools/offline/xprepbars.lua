-- The XP and rep bars' rows offline (StatusBars.lua, 2026-12-06): the game's
-- two bar slots each fade with the row of the bar they show (Experience bar,
-- Reputation bar; the Gamepad page's too), and the Show Advanced page's
-- "show it every N%" reveal: the step math, its gates, and the frames it
-- brings up. Probes q09ac and q7525 (WoW Forever) gave the shapes used here:
-- XP alone in the main slot; a watched faction takes the main slot and moves
-- XP to the second; GetWatchedFactionData's currentStanding,
-- currentReactionThreshold, nextReactionThreshold plain outside fights.
-- python -I Tools/offline/run.py Tools/offline/xprepbars.lua [forever|retail]
local client = arg and arg[1] or "forever"
local now = 1000
local xp, xpMax, level, xpSecret = 0, 1000, 10, false
local watched -- GetWatchedFactionData's answer

-- luacheck: push ignore 111 112 113 121 122 142 143
local ns, wow = dofile("Tools/offline/load.lua")(client, nil, function()
	GetTime = function() return now end
	UnitXP = function() return xp end
	UnitXPMax = function() return xpMax end
	UnitLevel = function() return level end
	IsXPUserDisabled = function() return false end
	issecretvalue = function(v) return xpSecret and v == xp end
	C_Reputation = C_Reputation or {}
	C_Reputation.GetWatchedFactionData = function() return watched end
	StatusTrackingBarInfo = { BarsEnum = { None = -1, Reputation = 1, Honor = 2, Artifact = 3, Experience = 4,
		Azerite = 5, HouseFavor = 6 } }
end)
-- luacheck: pop

local failed = 0
local function Check(ok, text, detail)
	print((ok and "PASS " or "FAIL ") .. text .. (detail and (" (" .. tostring(detail) .. ")") or ""))
	if not ok then failed = failed + 1 end
end
local function Has(list, name)
	for _, each in ipairs(list or {}) do
		if each == name then return true end
	end
	return false
end

local SB = ns.StatusBars
Check(SB ~= nil, "StatusBars.lua loaded")
-- (The rows list our stand-ins over the game's two slots, not the slots: q7010.)
local GAME_MAIN, GAME_SECOND = "MainStatusTrackingBarContainer", "SecondaryStatusTrackingBarContainer"
local MAIN, SECOND = "CinematicStatusSlot1", "CinematicStatusSlot2"

-- 1 The rows: two per place, labels of their own, the parent not faded.
local rows = {}
for _, item in ipairs(ns.COMBAT_SHOW) do rows[item.key] = item end
for _, key in ipairs({ "xp", "rep", "gamepadxp", "gamepadrep" }) do
	Check(rows[key] ~= nil, "row " .. key .. " there")
end
Check(rows.xp and rows.rep and rows.xp.label ~= rows.rep.label, "Experience and Reputation rows named apart",
	rows.xp and (rows.xp.label .. " / " .. rows.rep.label))
Check(rows.rep and rows.rep.default == rows.xp.default and rows.rep.notGamepad, "rep row starts as xp's (default, notGamepad)")
Check(rows.gamepadrep and rows.gamepadrep.gamepadOnly and rows.gamepadrep.page == "gamepad",
	"gamepadrep row on the Gamepad page, gamepad mode only")
local managerListed = false
for _, item in ipairs(ns.COMBAT_SHOW) do
	if Has(item.frames, "StatusTrackingBarManager") then managerListed = item.key end
end
Check(not managerListed, "no row fades StatusTrackingBarManager (it took both slots with it)", managerListed)
local slotListed = false
for _, item in ipairs(ns.COMBAT_SHOW) do
	if Has(item.frames, GAME_MAIN) or Has(item.frames, GAME_SECOND) then slotListed = item.key end
end
Check(not slotListed, "no row fades the game's slots themselves (their own alpha is the game's: q7010)", slotListed)
Check(_G[MAIN] ~= nil and _G[SECOND] ~= nil, "the stand-ins are made at load")

-- 2 The slots follow their bars.
local main, second = CreateFrame("Frame", GAME_MAIN), CreateFrame("Frame", GAME_SECOND)
main.shownBarIndex, second.shownBarIndex = 4, -1
_G[GAME_MAIN], _G[GAME_SECOND] = main, second
SB.Sort()
Check(Has(rows.xp.frames, MAIN) and not Has(rows.rep.frames, MAIN), "XP alone: main slot in the XP row")
Check(Has(rows.rep.frames, SECOND) and not Has(rows.xp.frames, SECOND), "XP alone: empty second slot in the rep row")
main.shownBarIndex, second.shownBarIndex = 1, 4 -- (q7525: a faction watched)
Check(SB.Sort() == true, "a faction watched: Sort says a slot moved")
Check(Has(rows.rep.frames, MAIN) and Has(rows.xp.frames, SECOND), "rep in main, XP in second: rows follow")
Check(not Has(rows.xp.frames, MAIN) and not Has(rows.rep.frames, SECOND), "each slot in one kind's row only")
Check(Has(rows.gamepadrep.frames, MAIN) and Has(rows.gamepadxp.frames, SECOND), "the Gamepad page's rows follow too")
Check(ns.HoverRowFor({ name = MAIN, group = "bars" }) == "rep" and ns.HoverRowFor({ name = SECOND, group = "bars" }) == "xp",
	"hover groups: each slot by its bar's row")
main.shownBarIndex = 2 -- (honor goes with rep)
Check(SB.Sort() == false and Has(rows.rep.frames, MAIN), "honor stays with the Reputation row")
local count = #rows.rep.frames
SB.Sort()
Check(#rows.rep.frames == count, "sorting again adds nothing (no duplicates)")

-- 2b A stand-in's alpha onto its slot's insides; the slot's own left alone.
-- (Hooks don't run offline, wow.lua: the stand-in's SetAlpha hook's own body.)
local function StandInAlpha(i, alpha)
	_G[i == 1 and MAIN or SECOND]:SetAlpha(alpha)
	SB.alpha[i] = alpha
	SB.ApplyAlpha(i)
end
-- (The stand-in game's frames read alpha 1 whatever is set: what's set is noted.)
local function Noted(object)
	object.SetAlpha = function(self, alpha) self.noted = alpha end
	object.GetAlpha = function(self) return self.noted or 1 end
	return object
end
local bar1, bar2 = Noted(CreateFrame("Frame", nil, main)), Noted(CreateFrame("Frame", nil, main))
main.BarFrameTexture = Noted(main:CreateTexture())
Noted(main)
Noted(second)
StandInAlpha(1, 0)
Check(bar1:GetAlpha() == 0 and bar2:GetAlpha() == 0 and main.BarFrameTexture:GetAlpha() == 0,
	"stand-in at 0: the slot's bars and frame art at 0", ("%s %s %s"):format(tostring(bar1:GetAlpha()),
	tostring(bar2:GetAlpha()), tostring(main.BarFrameTexture:GetAlpha())))
Check(main.noted == nil, "the slot's own alpha never set (the game's)", main.noted)
local bar3 = Noted(CreateFrame("Frame", nil, main)) -- (a divider from the pool, made later)
StandInAlpha(1, 0.5)
Check(bar3:GetAlpha() == 0.5 and bar1:GetAlpha() == 0.5, "a child made later gets it too")
StandInAlpha(1, 1)
Check(bar1:GetAlpha() == 1 and bar3:GetAlpha() == 1, "stand-in back at 1: all back")
Check(second.noted == nil and main.noted == nil, "neither slot's own alpha set")
-- 2c Held: something else puts a faded bar back to 1 (run q8c0a, 2026-12-06:
-- every child of the XP slot and its frame art at 1, the stand-in and
-- SB.alpha at 0, the bar on screen while Why said HIDDEN). Each part hooked
-- once; anyone's alpha but ours set back (SB.Held: the hook's own body).
StandInAlpha(1, 0)
Check(SB.held[bar1] == 1 and SB.held[bar3] == 1 and SB.held[main.BarFrameTexture] == 1,
	"the slot's children and frame art held, by slot")
for _, part in ipairs({ bar1, bar2, bar3, main.BarFrameTexture }) do
	part:SetAlpha(1) -- (someone else)
	SB.Held(part, 1)
end
Check(bar1:GetAlpha() == 0 and bar2:GetAlpha() == 0 and bar3:GetAlpha() == 0 and main.BarFrameTexture:GetAlpha() == 0,
	"set to 1 by someone else while faded: back to 0 at once", ("%s %s %s %s"):format(tostring(bar1:GetAlpha()),
	tostring(bar2:GetAlpha()), tostring(bar3:GetAlpha()), tostring(main.BarFrameTexture:GetAlpha())))
-- 2d Drift: the insides changed with no SetAlpha any hook sees (run q272b:
-- read 0 at load, then 1.00, later 0.20). SB.Drift reads them and puts ours
-- back; the stand-ins carry it for Frames.lua's faded-frame check.
for _, part in ipairs({ bar1, bar2, bar3, main.BarFrameTexture }) do part.noted = 1 end -- (unseen)
Check(SB.Drift(1) == true and bar1:GetAlpha() == 0 and bar3:GetAlpha() == 0 and main.BarFrameTexture:GetAlpha() == 0,
	"insides at 1 unseen while ours is 0: Drift puts them back", ("%s %s"):format(tostring(bar1:GetAlpha()),
	tostring(main.BarFrameTexture:GetAlpha())))
Check(SB.Drift(1) == false, "as ours: Drift does nothing")
Check(type(_G[MAIN].CinematicDrift) == "function" and type(_G[SECOND].CinematicDrift) == "function",
	"both stand-ins carry the check for Frames.lua")
StandInAlpha(1, 0.4)
bar1:SetAlpha(0.4)
SB.Held(bar1, 0.4)
Check(bar1:GetAlpha() == 0.4, "ours (the same as given) left as it is")
StandInAlpha(1, 1)
Check(bar1:GetAlpha() == 1 and main.BarFrameTexture:GetAlpha() == 1, "up again: all at 1")

-- 2e Another addon's two bars in the slots' place (Leatrix Plus's, XP always in
-- its first): each fades with the slot whose bar it shows, as the slots swap too.
do
	local xpRow, otherRow = Noted(CreateFrame("Frame")), Noted(CreateFrame("Frame"))
	main.shownBarIndex, second.shownBarIndex = 4, -1
	SB.Sort()
	SB.ReplaceRows({ xpRow, otherRow })
	StandInAlpha(1, 0)
	StandInAlpha(2, 1)
	Check(xpRow:GetAlpha() == 0 and otherRow:GetAlpha() == 1, "replaced, XP in the main slot: its first bar with it")
	main.shownBarIndex, second.shownBarIndex = 1, 4
	SB.Sort()
	Check(xpRow:GetAlpha() == 1 and otherRow:GetAlpha() == 0, "replaced, a faction watched: XP's bar with the second slot",
		("%s %s"):format(tostring(xpRow:GetAlpha()), tostring(otherRow:GetAlpha())))
	Check(ns.hoverStandIn[xpRow] == _G[SECOND] and ns.hoverStandIn[otherRow] == _G[MAIN], "replaced: the mouse on each counts as on its slot")
	SB.theirRows, SB.rowOf = nil, {}
	StandInAlpha(1, 1)
end

-- 3 The step math.
local B = SB.Bucket
Check(B(49, 1000, 5) == 0 and B(50, 1000, 5) == 1 and B(999, 1000, 5) == 19 and B(1000, 1000, 5) == 20,
	"Bucket: 5% steps at 4.9 / 5 / 99.9 / 100%")
Check(B(0, 0, 5) == nil and B(nil, 1000, 5) == nil, "Bucket: no top or no value reads nothing")
Check(B(30, 1000, 1) == 3 and B(250, 1000, 25) == 1, "Bucket: 1% and 25% steps")
Check(B(5047, 12000, 5) == 8, "Bucket: q7525's Darnassus 5047/12000 is in step 8 (42%)")
local function Run(steps)
	local last, out = {}, {}
	for _, s in ipairs(steps) do
		out[#out + 1] = SB.Crossed(last, s[1], s[2], s[3], s[4]) and "y" or "n"
	end
	return table.concat(out)
end
-- { step, whole (level / faction), rank (rep only), bucket }
Check(Run({ { 5, 10, nil, 3 }, { 5, 10, nil, 3 }, { 5, 10, nil, 4 }, { 5, 10, nil, 4 }, { 5, 11, nil, 0 },
	{ 5, 11, nil, 1 } }) == "nnynyy", "XP: first reading no, same no, next step yes, level up yes")
Check(Run({ { 5, 10, nil, 3 }, { 10, 10, nil, 4 }, { 10, 10, nil, 4 }, { 10, 10, nil, 5 } }) == "nnny",
	"XP: a new step size starts over (no reveal for the change itself)")
Check(Run({ { 5, 10, nil, 6 }, { 5, 10, nil, 5 }, { 5, 10, nil, 6 } }) == "nny", "XP: a loss doesn't count, back up does")
Check(Run({ { 5, 69, 6, 8 }, { 5, 69, 6, 9 }, { 5, 69, 7, 0 }, { 5, 72, 4, 3 }, { 5, 72, 4, 4 } }) == "nyyny",
	"rep: next step yes, next rank yes, another faction no, then its step yes")
Check(Run({ { 5, 69, 6, 8 }, { 5, 69, 5, 19 } }) == "nn", "rep: down a rank doesn't count")

-- 4 End to end: the events, the gates, the frames brought up.
ns.db.handleFrames, ns.db.showInInterface, ns.db.handleInfoBars = true, true, true
ns.db.xpPeek, ns.db.xpPeekStep, ns.db.xpPeekTime = false, 5, 4
ns.db.repPeek, ns.db.repPeekStep, ns.db.repPeekTime = false, 5, 4
SB.peekUntil.xp, SB.peekUntil.rep = 0, 0
xp, xpMax, level = 140, 1000, 20
wow.Fire("PLAYER_XP_UPDATE", "player")
xp = 160
wow.Fire("PLAYER_XP_UPDATE", "player")
Check(SB.peekUntil.xp <= now, "xpPeek off: 14% to 16% brings nothing")
Check(SB.last.xp.whole == nil, "xpPeek off: nothing read or kept")
ns.db.xpPeek = true
wow.Fire("PLAYER_XP_UPDATE", "player")
Check(SB.peekUntil.xp <= now, "xpPeek on: the first reading only starts it")
xp = 199
wow.Fire("PLAYER_XP_UPDATE", "player")
Check(SB.peekUntil.xp <= now, "19.9%: no step crossed")
xp = 205
wow.Fire("PLAYER_XP_UPDATE", "player")
Check(math.abs(SB.peekUntil.xp - (now + 4)) < 0.01, "20.5%: crossed 20%, up for xpPeekTime (4 s)", SB.peekUntil.xp - now)
Check(SB.NextEnd(now) == SB.peekUntil.xp, "the frames pass is woken at its end")
Check(ns.StatusBarPeekState(now) == 1 and ns.StatusBarPeekState(now + 4.1) == 0,
	"the pass's kept list sees the reveal start and end (q7010: it was kept, the reveal never showed)")
local shown = {}
ns.StatusBarPeekShown(shown, now)
Check(shown[SECOND] and not shown[MAIN], "the slot holding XP (second, a faction watched) comes up, not rep's")
local after = {}
ns.StatusBarPeekShown(after, now + 4.1)
Check(not after[SECOND], "4 s later: no longer")
-- (A step of 25%: 20.5% is in step 0; 25% crosses.)
ns.db.xpPeekStep, ns.db.xpPeekTime = 25, 10
SB.peekUntil.xp = 0
xp = 210
wow.Fire("PLAYER_XP_UPDATE", "player")
xp = 249
wow.Fire("PLAYER_XP_UPDATE", "player")
Check(SB.peekUntil.xp <= now, "25% steps: 21% to 24.9% brings nothing")
xp = 251
wow.Fire("PLAYER_XP_UPDATE", "player")
Check(math.abs(SB.peekUntil.xp - (now + 10)) < 0.01, "25% steps: crossing 25% up for 10 s", SB.peekUntil.xp - now)
-- (The page off: nothing, even with the setting on.)
SB.peekUntil.xp, ns.db.handleInfoBars = 0, false
xp = 600
wow.Fire("PLAYER_XP_UPDATE", "player")
Check(SB.peekUntil.xp <= now, "Show Advanced page off: no reveal")
ns.db.handleInfoBars = true
-- (A secret XP: no reading, the last one kept.)
wow.Fire("PLAYER_XP_UPDATE", "player")
local kept = SB.last.xp.bucket
xpSecret, xp = true, 900
wow.Fire("PLAYER_XP_UPDATE", "player")
Check(SB.peekUntil.xp <= now and SB.last.xp.bucket == kept, "secret XP: no reveal, last reading kept")
xpSecret = false
-- Rep.
ns.db.repPeek = true
watched = { factionID = 69, reaction = 6, currentStanding = 14047, currentReactionThreshold = 9000,
	nextReactionThreshold = 21000, name = "Darnassus" }
wow.Fire("UPDATE_FACTION")
watched.currentStanding = 14700 -- (5700 of 12000: 47.5%, step 9)
wow.Fire("UPDATE_FACTION")
Check(math.abs(SB.peekUntil.rep - (now + 4)) < 0.01, "rep: 42% to 47.5% crossed 45%, up for 4 s")
local repShown = {}
ns.StatusBarPeekShown(repShown, now)
Check(repShown[MAIN] and not repShown[SECOND], "the slot holding rep (main) comes up, not XP's")
SB.peekUntil.rep = 0
watched = nil
wow.Fire("UPDATE_FACTION")
Check(SB.peekUntil.rep <= now, "no faction watched: nothing")

-- 5 The update (Migrations.lua): the rep rows start as the old row was.
local old = {
	cineShow = { xp = true }, combatShow = { xp = false, gamepadxp = true }, enemyShow = { xp = true },
	instanceShow = { xp = false, rep = true }, frameRules = { xp = "combat and not mounted" },
	rowFollow = { xp = "micro" }, chatPeekTypes = { xp = true },
	hoverGroups = { { name = "Action bars", members = { "mainbar", "xp", "bags" } }, { members = { "xp", "rep" } } },
	profiles = { Mine = { combatShow = { xp = true }, settings = { worldShow = { xp = true } } } },
	profileResetPoints = { Cinema = { enemyShow = { gamepadxp = false } } },
	frameForce = { xp = "hide" }, frameForceAt = { xp = 12 },
	keyGroups = { { members = { "micro", "xp" } } },
}
ns.XpRepSplitAll(old)
Check(old.cineShow.rep == true and old.combatShow.rep == false and old.enemyShow.rep == true,
	"update: Always, In combat, Tar enemy copied to rep")
Check(old.combatShow.gamepadrep == true, "update: gamepadxp's tick to gamepadrep")
Check(old.instanceShow.rep == true, "update: a rep value already there kept (not overwritten)")
Check(old.frameRules.rep == "combat and not mounted" and old.rowFollow.rep == "micro", "update: rule and follow copied")
Check(old.chatPeekTypes.rep == nil, "update: the chat message type xp left alone")
Check(table.concat(old.hoverGroups[1].members, ",") == "mainbar,xp,rep,bags", "update: rep after xp in a mouseover group",
	table.concat(old.hoverGroups[1].members, ","))
Check(table.concat(old.hoverGroups[2].members, ",") == "xp,rep", "update: a group with rep already gets no second")
Check(old.profiles.Mine.combatShow.rep == true and old.profiles.Mine.settings.worldShow.rep == true,
	"update: saved profiles and their settings")
Check(old.profileResetPoints.Cinema.enemyShow.gamepadrep == false, "update: reset points")
Check(old.frameForce.rep == "hide" and old.frameForceAt.rep == 12, "update: Keybinds' forced row")
Check(table.concat(old.keyGroups[1].members, ",") == "micro,xp,rep", "update: key groups")
ns.XpRepSplitAll(old)
Check(table.concat(old.hoverGroups[1].members, ",") == "mainbar,xp,rep,bags", "update run twice: nothing more")
-- (The rows' defaults: rep as xp in every list a fresh install reads.)
ns.db.combatShow, ns.db.enemyShow, ns.db.cineShow = {}, {}, {}
Check(ns.IsCombatShowOn("rep") == ns.IsCombatShowOn("xp"), "fresh: In combat rep as xp")
ns.db.combatShow.xp = false
Check(ns.IsCombatShowOn("rep") == false, "unset rep follows xp (ROW_FALLBACK)")
ns.db.combatShow.rep = true
Check(ns.IsCombatShowOn("rep") == true and ns.IsCombatShowOn("xp") == false, "set apart, each its own")
local repRow = rows.rep
Check(repRow.page == "interface", "rep row in the Menus & Info section", repRow.page)

-- 9 Hover (user 2026-12-07, "i cant mouseover my xp bar"): the mouse on a
-- slot's bar counts as on its stand-in, the frame Cinematic fades. The bar is
-- the slot's child, not the stand-in's: IsInside never reached the stand-in,
-- so the faded bar never came up under the mouse.
main.ApplyPendingBarToShow = main.ApplyPendingBarToShow or function() end
wow.Fire("PLAYER_ENTERING_WORLD")
local standIn1 = _G[MAIN]
Check(ns.hoverStandIn and ns.hoverStandIn[main] == standIn1, "hover: the main slot counts as its stand-in's")
rawset(_G, "GetMouseFoci", function() return { bar1 } end)
rawset(_G, "GetMouseFocus", function() return bar1 end)
standIn1:Show()
standIn1.IsVisible = function() return true end
standIn1.IsMouseOver = function() return true end
Check(ns.IsEntryHovered({ frame = standIn1, name = MAIN, group = "bars", alpha = 0 }) == true,
	"hover: the mouse on the XP bar brings its faded stand-in up")

print(failed == 0 and "ALL PASS" or ("FAILED " .. failed))
os.exit(failed == 0 and 0 or 1)

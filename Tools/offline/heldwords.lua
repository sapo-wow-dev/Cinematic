-- CQL's word[seconds] test (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/heldwords.lua < /dev/null
-- autorun[15]: the word once it has held that long without a break (Frames.lua,
-- tickTables.UpdateHeld). On the stand-in game, Forever then retail: what reads
-- and what doesn't, the moment it comes true and goes, the count starting over,
-- the facts watch and ns.HeldWordDue around that moment, combat[n] by who asks,
-- and the grid and /cine why readers.
-- luacheck: push ignore 111 112 113 121 122 212 431
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end

local function RunClient(client)
	print("== " .. client)
	local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
	local now, combat, calm = 100, false, false
	GetTime = function() return now end
	InCombatLockdown = function() return combat end
	UnitAffectingCombat = function() return combat end
	ns.InCalm = function() return calm end
	ns.ShoulderSelfTargetUp = nil
	ns.OnTaxi = function() return false end
	ns.testTravel = nil
	local running = false
	ns.IsRPWalking = function() return false end
	ns.IsAutoRunning = function() return running end
	local function Run(on) running, ns.playerMoving = on, on end

	-- Reading.
	for _, text in ipairs({ "autorun[15]", "autorunning[15]", "not autorun[ 2.5 ] and calm", "(mounted[5] or afk[60])" }) do
		local test, err = ns.CompileRule(text)
		Check("reads: " .. text, test ~= nil, err)
	end
	for _, bad in ipairs({ "autorun[", "autorun[]", "autorun[abc]", "autorun[15", "[15]", "autorun [15]",
		"nosuch[3]", "entering[3]", "tipquest[3]", "zone:1[3]", "autorun[1][2]" }) do
		local test, err = ns.CompileRule(bad)
		Check("refused: " .. bad, test == nil and type(err) == "string", err)
	end

	-- (Those rules' own counts dropped: from here only the ones below are timed.)
	for key in pairs(ns.heldByKey) do ns.heldByKey[key] = nil end
	for i = #ns.heldWords, 1, -1 do ns.heldWords[i] = nil end

	local test = ns.CompileRule("autorun[15]")
	local notYet = ns.CompileRule("not autorun[15]")
	local function Facts() return ns.RuleFacts(combat or calm, combat) end
	local function At(t)
		now = t
		return Facts()
	end
	Check("standing: false", not test(At(200)))
	Check("standing: nothing due", ns.HeldWordDue() == math.huge, ns.HeldWordDue())
	Run(true)
	Check("just started: false", not test(At(201)))
	Check("just started: not[] true", notYet(Facts()))
	Check("due 15 s on", math.abs(ns.HeldWordDue() - 216) < 0.001, ns.HeldWordDue())
	Check("14.9 s: false", not test(At(215.9)))
	local stamp = ns.factsStamp
	-- (Inside the facts' 0.1 s hold of the last working out: due all the same.)
	Check("15 s: true, the hold not in the way", test(At(216)))
	Check("15 s: the rows' stamp moved", ns.factsStamp ~= stamp)
	Check("true: nothing due", ns.HeldWordDue() == math.huge, ns.HeldWordDue())
	Run(false)
	Check("stopped: false at once", not test(At(217)))
	Run(true)
	Check("started again: counts from 0", not test(At(218)) and not test(At(232.9)))
	Check("15 s after the restart: true", test(At(233)))
	Run(false)
	At(234)

	-- The frames' row answers, kept by the stamp: a row's rule follows.
	ns.db.frameRules = { minimap = "autorun[3]" }
	Run(true)
	At(300)
	Check("row: not yet", ns.RuleShows("minimap", ns.RuleFactsFor("minimap")) == false)
	now = 303
	Check("row: after 3 s", ns.RuleShows("minimap", ns.RuleFactsFor("minimap")) == true)
	ns.db.frameRules = nil
	Run(false)
	At(304)

	-- The facts watch, standing still: nothing else to look for, it still looks when one comes due.
	local seated = false
	ns.IsSitting = function() return seated end
	local sat = ns.CompileRule("sitting[4]")
	seated = true
	At(400)
	now = 404.05
	ns.FramesWatch(nil, true)
	Check("watch: worked out as it came due", sat(ns.sharedFacts) == true)
	seated = false
	At(405)

	-- combat[n]: the fight's seconds, whoever asks; the calm after it keeps counting for rows.
	local fought = ns.CompileRule("combat[5]")
	combat = true
	At(500)
	Check("combat[5]: not at 4 s", not fought(At(504)))
	Check("combat[5]: at 5 s", fought(At(505)))
	combat, calm = false, true
	Check("calm, a row's ask: still true", fought(At(506)))
	now = 506.5
	Check("calm, the plates' ask (fight only): false", not fought(ns.RuleFacts(false, false)))
	Check("calm, a row's ask again: not counted over", fought(At(507)))
	calm = false
	Check("calm over: false", not fought(At(520)))

	-- The other readers.
	local always, why = ns.ReadGridRule("autorun[15] or combat", { autorun = true, combat = true })
	Check("dropdowns: it stays a typed rule", always == nil and why == ns.L["the dropdowns have no [seconds]"], why)
	local colored = ns.ColoredRule("autorun[15]")
	Check("colored text: the same words", colored:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") == "autorun[15]", colored)
	Check("colored text: the number not red", not colored:find("|cffff6161", 1, true), colored)
	Check("rule words: the word itself", ns.RuleWords("swimming[9]").swimming == true)
end

for _, client in ipairs({ "forever", "retail" }) do RunClient(client) end
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
-- luacheck: pop

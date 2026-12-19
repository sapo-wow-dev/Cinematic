-- CQL's word[secs:n] test (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/heldwords.lua < /dev/null
-- autorun[secs:15]: the word once it has held that long without a break (Frames.lua,
-- tickTables.UpdateHeld). On the stand-in game, Forever then retail: what reads
-- and what doesn't, the moment it comes true and goes, the count starting over,
-- the facts watch and ns.HeldWordDue around that moment, combat[secs:n] by who asks,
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
	for _, text in ipairs({ "autorun[secs:15]", "autorunning[secs:15]", "not autorun[secs:2.5] and calm", "(mounted[secs:5] or afk[secs:60])" }) do
		local test, err = ns.CompileRule(text)
		Check("reads: " .. text, test ~= nil, err)
	end
	for _, bad in ipairs({ "autorun[", "autorun[]", "autorun[secs]", "autorun[secs:]", "autorun[secs:abc]",
		"autorun[secs:15", "autorun[15]", "autorun[sec:15]", "[secs:15]", "autorun [secs:15]", "nosuch[secs:3]",
		"entering[secs:3]", "tipquest[secs:3]", "zone:1[secs:3]", "autorun[secs:1][secs:2]" }) do
		local test, err = ns.CompileRule(bad)
		Check("refused: " .. bad, test == nil and type(err) == "string", err)
	end

	-- (Those rules' own counts dropped: from here only the ones below are timed.)
	for key in pairs(ns.heldByKey) do ns.heldByKey[key] = nil end
	for i = #ns.heldWords, 1, -1 do ns.heldWords[i] = nil end

	local test = ns.CompileRule("autorun[secs:15]")
	local notYet = ns.CompileRule("not autorun[secs:15]")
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
	ns.db.frameRules = { minimap = "autorun[secs:3]" }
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
	local sat = ns.CompileRule("sitting[secs:4]")
	seated = true
	At(400)
	now = 404.05
	ns.FramesWatch(nil, true)
	Check("watch: worked out as it came due", sat(ns.sharedFacts) == true)
	seated = false
	At(405)

	-- combat[secs:n]: the fight's seconds, whoever asks; the calm after it keeps counting for rows.
	local fought = ns.CompileRule("combat[secs:5]")
	combat = true
	At(500)
	Check("combat[secs:5]: not at 4 s", not fought(At(504)))
	Check("combat[secs:5]: at 5 s", fought(At(505)))
	combat, calm = false, true
	Check("calm, a row's ask: still true", fought(At(506)))
	now = 506.5
	Check("calm, the plates' ask (fight only): false", not fought(ns.RuleFacts(false, false)))
	Check("calm, a row's ask again: not counted over", fought(At(507)))
	calm = false
	Check("calm over: false", not fought(At(520)))

	-- The other readers.
	local always, why = ns.ReadGridRule("autorun[secs:15] or combat", { autorun = true, combat = true })
	Check("dropdowns: it stays a typed rule", always == nil and why == ns.L["the dropdowns have no [secs:n]"], why)
	local colored = ns.ColoredRule("autorun[secs:15]")
	Check("colored text: the same words", colored:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") == "autorun[secs:15]", colored)
	Check("colored text: the number not red", not colored:find("|cffff6161", 1, true), colored)
	Check("rule words: the word itself", ns.RuleWords("swimming[secs:9]").swimming == true)
	local axed = ns.ColoredRule("afk[secs:9] and zone:1453")
	Check("colored text: [] beside an axis word", axed:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):find("^afk%[secs:9%] and zone:1453") ~= nil, axed)
	Check("colored text: [] in the logic's grey", not axed:find("secs|r", 1, true) and axed:find("|cff%x%x%x%x%x%x%[secs:9%]|r") ~= nil, axed)
	-- (The messages: the name that isn't a setting, and the old bare number, both say secs.)
	local _, named = ns.CompileRule("autorun[sec:15]")
	Check("message: an unknown name says secs", named and named:find("\"sec\" isn't", 1, true) and named:find("autorun[secs:15]", 1, true), named)
	local _, bare = ns.CompileRule("autorun[16]")
	Check("message: a bare number shows the form", bare and bare:find("autorun[secs:15]", 1, true), bare)
	Check("reads: any case, spaces", ns.CompileRule("autorun[ Secs : 7 ]") ~= nil)
	-- (/cine why's rule line: the word and its brackets in one color, the words after still colored.)
	ns.db.frameRules = { ["tooltip:All"] = "autorun[secs:3] or combat" }
	ns.lastTooltipWhy = { handled = true, cinematic = true, kinds = { tipenemy = true } }
	local _, _, lines = ns.WhyExplainForTest({ tooltip = true })
	local shown
	for _, line in ipairs(lines or {}) do
		if line.text and line.text:find("autorun", 1, true) then shown = line.text end
	end
	Check("why: the brackets stay with their word", shown and shown:find("|cff%x%x%x%x%x%xautorun%[secs:3%]|r or |cff%x%x%x%x%x%xcombat|r") ~= nil, shown)
	ns.db.frameRules = nil
end

for _, client in ipairs({ "forever", "retail" }) do RunClient(client) end
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
-- luacheck: pop

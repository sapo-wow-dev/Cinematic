-- /cine debug mousewords: the rules' Mouse over words (Frames.lua's
-- ns.HoverWords, 2026-11-24: a player wished for tooltips only on corpses,
-- or only over unit frames). One action: put the mouse on a unit out in the
-- world, then onto your own portrait when the box says. Out of combat.
-- (Named mousewords: /cine debug hover... is the older hover watch.)
--   1 editor  the rule editor opened on the Tooltips row (its Tooltip line
--             too) and on the Minimap row, each line capped at two rows
--             (2026-11-24): the Target and Mouse over lines closed (two
--             rows, a +N counting what's behind it), opened (Fewer, every
--             word), and closed with a word behind the +N in the rule (it
--             shows); in each: none cut short or covered, nothing past the
--             editor's right edge, the editor on screen; a shot each
--   2 world   the Tooltips page on, CineMode on, the Tooltips row's rule
--             "hoverdead or hoverframe" (the player's case), Hide when still
--             off. Waits for the GAME's mouseover on a unit in the world:
--             the words against the game's own answers (dead, kind, you),
--             hoverframe false; the row off for a living one (its tooltip
--             hidden), on for a corpse; shot
--   3 frame   waits for the mouse on your player frame: hover, hoverself,
--             hoverfriendly and hoverframe on in the frame it came (no lag),
--             the kind words off; the row on, the tooltip shown; shot
--   instance  (support, 2026-12-12) in a dungeon, delve or raid, the mouse on
--             a living unit: whether tipenemy / tipfriendly and the mouse
--             words know it, out of a fight and (if fine there) in one
-- Everything changed is put back at the end. Into CinematicDB.mouseWordsTestLog.
-- Dev copy only.
local _, ns = ...

local WORDS = { "hover", "hoverself", "hoverdead", "hoverenemy", "hoverfriendly", "hoverenemyplayer",
	"hoverhostilenpc", "hoverneutralplayer", "hoverneutralnpc", "hoverfriendlyplayer", "hoverfriendlynpc",
	"hoverframe" }
local KIND_WORD = { TargetEnemyPlayer = "hoverenemyplayer", TargetEnemyNPC = "hoverhostilenpc",
	TargetNeutralPlayer = "hoverneutralplayer", TargetNeutralNPC = "hoverneutralnpc",
	TargetFriendlyPlayer = "hoverfriendlyplayer", TargetFriendlyNPC = "hoverfriendlynpc" }
local RULE = "hoverdead or hoverframe"
local ROW = "tooltip:All"

local function Plain(value)
	return not (issecretvalue and issecretvalue(value))
end

-- The game's settings window closed, whichever this client has (Forever:
-- InterfaceOptionsFrame; run qc7ea left it open, and the phase 2 checks read
-- it as a game window).
local function CloseSettings()
	if InCombatLockdown() then return end
	for _, name in ipairs({ "SettingsPanel", "InterfaceOptionsFrame" }) do
		local panel = _G[name]
		if panel and ns.Flag(panel:IsShown()) then HideUIPanel(panel) end
	end
end

-- The game windows shown now, by name (for the log: what menuopen sees).
local WINDOW_NAMES = { "SettingsPanel", "InterfaceOptionsFrame", "WorldMapFrame", "CharacterFrame", "GameMenuFrame",
	"SpellBookFrame", "PlayerSpellsFrame", "QuestLogFrame", "FriendsFrame", "EditModeManagerFrame", "KeyBindingFrame",
	"ContainerFrameCombinedBags", "GossipFrame", "QuestFrame", "MerchantFrame", "ItemTextFrame", "TalkingHeadFrame" }
local function WindowsUp()
	local up = {}
	for _, name in ipairs(WINDOW_NAMES) do
		local f = _G[name]
		if f then
			local shown = f:IsShown()
			if not Plain(shown) then up[#up + 1] = name .. "(secret)"
			elseif shown then up[#up + 1] = name end
		end
	end
	if ns.OurSettingsShown and ns.OurSettingsShown() then up[#up + 1] = "our settings" end
	return #up == 0 and "none" or table.concat(up, ", ")
end

-- The words as the rows read them now, one line.
local function WordsLine(facts)
	local on = {}
	for _, word in ipairs(WORDS) do
		if facts[word] then on[#on + 1] = word end
	end
	return #on == 0 and "none" or table.concat(on, " ")
end

-- The unit under the mouse as the game says it (for the log).
local function GameLine()
	local name = UnitName("mouseover")
	local dead = UnitIsDeadOrGhost("mouseover")
	local focus = ns.MouseFocus()
	local focusName = focus and focus.GetName and focus:GetName()
	return ("mouseover %s, dead %s, you %s, attackable %s, kind %s, under the mouse %s"):format(
		Plain(name) and tostring(name) or "secret", Plain(dead) and tostring(dead) or "secret",
		tostring(ns.Flag(UnitIsUnit("mouseover", "player"))), tostring(ns.IsEnemyUnit("mouseover")),
		tostring(ns.TargetNameRow and ns.TargetNameRow("mouseover")),
		focus == nil and "nothing" or (Plain(focusName) and tostring(focusName or "(no name)") or "secret"))
end

-- Whether the frame under the mouse is out in the world (WorldFrame or on
-- it; nothing read counts as the world, as ns.HoverWords has it).
local function InWorld()
	local f = ns.MouseFocus()
	if f == nil then return true end
	for _ = 1, 8 do
		if f == nil then return false end
		if f == WorldFrame then return true end
		local ok, parent = pcall(UIParent.GetParent, f)
		f = ok and Plain(parent) and parent or nil
	end
	return false
end

-- The rule editor's pane as drawn (UI/RuleEditor.lua, 2026-11-25): its word buttons shown
-- (each once), those cut short, covered (r:Overlaps), past the pane's right edge, or below
-- its bottom (it would scroll); and the sidebar entries covered.
local function PaneLook(r, editor)
	local seen, shown, cut, covered, past, below = {}, 0, 0, {}, {}, {}
	local right, bottom = editor.scroll:GetRight(), editor.scroll:GetBottom()
	for _, b in pairs(editor.wordButtons) do
		if not seen[b] and b:IsVisible() then
			seen[b] = true
			shown = shown + 1
			local name = b.it and b.it.entry.w or "?"
			if b.text and b.text:IsTruncated() == true then cut = cut + 1 end
			local hits = r:Overlaps(b, editor)
			if #hits > 0 then covered[#covered + 1] = name .. " (" .. table.concat(hits, ", ") .. ")" end
			if not ns.noRealLayout then
				local edge, low = b:GetRight(), b:GetBottom()
				if edge and right and edge > right - 2 then past[#past + 1] = name end
				if low and bottom and low < bottom then below[#below + 1] = name end
			end
		end
	end
	-- (The captions down the left too: "Spell ra..." passed run q172e.)
	for _, fs in ipairs(editor.labels) do
		if fs:IsVisible() and fs:IsTruncated() == true then
			cut = cut + 1
			covered[#covered + 1] = "caption cut: " .. tostring(fs:GetText())
		end
	end
	for _, b in ipairs(editor.catButtons) do
		if b:IsVisible() then
			shown = shown + 1
			local hits = r:Overlaps(b, editor)
			if #hits > 0 then covered[#covered + 1] = "line " .. tostring(b.key) .. " (" .. table.concat(hits, ", ") .. ")" end
		end
	end
	return { shown = shown, cut = cut, covered = covered, past = past, below = below }
end

ns.TestKit.Define({
	name = "mousewords",
	key = "mouseWordsTest",
	title = "Mouse over and unit rule words",
	about = "the rules' Mouse over words: the editor's line, a unit in the world, then your portrait",
	needs = "A unit in view to mouse over (any NPC or player), out of combat",
	settings = { "handleTooltips", "tooltipStillMode", "mouseover", "stayInCombat" },
	gamepad = false,
	cineMode = true,
	context = function()
		return ("Tooltips page %s, Tooltips row rule %q, Hide when still %s"):format(tostring(ns.db.handleTooltips),
			tostring(ns.db.frameRules and ns.db.frameRules[ROW] or ""), tostring(ns.db.tooltipStillMode))
	end,
	putBack = function(extra)
		local said = {}
		if extra.editorKept then
			ns.db.ruleEditorCat = extra.editorCat ~= "<none>" and extra.editorCat or nil
			ns.db.ruleEditorUnit = extra.editorUnit ~= "<none>" and extra.editorUnit or nil
			said[#said + 1] = "the editor's last category and unit as they were"
		end
		if extra.ruleKept then
			ns.db.frameRules = ns.db.frameRules or {}
			local was = extra.ruleWas
			ns.db.frameRules[ROW] = was ~= "<none>" and was or nil
			said[#said + 1] = "Tooltips row rule back to " .. tostring(was)
		end
		if extra.cineTurnedOn and ns.IsCineModeOn and ns.IsCineModeOn() and Cinematic_ToggleCineMode then
			pcall(Cinematic_ToggleCineMode)
			said[#said + 1] = "CineMode off again"
		end
		return #said > 0 and table.concat(said, "; ") or "nothing of its own"
	end,
	steps = {
		{ key = "editor", title = "the rule editor: every category, unit and context, drawn clean", seconds = 40,
			proven = "run 2 (queue qd614), 2026-12-27: 36/36", run = function(r)
			-- (Unproven again 2026-12-27: the window was rebuilt. First: Tools/rule-editor-redesign-plan.md. Each case shown as
			-- a click would; its words in the pane, nothing cut, covered, past the edge or below
			-- it (no scrolling for a category); the window the same size each time; a paced
			-- shot each. No action.)
			-- (The dev error window, if an earlier test left it up, hid the editor's top half in
			-- run q3e73's shots: out of the way for the step, its errors kept.)
			local errors = _G.CinematicDevErrorWindow
			if errors and errors:IsShown() then
				errors:Hide()
				r:Log("the dev error window was up: hidden for the shots (" .. tostring(ns.DevErrorCount and
					ns.DevErrorCount() or "?") .. " errors in it)")
			end
			ns.OpenOptions("Tooltips")
			r:Sleep(0.5)
			r:Keep("editorKept", true)
			r:Keep("editorCat", ns.db.ruleEditorCat or "<none>")
			r:Keep("editorUnit", ns.db.ruleEditorUnit or "<none>")
			local rule = "nocombat and not hostile and (rain or night)"
			local function OpenRule(key)
				ns.OpenRuleEditor({ key = key, label = key, Text = function() return rule end,
					SetText = function() end, ResetToGrid = function() end, Close = function() end })
				r:Sleep(0.4)
				return _G.CinematicRuleEditor
			end
			local editor = OpenRule("minimap")
			if not (editor and editor:IsShown() and editor.ShowCategory) then
				return r:Fail("the rule editor didn't open")
			end
			local w0, h0 = editor:GetWidth(), editor:GetHeight()
			local function Judge(where, wantWords, scrolls)
				local look = PaneLook(r, editor)
				r:Verdict(look.shown >= (wantWords or 1) and look.cut == 0 and #look.covered == 0 and #look.past == 0
					and (scrolls or #look.below == 0),
					("%s: %d words, %d cut short, %d covered, %d past the edge, %d below%s"):format(where, look.shown,
					look.cut, #look.covered, #look.past, #look.below, #look.covered > 0 and (": " .. table.concat(look.covered,
					"; ")) or (#look.past > 0 and (": " .. table.concat(look.past, ", ")) or "")))
				r:Verdict(editor:GetWidth() == w0 and editor:GetHeight() == h0,
					("%s: the window the same size (%d x %d)"):format(where, editor:GetWidth(), editor:GetHeight()))
				r:Shot("rule editor: " .. where, { behind = editor })
				r:Sleep(1.1) -- (paced: a shot a second)
			end
			if not ns.noRealLayout then
				local bottom, top = editor:GetBottom(), editor:GetTop()
				r:Verdict(bottom ~= nil and bottom >= 0 and top ~= nil and top <= UIParent:GetTop() + 1,
					("the editor on screen (bottom %s, top %s)"):format(tostring(bottom), tostring(top)))
			end
			for _, cat in ipairs(ns.RuleCatalog()) do
				if not cat.only then
					if cat.units then
						for _, unit in ipairs(cat.units) do
							editor.ShowCategory("units", unit.key)
							Judge("Units: " .. unit.label, 10)
						end
					else
						editor.ShowCategory(cat.key)
						Judge(cat.name, 2)
					end
				end
			end
			editor.ShowCategory(nil)
			Judge("the list", 10)
			editor.SetFind("yards")
			r:Sleep(0.3)
			local hits = 0
			for _, b in ipairs(editor.hitRows) do if b:IsVisible() then hits = hits + 1 end end
			r:Verdict(hits >= 3, ("Find: yards: %d lines"):format(hits))
			r:Shot("rule editor: Find: yards", { behind = editor })
			r:Sleep(1.1)
			editor.SetFind("")
			-- (Contexts: the Tooltips row's own category; a fight row's Entering/Leaving.)
			editor = OpenRule(ROW)
			editor.ShowCategory("tip")
			Judge("the Tooltips row: Tooltip", 5)
			editor = OpenRule("card:combatIn")
			editor.ShowCategory("fight")
			local entering = editor.wordButtons["entering"]
			r:Verdict(entering ~= nil and entering:IsVisible(), "a fight row: Entering combat offered")
			Judge("a fight row: Fight", 8)
			-- (Typing: suggestions under the box; an error in the readout.)
			editor = OpenRule("minimap")
			editor.SetTyping(true)
			editor.SetRuleText("nocombat and ta", 15)
			editor.box:GetScript("OnTextChanged")(editor.box, true)
			r:Sleep(0.3)
			-- (The list floats over the readout on purpose: judged by where it sits, inside the
			-- editor's width, its top at the box's bottom. Run q3e73 counted the float as covered.)
			local sl, sr, st = editor.sugg:GetLeft(), editor.sugg:GetRight(), editor.sugg:GetTop()
			local el, er, bb = editor:GetLeft(), editor:GetRight(), editor.box:GetParent():GetBottom()
			local placed = ns.noRealLayout or (sl and el and sl >= el and sr <= er and st and bb and math.abs(st - (bb - 2)) < 2)
			r:Verdict(editor.sugg:IsVisible() and #editor.state.sugg > 0 and placed and true or false,
				("suggestions under the box (%d; left %s right %s top %s, box bottom %s)"):format(#editor.state.sugg,
				tostring(sl), tostring(sr), tostring(st), tostring(bb)))
			r:Shot("rule editor: suggestions for \"ta\"", { behind = editor })
			r:Sleep(1.1)
			editor.SetRuleText("nocombat and (rain or", 21)
			r:Sleep(0.3)
			local said = tostring(editor.verdict:GetText() or "")
			r:Verdict(said:find("Not finished", 1, true) ~= nil and not editor.Finished(),
				"an unfinished rule: the picture's corner says so")
			r:Verdict(not editor.sugg:IsShown(), "the rule changed by other means: the suggestions gone")
			r:Shot("rule editor: an unfinished rule", { behind = editor })
			editor.SetTyping(false)
			editor:Hide()
			CloseSettings()
		end },
		{ key = "world", title = "a unit out in the world", proven = "run 2 (queue qf726), 2026-11-24: 4/4",
			run = function(r)
			ns.db.frameRules = ns.db.frameRules or {}
			-- (Kept once: a rerun keeps the first value.)
			local was = ns.db.frameRules[ROW]
			r:Keep("ruleWas", was == nil and "<none>" or was)
			r:Keep("ruleKept", true)
			ns.db.frameRules[ROW] = RULE
			ns.CompileRule(RULE) -- (its mouse words read from now, ns.hoverState.used, not at the first tooltip)
			r:Set("handleTooltips", true)
			r:Set("tooltipStillMode", "off")
			if not (ns.IsCineModeOn and ns.IsCineModeOn()) and Cinematic_ToggleCineMode then
				r:Keep("cineTurnedOn", true)
				Cinematic_ToggleCineMode()
			end
			r:Sleep(1)
			-- (Read in the check itself, the game and the words in the same
			-- moment, once a unit has stayed under the mouse 0.5 s: run 1 read
			-- 0.4 s after the wait, and the mouse had left by then.)
			local heldSince, read
			local function InWorldUnit()
				return ns.Flag(UnitExists("mouseover")) and not ns.Flag(UnitIsUnit("mouseover", "player")) and InWorld()
			end
			r:WaitFor("Put the mouse on any NPC or player out in the world (a corpse is fine too) and hold it there.",
				{ check = function()
					if not InWorldUnit() then heldSince = nil return nil end
					heldSince = heldSince or GetTime()
					if GetTime() - heldSince < 0.5 then return nil end
					local facts = ns.RuleFactsNow()
					local copy = {}
					for _, word in ipairs(WORDS) do copy[word] = facts[word] end
					read = { game = GameLine(), facts = copy, dead = UnitIsDeadOrGhost("mouseover"),
						kind = ns.TargetNameRow and ns.TargetNameRow("mouseover"),
						on = ns.RowOnNow(ROW, ns.db.tooltipAlways, true) }
					return true
				end })
			r:Log("game: " .. read.game)
			local facts = read.facts
			r:Log("words: " .. WordsLine(facts))
			local dead, kind = read.dead, read.kind
			r:Verdict(facts.hover == true and facts.hoverframe == false and facts.hoverself == false,
				"hover on, hoverframe and hoverself off")
			if Plain(dead) then
				r:Verdict(facts.hoverdead == (dead and true or false), ("hoverdead matches the game (%s)"):format(tostring(dead)))
			end
			local wrongKind = {}
			for row, word in pairs(KIND_WORD) do
				if (facts[word] and true or false) ~= (kind == row) then wrongKind[#wrongKind + 1] = word end
			end
			r:Verdict(#wrongKind == 0, ("the kind words match the game (%s)%s"):format(tostring(kind),
				#wrongKind > 0 and (": wrong " .. table.concat(wrongKind, ", ")) or ""))
			local on = read.on
			local last = ns.lastTooltipWhy
			r:Log(("Tooltips row %s; tooltip shown %s, last decided %s (hide %s, why %s)"):format(tostring(on),
				tostring(GameTooltip:IsShown()), tostring(last and last.name), tostring(last and last.hide),
				tostring(last and last.why)))
			r:Verdict(on == (facts.hoverdead and true or false), ("Tooltips row \"%s\": %s here"):format(RULE,
				on and "on" or "off"))
			r:Shot("a unit in the world under the mouse")
		end },
		{ key = "frame", title = "your own portrait", proven = "run 2 (queue qf726), 2026-11-24: 4/4", run = function(r)
			if not (ns.db.frameRules and ns.db.frameRules[ROW] == RULE) then
				return r:Skip("step 2 sets the Tooltips row's rule: run it first")
			end
			-- (The words read as the game's mouseover changes: in the same frame.)
			local seenAt, wordsAt
			local watch = CreateFrame("Frame")
			watch:SetScript("OnUpdate", function()
				local now = GetTime()
				if not seenAt and ns.Flag(UnitIsUnit("mouseover", "player")) and not InWorld() then seenAt = now end
				if seenAt and not wordsAt then
					local facts = ns.RuleFactsNow()
					if facts.hoverself and facts.hoverframe then wordsAt = now end
				end
			end)
			r:WaitFor("Now move the mouse onto your own portrait (your player frame).",
				{ check = function() return wordsAt ~= nil or nil end })
			watch:SetScript("OnUpdate", nil)
			r:Sleep(0.5)
			r:Log("game: " .. GameLine())
			local facts = ns.RuleFactsNow()
			r:Log("words: " .. WordsLine(facts))
			r:Verdict(wordsAt ~= nil and seenAt ~= nil and wordsAt - seenAt < 0.05,
				("the words came with the mouse (%.3f s after)"):format((wordsAt or 0) - (seenAt or 0)))
			r:Verdict(facts.hover and facts.hoverself and facts.hoverfriendly and facts.hoverframe and true or false,
				"hover, hoverself, hoverfriendly, hoverframe on")
			local kinds = {}
			for _, word in pairs(KIND_WORD) do if facts[word] then kinds[#kinds + 1] = word end end
			r:Verdict(#kinds == 0 and not facts.hoverenemy and not facts.hoverdead,
				"no kind word, not hoverenemy or hoverdead" .. (#kinds > 0 and (": " .. table.concat(kinds, ", ")) or ""))
			local on = ns.RowOnNow(ROW, ns.db.tooltipAlways, true)
			local last = ns.lastTooltipWhy
			r:Verdict(on == true, "Tooltips row on over your portrait")
			r:Log(("tooltip shown %s, last decided %s (hide %s, why %s)"):format(tostring(GameTooltip:IsShown()),
				tostring(last and last.name), tostring(last and last.hide), tostring(last and last.why)))
			-- (Shoulder Cam's self-target stand-in, CinematicShoulderSelfButton,
			-- sits over your portrait with no tooltip of its own: run 1. Then no
			-- tooltip is the stand-in's, not the rule's.)
			local standIn = _G.CinematicShoulderSelfButton
			if standIn and ns.MouseFocus() == standIn then
				r:Log("the mouse is on Shoulder Cam's self-target stand-in (no tooltip of its own): tooltip not judged")
			else
				r:Verdict(GameTooltip:IsShown() and (GameTooltip:GetAlpha() or 0) > 0.5,
					("your tooltip shows (alpha %.2f)"):format(GameTooltip:GetAlpha() or 0))
			end
			r:Shot("your portrait under the mouse", { behind = GameTooltip })
		end },
		{ key = "units", title = "the unit words on your target and focus", seconds = 20,
			proven = "run 1 (queue q68c0), 2026-11-25: 7/7", run = function(r)
			-- (Tools/cql-words-plan.md phase 1, 2026-11-25: hostile, neutral,
			-- player, npc for your target, and the focus words. Each against
			-- the game's own answers, not ns.TargetNameRow, which makes them.)
			ns.CompileRule("focus or focushostile") -- (the focus words read from now: ns.focusState.used)
			local function Game(unit)
				local dead = UnitIsDeadOrGhost(unit)
				local attack, isPlayer = UnitCanAttack("player", unit), UnitIsPlayer(unit)
				local friend, reaction = UnitIsFriend("player", unit), UnitReaction(unit, "player")
				for _, v in ipairs({ dead, attack, isPlayer, friend, reaction }) do
					if not Plain(v) then return nil end
				end
				local enemy = not dead and (attack or (isPlayer and not friend))
				local neutral = enemy and (isPlayer and not attack or not isPlayer and reaction == 4) or false
				return { hostile = enemy and not neutral or false, neutral = neutral, player = isPlayer and true or false,
					npc = not isPlayer, dead = dead and true or false }, ("dead %s, attackable %s, player %s, friend %s,"
					.. " reaction %s"):format(tostring(dead), tostring(attack), tostring(isPlayer), tostring(friend),
					tostring(reaction))
			end
			if _G.FocusFrame == nil then
				r:Log("this client has no focus frame: the focus words left out")
			else
				r:WaitFor("Target any NPC or player near you, then type /focus", { check = function()
					return ns.Flag(UnitExists("focus")) and ns.Flag(UnitExists("target"))
						and not ns.Flag(UnitIsUnit("target", "player")) or nil
				end })
			end
			r:Sleep(0.5)
			local facts = ns.RuleFactsNow()
			local PAIRS = { enemyplayer = "hostile and player", hostilenpc = "hostile and npc",
				neutralplayer = "neutral and player", neutralnpc = "neutral and npc",
				friendlyplayer = "not hostile and not neutral and player",
				friendlynpc = "not hostile and not neutral and npc" }
			for _, who in ipairs({ { unit = "target", prefix = "" }, { unit = "focus", prefix = "focus" } }) do
				if ns.Flag(UnitExists(who.unit)) and not ns.Flag(UnitIsUnit(who.unit, "player")) then
					local want, line = Game(who.unit)
					r:Log(who.unit .. ": " .. (line or "secret") .. "; words " .. table.concat((function()
						local on = {}
						for _, atom in ipairs(ns.UNIT_ATOMS) do
							if facts[who.prefix .. atom] then on[#on + 1] = who.prefix .. atom end
						end
						return on
					end)(), " "))
					if want then
						local wrong = {}
						for _, atom in ipairs(ns.UNIT_ATOMS) do
							if (facts[who.prefix .. atom] and true or false) ~= want[atom] then
								wrong[#wrong + 1] = who.prefix .. atom
							end
						end
						r:Verdict(#wrong == 0, ("%s: hostile, neutral, player, npc match the game%s"):format(who.unit,
							#wrong > 0 and (": wrong " .. table.concat(wrong, ", ")) or ""))
					end
				end
			end
			-- (Your target: each old kind word equals its atoms joined with and.)
			local odd = {}
			for old, text in pairs(PAIRS) do
				local a, b = ns.CompileRule(old), ns.CompileRule(text)
				if not (a and b) or a(facts) ~= b(facts) then odd[#odd + 1] = old end
			end
			r:Verdict(#odd == 0, "target: the old kind words equal their atoms" .. (#odd > 0 and (": " .. table.concat(odd,
				", ")) or ""))
			if _G.FocusFrame ~= nil then
				local dead = UnitIsDeadOrGhost("focus")
				r:Verdict(facts.focus == true and (not Plain(dead) or facts.focusdead == (dead and true or false)),
					("focus on, focusdead matches the game (%s)"):format(Plain(dead) and tostring(dead) or "secret"))
				local near = CheckInteractDistance and select(2, pcall(CheckInteractDistance, "focus", 4))
				if type(near) == "boolean" and Plain(near) then
					r:Verdict(facts.focusnear28 == near, ("focusnear28 matches the game's 28 yards (%s)"):format(tostring(near)))
				end
				-- (The editor's Focus words: the editor step's Units: Focus, since 2026-11-25.)
			end
		end },
		{ key = "props", title = "phase 3's words: elite, rare, boss, quest, tapped, critter, targeting you",
			seconds = 20, proven = "run 7 (queue q504b), 2026-11-25: a normal humanoid, all false", run = function(r)
			-- (Tools/cql-words-plan.md phase 3, 2026-11-25: Frames.lua's
			-- ns.SetUnitProps, each against the game's own answer for your
			-- target, and your focus if you have one.)
			local fields = {}
			for _, prefix in ipairs({ "target", "focus" }) do
				for _, prop in ipairs(ns.UNIT_PROPS) do fields[#fields + 1] = ns.UnitPropField(prefix, prop) end
			end
			ns.CompileRule(table.concat(fields, " or "))
			-- (A target kept from the step before will do: asked only without
			-- one, as an ask already true waits for a change, 2026-12-10.)
			local function Targeted()
				return ns.Flag(UnitExists("target")) and not ns.Flag(UnitIsUnit("target", "player")) or nil
			end
			if Targeted() then
				r:Log("a target kept from the step before: not asked")
			else
				r:WaitFor("Target any mob or NPC near you (not yourself).", { check = Targeted })
			end
			r:Sleep(0.5)
			local facts = ns.RuleFactsAll()
			local function Say(fn, ...)
				if type(fn) ~= "function" then return nil, "none" end
				local ok, a, b = pcall(fn, ...)
				if not ok then return nil, "error" end
				if not Plain(a) or not Plain(b) then return nil, "secret" end
				return a, b
			end
			for _, unit in ipairs({ "target", "focus" }) do
				if ns.Flag(UnitExists(unit)) and not ns.Flag(UnitIsUnit(unit, "player")) then
					local rank = Say(UnitClassification, unit)
					local _, ctype = Say(UnitCreatureType, unit)
					local game = {
						elite = rank == "elite" or rank == "rareelite" or rank == "worldboss",
						rare = rank == "rare" or rank == "rareelite",
						tapped = Say(UnitIsTapDenied, unit) == true,
						critter = ns.CRITTER_TYPES[ctype] == true,
						quest = Say(C_QuestLog and C_QuestLog.UnitIsRelatedToActiveQuest, unit) == true
							or Say(UnitIsQuestBoss, unit) == true,
						targetingyou = Say(UnitIsUnit, unit .. "target", "player") == true,
					}
					r:Log(("%s: rank %s, creature type %s, level %s; words %s"):format(unit, tostring(rank), tostring(ctype),
						tostring(UnitLevel(unit)), table.concat((function()
							local on = {}
							for _, prop in ipairs(ns.UNIT_PROPS) do
								if facts[ns.UnitPropField(unit, prop)] then on[#on + 1] = ns.UnitPropField(unit, prop) end
							end
							return #on > 0 and on or { "none" }
						end)(), " ")))
					local wrong = {}
					for prop, want in pairs(game) do
						local field = ns.UnitPropField(unit, prop)
						if (facts[field] and true or false) ~= want then wrong[#wrong + 1] = field end
					end
					r:Verdict(#wrong == 0, ("%s: elite, rare, quest, tapped, critter, targeting you match the game%s"):format(
						unit, #wrong > 0 and (": wrong " .. table.concat(wrong, ", ")) or ""))
				end
			end
		end },
		{ key = "values", title = "phase 4's value words: zone:, aura: and the rest, where you stand", seconds = 20,
			proven = "run 2 (queue qde9b), 2026-11-25: 15/15", run = function(r)
			-- (Tools/cql-words-plan.md phase 4, 2026-11-25: RuleAxes.lua. Each
			-- axis's menu picks what's here; that word must read true here,
			-- and a made-up value false. No action.)
			CloseSettings()
			local function Pick(axis)
				local a = ns.RULE_AXES[axis]
				local ok, list = pcall(a.Pick)
				return ok and list or {}, not ok and list or nil
			end
			for _, axis in ipairs({ "zone", "subzone", "instance", "class", "race", "spec", "aura", "form", "mount",
				"targetid", "window", "camera" }) do
				local list, err = Pick(axis)
				if err then
					r:Verdict(false, axis .. ": its menu errored: " .. tostring(err))
				else
					r:Log(("%s menu: %d (%s)"):format(axis, #list, table.concat((function()
						local t = {}
						for i = 1, math.min(4, #list) do t[#t + 1] = list[i][1] .. " = " .. tostring(list[i][2]) end
						return t
					end)(), "; ")))
				end
				-- (Where the menu offers what's here: its first must read true.
				-- window, camera and class list every kind, not what's here
				-- (run q1d3a: class:warrior first, on a warlock); class: yours.)
				if axis == "class" then
					local _, file = UnitClass("player")
					list = file and { { "class:" .. file:lower(), file } } or {}
				end
				if list[1] and axis ~= "window" and axis ~= "camera" then
					local test, why = ns.CompileRule(list[1][1])
					ns.RuleFactsAll()
					local on = test and test(ns.RuleFactsAll())
					r:Verdict(on == true, ("%s: %s reads true here%s"):format(axis, list[1][1], why and (" (" .. why .. ")") or ""))
					local fake = ns.CompileRule(axis .. ":nosuchvalue987")
					r:Verdict(fake ~= nil and fake(ns.RuleFactsAll()) == false, axis .. ": a made-up value reads false")
				end
			end
			-- (A whole rule as the editor shows it: the names next to the ids.)
			local zone = Pick("zone")
			if zone[1] then
				local shown = ns.ColoredRule(zone[1][1] .. " and not combat")
				r:Log("shown: " .. shown:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
				r:Verdict(shown:find(zone[1][2], 1, true) ~= nil, "the editor shows the zone's name next to its id")
			end
			-- (The value menus in the editor: the editor step's Place, You and Character, since 2026-11-25.)
		end },
		{ key = "state", title = "phase 2's words: you, the zone, your screen, talking", seconds = 40,
			proven = "run 2 (queue q4a77), 2026-11-25: 32/32", run = function(r)
			-- (Tools/cql-words-plan.md phase 2, 2026-11-25: Frames.lua's
			-- ns.StateWords. Each against the game's own answer; the map and a
			-- game window opened by the test; one action: talk to an NPC.)
			CloseSettings() -- (a step before left them open: run qc7ea)
			r:Sleep(0.6)
			r:Log("windows up at the start: " .. WindowsUp())
			local words = {}
			for _, w in ipairs(ns.STATE_WORDS) do words[#words + 1] = w[1] end
			ns.CompileRule(table.concat(words, " or ")) -- (read from now: ns.factsUsed)
			local function Facts() return ns.RuleFactsAll() end
			local function Say(fn, ...)
				if type(fn) ~= "function" then return "none" end
				local ok, v = pcall(fn, ...)
				if not ok then return "error" end
				if not Plain(v) then return "secret" end
				return v
			end
			local facts = Facts()
			local line = {}
			for _, w in ipairs(words) do line[#line + 1] = w .. "=" .. tostring(facts[w]) end
			r:Log("words: " .. table.concat(line, " "))
			local pvpGet = C_PvP and C_PvP.GetZonePVPInfo or GetZonePVPInfo
			local pvp = Say(pvpGet)
			local cap = Say(GetMaxLevelForPlayerExpansion or GetMaxPlayerLevel)
			local pad = Say(C_GamePad and C_GamePad.GetActiveDeviceID)
			r:Log(("game: ghost %s, dnd %s, vehicle %s, pet %s, leader %s, raid %s, level %s of %s, falling %s,"
				.. " full control %s, zone pvp %s, instance %s, gamepad on %s, active device %s, last pad event %s"):format(
				tostring(Say(UnitIsGhost, "player")), tostring(Say(UnitIsDND, "player")),
				tostring(Say(UnitInVehicle, "player")), tostring(Say(UnitExists, "pet")),
				tostring(Say(UnitIsGroupLeader, "player")), tostring(Say(IsInRaid)), tostring(UnitLevel("player")),
				tostring(cap), tostring(Say(IsFalling)), tostring(Say(HasFullControl)), tostring(pvp),
				tostring(select(2, IsInInstance())), tostring(ns.IsGamePadOn()), tostring(pad),
				tostring(ns.gamePadState.active)))
			local function Match(word, game)
				if game == "secret" or game == "error" or game == "none" then
					return r:Log(word .. ": the game won't say (" .. game .. "), not judged")
				end
				r:Verdict((facts[word] and true or false) == (game and true or false),
					("%s matches the game (%s)"):format(word, tostring(game)))
			end
			Match("ghost", Say(UnitIsGhost, "player"))
			Match("dnd", Say(UnitIsDND, "player"))
			Match("pet", Say(UnitExists, "pet"))
			Match("raidgroup", Say(IsInRaid))
			Match("falling", Say(IsFalling))
			if type(cap) == "number" then Match("maxlevel", UnitLevel("player") >= cap) end
			local full = Say(HasFullControl)
			if type(full) == "boolean" then Match("controlled", not full and not ns.OnTaxi()) end
			Match("sanctuary", pvp == "sanctuary")
			Match("contested", pvp == "contested")
			Match("scenario", select(2, IsInInstance()) == "scenario")
			-- (Phase 2's rest: each where the client has its call.)
			local threat = Say(UnitThreatSituation, "player")
			if type(threat) == "number" or threat == nil then Match("aggro", (threat or 0) >= 2) end
			if C_PvP and C_PvP.IsWarModeActive then Match("warmode", Say(C_PvP.IsWarModeActive)) end
			if C_PartyInfo and C_PartyInfo.IsDelveInProgress then Match("delve", Say(C_PartyInfo.IsDelveInProgress)) end
			if C_ChallengeMode and C_ChallengeMode.IsChallengeModeActive then
				Match("mythicplus", Say(C_ChallengeMode.IsChallengeModeActive))
			end
			if C_Housing and C_Housing.IsInsideHouseOrPlot then Match("housing", Say(C_Housing.IsInsideHouseOrPlot)) end
			local _, class = UnitClass("player")
			local form = Say(GetShapeshiftForm)
			r:Log(("form %s (%s), threat %s, pvp fight now %s"):format(tostring(form), tostring(class), tostring(threat),
				tostring(ns.CardPvpFight and ns.CardPvpFight())))
			if type(form) == "number" then
				local formClass = class == "DRUID" or class == "SHAMAN" or class == "PRIEST" or class == "WARLOCK"
				Match("shapeshifted", formClass and form > 0)
			end
			Match("pvpfight", false) -- (out of a fight: never)
			local editMode, WorldMapFrame = _G.EditModeManagerFrame, _G.WorldMapFrame
			Match("editmode", editMode ~= nil and editMode:IsShown())
			-- (The map, opened and closed by the test: mapopen, and menuopen with it.)
			if ToggleWorldMap and WorldMapFrame and not WorldMapFrame:IsShown() then
				ToggleWorldMap()
				r:Sleep(0.6)
				facts = Facts()
				r:Log("map: windows up " .. WindowsUp())
				r:Verdict(WorldMapFrame:IsShown() and facts.mapopen == true and facts.menuopen == true,
					("map open: mapopen %s, menuopen %s"):format(tostring(facts.mapopen), tostring(facts.menuopen)))
				r:Shot("the map open (mapopen)")
				ToggleWorldMap()
				r:Sleep(0.6)
				facts = Facts()
				r:Verdict(not WorldMapFrame:IsShown() and facts.mapopen == false,
					"map closed: mapopen " .. tostring(facts.mapopen))
			end
			-- (Your character window: menuopen, not mapopen.)
			if ToggleCharacter and CharacterFrame then
				ToggleCharacter("PaperDollFrame")
				r:Sleep(0.6)
				facts = Facts()
				r:Log("character window: windows up " .. WindowsUp())
				r:Verdict(CharacterFrame:IsShown() and facts.menuopen == true and facts.mapopen == false,
					("character window: menuopen %s, mapopen %s"):format(tostring(facts.menuopen),
					tostring(facts.mapopen)))
				if CharacterFrame:IsShown() then HideUIPanel(CharacterFrame) end
				r:Sleep(0.6)
				local closed = Facts().menuopen
				r:Verdict(closed == false, "character window closed: menuopen false (windows up " .. WindowsUp() .. ")")
			end
			-- (The one action: a conversation. talking with interacting; and
			-- talking false again once it's closed. Not a vendor: a shop is
			-- interacting, not talking (run qc7ea got stuck on one). Each change
			-- logged, so a stuck wait says what it saw.)
			local talked, seen = false, nil
			local function Up(name) local f = _G[name] return tostring(f ~= nil and f:IsShown()) end
			r:WaitFor("Talk to an NPC that greets you with text (an innkeeper, a guard or a quest giver), then close it.", {
				check = function()
					local f = Facts()
					local now = ("interacting %s, talking %s; windows %s; npc unit %s"):format(tostring(f.interacting),
						tostring(f.talking), WindowsUp(), tostring(ns.Flag(UnitExists("npc"))))
					if now ~= seen then seen = now r:Log("seen: " .. now) end
					if f.talking and f.interacting and not talked then
						talked = true
						r:Log(("talking: gossip %s, quest %s, item text %s, talking head %s, npc unit %s"):format(
							Up("GossipFrame"), Up("QuestFrame"), Up("ItemTextFrame"), Up("TalkingHeadFrame"),
							tostring(ns.Flag(UnitExists("npc")))))
					end
					return (talked and not f.talking and not f.interacting) or nil
				end })
			r:Verdict(talked, "talking and interacting while you talked to the NPC, both off after")
			-- (The editor's You and Doing words: the editor step's, since 2026-11-25.)
		end },
		{ key = "instance", title = "a mob in an instance: the tooltip words against the mouse words", seconds = 20,
			run = function(r)
			-- (Support, 2026-12-12: a player's Tooltips rule with "not tipenemy and not tipfriendly" works in
			-- the open world and shows every tooltip in instances. The idea: tipenemy and tipfriendly ask the
			-- tooltip for its unit (GetUnit: UnitTokenFromGUID, secret where the game restricts identities),
			-- the mouse words ask "mouseover" itself. Both read in the same moment, with the player's whole
			-- rule and the one with mouse words, each worked out as in a fight. One action: the mouse held on
			-- a living mob or NPC in an instance; a second, in a fight, only if it reads fine out of one.)
			local PLAYERS = "nocombat or combat and not hoverdead and not tipenemy and not tipfriendly or calm and"
				.. " not hoverdead and not tipenemy and not tipfriendly"
			local MOUSE = "nocombat or not hover"
			ns.db.frameRules = ns.db.frameRules or {}
			local was = ns.db.frameRules[ROW]
			r:Keep("ruleWas", was == nil and "<none>" or was)
			r:Keep("ruleKept", true)
			-- (The player's words without the fight part, so the tooltip itself shows the answer out of one.)
			ns.db.frameRules[ROW] = "not tipenemy and not tipfriendly"
			local playersTest, mouseTest = ns.CompileRule(PLAYERS), ns.CompileRule(MOUSE)
			r:Set("handleTooltips", true)
			r:Set("tooltipStillMode", "off")
			r:Set("mouseover", true) -- (the Tooltips page's parent switch: off, it handles nothing)
			r:Set("stayInCombat", true) -- (CineMode kept on in the fight: the page hides only in CineMode)
			if not (ns.IsCineModeOn and ns.IsCineModeOn()) and Cinematic_ToggleCineMode then
				r:Keep("cineTurnedOn", true)
				Cinematic_ToggleCineMode()
			end
			local function Say(fn, ...)
				local ok, v = pcall(fn, ...)
				if not ok then return "error" end
				if not Plain(v) then return "secret" end
				return tostring(v)
			end
			local function TooltipUnit() return (select(2, GameTooltip:GetUnit())) end
			local function TooltipGuid()
				local data = GameTooltip:GetTooltipData()
				if not Plain(data) then return data end
				return data and data.guid
			end
			local function Fighting() return ns.Flag(UnitAffectingCombat("player")) and true or false end
			-- (Run 1, q1567: the user held the mouse on a unit and the wait never ended, with nothing in the
			-- log. It wanted the mouse on the world (a locked nameplate isn't, to us) and Effects' decision
			-- no older than the hover, and the kit drops a check's error. Now any living unit under the
			-- mouse will do, Effects is asked here, and each change in what's seen, or an error, is logged.)
			local function Hold(text, fight)
				local heldSince, read
				local seen = {}
				local function Note(line, kind) -- (each kind of line logged when it changes)
					kind = kind or "state"
					if line ~= seen[kind] then seen[kind] = line r:Log("seen: " .. line) end
				end
				local function Look()
					local unit = ns.Flag(UnitExists("mouseover")) and true or false
					local dead = unit and ns.Flag(UnitIsDeadOrGhost("mouseover")) and true or false
					local me = unit and ns.Flag(UnitIsUnit("mouseover", "player")) and true or false
					local inside = IsInInstance() and true or false
					Note(("in an instance %s, unit under the mouse %s, dead %s, you %s, on the world %s, fighting %s, tooltip"
						.. " shown %s"):format(tostring(inside), tostring(unit), tostring(dead), tostring(me),
						tostring(InWorld()), tostring(Fighting()), Say(GameTooltip.IsShown, GameTooltip)))
					if not inside or not unit or dead or me or fight and not Fighting() then
						heldSince = nil
						return nil
					end
					heldSince = heldSince or GetTime()
					if GetTime() - heldSince < 0.5 then return nil end
					-- (The game's answers first: Effects may hide the tooltip as it decides.)
					local got = { fight = Fighting(), place = tostring(select(2, IsInInstance())),
						enemy = ns.IsEnemyUnit("mouseover"), unit = Say(TooltipUnit), guid = Say(TooltipGuid),
						moGuid = Say(UnitGUID, "mouseover"), attack = Say(UnitCanAttack, "player", "mouseover"),
						alpha = Say(GameTooltip.GetAlpha, GameTooltip), shown = Say(GameTooltip.IsShown, GameTooltip),
						world = InWorld() }
					if got.shown == "true" then ns.OnTooltipShow(GameTooltip) end
					local last = ns.lastTooltipWhy
					if not last or (last.at or 0) < heldSince - 1 or not (last.handled and last.cinematic) then
						Note(("no decision on this tooltip yet: one before %s, page on %s, CineMode %s, tooltip shown %s"):format(
							tostring(last ~= nil), tostring(last and last.handled), tostring(last and last.cinematic),
							got.shown), "decision")
						-- (Held 3 s with none: the game's answers are kept and the wait ends.)
						if GetTime() - heldSince < 3 then return nil end
						got.undecided, read = true, got
						return true
					end
					local facts = {}
					for k, v in pairs(ns.RuleFactsNow()) do facts[k] = v end
					for _, word in ipairs({ "tipenemy", "tipfriendly", "tipgather", "tipquest", "tipother" }) do
						facts[word] = last.kinds[word] or false
					end
					facts.combat, facts.nocombat, facts.calm = true, false, false
					got.words, got.tip = WordsLine(facts), facts.tipenemy or facts.tipfriendly or false
					got.hide, got.handled, got.cine = last.hide, last.handled, last.cinematic
					got.why = (last.kinds.tipenemy and "tipenemy " or "") .. (last.kinds.tipfriendly and "tipfriendly "
						or "") .. (last.kinds.tipquest and "tipquest " or "") .. (last.kinds.tipother and "tipother" or "")
					got.players, got.mouse = playersTest(facts) and true or false, mouseTest(facts) and true or false
					read = got
					return true
				end
				r:WaitFor(text, { check = function()
					local ok, value = pcall(Look)
					if not ok then Note("the check errored: " .. (Plain(value) and tostring(value) or "secret"), "error") return nil end
					return value
				end })
				return read
			end
			local function Judge(read)
				local where = read.fight and "in a fight" or "out of a fight"
				r:Log(("%s, %s: tooltip GetUnit %s, its guid %s; mouseover guid %s, attackable %s (enemy %s); on the world %s"):format(
					read.place, where, read.unit, read.guid, read.moGuid, read.attack, tostring(read.enemy), tostring(read.world)))
				if read.undecided then
					return r:Fail(where .. ": no tooltip decision came in 3 s (shown " .. read.shown .. "): see the seen: lines")
				end
				r:Log(("%s: Effects decided hide %s, kinds %s (page on %s, CineMode %s); tooltip shown %s, alpha %s; mouse words %s")
					:format(where, tostring(read.hide), read.why, tostring(read.handled), tostring(read.cine), read.shown,
					read.alpha, read.words))
				r:Verdict(read.enemy ~= nil and read.attack ~= "secret" and read.attack ~= "error",
					where .. ": the game says whether the mouse's unit is an enemy")
				r:Verdict(read.tip, where .. ": tipenemy or tipfriendly knows the unit (FAIL: the reported case)")
				r:Verdict(not read.players, where .. ": the player's rule hides it in a fight (FAIL: the reported case)")
				r:Verdict(not read.mouse, where .. ": \"" .. MOUSE .. "\" hides it in a fight")
			end
			local read = Hold("Inside any dungeon, delve or raid: put the mouse on a living mob or NPC and hold it there.")
			if not read then return r:Fail("nothing read") end
			Judge(read)
			r:Shot("a mob in an instance under the mouse", { behind = GameTooltip })
			if read.tip and not read.fight then
				read = Hold("Now fight any mob here, and hold the mouse on a living one during the fight.", true)
				if not read then return r:Fail("nothing read in the fight") end
				Judge(read)
				r:Shot("the same in a fight", { behind = GameTooltip })
			end
		end },
		{ key = "cqlchips", title = "the rule as chips: every click, Undo, CQL, the ... menu, closing", seconds = 35,
			proven = "run 1 (queue q172e), 2026-12-27: 18/18",
			run = function(r)
			-- (2026-12-27, the window rebuilt: UI/RuleEditor.lua. No action: each click is the
			-- control's own OnClick. Cursor Hide's rule, whose words the old window left unlit.)
			local errors = _G.CinematicDevErrorWindow
			if errors and errors:IsShown() then errors:Hide() end
			ns.OpenOptions("Tooltips")
			r:Sleep(0.5)
			r:Keep("editorKept", true)
			r:Keep("editorCat", ns.db.ruleEditorCat or "<none>")
			r:Keep("editorUnit", ns.db.ruleEditorUnit or "<none>")
			local rule, saved, closed = "cam_flight or cam_idle", nil, nil
			local own
			local target = { key = "cursor:hide", label = ns.L["Cursor Hide"], grid = { combat = true },
				Text = function() return rule end, SetText = function(text) saved = text end,
				ResetToGrid = function() end, Close = function(text) closed = text end,
				opacity = { own = function() return own end, set = function(v) own = v end, master = function() return 0.3 end },
				follow = { key = "cursor:hide", choices = function() return {} end, leader = function() end, set = function() end } }
			ns.OpenRuleEditor(target)
			r:Sleep(0.6)
			local editor = _G.CinematicRuleEditor
			if not (editor and editor:IsVisible() and editor.chips) then return r:Fail("the window didn't open") end
			local function Bare(text) return (tostring(text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
			local function Find(pool, words)
				for _, w in ipairs(pool) do
					if w:IsVisible() and Bare(w.text:GetText()):find(words, 1, true) then return w end
				end
			end
			local function Press(what, w)
				if not w then r:Fail(what .. ": not on screen") return end
				w:GetScript("OnClick")(w, "LeftButton")
				r:Sleep(0.2)
			end
			local function Rule(what, want)
				local text = editor.box:GetText()
				r:Verdict(text == want, ("%s: %q"):format(what, tostring(text)))
			end
			-- (The chips as drawn: none cut, none on another, all in the picture.)
			local function Chips(what)
				local shown, bad, named = 0, {}, {}
				for _, c in ipairs(editor.chips) do
					if c:IsVisible() then
						shown = shown + 1
						local name = Bare(c.text:GetText())
						named[#named + 1] = name
						if not ns.noRealLayout then
							if c.text:IsTruncated() == true then bad[#bad + 1] = name .. " cut" end
							if c:GetLeft() < editor.stage:GetLeft() or c:GetRight() > editor.stage:GetRight()
								or c:GetTop() > editor.stage:GetTop() or c:GetBottom() < editor.stage:GetBottom() + 30 then
								bad[#bad + 1] = name .. " out of the picture"
							end
							for _, o in ipairs(editor.chips) do
								if o ~= c and o:IsVisible() and c:GetLeft() < o:GetRight() - 1 and o:GetLeft() < c:GetRight() - 1
									and c:GetBottom() < o:GetTop() - 1 and o:GetBottom() < c:GetTop() - 1 then
									bad[#bad + 1] = name .. " on another"
								end
							end
						end
					end
				end
				r:Verdict(shown > 0 and #bad == 0, ("%s: %d chips (%s)%s"):format(what, shown, table.concat(named, ", "),
					#bad > 0 and (": " .. table.concat(bad, ", ")) or ""))
			end
			local function Shot(what)
				r:Shot("CQL window: " .. what, { behind = editor })
				r:Sleep(1.1)
			end
			Chips("Cursor Hide's rule")
			r:Verdict(Find(editor.chips, "cam_") == nil, "no raw cam_ name on a chip")
			local facts = ns.RuleFactsFor("cursor:hide")
			local want = ns.CompileRule(rule)(facts) and ns.L["True now"] or ns.L["Not true now"]
			r:Verdict(editor.verdict:GetText() == want, ("the corner says %q"):format(tostring(editor.verdict:GetText())))
			Shot("Cursor Hide's rule")
			editor.ShowCategory("camera")
			r:Sleep(0.3)
			local flight, idle = editor.wordButtons["camera:flight"], editor.wordButtons["camera:idle"]
			r:Verdict(flight and flight:IsVisible() and flight.on and idle and idle.on and true or false,
				"Flight and AFK are lit in the list")
			Shot("its words lit in Camera")
			Press("Flight", flight)
			Rule("Flight clicked takes cam_flight out", "cam_idle")
			r:Verdict(saved == "cam_idle", "and the row got it: " .. tostring(saved))
			r:Verdict(editor.undo:IsVisible() and true or false, "Undo shows after a change")
			Press("Undo", editor.undo)
			Rule("Undo puts it back", rule)
			Press("or", Find(editor.joiners, "or"))
			Rule("or clicked is and", "cam_flight and cam_idle")
			Press("Flight's chip", Find(editor.chips, "Flight"))
			Rule("a word clicked gets not", "not cam_flight and cam_idle")
			Chips("with a not")
			local chip = Find(editor.chips, "Flight")
			Press("Flight's x", chip and chip.x)
			Rule("its x takes the word, its not and the and", "cam_idle")
			-- (The longest it has to hold: four lines.)
			local long = "combat and (enemy or boss) and not mounted and not city and (hoverelite or hoverrare or targetquest)"
			editor.SetRuleText(long, #long)
			r:Sleep(0.3)
			Chips("a long rule")
			Shot("a long rule")
			editor.SetRuleText("combat and nosuchword", 21)
			r:Sleep(0.3)
			local words = tostring(editor.verdict:GetText())
			r:Verdict(words:find("nosuchword", 1, true) ~= nil and (ns.noRealLayout or editor.verdict:IsTruncated() ~= true),
				"an unknown word: the corner names it, not cut: " .. words)
			Shot("an unknown word")
			editor.SetRuleText("combat and calm", 15)
			-- (CQL: the chips give way to the typed rule, and back.)
			Press("CQL", editor.cql)
			r:Verdict(editor.box:GetParent():IsShown() and not editor.ruleScroll:IsShown() and true or false, "CQL shows the typed rule")
			Shot("CQL")
			Press("CQL", editor.cql)
			r:Verdict(editor.ruleScroll:IsShown() and not editor.box:GetParent():IsShown() and true or false, "CQL again: the chips")
			-- (The real menu, opened by its button; what it lists read as it's built.)
			local listed, Real = {}, ns.ContextMenu
			ns.ContextMenu = function(owner, build)
				return Real(owner, function(menuOwner, root, ...)
					build(nil, { CreateButton = function(_, line)
						listed[#listed + 1] = line
						return setmetatable({}, { __index = function() return function() end end })
					end })
					return build(menuOwner, root, ...)
				end)
			end
			local ok, err = pcall(editor.menuButton:GetScript("OnClick"), editor.menuButton, "LeftButton")
			ns.ContextMenu = Real
			r:Sleep(0.4)
			local said = table.concat(listed, " | ")
			local manager = Menu and Menu.GetManager and Menu.GetManager()
			local up = manager and manager.GetOpenMenu and manager:GetOpenMenu()
			r:Verdict(ok and #listed == 4 and (ns.noRealLayout or up ~= nil), ("the ... menu opens with 4 lines: %s%s"):format(said,
				ok and "" or " / " .. tostring(err)))
			Shot("the ... menu")
			if manager and manager.CloseMenus then manager:CloseMenus() end
			r:Sleep(0.3)
			-- (Closed by its x: the row gets the rule.)
			Press("x", editor.close)
			r:Verdict(not editor:IsShown() and closed == "combat and calm", "closed by its x, the rule kept: " .. tostring(closed))
			CloseSettings()
		end },
		{ key = "camerabuttons", title = "the Camera page: a button for each camera, no Which camera... menu",
			proven = "run 1 (queue q172e), 2026-12-27: 6/6", seconds = 20, run = function(r)
			-- (2026-12-17, the user: no dropdown for cameras. Rule camera:mouselook: the Camera page lists
			-- every camera, one click types camera:flight, In this rule lists mouselook. No action.)
			local errors = _G.CinematicDevErrorWindow
			if errors and errors:IsShown() then errors:Hide() end
			ns.OpenOptions("Tooltips")
			r:Sleep(0.5)
			r:Keep("editorKept", true)
			r:Keep("editorCat", ns.db.ruleEditorCat or "<none>")
			r:Keep("editorUnit", ns.db.ruleEditorUnit or "<none>")
			local rule = "camera:mouselook"
			ns.OpenRuleEditor({ key = "minimap", label = "minimap", Text = function() return rule end,
				SetText = function() end, ResetToGrid = function() end, Close = function() end })
			r:Sleep(0.4)
			local editor = _G.CinematicRuleEditor
			if not (editor and editor:IsShown() and editor.ShowCategory) then
				return r:Fail("the rule editor didn't open")
			end
			editor.ShowCategory("camera")
			r:Sleep(0.4)
			local buttons = editor.wordButtons
			local want = { "camera", "camera:flight", "camera:mouselook", "camera:script", "camera:chatcam" }
			local missing = {}
			for _, word in ipairs(want) do
				local b = buttons[word]
				if not (b and b:IsVisible()) then missing[#missing + 1] = word end
			end
			r:Verdict(#missing == 0, "the Camera page shows " .. table.concat(want, ", ")
				.. (#missing > 0 and (" (not shown: " .. table.concat(missing, ", ") .. ")") or ""))
			r:Verdict(buttons["camera:"] == nil or not buttons["camera:"]:IsVisible(), "no Which camera... menu button")
			if not ns.noRealLayout and buttons["camera"] then
				local pane = buttons["camera"]:GetParent()
				local left, right = pane:GetLeft(), pane:GetRight()
				local past = {}
				for word, b in pairs(buttons) do
					if word:find("^camera") and b:IsVisible() and (b:GetRight() > right + 1 or b:GetLeft() < left - 1) then
						past[#past + 1] = word
					end
				end
				r:Verdict(#past == 0, "every camera button inside the pane" .. (#past > 0 and (": " .. table.concat(past, ", ")) or ""))
			end
			r:Shot("rule editor: Camera page, rule camera:mouselook", { behind = editor })
			r:Sleep(1.1)
			local inRule = buttons["camera:mouselook"]
			r:Verdict(inRule ~= nil and inRule.on == true, "Mouse Look is lit: it's in the rule")
			local flight = buttons["camera:flight"]
			if flight then flight:GetScript("OnClick")(flight) end
			r:Sleep(0.3)
			local text = tostring(editor.box:GetText() or "")
			r:Verdict(text:find("camera:mouselook", 1, true) and text:find("camera:flight", 1, true) and true or false,
				("one click on Flight typed its word (rule now %q)"):format(text))
			r:Verdict(editor.Finished() and true or false, "the rule reads as finished")
			r:Shot("rule editor: after clicking Flight", { behind = editor })
			r:Sleep(1.1)
			editor:Hide()
			CloseSettings()
		end },
	},
})

-- /cine debug tooltipmap and tooltipforced: how tooltips read in a dungeon against the open
-- world (support, 2026-12-12; Tools/tests/tooltip-instances.md Q4 on). Each read's state
-- (plain, secret, nil, error) by kind of tooltip and place is kept in
-- CinematicDB.tooltipMapCells, so the two compare whatever day each ran.
--   tooltipmap     in a dungeon: every tooltip that comes up read, whatever it is, each
--                  event with its time; two hovers, your own frame, one fight (q930a: done)
--   tooltipforced  in the open world, hands off: the game's six restriction switches
--                  (addonMapRestrictionsForced and the rest) on and off one by one, an NPC
--                  near read with Map on, then Map and Combat, against the dungeon's cells;
--                  a Reload only if Map does nothing live. (Its own test: the user, q930a.)
-- The six switches are CVars the game keeps between sessions: the player's values are
-- in the undo before the first change, and put back at the end, on Stop, after an
-- error and at the next login (putBack below; a login line if one is ever left on).
do
local PLAYERS = "nocombat or combat and not hoverdead and not tipenemy and not tipfriendly or calm and"
	.. " not hoverdead and not tipenemy and not tipfriendly"
local SHOW = "hover or not hover" -- (always on: the tooltip stays up to be read; what the player's rule says is worked out)
local FORCED = { -- { CVar, Enum.AddOnRestrictionType's name }
	{ "addonMapRestrictionsForced", "Map" }, { "addonCombatRestrictionsForced", "Combat" },
	{ "addonEncounterRestrictionsForced", "Encounter" }, { "addonChallengeModeRestrictionsForced", "ChallengeMode" },
	{ "addonPvPMatchRestrictionsForced", "PvPMatch" }, { "addonChatRestrictionsForced", "Chat" },
}
local MAP, COMBAT = FORCED[1][1], FORCED[2][1]
local EVENT_CAP, PER_KIND = 260, 2 -- (event lines a run; tooltips of one kind written out in full a place)

local function CVar(name)
	local ok, value = pcall(C_CVar and C_CVar.GetCVar or GetCVar, name)
	return ok and value or nil
end
local function SetIt(name, value) return pcall(C_CVar and C_CVar.SetCVar or SetCVar, name, value) end
local function Extra(r) return (CinematicDB[r.def.key .. "Undo"] or {}).extra or {} end

-- The restriction types' states now, one line: "Map 2/true ..." (state / active).
local function Restrictions()
	local api, types = C_RestrictedActions, Enum and Enum.AddOnRestrictionType
	if not (api and api.GetAddOnRestrictionState and types) then return "no C_RestrictedActions here", nil end
	local said, states = {}, {}
	for _, each in ipairs(FORCED) do
		local kind = types[each[2]]
		local ok, state = pcall(api.GetAddOnRestrictionState, kind)
		local okOn, on = pcall(api.IsAddOnRestrictionActive, kind)
		states[each[2]] = okOn and Plain(on) and on and true or false
		said[#said + 1] = ("%s %s/%s"):format(each[2], ok and Plain(state) and tostring(state) or "?",
			okOn and Plain(on) and tostring(on) or "?")
	end
	return table.concat(said, " "), states
end

-- (As this file loads, with the switch left on: whether the game took it at the load.)
if (CVar(MAP) or "0") ~= "0" then ns.tooltipMapAtLoad = (Restrictions()) end

-- A read's state and, plain, its value: "plain", "Kobold" / "secret" / "nil" / "error".
local function State(fn, ...)
	local ok, value = pcall(fn, ...)
	if not ok then return "error", Plain(value) and tostring(value):sub(-90) or nil end
	if not Plain(value) then return "secret" end
	if value == nil then return "nil" end
	return "plain", type(value) == "table" and "table" or tostring(value)
end

-- A tooltip data's lines: "1 t2/plain, 2 t47/secret" (number, kind / its text's state, an
-- objective's done); the states alone, for the cells; whether one is a quest objective.
local function Lines(data)
	if not Plain(data) then return "data secret", "secret", false end
	if data == nil then return "no data", "nil", false end
	local lines = data.lines
	if not Plain(lines) then return "lines secret", "secret", false end
	if type(lines) ~= "table" then return "no lines", "nil", false end
	local said, kinds, texts, quest = {}, "plain", "plain", false
	local objective = Enum and Enum.TooltipDataLineType and Enum.TooltipDataLineType.QuestObjective
	for i, line in ipairs(lines) do
		if not Plain(line) then
			said[#said + 1], kinds, texts = i .. " secret", "secret", "secret"
		else
			local kind, text, done, color = line.type, line.leftText, line.completed, line.leftColor
			if not Plain(kind) then kinds = "secret"
			elseif kind ~= nil and kind == objective then quest = true end
			if not Plain(text) then texts = "secret" end
			local doneSaid = ""
			if not Plain(done) then doneSaid = "/done secret" elseif done ~= nil then doneSaid = "/done " .. tostring(done) end
			said[#said + 1] = ("%d t%s/%s%s%s"):format(i, Plain(kind) and tostring(kind) or "S",
				(State(function() return text end)), doneSaid, Plain(color) and "" or "/color secret")
		end
	end
	return table.concat(said, ", "), "kinds " .. kinds .. ", texts " .. texts, quest
end

-- Every read of a tooltip up now, in order: { name, fn }.
local TIP = {
	{ "GetUnit name", function() return (GameTooltip:GetUnit()) end },
	{ "GetUnit unit", function() return (select(2, GameTooltip:GetUnit())) end },
	{ "GetUnit guid", function() return (select(3, GameTooltip:GetUnit())) end },
	{ "data", function() return GameTooltip:GetTooltipData() end },
	{ "data.type", function() return GameTooltip:GetTooltipData().type end },
	{ "data.guid", function() return GameTooltip:GetTooltipData().guid end },
	{ "IsTooltipType(Unit)", function() return GameTooltip:IsTooltipType(Enum.TooltipDataType.Unit) end },
	{ "line 1 text", function() return GameTooltipTextLeft1:GetText() end },
	{ "line 2 text", function() return _G.GameTooltipTextLeft2:GetText() end },
	{ "line 2 color", function() return (_G.GameTooltipTextLeft2:GetTextColor()) end },
	{ "NumLines", function() return GameTooltip:NumLines() end },
	{ "width", function() return GameTooltip:GetWidth() end },
	{ "height", function() return GameTooltip:GetHeight() end },
	{ "left edge", function() return GameTooltip:GetLeft() end },
	{ "owner", function()
		local owner = GameTooltip:GetOwner()
		if not Plain(owner) or owner == nil then return owner end
		return owner.GetName and owner:GetName() or "a frame"
	end },
	{ "owner.unit", function() return GameTooltip:GetOwner().unit end },
	{ "shown", function() return GameTooltip:IsShown() end },
	{ "alpha", function() return GameTooltip:GetAlpha() end },
}
local function Info(name, ...) return C_TooltipInfo[name](...) end
-- Every read of a unit: { name, fn(unit) }.
local UNIT = {
	{ "UnitExists", function(u) return UnitExists(u) end },
	{ "UnitCanAttack", function(u) return UnitCanAttack("player", u) end },
	{ "UnitIsPlayer", function(u) return UnitIsPlayer(u) end },
	{ "UnitIsDead", function(u) return UnitIsDead(u) end },
	{ "UnitIsDeadOrGhost", function(u) return UnitIsDeadOrGhost(u) end },
	{ "UnitReaction", function(u) return UnitReaction(u, "player") end },
	{ "UnitIsFriend", function(u) return UnitIsFriend("player", u) end },
	{ "UnitPlayerControlled", function(u) return UnitPlayerControlled(u) end },
	{ "UnitIsUnit player", function(u) return UnitIsUnit(u, "player") end },
	{ "UnitIsUnit pet", function(u) return UnitIsUnit(u, "pet") end },
	{ "UnitIsUnit target", function(u) return UnitIsUnit(u, "target") end },
	{ "UnitName", function(u) return (UnitName(u)) end },
	{ "UnitGUID", function(u) return UnitGUID(u) end },
	{ "UnitClass", function(u) return (UnitClass(u)) end },
	{ "UnitCreatureType", function(u) return UnitCreatureType(u) end },
	{ "UnitLevel", function(u) return UnitLevel(u) end },
	{ "UnitClassification", function(u) return UnitClassification(u) end },
	{ "UnitInParty", function(u) return UnitInParty(u) end },
	{ "GetGuildInfo", function(u) return (GetGuildInfo(u)) end },
	{ "related to quest", function(u) return C_QuestLog.UnitIsRelatedToActiveQuest(u) end },
	{ "identity secret", function(u) return C_Secrets.ShouldUnitIdentityBeSecret(u) end },
	{ "TooltipInfo type", function(u) return Info("GetUnit", u).type end },
	{ "TooltipInfo guid", function(u) return Info("GetUnit", u).guid end },
	{ "ours IsEnemyUnit", function(u) return ns.IsEnemyUnit(u) end },
	{ "ours kind", function(u) return ns.TargetNameRow(u) end },
	{ "ours quest mob", function(u) return ns.IsQuestMob(u) end },
}

-- A list of reads made: their states into cells (by label .. name), and one line for the log.
local function ReadList(list, cells, label, unit)
	local said = {}
	for _, each in ipairs(list) do
		local state, value = State(each[2], unit)
		cells[label .. each[1]] = state
		said[#said + 1] = each[1] .. "=" .. state .. (value and (" " .. value) or "")
	end
	return table.concat(said, "; ")
end
local function ReadLines(fn, ...)
	local ok, data = pcall(fn, ...)
	if not ok then return "error", "error", false end
	local okLines, said, states, quest = pcall(Lines, data)
	if not okLines then return "error in its lines", "error", false end
	return said, states, quest
end

local function Cells(place, kind)
	local all = CinematicDB.tooltipMapCells or {}
	CinematicDB.tooltipMapCells = all
	all[place] = all[place] or {}
	all[place][kind] = all[place][kind] or {}
	return all[place][kind]
end

local function Yes(fn, ...)
	local ok, value = pcall(fn, ...)
	return ok and Plain(value) and value and true or false
end

-- What the tooltip up now is, by what reads plain (the kinds the table is laid out by).
local function KindOf(quest)
	local types = Enum and Enum.TooltipDataType
	local ok, kind = pcall(function() return GameTooltip:GetTooltipData().type end)
	if not ok then return "no data" end
	if not Plain(kind) then return "type secret" end
	if types and kind ~= types.Unit then
		for name, value in pairs(types) do
			if value == kind then return name .. (quest and " (quest)" or "") end
		end
		return "type " .. tostring(kind)
	end
	if not Yes(UnitExists, "mouseover") then return "unit, no mouseover" end
	if Yes(UnitIsUnit, "mouseover", "player") then return "yourself" end
	if Yes(UnitIsUnit, "mouseover", "pet") then return "your pet" end
	if Yes(UnitIsDead, "mouseover") then return "corpse of a unit" end
	if Yes(UnitInParty, "mouseover") then return "party member" end
	if Yes(UnitIsPlayer, "mouseover") then return Yes(UnitCanAttack, "player", "mouseover") and "enemy player" or "player" end
	if Yes(UnitCanAttack, "player", "mouseover") then
		local _, reaction = State(UnitReaction, "mouseover", "player")
		return reaction == "4" and "neutral mob" or "enemy mob"
	end
	return "friendly NPC"
end

-- The recorder: on while `rec` is set. One table a run; its hooks made at the first run.
local rec, recFrame
local function Note(text)
	rec.count = rec.count + 1
	if rec.count > EVENT_CAP then
		if rec.count == EVENT_CAP + 1 then rec.run:Log("events: over the cap, the rest counted only") end
		return
	end
	rec.run:Log(("ev %s +%.3f %s"):format(rec.place, GetTime() - rec.since, text))
end
local function MouseWord()
	local exists, there = State(UnitExists, "mouseover")
	if exists ~= "plain" or there ~= "true" then return "mouseover " .. (exists == "plain" and "none" or exists) end
	local attack, can = State(UnitCanAttack, "player", "mouseover")
	-- (Whether it's the tooltip's own unit: only said where both GUIDs read plain.)
	local okTip, guid = pcall(function() return GameTooltip:GetTooltipData().guid end)
	local okMouse, mouse = pcall(UnitGUID, "mouseover")
	local same = "can't tell"
	if okTip and okMouse and Plain(guid) and Plain(mouse) and guid ~= nil and mouse ~= nil then same = tostring(guid == mouse) end
	return ("mouseover attackable %s, the tooltip's unit %s"):format(attack == "plain" and can or attack, same)
end
local function Decision()
	local last = ns.lastTooltipWhy
	if not last then return "no decision" end
	local words = {}
	for word in pairs(last.kinds) do words[#words + 1] = word end
	table.sort(words)
	return ("decided %.3f s ago: %s, hide %s"):format(GetTime() - (last.at or 0), table.concat(words, " "), tostring(last.hide))
end
local function FirstLine()
	local state, value = State(function() return GameTooltipTextLeft1:GetText() end)
	return state == "plain" and ("%q"):format(value) or state
end
local function Shown() return ns.Flag(GameTooltip:IsShown()) and true or false end
local function Fighting() return ns.Flag(UnitAffectingCombat("player")) and true or false end

-- What code may do with a secret unit, once a place.
local function Semantics(place)
	local ok, unit = pcall(function() return (select(2, GameTooltip:GetUnit())) end)
	if not ok or Plain(unit) or rec.semantics[place] then return end
	rec.semantics[place] = true
	local said = {}
	for _, each in ipairs({
		{ "if secret then", function() if unit then return "true" end return "false" end },
		{ "secret == nil", function() return unit == nil end },
		{ "secret == secret", function() local other = unit return unit == other end },
		{ "type(secret)", function() return type(unit) end },
		{ "UnitExists(secret unit)", function() return UnitExists(unit) end },
		{ "UnitCanAttack(player, secret unit)", function() return UnitCanAttack("player", unit) end },
		{ "UnitIsUnit(secret unit, mouseover)", function() return UnitIsUnit(unit, "mouseover") end },
		{ "UnitTokenFromGUID(secret guid)", function() return UnitTokenFromGUID(GameTooltip:GetTooltipData().guid) end },
	}) do
		local state, value = State(each[2])
		said[#said + 1] = each[1] .. ": " .. state .. (value and (" " .. value) or "")
	end
	rec.run:Log(("secret %s: %s"):format(place, table.concat(said, "; ")))
end

-- The tooltip up now read whole: its lines in the log (the first PER_KIND of a kind), its
-- states in the cells, what Cinematic made of it and what the player's rule would do in a fight.
local function ReadWhole(place)
	local tipLines, tipStates, quest = ReadLines(function() return GameTooltip:GetTooltipData() end)
	local kind = KindOf(quest)
	if not InWorld() then kind = kind .. " on a frame" end
	rec.kinds[kind] = (rec.kinds[kind] or 0) + 1
	local cells = Cells(place, kind)
	local tip = ReadList(TIP, cells, "tip ")
	local mouse = ReadList(UNIT, cells, "mouse ", "mouseover")
	local mouseLines, mouseStates = ReadLines(Info, "GetUnit", "mouseover")
	local cursorLines, cursorStates = ReadLines(Info, "GetWorldCursor")
	cells["tip lines"], cells["mouse lines"], cells["cursor lines"] = tipStates, mouseStates, cursorStates
	if rec.kinds[kind] <= PER_KIND then
		local at = ("read %s [%s] "):format(place, kind)
		rec.run:Log(at .. "tip: " .. tip)
		rec.run:Log(at .. "mouseover: " .. mouse)
		rec.run:Log(at .. "lines: the tooltip's " .. tipLines .. " | asked by mouseover " .. mouseLines
			.. " | the world cursor's " .. cursorLines)
	end
	local facts, last = {}, ns.lastTooltipWhy
	for k, v in pairs(ns.RuleFactsNow()) do facts[k] = v end
	local tips = {}
	for _, word in ipairs({ "tipenemy", "tipfriendly", "tipgather", "tipquest", "tipother" }) do
		facts[word] = last and last.kinds[word] or false
		cells["ours " .. word] = tostring(facts[word])
		if facts[word] then tips[#tips + 1] = word end
	end
	facts.combat, facts.nocombat, facts.calm = true, false, false
	local on = rec.players(facts) and true or false
	cells["ours player's rule shows it"], cells["ours hover words"] = tostring(on), WordsLine(facts)
	local _, frameUnit = State(function() return ns.TooltipFrameUnit(GameTooltip) end)
	rec.run:Log(("ours %s [%s] first line %s: tooltip words %s; mouse words %s; the player's rule in a fight %s; frame's unit %s")
		:format(place, kind, FirstLine(), #tips > 0 and table.concat(tips, " ") or "none", WordsLine(facts),
		on and "SHOWS it" or "hides it", frameUnit or "none"))
	Semantics(place)
	return kind
end

local function OnEvent(_, event, a, b)
	if not rec then return end
	-- (Each item or spell the game looks up sends one: only while a tooltip's up.)
	if event == "TOOLTIP_DATA_UPDATE" and not Shown() then return end
	Note(("%s %s %s | tooltip shown %s, %s"):format(event, Plain(a) and tostring(a) or "secret",
		Plain(b) and tostring(b) or "secret", tostring(Shown()), MouseWord()))
end
local function OnUpdate()
	if not rec then return end
	local now = GetTime()
	local there = ns.Flag(UnitExists("mouseover")) and true or false
	if there ~= rec.there then
		rec.there = there
		if not there then
			local _, alpha = State(GameTooltip.GetAlpha, GameTooltip)
			Note(("the mouse left the unit: tooltip shown %s, alpha %s, its unit %s"):format(tostring(Shown()), tostring(alpha),
				(State(TIP[2][2]))))
		end
	end
	-- (Read whole once it has stood 0.15 s, filled or shown afresh.)
	local from = math.max(rec.shownAt or 0, rec.filled or 0)
	if from == 0 or rec.settled or now - from < 0.15 or not Shown() then return end
	rec.settled = true
	local fight = Fighting()
	local ok, kind = pcall(ReadWhole, rec.place .. (fight and " fight" or ""))
	if not ok then
		return rec.run:Log("the read itself errored: " .. (Plain(kind) and tostring(kind) or "secret"))
	end
	local last = ns.lastTooltipWhy
	rec.reads = rec.reads + 1
	rec.read = { at = now, kind = kind, fight = fight, unit = there, frame = not InWorld(),
		mob = there and kind:find(" mob", 1, true) ~= nil, fresh = last ~= nil and (last.at or 0) >= from - 0.05,
		knows = last ~= nil and (last.kinds.tipenemy or last.kinds.tipfriendly) and true or false }
end
local function MakeHooks()
	if recFrame then return end
	recFrame = CreateFrame("Frame")
	for _, event in ipairs({ "WORLD_CURSOR_TOOLTIP_UPDATE", "UPDATE_MOUSEOVER_UNIT", "TOOLTIP_DATA_UPDATE",
		"ADDON_RESTRICTION_STATE_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do
		pcall(recFrame.RegisterEvent, recFrame, event)
	end
	recFrame:SetScript("OnEvent", OnEvent)
	recFrame:SetScript("OnUpdate", OnUpdate)
	if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall then
		TooltipDataProcessor.AddTooltipPostCall(TooltipDataProcessor.AllTypes or "ALL", function(tooltip)
			if not rec or tooltip ~= GameTooltip then return end
			rec.filled, rec.settled = GetTime(), nil
			local state, kind = State(TIP[5][2])
			Note(("filled: type %s, shown %s, first line %s, %s"):format(kind or state, tostring(Shown()), FirstLine(), MouseWord()))
		end)
	end
	GameTooltip:HookScript("OnShow", function()
		if not rec then return end
		rec.shownAt, rec.settled = GetTime(), nil
		Note(("OnShow: first line %s, %s; %s"):format(FirstLine(), MouseWord(), Decision()))
	end)
	GameTooltip:HookScript("OnHide", function()
		if rec then Note("OnHide, " .. MouseWord()) end
	end)
end

-- Waits for a tooltip read after the ask that passes fits(read); the log says what it's waiting for.
local function NextRead(r, text, fits, buttons)
	local since, said, got = GetTime(), nil, nil
	r:WaitFor(text, { buttons = buttons, check = function()
		local read = rec and rec.read
		local new = read and read.at > since
		if new and fits(read) then got = read return true end
		local state = ("waiting (%s...): %s, tooltip shown %s, last read since the ask %s, in a fight %s"):format(text:sub(1, 40),
			MouseWord(), tostring(Shown()), new and read.kind or "none", tostring(Fighting()))
		if state ~= said then said = state r:Log(state) end
	end })
	return got
end

-- Units and tooltips asked for straight, nothing hovered; and our own calls into GameTooltip.
-- A unit whose name a dungeon hides: your target or one with a nameplate, not a player's nor in your group.
local function Mob()
	for i = 0, 40 do
		local unit = i == 0 and "target" or "nameplate" .. i
		if Yes(UnitExists, unit) and not Yes(UnitPlayerControlled, unit) and not Yes(UnitIsPlayer, unit)
			and not Yes(UnitInParty, unit) then
			return unit
		end
	end
end
local function Controls(r, place)
	-- (q930a: run the moment a /reload ended, "player" wasn't there yet, nor the bars or bags.)
	if not Yes(UnitExists, "player") then
		r:WaitFor("Waiting for the game to be ready.", { handsOff = true, check = function() return Yes(UnitExists, "player") end })
		r:Sleep(1)
	end
	r:Log(("restrictions %s: %s"):format(place, (Restrictions())))
	local units, mob = { "player", "pet", "target", "party1" }, Mob()
	if mob and mob ~= "target" then units[#units + 1] = mob end
	for _, unit in ipairs(units) do
		if ns.Flag(UnitExists(unit)) then
			local cells = Cells(place, "by token " .. unit:gsub("%d+$", ""))
			local reads = ReadList(UNIT, cells, "", unit)
			local lines, states = ReadLines(Info, "GetUnit", unit)
			cells.lines = states
			r:Log(("token %s %s: %s; lines %s"):format(place, unit, reads, lines))
		else
			r:Log(("token %s %s: nobody, not tested"):format(place, unit))
		end
	end
	local owner = rec.owner or CreateFrame("Frame", nil, UIParent)
	rec.owner = owner
	owner:SetSize(10, 10)
	owner:SetPoint("CENTER", UIParent, "CENTER", -200, 100)
	local action
	for slot = 1, 60 do if Yes(HasAction, slot) then action = slot break end end
	for _, each in ipairs({ { "player", true, function() GameTooltip:SetUnit("player") end },
		{ "pet", ns.Flag(UnitExists("pet")), function() GameTooltip:SetUnit("pet") end },
		{ "target", ns.Flag(UnitExists("target")), function() GameTooltip:SetUnit("target") end },
		{ "mob", mob ~= nil, function() GameTooltip:SetUnit(mob) end },
		{ "item", true, function() GameTooltip:SetInventoryItem("player", 16) end },
		{ "action", action ~= nil, function() GameTooltip:SetAction(action) end } }) do
		if not each[2] then
			r:Log(("set %s %s: none here, not tested"):format(place, each[1]))
		else
			GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
			local ok, err = pcall(each[3])
			local reads = ReadList(TIP, Cells(place, "set " .. each[1]), "")
			if each[1] == "mob" then
				-- (As if hovered: under the kind a hovered mob's reads are kept, to compare with a dungeon's.)
				local cells = Cells(place, "enemy mob")
				ReadList(TIP, cells, "tip ")
				ReadList(UNIT, cells, "mouse ", mob)
				local lines, states = ReadLines(function() return GameTooltip:GetTooltipData() end)
				local _, asked = ReadLines(Info, "GetUnit", mob)
				cells["tip lines"], cells["mouse lines"] = states, asked
				r:Log(("set %s mob (%s): the tooltip's lines %s; its words: %s"):format(place, mob, lines, Decision()))
			end
			local state, link = State(function() return (select(2, GameTooltip:GetItem())) end)
			local said = ok and "set fine" or "set errored " .. (Plain(err) and tostring(err) or "secret")
			r:Log(("set %s %s: %s; item link %s; %s"):format(place, each[1], reads, link and "plain" or state, said))
			GameTooltip:Hide()
		end
	end
	r:Log(("minimap mouseover %s: %s"):format(place, (ReadLines(Info, "GetMinimapMouseover"))))
end

-- A switch changed: the player's value into the undo first (the first one only).
local function Force(r, name, value)
	r:Keep("force:" .. name, CVar(name))
	local ok, err = SetIt(name, value)
	return ok, CVar(name), Plain(err) and tostring(err) or "secret"
end
-- One put back as the player had it: true when it reads so.
local function ForceBack(name, extra)
	local was = extra["force:" .. name]
	if was == nil or was == "<nil>" then return true, was end
	SetIt(name, was)
	return CVar(name) == was, was
end

local function Inside() return IsInInstance() and true or false end
local function Place(r, place)
	rec.place, rec.since, rec.read, rec.kinds = place, GetTime(), nil, {}
	r:Log(("== place %s: in an instance %s (%s)"):format(place, tostring(Inside()), tostring(select(2, IsInInstance()))))
end
local function Met(r)
	local said = {}
	for kind, n in pairs(rec.kinds) do said[#said + 1] = kind .. " x" .. n end
	table.sort(said)
	r:Log(("met %s: %s (any other kind: not tested)"):format(rec.place, #said > 0 and table.concat(said, ", ") or "nothing"))
end

-- The two hovers: a living mob held, then straight on to something else.
local function TwoHovers(r, hold)
	local first = NextRead(r, hold, function(read) return read.mob and not read.frame end)
	if not first then return end
	-- (Logged, not judged: /cine debug mousewords' instance step is the one that fails until it's fixed.)
	r:Log("the tooltip words know the mob: " .. tostring(first.knows))
	r:Shot("dungeon: a mob's tooltip", { behind = GameTooltip, before = 0.3 })
	local reads = rec.reads
	local second = NextRead(r, "Now move the mouse straight onto another mob, NPC or corpse, the shortest way.",
		function(read) return read.unit and not read.frame and rec.reads > reads end)
	if second then
		-- (Q5: a reused tooltip decided again? The decision as new as the fill. Two of one name needn't be.)
		r:Log(("from %s to %s, the tooltip decided again: %s"):format(first.kind, second.kind, tostring(second.fresh)))
	end
end
-- Hands off: each switch on, its state read, off again. True: Map works live.
local function Switches(r, unit)
	local works = false
	local function Identity()
		local state, hidden = State(function() return C_Secrets.ShouldUnitIdentityBeSecret(unit) end)
		return hidden or state
	end
	for _, each in ipairs(FORCED) do
		local name, kind = each[1], each[2]
		if CVar(name) == nil then
			r:Log(("switch %s: this client has none"):format(name))
		else
			local before, hidden = (Restrictions()), Identity()
			local ok, now, err = Force(r, name, "1")
			local _, atOnce = Restrictions()
			r:Sleep(0.4)
			local line, states = Restrictions()
			r:Log(("switch %s: set %s%s, reads %s; %s active at once %s, 0.4 s on %s; its identity secret %s -> %s; its name %s, its tooltip guid %s; fight lock %s")
				:format(name, tostring(ok), ok and "" or (" (" .. err .. ")"), tostring(now), kind,
				tostring(atOnce and atOnce[kind]), tostring(states and states[kind]), hidden, Identity(),
				(State(UnitName, unit)), (State(UNIT[23][2], unit)), tostring(InCombatLockdown())))
			r:Log(("switch %s: before [%s] with it [%s]"):format(name, before, line))
			if name == MAP then works = states and states[kind] or false end
			local back, was = ForceBack(name, Extra(r))
			r:Sleep(0.2)
			local _, off = Restrictions()
			r:Verdict(back and not (off and off[kind]), ("%s back as you had it (%s), %s off again"):format(name, tostring(was), kind))
		end
	end
	return works
end

-- An NPC's reads with Map forced on, then Combat too; both off after.
local function Forced(r)
	Place(r, "forced")
	Controls(r, "forced")
	Force(r, COMBAT, "1")
	r:Sleep(0.3)
	Controls(r, "forced fight")
	local combatBack, mapBack = ForceBack(COMBAT, Extra(r)), ForceBack(MAP, Extra(r))
	r:Sleep(0.3)
	local line, states = Restrictions()
	r:Verdict(combatBack and mapBack, "both switches back as you had them")
	r:Log("after putting them back: " .. line .. (states and (states.Map or states.Combat) and " (on until a /reload)" or ""))
end
local function NeedMob(r)
	if not Mob() then
		r:WaitFor("Go near any NPC or mob, or target one.", { check = function() return Mob() ~= nil end })
	end
	return Mob()
end

local function Open(r)
	if not ns.Flag(UnitExists("player")) or Inside() then
		r:WaitFor("This one runs outside a dungeon. Step out when you can.", { check = function()
			return Yes(UnitExists, "player") and not Inside() end })
		r:Sleep(2)
	end
	local unit = NeedMob(r)
	if not unit then return end
	r:Prompt("Trying the game's own switches for dungeon rules. Hands off.", nil, 15, nil, true)
	Place(r, "open")
	Controls(r, "open")
	if not Switches(r, unit) then
		r:Log("the Map switch did nothing live: the next step tries it through a reload")
		return r:Keep("needReload", true)
	end
	r:Pass("the Map switch works live, no reload")
	Force(r, MAP, "1")
	r:Sleep(0.3)
	Forced(r)
end

local function Dungeon(r)
	if not Inside() then
		r:WaitFor("This one runs in a dungeon. Go into any when you can.", { check = Inside })
		r:Sleep(2)
	end
	Place(r, "dungeon")
	Controls(r, "dungeon")
	TwoHovers(r, "In the dungeon: put the mouse on a living mob and hold it there.")
	NextRead(r, "Now put the mouse on your own portrait (your player frame).", function(read) return read.frame end,
		{ "No tooltip there" })
	local fight = NextRead(r, "Last one here: fight one mob and put the mouse on it a moment. Or click No fight.",
		function(read) return read.fight and read.mob and not read.frame end, { "No fight" })
	if fight then Controls(r, "dungeon fight") else r:Log("no fight: a dungeon fight not tested") end
	Met(r)
end

local function Begin(r)
	ns.db.frameRules = ns.db.frameRules or {}
	local was = ns.db.frameRules[ROW]
	r:Keep("ruleWas", was == nil and "<none>" or was)
	r:Keep("ruleKept", true)
	ns.db.frameRules[ROW] = SHOW
	ns.CompileRule(SHOW)
	r:Set("handleTooltips", true)
	r:Set("tooltipStillMode", "off")
	r:Set("mouseover", true) -- (the Tooltips page's parent switch: off, it handles nothing)
	r:Set("stayInCombat", true) -- (CineMode kept on in the fight: the page hides only in CineMode)
	if not (ns.IsCineModeOn and ns.IsCineModeOn()) and Cinematic_ToggleCineMode then
		r:Keep("cineTurnedOn", true)
		Cinematic_ToggleCineMode()
	end
	MakeHooks()
	rec = { run = r, place = "start", since = GetTime(), count = 0, reads = 0, kinds = {}, semantics = {},
		players = ns.CompileRule(PLAYERS) }
end

local function ReloadStep(r)
	local extra = Extra(r)
	if not extra.needReload then return r:Log("not needed: the Map switch worked live, or wasn't tried") end
	Force(r, MAP, "1")
	extra.needReload, extra.reloaded = nil, true
	r:Log("the Map switch set to " .. tostring(CVar(MAP)) .. " for the reload")
	-- (The run picks up at the step after this one, which reads what the load found.)
	r:WaitFor("The game's dungeon switch did nothing on its own: it's tried through a reload. Click Reload.",
		{ buttons = { { kind = "reload" } }, check = function() return false end })
end
local function AfterReload(r)
	local extra = Extra(r)
	if not extra.reloaded then return r:Log("not needed: no reload was made") end
	extra.reloaded = nil
	local line, states = Restrictions()
	r:Log(("after the reload: the switch reads %s; as our files loaded [%s], now [%s]"):format(tostring(CVar(MAP)),
		tostring(ns.tooltipMapAtLoad), line))
	if states and states.Map then
		r:Pass("the Map switch works after a reload")
		if NeedMob(r) then Forced(r) end
		return
	end
	r:Log("the Map switch does nothing, live or through a reload")
	r:Verdict((ForceBack(MAP, extra)), "the Map switch back as you had it")
end

-- A place's cells with a neutral mob's under "enemy mob" (a critter outside, a hostile inside).
local function Folded(cells)
	local out = {}
	for kind, list in pairs(cells) do
		local to = kind:gsub("neutral mob", "enemy mob")
		out[to] = out[to] or {}
		for name, state in pairs(list) do
			if out[to][name] == nil or kind == to then out[to][name] = state end
		end
	end
	return out
end
-- Two places' cells against each other: how many kinds both have, reads alike, and each that one
-- gives secret and the other plain. (Nil or an error on one side: that unit hasn't it, not counted.)
local function Against(a, b)
	local same, kinds, differ = 0, 0, {}
	a, b = Folded(a), Folded(b)
	for kind, cells in pairs(a) do
		if b[kind] then
			kinds = kinds + 1
			for name, state in pairs(cells) do
				local other = b[kind][name]
				if other ~= nil and name:find("ours", 1, true) == nil then
					local empty = state == "nil" or other == "nil" or state == "error" or other == "error"
					if other == state then same = same + 1
					elseif not empty and (state:find("secret") ~= nil) ~= (other:find("secret") ~= nil) then
						differ[#differ + 1] = ("%s %s: %s / %s"):format(kind, name, state, other)
					end
				end
			end
		end
	end
	table.sort(differ)
	return kinds, same, differ
end
local function Compare(r)
	local all = CinematicDB.tooltipMapCells or {}
	for _, pair in ipairs({ { "open", "forced" }, { "open", "dungeon" }, { "forced", "dungeon" },
		{ "forced fight", "dungeon fight" }, { "dungeon", "dungeon fight" } }) do
		local a, b = all[pair[1]], all[pair[2]]
		if not (a and b) then
			r:Log(("compare %s / %s: not both read yet"):format(pair[1], pair[2]))
		else
			local kinds, same, differ = Against(a, b)
			r:Log(("compare %s / %s: %d kinds in both, %d reads the same, %d differ%s"):format(pair[1], pair[2], kinds, same,
				#differ, #differ > 0 and (": " .. table.concat(differ, "; ", 1, math.min(#differ, 60))) or ""))
			if pair[1] == "forced" then
				if kinds == 0 then r:Skip("forced and dungeon have no kind of tooltip in common") else
					r:Verdict(#differ == 0, ("the Map switch reads as a real dungeon does (%d kinds, %d reads, %d differ)"):format(
						kinds, same + #differ, #differ))
				end
			end
		end
	end
end

-- The fixes of 2026-12-12 with the game's own hover, Map forced on: a mob or NPC known though its
-- name is secret, decided again moving straight on, hidden by a rule naming both, its name colored.
-- Two hovers, the rest hands off.
local function Fix(r)
	if Inside() then
		r:WaitFor("This one runs outside a dungeon. Step out when you can.", { check = function() return not Inside() end })
		r:Sleep(2)
	end
	r:Set("styleGeneral", true)
	r:Set("tooltipStyle", true)
	r:Set("tooltipNames", "class")
	r:Set("tooltipEdge", "colored")
	if ns.RefreshTooltipStyle then ns.RefreshTooltipStyle() end
	Place(r, "fixed")
	Force(r, MAP, "1")
	r:Sleep(0.3)
	local _, states = Restrictions()
	if not (states and states.Map) then return r:Fail("the Map switch didn't turn on") end
	local function NPC(read) return read.unit and not read.frame and read.kind ~= "player" and read.kind ~= "yourself"
		and read.kind ~= "your pet" end
	local function Want() return Yes(UnitCanAttack, "player", "mouseover") and "tipenemy" or "tipfriendly" end
	local function Right(read)
		local last = ns.lastTooltipWhy
		local secret = not Plain((select(2, GameTooltip:GetUnit())))
		local want = Want()
		r:Log(("%s: its unit secret %s, wants %s, asked by %s; %s"):format(read.kind, tostring(secret), want,
			tostring((select(2, State(ns.TooltipUnitToken, GameTooltip)))), Decision()))
		if not secret then return r:Skip("this hover's unit read plain: it proves nothing of a dungeon") end
		r:Verdict(last.kinds[want] == true, ("a secret %s: its tooltip is %s"):format(read.kind, want))
		return true
	end
	local first = NextRead(r, "Put the mouse on any NPC or mob (not a player) and hold it there.", NPC)
	if not first then return end
	if Right(first) then
		local red = State(function() return (GameTooltipTextLeft1:GetTextColor()) end)
		local red1, g, b = GameTooltipTextLeft1:GetTextColor()
		r:Log("its name's color reads " .. red .. (red == "plain" and (" %.2f %.2f %.2f"):format(red1, g, b) or ""))
		r:Shot("its name and border in its color", { behind = GameTooltip, before = 0.3 })
	end
	local was = first.mob
	local second = NextRead(r, "Now straight onto a different one, the shortest way, and hold.",
		function(read) return NPC(read) and (ns.lastTooltipWhy.at or 0) > first.at end)
	if second then
		Right(second)
		r:Log(("from a %s to a %s"):format(was and "mob" or "friendly one", second.mob and "mob" or "friendly one"))
		r:Verdict(second.fresh, "moving straight on: decided again for the new one")
	end
	-- (The rule naming both, the mouse still on it: the tick or the next fill hides it.)
	ns.db.frameRules[ROW] = "not tipenemy and not tipfriendly"
	ns.CompileRule(ns.db.frameRules[ROW])
	GameTooltip:Hide()
	local shownAt
	r:WaitFor("Last one: move the mouse off and onto an NPC or mob once more. Its tooltip should stay hidden.", { check = function()
		local over = Yes(UnitExists, "mouseover") and InWorld() and not Yes(UnitPlayerControlled, "mouseover")
		if not over then shownAt = nil return false end
		shownAt = shownAt or GetTime()
		return GetTime() - shownAt > 0.5 and (ns.lastTooltipWhy.at or 0) >= shownAt - 0.5
	end })
	r:Verdict(not Shown(), "a rule with \"not tipenemy and not tipfriendly\" hides it; " .. Decision())
	r:Verdict((ForceBack(MAP, Extra(r))), "the Map switch back as you had it")
end

-- (Said at login if a switch is on with no run of ours to put it back.)
local watch = CreateFrame("Frame")
watch:RegisterEvent("PLAYER_LOGIN")
watch:SetScript("OnEvent", function()
	if CinematicDB and CinematicDB.tooltipForcedTestUndo then return end
	for _, each in ipairs(FORCED) do
		local value = CVar(each[1])
		if type(value) == "string" and value ~= "0" then
			ns.Print(("%s is %s: the game acts as if restricted. /console %s 0 turns it off."):format(each[1], value, each[1]))
		end
	end
end)

local function Finish(run)
	if rec then run:Log(("events seen %d, tooltips read %d"):format(rec.count, rec.reads)) end
	rec = nil
end
local function PutBack(extra)
	local said = {}
	for _, each in ipairs(FORCED) do
		local name = each[1]
		if extra["force:" .. name] ~= nil then
			local back, was = ForceBack(name, extra)
			said[#said + 1] = ("%s %s"):format(name, back and "back to " .. tostring(was) or "NOT BACK: " .. tostring(CVar(name)))
			if not back then ns.Print(("couldn't put %s back. Type /console %s %s"):format(name, name, was)) end
		end
	end
	if extra.ruleKept then
		ns.db.frameRules = ns.db.frameRules or {}
		local was = extra.ruleWas
		ns.db.frameRules[ROW] = was ~= "<none>" and was or nil
		said[#said + 1] = "Tooltips row rule back to " .. tostring(was)
	end
	if extra.cineTurnedOn and ns.IsCineModeOn and ns.IsCineModeOn() and Cinematic_ToggleCineMode then
		pcall(Cinematic_ToggleCineMode)
		said[#said + 1] = "CineMode off again"
	end
	if ns.RefreshTooltipStyle then pcall(ns.RefreshTooltipStyle) end
	return #said > 0 and table.concat(said, "; ") or "nothing of its own"
end
local FILES = { "Effects.lua", "UI/TooltipParts.lua", "Style/TooltipStyle.lua" }
local SETTINGS = { "styleGeneral", "tooltipStyle", "tooltipNames", "tooltipEdge", "handleTooltips", "tooltipStillMode", "mouseover", "stayInCombat" }
local CVARS = {}
for i, each in ipairs(FORCED) do CVARS[i] = each[1] end

ns.TestKit.Define({
	name = "tooltipmap",
	key = "tooltipMapTest",
	title = "Tooltips in a dungeon",
	about = "what every tooltip says in a dungeon, and what Cinematic makes of it",
	needs = "Any dungeon, with a mob near",
	files = FILES, settings = SETTINGS, cvars = CVARS,
	gamepad = false,
	cineMode = true,
	setup = Begin, finish = Finish, putBack = PutBack,
	steps = {
		{ key = "dungeon", title = "tooltips in a dungeon", proven = "q930a: every kind met there read, in and out of a fight",
			run = Dungeon },
	},
})
ns.TestKit.Define({
	name = "tooltipforced",
	key = "tooltipForcedTest",
	title = "Dungeon rules outside",
	about = "whether the game's own switch can stand in for a dungeon",
	needs = "Outside, with any NPC near",
	files = FILES, settings = SETTINGS, cvars = CVARS,
	gamepad = false,
	cineMode = true,
	setup = Begin, finish = Finish, putBack = PutBack,
	steps = {
		{ key = "switches", title = "the game's dungeon switches", proven = "q7c8a: all six work live, Map reads as a dungeon",
			run = Open },
		{ key = "reload", title = "the switch through a reload, if it needs one", proven = "q7c8a: not needed, Map works live", run = ReloadStep },
		{ key = "after", title = "after that reload", proven = "q7c8a: not needed", run = AfterReload },
		{ key = "compare", title = "against a real dungeon", proven = "q7c8a: 69 reads the same, 0 differ", run = Compare },
		{ key = "fix", title = "the dungeon fixes, by your own hover",
			proven = "q5914: 5/5, two neutral mobs outside, Map forced", run = Fix },
	},
})
end

-- Dev/PetLearnProbeTest.lua offline: the recorder told a learned pet ability
-- from a swapped pet, by line and by spellbook, and never logs other lines.
--   python -I Tools/offline/run.py Tools/offline/petlearnprobe.lua
local fails, lines = 0, {}
local function Check(ok, what) if not ok then fails = fails + 1 end print((ok and "PASS " or "FAIL ") .. what) end

local now, timers, frame = 100, {}, nil
_G.GetTime = function() return now end
_G.C_Timer = { After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end }
local function Advance(seconds)
	now = now + seconds
	local due = timers
	timers = {}
	for _, timer in ipairs(due) do if timer.at <= now then timer.fn() else timers[#timers + 1] = timer end end
end
_G.CreateFrame = function()
	frame = {}
	function frame:RegisterEvent() end
	function frame:RegisterUnitEvent() end
	function frame:UnregisterAllEvents() self.stopped = true end
	function frame:SetScript(_, fn) self.fire = fn end
	return frame
end
local SECRET = setmetatable({}, { __tostring = function() return "secret" end })
_G.issecretvalue = function(value) return value == SECRET end
_G.ERR_LEARN_SPELL_S = "You have learned a new spell: %s."
_G.ERR_PET_LEARN_SPELL_S = "Your pet has learned a new spell: %s."
_G.Enum = { SpellBookSpellBank = { Pet = 1 } }
local IMP = { { spellID = 3110, name = "Firebolt", subName = "Rank 1" } }
local VOID = { { spellID = 3716, name = "Torment", subName = "Rank 1" } }
local guid, book, class = "Pet-imp", IMP, "WARLOCK"
_G.UnitGUID = function() return guid end
_G.UnitClass = function() return class, class end
_G.UnitName = function() return "Pip" end
_G.UnitCreatureFamily = function() return "Imp" end
_G.PetHasSpellbook = function() return true end
_G.C_PetInfo = { GetPetTrainingPoints = function() return 0, 0 end }
_G.C_SpellBook = { HasPetSpells = function() return book and #book or nil end,
	GetSpellBookItemInfo = function(slot) return book[slot] end }
_G.C_Spell = { GetSpellName = function() return "Firebolt" end, GetSpellSubtext = function() return "Rank 2" end }
_G.C_Item = { GetItemSpell = function() return "Firebolt", 20270 end }
_G.GetMerchantNumItems = function() return 1 end
_G.GetMerchantItemID = function() return 16302 end

local def
assert(loadfile("Dev/PetLearnProbeTest.lua"))("Cinematic", { TestKit = { Define = function(d) def = d end } })

-- One step with script(Fire) played as its wait; what it came to.
local function Play(index, script)
	local out = {}
	lines = {}
	local r = { Log = function(_, line) lines[#lines + 1] = line end, Probe = function(_, _, fn, ...) return pcall(fn, ...) end,
		Sleep = function(_, seconds) Advance(seconds) end,
		Skip = function() out.skip = true end, Pass = function(_, what) out.pass = what end,
		Verdict = function(_, ok) out.verdict = ok end,
		WaitFor = function(_, _, opts)
			script(function(...) frame.fire(frame, ...) Advance(0.2) end)
			local value = opts.check()
			out.woke = value and true or false
			return value or "button"
		end }
	def.steps[index].run(r)
	out.log = table.concat(lines, "\n")
	return out
end

local out = Play(1)
Check(out.verdict == true and out.log:find("3110 Firebolt (Rank 1)", 1, true) ~= nil, "book: the pet's spells listed")

out = Play(2, function(Fire)
	Fire("MERCHANT_SHOW")
	Fire("CHAT_MSG_SYSTEM", "Somebody has come online.")
	Fire("CHAT_MSG_SYSTEM", SECRET)
	Fire("CHAT_MSG_SYSTEM", "You have learned a new spell: Corruption.")
end)
Check(out.skip and not out.woke, "learn: a spell of your own isn't the pet's")
Check(out.log:find("teaches or casts Firebolt 20270", 1, true) ~= nil, "learn: the trainer's grimoires listed")
Check(not out.log:find("Somebody", 1, true), "learn: other lines left out")
Check(out.log:find("CHAT_MSG_SYSTEM SECRET", 1, true) ~= nil, "learn: a secret line survived")

out = Play(2, function(Fire) Fire("CHAT_MSG_SYSTEM", "You have learned a new spell: |cff71d5ff|Hspell:3110|h[Firebolt]|h|r.") end)
Check(out.pass == "told by: line", "learn: a linked name that's on the pet")
out = Play(2, function(Fire) Fire("CHAT_MSG_SYSTEM", "Your pet has learned a new spell: Blood Pact.") end)
Check(out.pass == "told by: line", "learn: the pet's own wording")

out = Play(2, function(Fire)
	Advance(6)
	book = { { spellID = 7799, name = "Firebolt", subName = "Rank 2" } }
	Fire("SPELLS_CHANGED")
end)
Check(out.pass == "told by: book" and out.log:find("book - 3110", 1, true) ~= nil, "learn: a new rank, no line, by the book")

out = Play(2, function(Fire)
	Advance(6)
	guid, book = "Pet-void", VOID
	Fire("UNIT_PET", "player")
end)
Check(out.skip, "learn: getting the right demon out isn't learning")

out = Play(3, function(Fire)
	Advance(6)
	guid, book = nil, nil
	Fire("UNIT_PET", "player")
	guid, book = "Pet-imp", {}
	Fire("UNIT_PET", "player")
	book = IMP
	Fire("SPELLS_CHANGED")
end)
Check(out.woke and out.verdict == true, "swap: a book filling late isn't learned")
Check(frame.stopped == true, "no longer listening after")

class = "HUNTER"
out = Play(3, function() end)
Check(out.skip and not out.woke, "swap, hunter: nothing dismissed, still waiting")
class = "MAGE"
Check(Play(1).skip and Play(2).skip and Play(3).skip, "another class: skipped")
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)

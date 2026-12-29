-- Dev/StrangerLevelTest.lua offline: its watch step told a stranger's level up
-- by the event from one by a look alone, and left out your group and a level
-- gained out of sight. Its step 1 (pretend players) runs too.
--   python -I Tools/offline/run.py Tools/offline/strangerlevel.lua
local K = dofile("Tools/offline/checkkit.lua")

local now, frame, world, target = 100, nil, {}, nil
_G.GetTime = function() return now end
_G.issecretvalue = function() return false end
_G.CreateFrame = function()
	frame = {}
	function frame:RegisterEvent() end
	function frame:UnregisterAllEvents() self.fire = nil end
	function frame:SetScript(_, fn) self.fire = fn end
	return frame
end
local function Of(unit) if unit == "target" then unit = target end return unit and world[unit] end
_G.UnitGUID = function(unit) if unit == "player" then return "Player-1-000001" end return Of(unit) and Of(unit).guid end
_G.UnitLevel = function(unit) return Of(unit) and Of(unit).level or 0 end
_G.UnitName = function(unit) return Of(unit) and "Pip" end
_G.UnitClass = function() return "Mage", "MAGE" end
_G.UnitIsVisible = function() return true end
_G.UnitInParty = function(unit) return Of(unit) and Of(unit).group or false end
_G.UnitInRaid = function() return nil end
_G.UnitIsUnit = function(a, b) return Of(a) ~= nil and Of(a) == Of(b) end

local def
local ns = { TestKit = { Define = function(d) def = d end }, Flag = function(v) return v and true or false end,
	TestSteps = { Need = function() return true end } }
assert(loadfile("Dev/StrangerLevelTest.lua"))("Cinematic", ns)

local function Play(index, script)
	local out, lines = { bad = 0, good = 0 }, {}
	local r = { Log = function(_, line) lines[#lines + 1] = line end, Sub = function(_, line) out.sub = line end,
		PlateSetup = function() out.plates = true end, PlateSetupEnd = function() out.plates = false end,
		Skip = function(_, why) out.skip = why end,
		Fields = function(_, label, readers) for _, fn in pairs(readers) do fn() end lines[#lines + 1] = label end,
		Verdict = function(_, ok) if ok then out.good = out.good + 1 else out.bad = out.bad + 1 end end,
		WaitFor = function(_, _, opts)
			local function Pass(seconds) -- (the kit's check, 5 times a second)
				for _ = 1, seconds * 5 do now = now + 0.2 out.woke = out.woke or opts.check() end
			end
			Pass(2)
			script(function(...) frame.fire(frame, ...) end, Pass)
			if out.woke then return out.woke end
			return "button", "Can't do it"
		end }
	def.steps[index].run(r)
	out.log = table.concat(lines, "\n")
	return out
end
local function Has(out, text) return out.log:find(text, 1, true) ~= nil end
local function Fresh() world = { nameplate7 = { guid = "Player-1-ABCDEF", level = 1 } } target = nil end

local out = Play(1)
K.Check("step 1: the recorder's own checks", out.bad == 0 and out.good == 7, out.good .. " good, " .. out.bad .. " bad")

Fresh()
out = Play(2, function(Fire, Pass)
	world.nameplate7.level = 2
	Fire("UNIT_LEVEL", "nameplate7")
	Fire("UNIT_MAXHEALTH", "nameplate7")
	Pass(4)
end)
K.Check("event: Q1 yes, on the plate", Has(out, "ANSWER Q1: YES, UNIT_LEVEL came for them (nameplate7)"), out.log)
K.Check("event: the other signs and the card's reads logged", Has(out, "UNIT_MAXHEALTH nameplate7")
	and Has(out, "nameplate7 for the card"), out.log)
K.Check("event: one verdict, the plates put back", out.good == 1 and out.bad == 0 and out.plates == false)
K.Check("the box names who's in sight", out.sub and out.sub:find("Pip, level", 1, true) ~= nil, out.sub)

Fresh()
out = Play(2, function(_, Pass) world.nameplate7.level = 2 Pass(4) end)
K.Check("no event: Q1 no", Has(out, "ANSWER Q1: NO") and out.good == 1, out.log)

Fresh()
target = "nameplate7"
out = Play(2, function(Fire, Pass)
	world.nameplate7.level = 2
	Fire("UNIT_LEVEL", "target")
	Fire("UNIT_LEVEL", "nameplate7")
	Pass(4)
end)
K.Check("targeted: both tokens named", Has(out, "(target, nameplate7)"), out.log)

Fresh()
world.nameplate7.group = true
out = Play(2, function(Fire, Pass) world.nameplate7.level = 2 Fire("UNIT_LEVEL", "nameplate7") Pass(4) end)
K.Check("your group's: no answer from it", out.skip ~= nil and not Has(out, "ANSWER") and out.plates == false, out.log)

Fresh()
out = Play(2, function(_, Pass)
	local who = world.nameplate7
	world = {}
	Pass(3)
	who.level = 2
	world = { nameplate7 = who }
	Pass(4)
end)
K.Check("gained out of sight: marked, no answer from it", out.skip ~= nil and Has(out, "gained out of sight"), out.log)
K.Done()

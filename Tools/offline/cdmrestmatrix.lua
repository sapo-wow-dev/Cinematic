-- The Cooldown Manager's drain ring, Missing and stack counts at rest (the
-- rest sleep, 2026-12-03; UI/CooldownRing.lua, UI/CooldownMissing.lua,
-- UI/CooldownStacks.lua), offline (Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/cdmrestmatrix.lua [forever|retail] < /dev/null
-- Each run in its own process: "old" (ns.perfOld.cdmHooks and stacksSleep:
-- the timers, as before) and "new" (the bars' hooks, events, timers at
-- known times). On a stand-in tracked buffs bar (its pool, RefreshLayout,
-- OnAcquireItemFrame, each icon's SetAuraInstanceInfo / ClearAuraInstanceInfo
-- as Blizzard_CooldownViewer has them): a shield with a ring, a buff set
-- Missing, Arcane Blast's stacks. After each wake path (an aura put on or
-- taken off by the game with and without our UNIT_AURA, absorbs changed,
-- the bar laid out again with another spell, a cast, the seconds left
-- going down, the count's end), what shows must read the same in both
-- (FAIL: the new asleep where the old acted). Then 20 s standing still:
-- the new runs nothing, the old its loops. PASS or FAIL.
local client = arg and arg[1] or "forever"
local which = arg and arg[2]
local clock = dofile("Tools/offline/restclock.lua")

if which ~= "old" and which ~= "new" then
	local oldRuns, newRuns = clock.Compare("Tools/offline/cdmrestmatrix.lua", client)
	clock.RestCheck("rest ring", oldRuns, newRuns, 0, 300)
	clock.RestCheck("rest missing", oldRuns, newRuns, 0, 40)
	clock.RestCheck("rest stacks", oldRuns, newRuns, 0, 300)
	clock.RestCheck("counting stacks (5 s)", oldRuns, newRuns, 8, 20)
	clock.Done()
	return
end

local absorbs = 44
local auras = {} -- aura instance -> its data (the stack count's reads)
local SHIELD, SKIN, BLAST = 17, 687, 400574
-- luacheck: push ignore 111 112 113 121 122
local ns, wow = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function(stand)
	clock.Install()
	local function Fallback() return stand.Stub end
	UnitGetTotalAbsorbs = function() return absorbs end
	C_Spell = setmetatable({
		GetSpellDescription = function(id) if id == SHIELD then return "Shields the target, absorbing 44 damage." end end,
		GetSpellName = function(id) return ({ [SHIELD] = "Power Word: Shield", [SKIN] = "Demon Skin",
			[BLAST] = "Arcane Blast" })[id] end,
	}, { __index = Fallback })
	C_UnitAuras = setmetatable({
		GetAuraDataByAuraInstanceID = function(_, id) return auras[id] end,
		GetAuraDataByIndex = function() return nil end,
	}, { __index = Fallback })
	InCombatLockdown = function() return false end
	UnitAffectingCombat = function() return false end
end)
-- luacheck: pop
if which == "old" then ns.perfOld = { cdmHooks = true, stacksSleep = true } end
clock.Watch(wow, { "UI/CooldownRing.lua", "UI/CooldownMissing.lua", "UI/CooldownStacks.lua" })

-- The stand-in bar: its icons, the pool, the calls the game makes.
local items = {}
local pool = {}
function pool.GetNextActive(_, previous)
	if previous == nil then return items[1] end
	for i, item in ipairs(items) do
		if item == previous then return items[i + 1] end
	end
end
function pool.EnumerateActive()
	local i = 0
	return function()
		i = i + 1
		return items[i]
	end
end
local viewer = { itemFramePool = pool, acquired = 0 }
function viewer.RefreshLayout(self)
	for _, item in ipairs(items) do self:OnAcquireItemFrame(item) end
end
function viewer.RefreshData() end
function viewer.SetHideWhenInactive() end
function viewer.OnAcquireItemFrame(self) self.acquired = self.acquired + 1 end
_G.BuffIconCooldownViewer = viewer
_G.CooldownViewerSettings = wow.CreateFrame("Frame")
_G.CooldownViewerSettings:Hide()
local function Item(spell, on)
	local item = wow.CreateFrame("Frame")
	item.spell, item.cooldownID, item.hideWhenInactive = spell, spell, true
	item.Icon = item:CreateTexture()
	-- (As CooldownViewerItemDataMixin: the aura's instance kept, its data.)
	function item.SetAuraInstanceInfo(self, info)
		if self.auraInstanceID ~= info.auraInstanceID then
			self.auraInstanceID, self.auraDataCached = info.auraInstanceID, info
		end
	end
	function item.ClearAuraInstanceInfo(self)
		self.auraInstanceID, self.auraDataCached = nil, nil
	end
	-- (The game's UpdateShownState with Hide When Inactive on.)
	function item.GameShown(self)
		self:SetShown(self.cooldownID ~= nil and (not self.hideWhenInactive or self.auraInstanceID ~= nil))
	end
	if on then item:SetAuraInstanceInfo({ auraInstanceID = on }) end
	item:GameShown()
	items[#items + 1] = item
	return item
end
local shield, skin, blast = Item(SHIELD, 7), Item(SKIN, nil), Item(BLAST, nil)
ns.EachCooldownIcon = function(visit)
	for _, item in ipairs(items) do visit(item, item.spell, "BuffIconCooldownViewer") end
end
ns.IconCooldownInfo = function(item) return { spellID = item.spell, linkedSpellIDs = { item.spell } } end
ns.CooldownIconSpellOf = function(item) return item.spell end
ns.Reachable = function() return true end

local db = ns.db
for _, start in ipairs({ "handleCooldowns", ns.CDM_TABS.buffs, "cdmStyle" }) do
	local switch = start
	while switch do
		db[switch] = true
		switch = ns.PageSwitchOf(switch)
	end
end
db.cooldownStacks = true
ns.SetCooldownRow(SHIELD, "ring", "on")
db.cooldownBuffMode[SKIN] = "missing"
ns.BumpSettings()
wow.Fire("PLAYER_ENTERING_WORLD")
clock.Advance(2)

-- What shows.
local function RingShows()
	local ring = ns.CooldownRingOf(shield)
	if not (ring and ring.holder:IsShown()) then return "no ring" end
	return "ring " .. tostring(ring.text:GetText())
end
local function MissingShows()
	return ("%s%s"):format(skin._shown and "shown" or "hidden", ns.CooldownMissingShownHere(skin) and " (ours)" or "")
end
local function StacksShow()
	local out = {}
	for _, child in ipairs(blast._children) do
		for _, region in ipairs(child._regions) do
			if region._kind == "FontString" and region._shown and region._text and region._text ~= "" then
				out[#out + 1] = tostring(region._text)
			end
		end
	end
	return #out > 0 and table.concat(out, "/") or "none"
end
local function All(name)
	clock.Obs(name .. ": ring", RingShows())
	clock.Obs(name .. ": missing", MissingShows())
	clock.Obs(name .. ": stacks", StacksShow())
end
clock.Check("the bar's icons hooked (new) or not needed (old)", which == "old" or ns.CooldownViewerItemHooked(shield))
All("start")

-- The shield taken off by the game, our UNIT_AURA first (its look saw it still on).
wow.Fire("UNIT_AURA", "player")
shield:ClearAuraInstanceInfo()
shield:GameShown()
clock.Advance(1.2)
All("shield off, event first")
-- Put on again, the event first.
wow.Fire("UNIT_AURA", "player")
shield:SetAuraInstanceInfo({ auraInstanceID = 8 })
shield:GameShown()
clock.Advance(1.2)
All("shield on, event first")
-- Taken off with no UNIT_AURA of ours at all (the game's own look).
shield:ClearAuraInstanceInfo()
shield:GameShown()
clock.Advance(1.2)
All("shield off, no event")
shield:SetAuraInstanceInfo({ auraInstanceID = 9 })
shield:GameShown()
clock.Advance(1.2)
All("shield on, no event")
-- Absorbs taken.
absorbs = 20
wow.Fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")
clock.Advance(1.2)
All("absorbs 20")
-- The bar laid out again with another spell in the shield's place (no ring row), then back.
shield.spell = 999
viewer:RefreshLayout()
clock.Advance(1.2)
All("another spell laid out")
shield.spell = SHIELD
viewer:RefreshLayout()
clock.Advance(1.2)
All("the shield laid out again")
-- The Missing buff put on by the game, no event of ours; then taken off.
skin:SetAuraInstanceInfo({ auraInstanceID = 10 })
skin:GameShown()
clock.Advance(1.2)
All("skin on, no event")
skin:ClearAuraInstanceInfo()
skin:GameShown()
clock.Advance(1.2)
All("skin off, no event")
-- And with the event.
wow.Fire("UNIT_AURA", "player")
skin:SetAuraInstanceInfo({ auraInstanceID = 12 })
skin:GameShown()
clock.Advance(1.2)
All("skin on, event first")
skin:ClearAuraInstanceInfo()
skin:GameShown()
wow.Fire("UNIT_AURA", "player")
clock.Advance(1.2)
All("skin off, event after")

-- Standing still.
clock.Reset()
clock.Advance(20)
clock.Runs("rest ring", "UI/CooldownRing.lua")
clock.Runs("rest missing", "UI/CooldownMissing.lua")
clock.Runs("rest stacks", "UI/CooldownStacks.lua")

-- Arcane Blast: cast, its debuff on you (the icon's aura, its count read out of fights).
local castAt = clock.now
wow.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", BLAST)
auras[20] = { applications = 1, expirationTime = castAt + 18 }
blast:SetAuraInstanceInfo({ auraInstanceID = 20 })
blast:GameShown()
clock.Reset()
clock.Advance(1)
All("stacks 1 s after a cast")
clock.Advance(1)
wow.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", BLAST)
auras[20].applications = 2
clock.Advance(1)
All("stacks 1 s after a second cast")
clock.Advance(2)
clock.Runs("counting stacks (5 s)", "UI/CooldownStacks.lua")
All("stacks 5 s in")
clock.Advance(5)
All("stacks 10 s in")
-- Its end: the game takes the debuff off as it runs out.
clock.now = castAt + 18
blast:ClearAuraInstanceInfo()
blast:GameShown()
clock.Advance(0.6)
All("stacks ended")
clock.Done()

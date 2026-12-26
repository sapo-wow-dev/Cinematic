-- Other addons' quest marks on nameplates (Plates/PlateQuestMarks.lua): Better
-- Blizz Plates' (Support/BetterBlizzPlates.lua, through its own setup) and
-- EnhanceQoL's (found by its picture). Offline, Lua 5.1 via run.py:
--   python -I Tools/offline/run.py Tools/offline/platequestmarks.lua <forever|retail>
-- The player's report (2026-12-26): with only an NPC's name kept up, BBP's "?"
-- stayed at full, beside a bar that's gone. PASS or FAIL lines, exit 1 on a FAIL.
-- luacheck: push ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
-- (The stand-in's hooks never run: here they do, on the marks alone.)
local hookable = {}
local ns, wow = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function()
	local plain = hooksecurefunc
	hooksecurefunc = function(object, method, fn)
		if not hookable[object] then return plain(object, method, fn) end
		local was = object[method]
		object[method] = function(...)
			was(...)
			fn(...)
		end
	end
end)
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
local Marks = ns.plateQuestMarks

ns.Reachable = function(frame) return frame ~= nil and not frame.forbidden end
ns.IsQuestMob = function() return false end

-- (GetNumRegions isn't in the stand-in.)
local function Counted(frame)
	frame.GetNumRegions = function(self) return select("#", self:GetRegions()) end
	return frame
end
local function UnitFrame(plate)
	local uf = Counted(CreateFrame("Frame", nil, plate))
	uf.healthBar = CreateFrame("Frame", nil, uf)
	uf.healthBar:SetSize(100, 10)
	uf.HealthBarsContainer = uf.healthBar
	uf.name = uf:CreateFontString()
	return uf
end
local function Plate()
	local plate = CreateFrame("Frame")
	plate.UnitFrame = UnitFrame(plate)
	return plate
end
-- A mark that keeps what it's told (the stand-in's textures don't).
local function Mark(parent)
	local mark = parent:CreateTexture()
	hookable[mark] = true
	mark.alpha, mark.points = 1, {}
	mark.SetAlpha = function(self, a) self.alpha = a end
	mark.GetAlpha = function(self) return self.alpha end
	mark.ClearAllPoints = function(self) self.points = {} end
	mark.SetPoint = function(self, ...) self.points[#self.points + 1] = { ... } end
	mark.GetPoint = function(self, i) return unpack(self.points[i or 1] or {}) end
	mark.SetShown = function(self, on) self._shown = on and true or false end
	mark.Show = function(self) self._shown = true end
	return mark
end
-- As BBP does it: its mark on its overlay on the unit frame, anchored beside
-- the bar each time, then shown or not.
local function BBPDraws(uf, on)
	if not uf.questIndicator then
		uf.bbpPlateOverlay = CreateFrame("Frame", nil, uf)
		uf.questIndicator = Mark(uf.bbpPlateOverlay)
	end
	local mark = uf.questIndicator
	mark:ClearAllPoints()
	mark:SetPoint("CENTER", uf.healthBar, "LEFT", -8, 0)
	mark:SetShown(on)
	return mark
end
-- (BBP's own function: its spot, by its settings.)
BBP = { PositionQuestIndicator = function(uf)
	uf.questIndicator:ClearAllPoints()
	uf.questIndicator:SetPoint("CENTER", uf.healthBar, uf.wantsRight and "RIGHT" or "LEFT", 0, 0)
end }
-- What a mark was last anchored to.
local function On(mark)
	local _, rel = mark:GetPoint(1)
	return rel
end
local function Alpha(mark) return mark:GetAlpha() end
local function Near(a, b) return type(a) == "number" and math.abs(a - b) < 0.01 end

Check(Marks.up == false, "with none of these addons in: off")
wow.Fire("ADDON_LOADED", "BetterBlizzPlates")
Check(Marks.up == true, "Better Blizz Plates loaded: on")

-- Only the name kept, then the bar back, then its own updates.
local plate = Plate()
local mark = BBPDraws(plate.UnitFrame, true)
Check(Marks.Find(plate) and Marks.Of("bbpMoveIcons", plate) == mark, "BBP's mark found")
Check(not Marks.Find(plate), "and not a new one the next look")
ns.SetPlateBody(plate, 0, 1)
ns.RefreshPlateQuestMark(plate)
local spot = On(mark)
Check(spot ~= nil and spot ~= plate.UnitFrame.healthBar, "name alone: off BBP's spot beside the bar, on ours")
local share = Alpha(mark)
Check(Near(share, 1), "name alone: at the name's strength (" .. tostring(share) .. ")")
Check(mark:GetParent() == plate.UnitFrame.bbpPlateOverlay, "still on BBP's own frame (it fades with the plate)")
ns.SetPlateBody(plate, 0, 0.4)
Check(Near(Alpha(mark), 0.4), "the name fading: with it (" .. tostring(Alpha(mark)) .. ")")
ns.SetPlateBody(plate, 0, 0)
ns.RefreshPlateQuestMark(plate)
Check(Near(Alpha(mark), 0), "neither name nor bar kept: gone with them (" .. tostring(Alpha(mark)) .. ")")
ns.SetPlateBody(plate, 1, 0)
ns.RefreshPlateQuestMark(plate)
Check(Near(Alpha(mark), 1), "the bar shown: at full (" .. tostring(Alpha(mark)) .. ")")
Check(On(mark) == plate.UnitFrame.healthBar, "the bar shown: on BBP's own spot, by its settings")
-- (The game's own name-only plate, its bar hidden by the game: BBP puts its mark over the name itself.)
mark:ClearAllPoints()
mark:SetPoint("BOTTOM", plate.UnitFrame.name, "TOP", 0, 0)
ns.RefreshPlateQuestMark(plate)
Check(On(mark) == plate.UnitFrame.name, "a bar the game hides: left over the name, where BBP puts it")
for _, body in ipairs({ 0.4, 0.5, 0.6 }) do
	ns.SetPlateBody(plate, body, 1)
	Check(Near(Alpha(mark), math.abs(2 * body - 1)), ("the bar coming in, %.1f: at %.2f, nothing at the change of spot"):format(body, Alpha(mark)))
end
ns.SetPlateBody(plate, 0, 1)
BBPDraws(plate.UnitFrame, true)
Check(On(mark) == spot, "BBP anchors it again (a quest update): back on our spot at once")

-- No quest for this one: BBP hides it, then shows it as a quest is ready.
BBPDraws(plate.UnitFrame, false)
Check(Marks.Showing(plate) == false, "hidden by BBP: nothing to place")
ns.SetPlateBody(plate, 0, 0)
BBPDraws(plate.UnitFrame, true)
Check(Near(Alpha(mark), 0), "shown again by BBP: at the plate's strength at once, not at the next look")
ns.SetPlateBody(plate, 1, 0)

-- Ours up on the same unit: theirs see-through.
ns.IsQuestMob = function() return true end
local level = ns.QuestMarkLevel
ns.QuestMarkLevel = function() return 1 end
plate.namePlateUnitToken = "nameplate1"
ns.RefreshPlateQuestMark(plate)
Check(Near(Alpha(mark), 0), "our own mark up: theirs see-through under it (" .. tostring(Alpha(mark)) .. ")")
ns.IsQuestMob, ns.QuestMarkLevel = function() return false end, level
ns.RefreshPlateQuestMark(plate)
Check(Near(Alpha(mark), 1), "ours gone: theirs back")

-- The switch off: as BBP had it. On again: moved again.
ns.db.bbpMoveIcons = false
ns.RefreshPlateQuestMark(plate)
Check(On(mark) == plate.UnitFrame.healthBar and Near(Alpha(mark), 1), "the switch off: back on BBP's own spot, at full")
Check(not Marks.Find(plate), "the switch off: not looked for")
ns.db.bbpMoveIcons = true
Check(Marks.Find(plate), "the switch on: found again")
ns.RefreshPlateQuestMark(plate)
ns.SetPlateBody(plate, 0, 1)
Check(On(mark) ~= plate.UnitFrame.healthBar, "and moved again")

-- The plate goes; its unit frame comes back on another one (WoW Forever's
-- pool): the mark follows its unit frame, nothing left on the old plate.
local uf = plate.UnitFrame
plate.UnitFrame = nil
Marks.Gone(plate)
Check(not Marks.Held(plate) and On(mark) == uf.healthBar and Near(Alpha(mark), 1), "plate gone: let go of, as BBP had it")
local other = CreateFrame("Frame")
other.UnitFrame = uf
Check(Marks.Find(other) and Marks.Of("bbpMoveIcons", other) == mark, "its unit frame on another plate: held there")
-- (And moved with no removal heard.)
plate.UnitFrame = uf
other.UnitFrame = UnitFrame(other)
Check(Marks.Find(plate) and not Marks.Held(other), "moved on with no removal: let go of on the plate it left")
local locked = Plate()
BBPDraws(locked.UnitFrame, true)
locked.UnitFrame.forbidden = true
Check(Marks.Find(locked) == false, "a plate the game locks: left alone")

-- Drawn once before it's found, on a side the player picked: back there.
do
	local early = Plate()
	early.UnitFrame.wantsRight = true
	local one = BBPDraws(early.UnitFrame, true)
	BBP.PositionQuestIndicator(early.UnitFrame)
	Marks.Find(early)
	ns.SetPlateBody(early, 0, 1)
	Check(On(one) ~= early.UnitFrame.healthBar, "found after BBP drew it: moved by the name")
	ns.SetPlateBody(early, 1, 0)
	local _, rel, side = one:GetPoint(1)
	Check(rel == early.UnitFrame.healthBar and side == "RIGHT", "and back on the side the player picked in BBP")
end

-- A title shown alone (a service NPC, Titles only): its name is there,
-- see-through. The mark goes by the title (in-game run qf554: it went by the
-- name nobody saw, up and left of the title).
do
	local titled = Plate()
	local one = BBPDraws(titled.UnitFrame, true)
	Marks.Find(titled)
	local line, lineOf = { drawn = true }, ns.PlateLine2Text
	ns.PlateLine2Text = function(plate) return plate == titled and line or nil end
	ns.SetPlateBody(titled, 0, 1, 0, 0)
	ns.RefreshPlateQuestMark(titled)
	Check(On(one) and On(one).anchor == line, "a title alone: the mark is by the title")
	ns.SetPlateBody(titled, 0, 1, 0, 1)
	ns.RefreshPlateQuestMark(titled)
	Check(On(one).anchor ~= line, "name and title: by the name")
	line.iconFront = true
	ns.RefreshPlateQuestMark(titled)
	Check(On(one).anchor == line, "a service icon in front of the name: left of the icon")
	ns.PlateLine2Text = lineOf
end

-- EnhanceQoL's: a texture on the unit frame, floating on a frame of ours.
Marks.Start({ setting = "none", find = function() end }) -- (an addon with no mark there)
local wasLoaded = ns.AddOnLoaded
ns.AddOnLoaded = function(name) return name == "EnhanceQoL" or wasLoaded(name) end
Marks.AskEnhanceQoL()
local ePlate = Plate()
local euf = ePlate.UnitFrame
Check(not Marks.Find(ePlate), "EnhanceQoL: none made yet")
local plain = Mark(euf)
plain.GetAtlas = function() return "QuestNormal" end
Check(not Marks.Find(ePlate), "EnhanceQoL: the quest picture without its progress text isn't its mark")
local eqol = Mark(euf)
eqol.GetAtlas = function() return "QuestNormal" end
eqol.progress = euf:CreateFontString()
eqol:SetPoint("LEFT", euf.healthBar, "RIGHT", 2, 0)
Check(Marks.Find(ePlate) and Marks.Of("eqolMoveIcons", ePlate) == eqol, "EnhanceQoL: its mark found")
ns.RefreshPlateQuestMark(ePlate)
Check(eqol:GetParent() ~= euf and eqol:GetParent():GetParent() == ePlate and Near(Alpha(eqol), 1),
	"EnhanceQoL: on our frame on the plate, at full")
ePlate.UnitFrame = nil
Marks.Gone(ePlate)
Check(eqol:GetParent() == euf, "EnhanceQoL: plate gone, its mark back on its own unit frame (it stayed on the old plate before)")

-- No memory made per look at a plate with no mark.
local bare = Plate()
Marks.Find(bare)
collectgarbage("collect")
collectgarbage("stop")
local before = collectgarbage("count")
for _ = 1, 1000 do Marks.Find(bare) end
local kb = collectgarbage("count") - before
collectgarbage("restart")
Check(kb < 2, ("1000 looks at a plate with no mark made %.2f KB"):format(kb))

print(failed == 0 and "ALL PASSED" or (failed .. " FAILED"))
os.exit(failed == 0 and 0 or 1)
-- luacheck: pop

-- Cinematic: the frame guesser (/cine debug guess). Looks over the shown
-- frames for other addons' ones that nothing fades, says which addon made
-- each (the game tells, for named frames: an addon's CreateFrame taints the
-- global) and guesses which Standard Frames row it would follow: the game
-- frame it sits on top of, while that one is hidden (whole-UI addons swap
-- the game's frames for their own in the same spot), or else words in its
-- name. All of it goes in the saved log, for writing support (Support/).
--
-- Unnamed frames have no global to ask about: whose each is comes from where
-- it was made (below) or from the fields written on it.
local ADDON_NAME, ns = ...
local _, hooksecurefunc, C_Timer = ns.TimedFile("FrameGuess.lua")

-- Who made each frame put straight on UIParent: the first addon on the call
-- stack that isn't the game's (Blizzard_), or "game". Frames made before this
-- file loads are missed (it's early in the .toc, so Cinematic's own are all
-- caught), and so are ones made on nothing and moved onto UIParent later.
-- One comparison per frame made; only those are looked at. (For named ones
-- the game also says who wrote the global, but that can name another addon:
-- whichever's code the call ran under, a library's first loader.)
local madeBy = setmetatable({}, { __mode = "k" })
local GAME = "game"

local function StackAddon(stack)
	for line in stack:gmatch("[^\n]+") do
		if not line:find("FrameGuess.lua", 1, true) then
			local addon = line:match("AddOns[/\\]([^/\\]+)[/\\]")
			if addon and not addon:find("^Blizzard_") then
				return addon
			end
		end
	end
	return GAME
end

-- The unnamed ones already there: the game's, or an addon's loaded before
-- this one (folder names before Cinematic's, and their libraries).
local before = setmetatable({}, { __mode = "k" })
for _, frame in ipairs({ UIParent:GetChildren() }) do
	if ns.Reachable(frame) and not frame:GetName() then
		before[frame] = true
	end
end

-- (The hook isn't handed the new frame: its global, or UIParent's newest child.)
hooksecurefunc("CreateFrame", function(_, name, parent)
	if parent ~= nil and parent == UIParent then
		local frame
		if type(name) == "string" then
			frame = _G[name]
		else
			local count = UIParent:GetNumChildren()
			frame = count > 0 and select(count, UIParent:GetChildren())
		end
		if type(frame) == "table" then
			madeBy[frame] = StackAddon(ns.Stack(3, 8, 0))
		end
	end
end)

-- Words in a frame's name, by the row they point to: the first that's in
-- the name wins, so longer words go before the ones inside them.
local NAME_WORDS = {
	{ "targettarget", "tot" }, { "targetoftarget", "tot" }, { "focustarget", "focustot" },
	{ "player", "player" }, { "target", "target" }, { "focus", "focus" },
	{ "petbar", "pet" }, { "pet", "petframe" }, { "party", "party" }, { "raid", "raidplayers" },
	{ "castbar", "castbar" }, { "debuff", "buffs" }, { "buff", "buffs" }, { "aura", "buffs" },
	{ "minimap", "minimap" }, { "chat", "chat" },
	{ "objective", "quests" }, { "quest", "quests" }, { "tracker", "quests" },
	{ "experience", "xp" }, { "xpbar", "xp" }, { "reputation", "rep" },
	{ "micro", "micro" }, { "bag", "bags" }, { "stance", "stance" }, { "totem", "totems" },
	{ "swing", "swing" }, { "cooldown", "cooldowns" }, { "meter", "meters" },
	{ "actionbar", "mainbar (or another bar)" }, { "bar", "a bar row?" },
}

-- Shown frames this big are holders: what's just inside them is looked at.
local HOLDER_SHARE = 0.5
-- On top of a hidden game frame: overlapping this much of the smaller one.
local SPOT_SHARE = 0.5
local MAX_UNNAMED = 15 -- unnamed frames listed (the rest counted)

local function IsForbidden(frame)
	return not ns.Reachable(frame)
end

local function Plain(value)
	return type(value) == "number" and not (issecretvalue and issecretvalue(value))
end

local NamedOwner, UnnamedOwner -- (below)

-- Whose a frame is and how that's known (the dev copy's /cine debug
-- uncovered, Dev/Uncovered.lua): "game", an addon's folder ("Cinematic" for
-- ours), or nil when nothing tells.
function ns.FrameOwner(frame)
	local name, hidden = ns.Name(frame)
	if hidden then return nil end -- (a secret name: nothing tells)
	if name then
		return NamedOwner(frame, name)
	end
	return UnnamedOwner(frame)
end
ns.FRAME_OWNER_GAME = GAME

-- Whether the game made the global, and if not, the addon that did.
local function GlobalSource(name)
	if type(issecurevariable) ~= "function" then
		return false
	end
	local ok, secure, source = pcall(issecurevariable, name)
	if not ok then
		return false
	end
	return secure == true, type(source) == "string" and source or nil
end

-- The loaded addons' folder names (not the game's), longest first. Looked
-- up again after a few seconds (addons load on demand).
local LIST_AGE = 5
local folders, foldersAt = {}, nil
local function LoadedFolders()
	if not foldersAt or GetTime() - foldersAt > LIST_AGE then
		foldersAt = GetTime()
		wipe(folders)
		local count = C_AddOns and C_AddOns.GetNumAddOns and C_AddOns.GetNumAddOns() or GetNumAddOns and GetNumAddOns() or 0
		local info = C_AddOns and C_AddOns.GetAddOnInfo or GetAddOnInfo
		for i = 1, type(count) == "number" and count or 0 do
			local folder = info and info(i)
			if type(folder) == "string" and ns.AddOnLoaded(folder) and not folder:find("^Blizzard_") then
				folders[#folders + 1] = folder
			end
		end
		table.sort(folders, function(a, b) return #a > #b end)
	end
	return folders
end

-- The addon a frame's named after ("SilverDragonPopupButton"), or nil.
local function NamedAfter(name)
	for _, folder in ipairs(LoadedFolders()) do
		-- (Not a longer word: "Details" names DetailsBaseFrame1, not "Detailsome".
		-- Not a short name either: too likely by chance.)
		if #folder >= 4 and name:sub(1, #folder) == folder and not name:sub(#folder + 1, #folder + 1):find("%l") then
			return folder
		end
	end
	return nil
end

-- Whose a named frame is: who made it, else the addon it's named after,
-- else who wrote its global. GAME for the game's; nil if none tells. (Made
-- by the game only counts if its global says so too: a long file path can
-- be cut short on the call stack, leaving no addon to read there.)
function NamedOwner(frame, name)
	local maker = madeBy[frame]
	if maker and maker ~= GAME then
		return maker, "made by it"
	end
	local game, source = GlobalSource(name)
	if game then
		return GAME, "the game's global"
	end
	local after = NamedAfter(name)
	if after then
		return after, "named after it"
	end
	return source, "wrote its global"
end

-- left, bottom, width, height in UIParent's units, or nil.
local function Rect(frame)
	local ok, left, bottom, width, height = pcall(frame.GetRect, frame)
	if not (ok and Plain(left) and Plain(bottom) and Plain(width) and Plain(height)) then
		return nil
	end
	local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
	if not Plain(scale) then
		return nil
	end
	return left * scale, bottom * scale, width * scale, height * scale
end

-- A holder: an addon's frame covering most of the screen that its other
-- frames sit in (ElvUI's ElvUIParent). Never offered on its own: fading it
-- would fade all that addon's frames as one, and what's inside is looked at.
local function IsBigHolder(frame)
	local _, _, width, height = Rect(frame)
	return width ~= nil and width * height > UIParent:GetWidth() * UIParent:GetHeight() * HOLDER_SHARE
end

-- How much of the smaller of two rects the other covers (0 to 1).
local function Overlap(a, b)
	local across = math.min(a[1] + a[3], b[1] + b[3]) - math.max(a[1], b[1])
	local up = math.min(a[2] + a[4], b[2] + b[4]) - math.max(a[2], b[2])
	local smaller = math.min(a[3] * a[4], b[3] * b[4])
	if across <= 0 or up <= 0 or smaller <= 0 then
		return 0
	end
	return across * up / smaller
end

-- The game's frames on the Standard Frames rows that aren't showing (and
-- aren't faded by us): the spots an addon's frame may have taken.
local function HiddenGameFrames()
	local list = {}
	for _, row in ipairs(ns.COMBAT_SHOW) do
		for _, name in ipairs(row.frames or {}) do
			local frame = _G[name]
			if type(frame) == "table" and frame.GetRect and not IsForbidden(frame) and GlobalSource(name)
				and not ns.IsFaded(frame) then
				local alpha = frame:GetEffectiveAlpha()
				local hidden = not ns.Flag(frame:IsVisible()) or (Plain(alpha) and alpha < 0.05)
				local left, bottom, width, height = Rect(frame)
				if hidden and left and width > 0 and height > 0 then
					list[#list + 1] = { row = row.key, name = name, rect = { left, bottom, width, height } }
				end
			end
		end
	end
	return list
end

-- A frame's name without its addon's own in front ("BagSyncPanel" -> "Panel"): that says
-- whose it is, not what it is. (A folder's part before a _ or - counts too: BagSync_Forever.)
local function Cut(name, own)
	if own and #own >= 4 and name:sub(1, #own):lower() == own:lower() and not name:sub(#own + 1, #own + 1):find("%l") then
		return name:sub(#own + 1)
	end
	return nil
end
local function WithoutAddon(name, addon)
	if not addon then return name end
	return Cut(name, addon) or Cut(name, addon:match("^(%a+)[_%-]")) or name
end

local function NameGuess(name, addon)
	local lower = WithoutAddon(name, addon):lower()
	for _, word in ipairs(NAME_WORDS) do
		if lower:find(word[1], 1, true) then
			return word[2], word[1]
		end
	end
	return nil
end

-- The row a frame would follow, why (for the log), and the clue it goes by: "spot" and the
-- hidden game frame it's on, or "name" and the word in it. addon: whose it is, when known.
local function RowGuess(name, rect, hiddenGame, addon)
	local best, bestShare = nil, SPOT_SHARE
	for _, spot in ipairs(hiddenGame) do
		local share = rect and Overlap(rect, spot.rect) or 0
		if share >= bestShare then
			best, bestShare = spot, share
		end
	end
	if best then
		return best.row, ("on hidden %s (%d%%)"):format(best.name, bestShare * 100 + 0.5), "spot", best.name
	end
	local row, word = NameGuess(name, addon)
	if row then
		return row, ("name has \"%s\""):format(word), "name", word
	end
	return "own row", "no clue"
end

-- For the census (FrameCensus.lua): the hidden game frames' spots, worked out
-- once for a whole census, and the row a frame would follow, with why.
function ns.GuessSpots() return HiddenGameFrames() end
function ns.GuessRowFor(frame, name, spots)
	local left, bottom, width, height = Rect(frame)
	local rect = left and not IsBigHolder(frame) and { left, bottom, width, height } or nil
	return RowGuess(name, rect, spots or HiddenGameFrames())
end

-- The first named frame a few levels into an unnamed one, with its addon:
-- a hint at whose it is.
local function NamedInside(frame, depth)
	for _, child in ipairs({ frame:GetChildren() }) do
		if not IsForbidden(child) then
			local name, hidden = ns.Name(child)
			if name then
				local game, source = GlobalSource(name)
				if not game then
					return name, source
				end
			elseif not hidden and depth > 0 then
				local found, source = NamedInside(child, depth - 1)
				if found then
					return found, source
				end
			end
		end
	end
	return nil
end

-- Whose an unnamed frame is, and how that's known: who made it, or else the
-- addon that wrote most of the fields on it (the game's own writes don't
-- taint them; ours on others' frames, cinematic..., are left out). nil if
-- neither tells.
local MAX_FIELDS = 60
function UnnamedOwner(frame)
	local maker = madeBy[frame]
	if maker then
		return maker, "made by it"
	end
	if type(issecurevariable) ~= "function" then
		return nil
	end
	local counts, looked, best = {}, 0, nil
	for key in pairs(frame) do
		looked = looked + 1
		if looked > MAX_FIELDS then
			break
		end
		if type(key) == "string" and not key:find("^cinematic") then
			local ok, secure, source = pcall(issecurevariable, frame, key)
			if ok and not secure and type(source) == "string" then
				counts[source] = (counts[source] or 0) + 1
				if not best or counts[source] > counts[best] then
					best = source
				end
			end
		end
	end
	if best then
		return best, ("wrote %d of its fields"):format(counts[best])
	end
	return nil
end

-- Whether a supported addon's row takes the frame (Support/): one left
-- alone there (Always ticked) isn't a frame nothing fades.
local function Covered(frame, name)
	for _, known in ipairs(ns.ADDON_FRAMES) do
		for _, listed in ipairs(known.names or {}) do
			if listed == name then
				return true
			end
		end
		if name then
			for _, pattern in ipairs(known.patterns or {}) do
				if name:find(pattern) then
					return true
				end
			end
		elseif known.match then
			local ok, yes = pcall(known.match, frame)
			if ok and yes then
				return true
			end
		end
	end
	return false
end

-- Whether a frame draws anything: a shown texture or text in it, or in a
-- frame a few levels in. Anchors and movers (DetailsTooltipAnchor: where an
-- addon puts its tooltips) draw nothing, so there's nothing to fade.
-- Frames with too many parts count as drawing: unpacking thousands of them
-- overflows the game's stack (a client crash pcall can't catch).
local MAX_PARTS = 100
local function Parts(frame, count, method)
	local ok, n = pcall(frame[count], frame)
	if not ok or type(n) ~= "number" then
		return nil
	end
	if n > MAX_PARTS then
		return false
	end
	local list = { pcall(frame[method], frame) }
	return table.remove(list, 1) and list or nil
end
local function Draws(frame, depth)
	local regions = Parts(frame, "GetNumRegions", "GetRegions")
	if regions == false then
		return true
	end
	for _, region in ipairs(regions or {}) do
		if not IsForbidden(region) and ns.Flag(region:IsShown()) then
			local kind = region:GetObjectType()
			if kind == "Texture" then
				return true
			elseif kind == "FontString" then
				local text = region:GetText()
				if text == nil or (issecretvalue and issecretvalue(text)) or text ~= "" then
					return true
				end
			end
		end
	end
	if depth > 0 then
		local children = Parts(frame, "GetNumChildren", "GetChildren")
		if children == false then
			return true
		end
		for _, child in ipairs(children or {}) do
			if not IsForbidden(child) and ns.Flag(child:IsShown()) and Draws(child, depth - 1) then
				return true
			end
		end
	end
	return false
end

-- A window by its name (an addon's own, not on the game's lists of them):
-- its options, config or settings, or one called a window or dialog. Fading
-- one you're using leaves it invisible, still taking clicks.
local WINDOW_WORDS = { "window%d*$", "options", "config", "settings", "dialog" }
local function NamedLikeWindow(name)
	local lower = name and name:lower()
	if not lower then
		return false
	end
	for _, word in ipairs(WINDOW_WORDS) do
		if lower:find(word) then
			return true
		end
	end
	return false
end

-- Whether a frame in the dialog or fullscreen strata is an addon's part of
-- the screen, not a window: named by an addon we've no support for (those
-- have their rows), and not named like a window. (RoC UI draws its player
-- panel and portrait there.)
function ns.IsAddonDialogFrame(name)
	local game, source = GlobalSource(name)
	return not game and source ~= nil and not ns.IsSupportedAddon(source) and not NamedLikeWindow(name)
end

-- Other addons' shown frames that nothing fades, by addon: byAddon[addon] =
-- { frames = { { name (nil: unnamed), row, why, text }... } }, order (the
-- addons as found), and what was passed over, for the report.
-- (wantText: each frame's line for the log, GuessFrames; the background
-- look doesn't use them, and making them was much of its work. Run inside
-- the background look's coroutine, it yields every few top-level frames.)
local findThread
local COLLECT_SLICE = 20 -- top-level frames looked at between yields
local NAMED_SLICE = 150 -- named frames looked at between yields (FindNamedFrames)
local GLOBALS_SLICE = 4000 -- globals gone over between yields (FindNamedFrames)
local function Collect(wantText)
	local screen = UIParent:GetWidth() * UIParent:GetHeight()
	local hiddenGame = HiddenGameFrames()
	local byAddon, order = {}, {}
	local unnamed, unnamedCount, windows, own, covered, empty = {}, 0, 0, 0, 0, 0

	local function Consider(frame, depth, holder)
		-- (What's in a faded frame fades with it.)
		if IsForbidden(frame) or ns.IsFaded(frame) or not ns.Flag(frame:IsVisible()) or frame == ns.letterbox then
			return
		end
		local name, hidden = ns.Name(frame)
		if hidden then return end -- (a secret name: not listed)
		local left, bottom, width, height = Rect(frame)
		local rect = left and { left, bottom, width, height } or nil
		local area = rect and width * height or 0
		local big = area > screen * HOLDER_SHARE
		local source, how
		if name then
			source, how = NamedOwner(frame, name)
		else
			source, how = UnnamedOwner(frame)
		end
		if source == ADDON_NAME then
			own = own + 1
			return
		end
		-- What's inside a holder (screen-sized, unsized, or unnamed and no
		-- one's known) is looked at too.
		if depth == 0 and (big or area <= 0 or not source) then
			for _, child in ipairs({ frame:GetChildren() }) do
				Consider(child, 1, name or ns.DebugName(frame))
			end
		end
		if source == GAME or (name and not source) or area <= 0 then
			return
		elseif not source then
			if depth == 0 then
				unnamedCount = unnamedCount + 1
				if wantText and #unnamed < MAX_UNNAMED then
					local inside, insideSource = NamedInside(frame, 2)
					unnamed[#unnamed + 1] = ("  %s %s %dx%d at %d,%d strata=%s holds %s%s"):format(
						ns.DebugName(frame) or "?", frame:GetObjectType(), width, height, left, bottom,
						frame:GetFrameStrata(), inside and ("%s (%s)"):format(inside, insideSource or "?")
						or "nothing named", before[frame] and ", made before Cinematic loaded (the game's " ..
						"or an earlier addon's)" or "")
				end
			end
			return
		end
		local status = big and "a holder: what's inside is listed too" or nil
		if name and ns.db.ignoredFrames[name] then
			status = "you keep it shown"
		elseif ns.IsWindow(frame, name) or NamedLikeWindow(name) then
			windows = windows + 1
			return
		elseif Covered(frame, name) then
			covered = covered + 1
			return
		elseif not Draws(frame, 2) then
			empty = empty + 1
			return
		end
		local entry = byAddon[source]
		if not entry then
			entry = { frames = {} }
			byAddon[source] = entry
			order[#order + 1] = source
		end
		local row, why, clue, word = RowGuess(name or "", rect, hiddenGame, source)
		local alpha = frame:GetAlpha()
		entry.frames[#entry.frames + 1] = {
			name = name, row = row, why = why, clue = clue, word = word, kept = status == "you keep it shown", top = depth == 0, holder = big,
			text = wantText and ("  %s %s %dx%d at %d,%d strata=%s alpha=%s mouse=%s%s -> %s (%s)%s")
				:format(name or ("(unnamed: %s) %s"):format(how, ns.DebugName(frame) or "?"), frame:GetObjectType(),
				width, height, left, bottom, frame:GetFrameStrata(),
				Plain(alpha) and ("%.2f"):format(alpha) or "secret", tostring(ns.Flag(frame:IsMouseEnabled())),
				holder and (" in " .. holder) or "", row, why, status and (", " .. status) or ""),
		}
	end
	local inThread = findThread ~= nil and coroutine.running() == findThread
	for i, frame in ipairs({ UIParent:GetChildren() }) do
		Consider(frame, 0)
		if inThread and i % COLLECT_SLICE == 0 then coroutine.yield() end
	end
	return {
		byAddon = byAddon, order = order, unnamed = unnamed, unnamedCount = unnamedCount, windows = windows,
		own = own, covered = covered, empty = empty, hiddenGame = hiddenGame,
	}
end

function ns.GuessFrames()
	local function Line(text)
		ns.Log("guess", text)
	end
	local build = GetBuildInfo and select(4, GetBuildInfo()) or "?"
	Line(("client %s (%s), %s, %s, %s"):format(tostring(build),
		-- (isClassicEra is only ever true off retail: asked first. The build
		-- number before it tells Forever from the other Classic clients.)
		ns.isRetail and "retail" or ns.isClassicEra and "Classic Era" or "Forever/Classic",
		ns.lastCinematic and "in CineMode (rows' game frames faded by us aren't spots)" or "not in CineMode",
		InCombatLockdown() and "in combat" or "out of combat", IsInRaid() and "in a raid"
			or IsInGroup() and "in a group" or "solo"))
	local found = Collect(true)
	local byAddon, order, unnamed, unnamedCount = found.byAddon, found.order, found.unnamed, found.unnamedCount
	local windows, own, hiddenGame = found.windows, found.own, found.hiddenGame
	local covered, empty = found.covered, found.empty

	table.sort(order)
	local summary = {}
	for _, source in ipairs(order) do
		local entry = byAddon[source]
		local supported = ns.IsSupportedAddon(source)
		Line(("%s%s: %d frame(s)"):format(source, supported and " (supported, so these were missed)" or "",
			#entry.frames))
		for _, item in ipairs(entry.frames) do
			Line(item.text)
		end
		summary[#summary + 1] = ("%s %d"):format(source, #entry.frames)
	end
	Line(("unnamed shown frames on the screen, not faded, whose no one can tell: %d"):format(unnamedCount))
	for _, text in ipairs(unnamed) do
		Line(text)
	end
	if unnamedCount > #unnamed then
		Line(("  ...and %d more"):format(unnamedCount - #unnamed))
	end
	local spots = {}
	for _, spot in ipairs(hiddenGame) do
		spots[#spots + 1] = spot.name
	end
	local new = ns.NewAddons()
	Line(("background looks (%s): still for %s"):format(ns.db.smartFindBackground and "on" or "off",
		#new > 0 and table.concat(new, ", ") or "none: every loaded addon has had its looks"))
	Line(("hidden game frames an addon may stand in for: %s"):format(#spots > 0 and table.concat(spots, ", ")
		or "none"))
	Line(("skipped: %d window(s), %d of Cinematic's own, %d a supported addon's row takes (left alone there), "
		.. "%d drawing nothing (anchors)"):format(windows, own, covered, empty))

	ns.Print(("frame guess: %d addon(s) with frames nothing fades%s"):format(#order,
		#order > 0 and (": " .. table.concat(summary, ", ")) or ""))
	ns.Print(("frame guess: %d unnamed, %d hidden game frame(s) as spots. Every frame and its guess is in the " ..
		"saved log (/cine log, or /reload to save it)."):format(unnamedCount, #spots))
end

-- Found frames (the Advanced Frames page) ------------------------------------

-- db.foundFrames[name] = { addon, follow, dismissed, count }: frames the Find
-- frames tab lists, each with Add (then it's an added frame, db.extraFrames,
-- faded by name like those, on the Loaded tab). An addon's unnamed
-- frames on UIParent are one row of their own, "@<addon>" (count: how many
-- were seen). follow: the Standard Frames row a found frame takes its ticks
-- from until it has its own (ns.ROW_FALLBACK), when there was a guess.
local UNNAMED = "@"
ns.UNNAMED_PREFIX = UNNAMED
-- Whether a found frame is there now. A name stays on file across logins, and a window an addon makes
-- only when it opens (Skycoat's first setup) has no frame after a /reload: Add could do nothing for it,
-- and said nothing. Kept on file, so it's listed again once its addon makes it.
-- Cost: one global read a listed find, as a list is drawn.
function ns.FoundIsThere(name)
	local unnamed = ns.UNNAMED_PREFIX
	return type(rawget(_G, name)) == "table" or name:sub(1, #unnamed) == unnamed
end

local rowKeys -- (the Standard Frames rows' keys, made when first needed)
local function IsRowKey(key)
	if not rowKeys then
		rowKeys = {}
		for _, item in ipairs(ns.COMBAT_SHOW) do
			rowKeys[item.key] = true
		end
	end
	return key ~= nil and rowKeys[key] or false
end

local function Follow(name, row)
	if IsRowKey(row) then
		ns.ROW_FALLBACK["extra:" .. name] = row
	end
end

-- A found frame's guess, kept with it: the row, and the clue it goes by ("none": looked, no clue;
-- nil: found by a version that didn't keep it).
local function SetGuess(name, known, row, clue, word)
	known.follow = IsRowKey(row) and row or nil
	known.clue, known.word = known.follow and clue or "none", known.follow and word or nil
	ns.ROW_FALLBACK["extra:" .. name] = known.follow
end

-- The row you picked for a found frame (its card on the Addons page), nil: its own row.
-- Later scans leave it be.
function ns.SetFoundRow(name, row)
	local known = ns.db.foundFrames[name]
	if not known then return end
	SetGuess(name, known, row, "yours")
	known.rowPicked = true
end

-- A Standard Frames row's name on the page, or nil.
function ns.RowLabel(key)
	for _, item in ipairs(ns.COMBAT_SHOW) do
		if item.key == key then
			return item.label
		end
	end
	return nil
end

-- Boxes: an addon's frame that other rows' frames sit inside (Daylight Polestar's
-- box holds Polestar's guide window, a row's own). Faded on a row of its own it
-- would hide them whatever their row says, so Add refused it, saying so only in
-- the chat: the button looked dead (a player, 2026-12-28). Now a box holding ONE
-- row's frames joins that row (db.joinedFrames[name] = { row, group }, the
-- account's): both fade as one. One holding several rows' is still refused, and
-- the page names them.

-- The rows whose frames sit inside each named frame: { [name] = { row keys, group = the first's fade group } },
-- nothing for one that holds none. names: { [name] = true }. Rows on Always count too: what's in the box
-- isn't faded now, but would go with it.
-- Cost: one pass over the frames we fade and the names our rows list, each one's parents; per click, per
-- redraw of a page listing found frames, and per change of the fade list while a box has joined a row.
function ns.HeldRows(names)
	local boxes, out = {}, {}
	for name in pairs(names) do
		local frame = _G[name]
		if type(frame) == "table" and type(frame.GetParent) == "function" and not IsForbidden(frame) then
			boxes[frame] = name
		end
	end
	if not next(boxes) then return out end
	-- (Listed first, then climbed: one inside another row's frame goes with that one already,
	-- as Polestar's buttons docked on its guide do, so only the outer one counts.)
	local rowOf, groupOf = {}, {}
	local function Note(frame, row, group)
		if type(frame) == "table" and type(frame.GetParent) == "function" and not rowOf[frame] and not IsForbidden(frame) then
			rowOf[frame], groupOf[frame] = row, group
		end
	end
	local function Climb(frame, row, group)
		local parent, depth = frame:GetParent(), 0
		while parent and depth < 30 do
			if IsForbidden(parent) or (rowOf[parent] and not boxes[parent]) then return end
			local name = boxes[parent]
			if name then
				local rows = out[name]
				if not rows then
					rows = { group = group }
					out[name] = rows
				end
				local have = false
				for _, key in ipairs(rows) do have = have or key == row end
				if not have then rows[#rows + 1] = row end
			end
			parent, depth = parent:GetParent(), depth + 1
		end
	end
	for _, entry in ipairs(ns.managed or {}) do
		if not entry.group:find("^extra:") then Note(entry.frame, ns.HoverRowFor(entry), entry.group) end
	end
	local asked = {} -- (one table for every name asked about)
	ns.EachGroupName(function(name, group)
		asked.name, asked.group = name, group
		if _G[name] then Note(_G[name], ns.HoverRowFor(asked), group) end
	end)
	for _, known in ipairs(ns.ADDON_FRAMES) do
		if known.loaded then
			for _, name in ipairs(known.names or {}) do
				if _G[name] then Note(_G[name], "addon:" .. known.key, "addon:" .. known.key) end
			end
		end
	end
	for frame, row in pairs(rowOf) do Climb(frame, row, groupOf[frame]) end
	for _, rows in pairs(out) do table.sort(rows) end -- (the same words each time)
	return out
end

local function AddonRow(row)
	local key = row:match("^addon:(.+)$")
	for _, known in ipairs(key and ns.ADDON_FRAMES or {}) do
		if known.key == key then return known end
	end
	return nil
end

-- A row's name, an addon's own too, or its key.
local function RowName(row)
	local known = AddonRow(row)
	return known and (known.short or known.label) or ns.RowLabel(row) or row
end

-- The row a box can join: the only one inside it, and it's an addon's own frame
-- (not the game's: its PartyFrame holds the party's), not screen-sized.
local function RowToJoin(name, rows)
	if not rows or #rows ~= 1 or not ns.FrameAddon(name) or IsBigHolder(_G[name]) then return nil end
	return (AddonRow(rows[1]) or IsRowKey(rows[1])) and rows[1] or nil
end

-- What the page says of a found frame that holds rows' frames (rows: ns.HeldRows'):
-- the row Add would join it to, or false when Add can't, and the words. nil: it holds none.
function ns.HeldSays(name, rows)
	if not rows then return nil end
	local row = RowToJoin(name, rows)
	if row then return row, ns.L["Fades with %s"]:format(RowName(row)) end
	local words = RowName(rows[1])
	if rows[2] then words = words .. ", " .. RowName(rows[2]) end
	if #rows > 2 then words = words .. " +" .. (#rows - 2) end
	return false, ns.L["Set on its own rows: %s"]:format(words)
end

-- The joined boxes put with their rows: at login, and as one joins.
local applied = {} -- name -> its join, while we put it there (a support file's own name isn't ours to take off)
local function ApplyJoin(name, join)
	local known = AddonRow(join.row)
	if known then
		known.names = known.names or {}
		for _, listed in ipairs(known.names) do
			if listed == name then return end
		end
		table.insert(known.names, name)
	elseif IsRowKey(join.row) then
		ns.FadeWithRow(join.row, join.group, { name }, true, true)
	else
		return -- (a row this version hasn't)
	end
	applied[name] = join
end

function ns.ApplyJoins()
	for name, join in pairs(ns.db.joinedFrames) do ApplyJoin(name, join) end
end

-- The row a box joined, and its name; nil for any other frame.
function ns.JoinedRow(name)
	local join = ns.db.joinedFrames and ns.db.joinedFrames[name]
	if not join then return nil end
	return join.row, RowName(join.row)
end

-- Taken off its row again (the page's X).
function ns.LeaveRow(name)
	local join = applied[name]
	applied[name] = nil
	if ns.db.joinedFrames then ns.db.joinedFrames[name] = nil end
	if not join then return end
	local known = AddonRow(join.row)
	if known then
		for i = #known.names, 1, -1 do
			if known.names[i] == name then table.remove(known.names, i) end
		end
		ns.LetGoOf(join.row, function(frame) return frame == _G[name] end)
	else
		ns.UnfadeWithRow(join.row, join.group, name)
	end
end

-- A joined box another row's frames were put in later (an addon that makes them
-- as it goes): it would hide those too, so it's let go, and the chat says which row.
-- Runs with each scan; looks only when the fade list changed since its last look.
local joinsLookedAt
function ns.CheckJoins()
	local joins = ns.db.joinedFrames
	if not joins or not next(joins) or joinsLookedAt == ns.managedVersion then return end
	joinsLookedAt = ns.managedVersion
	for name, rows in pairs(ns.HeldRows(joins)) do
		for _, row in ipairs(rows) do
			if row ~= joins[name].row then
				ns.Print(ns.RowMessage(name, row))
				ns.Log("state", "box " .. name .. " let go: it holds frames of " .. row .. " too")
				for _, names in pairs(ns.db.frameMaps or {}) do names[name] = nil end
				ns.LeaveRow(name)
				break
			end
		end
	end
end

-- Add on the Find frames tab: an added frame from then on, faded,
-- with the Default row's settings as they are now, Always too. (Changing that
-- row later leaves it be: Copy to all is for that.) A box joins the row inside it.
-- quiet: one of many (Load all), nothing in the chat for one that can't be.
function ns.AdoptFoundFrame(name, quiet)
	local rows = ns.HeldRows({ [name] = true })[name]
	if rows then
		local row = RowToJoin(name, rows)
		if row then
			local join = { row = row, group = rows.group }
			ns.db.joinedFrames[name] = join
			ns.db.ignoredFrames[name] = nil
			ApplyJoin(name, join)
			ns.BuildManagedList()
		elseif not quiet then
			ns.Print(ns.RowMessage(name, rows[1]))
		end
		return
	end
	ns.db.extraFrames[name] = true
	ns.ApplyExtraDefault(name, true)
	ns.BuildManagedList()
end

local MAX_PER_ADDON = 20 -- frames listed for one addon, at most

-- A frame you picked (the search, Hover Find): onto the list as Smart Find's
-- are, with its addon and the row it'd follow. picked: kept on the list
-- whatever the checks below say (you chose it). Whether it could be listed.
function ns.NoteFoundFrame(name)
	local db, frame = ns.db, _G[name]
	if type(frame) ~= "table" or type(frame.GetObjectType) ~= "function" or IsForbidden(frame) then
		return false
	end
	local known = db.foundFrames[name]
	if not known then
		local left, bottom, width, height = Rect(frame)
		local addon = NamedOwner(frame, name)
		known = { addon = addon ~= GAME and addon or nil }
		local row, _, clue, word = RowGuess(name, left and { left, bottom, width, height }, HiddenGameFrames(), known.addon)
		db.foundFrames[name] = known
		SetGuess(name, known, row, clue, word)
	end
	known.dismissed, known.picked = nil, true
	return true
end

-- A look for found frames now (the Find frames tab, Smart Find): new ones are noted,
-- ones noted before are kept (they may be hidden now).
function ns.FindFoundFrames()
	local db = ns.db
	-- (Ones a supported row takes now, noted before it did, or while that
	-- row's Always was ticked: let go, unless you faded them already.)
	for name in pairs(db.foundFrames) do
		local frame = _G[name]
		local known = db.foundFrames[name]
		-- (One the name walk listed that is on screen now has been seen: it moves from "by name only" to the
		-- list. Asked of the listed ones only, at any depth: a handful of frames, not a walk.)
		if known.byName and type(frame) == "table" and frame.IsVisible and not IsForbidden(frame)
			and ns.Flag(frame:IsVisible()) and not IsBigHolder(frame) and Draws(frame, 2) then
			known.byName = nil
		end
		if not db.extraFrames[name] and not known.picked and type(frame) == "table"
			and frame.GetObjectType and not IsForbidden(frame) and (Covered(frame, name) or NamedLikeWindow(name)
			or (not known.byName and (not Draws(frame, 2) or IsBigHolder(frame)))) then
			db.foundFrames[name] = nil
			ns.ROW_FALLBACK["extra:" .. name] = nil
		end
	end
	local found = Collect()
	-- (How many each addon has listed already: MAX_PER_ADDON at most, so an
	-- addon making frames by the hundred doesn't fill the list.)
	local listed = {}
	for _, known in pairs(db.foundFrames) do
		if known.addon then listed[known.addon] = (listed[known.addon] or 0) + 1 end
	end
	for addon, entry in pairs(found.byAddon) do
		local unnamed = 0
		for _, item in ipairs(entry.frames) do
			if item.name then
				local known = db.foundFrames[item.name]
				-- (yours already: its row stays as it was when you added it)
				local yours = db.extraFrames[item.name] or db.joinedFrames[item.name]
				if known and not yours then
					-- (Guessed again only for a better reason: found before the clue was kept, or seen on a
					-- hidden game frame's spot now. Never one whose row you picked.)
					if not known.rowPicked and (known.clue == nil or (item.clue == "spot" and known.clue ~= "spot")) then
						SetGuess(item.name, known, item.row, item.clue, item.word)
					end
				elseif not yours and not item.kept and not item.holder and (listed[addon] or 0) < MAX_PER_ADDON then
					listed[addon] = (listed[addon] or 0) + 1
					known = { addon = addon }
					db.foundFrames[item.name] = known
					SetGuess(item.name, known, item.row, item.clue, item.word)
				end
			elseif item.top and not item.holder then
				unnamed = unnamed + 1
			end
		end
		local key = UNNAMED .. addon
		if unnamed > 0 and not db.extraFrames[key] then
			local known = db.foundFrames[key] or { addon = addon }
			known.count = unnamed
			db.foundFrames[key] = known
		end
	end
end

-- Whether a frame comes along with one above it: that one's faded, the
-- game's, or an addon's named frame that could be added itself. Only an
-- addon's root (straight on UIParent, screen-sized or unsized) doesn't count:
-- a whole-UI addon keeps everything in one (Reforged UI), and each part is
-- wanted on its own. Not under UIParent at all: not part of the UI.
local function ComesWithParent(frame)
	local parent = frame:GetParent()
	while parent and parent ~= UIParent do
		if IsForbidden(parent) or ns.IsFaded(parent) then
			return true
		end
		if parent:GetName() then
			local _, _, width, height = Rect(parent)
			local root = parent:GetParent() == UIParent and (not width or width * height <= 0 or IsBigHolder(parent))
			if not root then
				return true
			end
		end
		parent = parent:GetParent()
	end
	return parent == nil
end

-- The addon to list a named frame under, or nil: not the game's or ours, not
-- a supported addon's (its rows have it), and something that could be faded.
local function NamedFrameAddon(frame, name)
	local db = ns.db
	if ns.Name(frame) ~= name or IsForbidden(frame) or db.foundFrames[name] or db.extraFrames[name]
		or db.joinedFrames[name] or db.ignoredFrames[name] or not frame:IsObjectType("Frame") or frame:IsObjectType("GameTooltip") then
		return nil
	end
	local addon = NamedOwner(frame, name)
	if not addon or addon == GAME or addon == ADDON_NAME or not ns.AddOnLoaded(addon)
		or ns.IsSupportedAddon(addon) then
		return nil
	end
	if ns.IsFaded(frame) or ns.IsWindow(frame, name) or NamedLikeWindow(name) or Covered(frame, name)
		or ComesWithParent(frame) or not Draws(frame, 2) then
		return nil
	end
	return addon
end

-- A look through every named frame, by elimination: what isn't the game's or
-- ours is another addon's, shown or not (a target frame with no target), and
-- however deep. Goes through all the globals, so once per Smart Find, not each
-- look. Screen-sized frames are told by their names: their spot says nothing.
-- The names of every global frame, for a look of its own at each; nil when the globals kept changing.
local function GlobalFrames(inThread)
	-- (First the names that could be frames, then the dear look at each,
	-- both a slice a frame inside the background look's coroutine: all at
	-- once it took 80 ms, the trip over the globals alone 30. Addons add
	-- globals between slices, which can upset next(): then the trip starts
	-- over, keeping the names already found, as it's only a guess anyway.)
	local names, have = {}, {}
	local key, count, restarts = nil, 0, 0
	repeat
		local ok, name, frame = pcall(next, _G, key)
		if not ok then
			-- (The globals changed under it: from the top. Over and over: not
			-- this look, the next one tries again.)
			restarts = restarts + 1
			if restarts > 3 then return end
			key = nil
		else
			key = name
			if type(name) == "string" and not have[name] and type(frame) == "table"
				and type(frame.GetObjectType) == "function" and type(frame.SetAlpha) == "function" then
				have[name] = true
				names[#names + 1] = name
			end
			count = count + 1
			if inThread and count % GLOBALS_SLICE == 0 then coroutine.yield() end
		end
	until ok and key == nil
	return names
end

function ns.FindNamedFrames()
	if InCombatLockdown() then
		return
	end
	local db = ns.db
	local byAddon = {}
	local inThread = findThread ~= nil and coroutine.running() == findThread
	local names = GlobalFrames(inThread)
	if not names then return end
	if inThread then coroutine.yield() end
	for i, name in ipairs(names) do
		local frame = _G[name]
		-- (pcall: a mixin table can look like a frame and error on its methods.)
		if type(frame) == "table" then
			local ok, addon = pcall(NamedFrameAddon, frame, name)
			if ok and addon then
				byAddon[addon] = byAddon[addon] or {}
				table.insert(byAddon[addon], name)
			end
		end
		if inThread and i % NAMED_SLICE == 0 then
			coroutine.yield()
			if InCombatLockdown() then return end -- (a fight started: next look)
		end
	end
	local listed = {}
	for _, known in pairs(db.foundFrames) do
		if known.addon then listed[known.addon] = (listed[known.addon] or 0) + 1 end
	end
	local hiddenGame = HiddenGameFrames()
	for addon, names in pairs(byAddon) do
		-- (The shortest first: an addon's main frames before its parts.)
		table.sort(names, function(a, b)
			if #a ~= #b then return #a < #b end
			return a < b
		end)
		for _, name in ipairs(names) do
			if (listed[addon] or 0) >= MAX_PER_ADDON then
				break
			end
			listed[addon] = (listed[addon] or 0) + 1
			local frame = _G[name]
			local left, bottom, width, height = Rect(frame)
			local rect = left and not IsBigHolder(frame) and { left, bottom, width, height } or nil
			local row, _, clue, word = RowGuess(name, rect, hiddenGame, addon)
			local known = { addon = addon, byName = true }
			db.foundFrames[name] = known
			SetGuess(name, known, row, clue, word)
		end
	end
	return true
end

-- How sure a find is ------------------------------------------------------------------------

-- Words of a frame that's no part of the screen (the Support Lab's, Dev/SupportLab.lua, less two too
-- wide for a player's list). Such a find is folded away, never dropped.
local FOLD_WORDS = { "Options", "Settings", "Config", "Setup", "Window", "Dialog", "Popup", "Tooltip", "Welcome", "Wizard",
	"Editor", "Panel", "Proxy", "Owner", "Catcher", "Capture", "Helper", "Template", "Gallery", "Tutorial", "Profiler",
	"Search", "Report", "Sizer", "Diagram", "Integration", "Toast", "Pane", "Keybind", "Binding", "MinimapButton",
	"AutoComplete", "Header", "Mover" }
local function FoldWord(name, addon)
	local rest = WithoutAddon(name, addon)
	for _, word in ipairs(FOLD_WORDS) do
		if rest:find(word, 1, true) then return true end
	end
	return false
end

-- Whether a frame's name starts as its addon's does (the first five letters).
local function NamedForAddon(name, addon)
	local own = addon and addon:gsub("^%A+", ""):sub(1, 5):lower() or "" -- utf8: ascii (a folder's name, only compared, never shown)
	return own ~= "" and name:gsub("^%A+", ""):sub(1, #own):lower() == own
end

-- What a frame sits in: "window" (one of the game's), "game" (another of its frames) or "part" (an
-- addon's own named frame), and that one's name; nil: the screen, or an addon's root (ComesWithParent's).
local function SitsIn(frame)
	local parent = type(frame) == "table" and type(frame.GetParent) == "function" and not IsForbidden(frame) and frame:GetParent()
	while parent and parent ~= UIParent do
		if IsForbidden(parent) then return "game" end
		local name = ns.Name(parent)
		if name then
			if NamedOwner(parent, name) == GAME then
				return ns.IsWindow(parent, name) and "window" or "game", name
			end
			local _, _, width, height = Rect(parent)
			if not (parent:GetParent() == UIParent and (not width or width * height <= 0 or IsBigHolder(parent))) then
				return "part", name
			end
		end
		parent = parent:GetParent()
	end
	return nil
end

-- A find's place on the page and the words for it: "ready" (seen on screen, and something says which row it
-- stands in for), "unsure", or "fold" (likely a window or a piece of another frame).
-- joins: ns.HeldSays' answer (its row, false: can't be added, nil: holds no row's frames).
-- Cost: a few names and its parents, per listed find (20 an addon at most), as the page draws it.
function ns.FoundSort(name, known, joins)
	local L = ns.L
	if joins then return "ready" elseif joins == false then return "unsure" end
	if known.rowPicked then return "ready", L["The row you picked"] end
	local clue, word = known.clue, known.word
	if clue == nil and known.follow then -- (found before the clue was kept)
		local row, has = NameGuess(name, known.addon)
		if row == known.follow then clue, word = "name", has end
	end
	local says = clue == "spot" and L["Covers the game's %s"]:format(word)
		or clue == "name" and L["Its name has \"%s\""]:format(word) or L["No clue which row"]
	local sits, holder = SitsIn(_G[name])
	if not known.picked then -- (one you picked yourself is never folded)
		if clue ~= "spot" and FoldWord(name, known.addon) then return "fold", L["Named like a window"] end
		if sits == "part" then return "fold", L["Part of %s"]:format(holder) end
		if sits == "window" then return "fold", L["Inside the game's %s"]:format(holder) end
	end
	if known.byName then return "unsure", L["Not seen on screen yet"] end
	if clue ~= "spot" and clue ~= "name" then return "unsure", says end
	if sits and sits ~= "part" then return "unsure", holder and L["Inside the game's %s"]:format(holder) or says end
	if not NamedForAddon(name, known.addon) then return "unsure", L["Not named after its addon"] end
	return "ready", says
end

-- An addon's update --------------------------------------------------------------------------
-- What an addon had is kept, and looked at again once when its version changes: names it didn't
-- have before are found frames (known.update), rows' frames that were there and are gone are said on
-- its page. db.addonLooks[addon] = { roots = { [kind] = true }, chars = { [your GUID] = { v = its version,
-- rows = { [kind] = a name }, gone = { names }, from = the version they were last there in } } }.
-- A kind is a name with its numbers as # (one for a bar's twelve buttons). Rows are per character: a
-- druid's frames aren't gone because you logged in on a mage. The first look only takes note.
-- Cost: a version read per supported addon at login; the look itself (every global frame, in slices, out of
-- fights) only when one is new or changed. Nothing per frame otherwise.
local GONE_SHARE = 0.25 -- more than this share of the rows' frames gone: said (as FrameMaps.lua's)
local MAX_ROOTS = 400 -- kinds kept an addon

local function Kind(name) return (name:gsub("%d+", "#")) end
local function Version(addon)
	local get = C_AddOns and C_AddOns.GetAddOnMetadata or _G.GetAddOnMetadata
	local ok, version = pcall(get, addon, "Version")
	return ok and type(version) == "string" and version or ""
end
local function Me()
	local guid = UnitGUID("player")
	return type(guid) == "string" and not (issecretvalue and issecretvalue(guid)) and guid or nil
end

-- The loaded addons whose look is due, { [addon] = its version }, and the frames you added by addon's name; nil: none.
local function DueForLook()
	local db, me = ns.db, Me()
	if not me then return nil end
	local added = {}
	for name in pairs(db.extraFrames) do
		local addon = name:sub(1, #UNNAMED) ~= UNNAMED and ns.FrameAddon(name)
		if addon then added[addon] = true end
	end
	local due
	for _, addon in ipairs(LoadedFolders()) do
		if addon ~= ADDON_NAME and (added[addon] or (ns.IsSupportedAddon(addon) and not ns.AddonSupportOffAtLoad(addon))) then
			local look, version = db.addonLooks[addon], Version(addon)
			local mine = look and look.chars[me]
			if not mine or mine.v ~= version then
				due = due or {}
				due[addon] = version
			end
		end
	end
	return due
end

-- Whether a name an update brought is worth listing.
local function WorthListing(frame, name)
	local db = ns.db
	return not (db.extraFrames[name] or db.joinedFrames[name] or db.ignoredFrames[name] or ns.IsFaded(frame)
		or ns.IsLeftAlone(name) or ns.IsLeftAloneFrame(frame) or ns.IsWindow(frame, name) or NamedLikeWindow(name)
		or Covered(frame, name)) and Draws(frame, 2)
end

local function LookForUpdates(due)
	local db, me = ns.db, Me()
	local inThread = findThread ~= nil and coroutine.running() == findThread
	-- the due addons' rows: by name, and their patterns
	local rowNames, patterns = {}, {}
	for _, known in ipairs(ns.ADDON_FRAMES) do
		if due[known.addon] then
			for _, name in ipairs(known.names or {}) do rowNames[name] = known.addon end
			for _, pattern in ipairs(known.patterns or {}) do patterns[#patterns + 1] = { pattern, known.addon } end
		end
	end
	for name in pairs(db.extraFrames) do
		local addon = name:sub(1, #UNNAMED) ~= UNNAMED and ns.FrameAddon(name)
		if addon and due[addon] then rowNames[name] = addon end
	end
	local rows, roots = {}, {}
	for addon in pairs(due) do rows[addon], roots[addon] = {}, {} end
	local function Keep(list, name) -- (the first by name: the same one each look)
		local kind = Kind(name)
		if not list[kind] or name < list[kind] then list[kind] = name end
	end
	local function LookAt(name, frame)
		if IsForbidden(frame) then return end
		if rowNames[name] then return Keep(rows[rowNames[name]], name) end
		if ns.Name(frame) ~= name then return end
		local owner = NamedOwner(frame, name)
		if not owner or owner == GAME then return end
		for _, pattern in ipairs(patterns) do
			if name:find(pattern[1]) then return Keep(rows[pattern[2]], name) end
		end
		if due[owner] and frame:IsObjectType("Frame") and not frame:IsObjectType("GameTooltip") and not ComesWithParent(frame) then
			Keep(roots[owner], name)
		end
	end
	local names = GlobalFrames(inThread)
	if not names then return false end
	for i, name in ipairs(names) do
		-- (pcall: a mixin table can look like a frame and error on its methods.)
		if type(_G[name]) == "table" then pcall(LookAt, name, _G[name]) end
		if inThread and i % NAMED_SLICE == 0 then coroutine.yield() end
	end
	local hiddenGame
	for addon, version in pairs(due) do
		if inThread then coroutine.yield() end
		local look = db.addonLooks[addon] or { roots = {}, chars = {} }
		local mine = look.chars[me]
		local gone, from, new = {}, nil, 0
		if mine then
			local had = 0
			for kind, name in pairs(mine.rows) do
				had = had + 1
				if not rows[addon][kind] and type(_G[name]) ~= "table" then gone[#gone + 1] = name end
			end
			if #gone > 0 and #gone / had > GONE_SHARE then from = mine.v else gone = {} end
			for _, name in ipairs(mine.gone or {}) do -- (gone since an earlier one, and still)
				if type(_G[name]) ~= "table" then
					gone[#gone + 1] = name
					from = mine.from
				end
			end
			table.sort(gone)
			local fresh = {}
			for kind, name in pairs(roots[addon]) do
				if not look.roots[kind] then fresh[#fresh + 1] = name end
			end
			table.sort(fresh)
			for _, name in ipairs(fresh) do
				local frame = _G[name]
				local ok, worth = pcall(WorthListing, frame, name)
				if ok and worth and new < MAX_PER_ADDON then
					new = new + 1
					local known = db.foundFrames[name]
					if not known then
						known = { addon = addon, byName = not ns.Flag(frame:IsVisible()) or nil }
						db.foundFrames[name] = known
						hiddenGame = hiddenGame or HiddenGameFrames()
						local left, bottom, width, height = Rect(frame)
						local rect = left and not IsBigHolder(frame) and { left, bottom, width, height } or nil
						local row, _, clue, word = RowGuess(name, rect, hiddenGame, addon)
						SetGuess(name, known, row, clue, word)
					end
					known.update = true
				end
			end
			if new > 0 or #gone > 0 then
				ns.Log("support", ("%s updated (%s to %s): %d new frames, %d gone"):format(addon, mine.v, version, new, #gone))
			end
		end
		local kept = 0
		for _ in pairs(look.roots) do kept = kept + 1 end
		for kind in pairs(roots[addon]) do
			if not look.roots[kind] and kept < MAX_ROOTS then
				look.roots[kind] = true
				kept = kept + 1
			end
		end
		look.chars[me] = { v = version, rows = rows[addon], gone = #gone > 0 and gone or nil, from = from }
		db.addonLooks[addon] = look
	end
	if ns.AddonsPage then ns.AddonsPage.Redraw() end -- (only while it's open)
	return true
end

-- The rows' frames an update took away and that are still not there: names, and the version that
-- last had them; nil: none. (One made late, a target's or a group's, drops off as it comes.)
function ns.AddonGone(addon)
	local look = ns.db and ns.db.addonLooks and ns.db.addonLooks[addon]
	local mine = look and look.chars[Me() or ""]
	if not (mine and mine.gone) then return nil end
	local names = {}
	for _, name in ipairs(mine.gone) do
		if type(_G[name]) ~= "table" then names[#names + 1] = name end
	end
	if #names == 0 then return nil end
	return names, mine.from
end

function ns.ClearAddonGone(addon)
	local look = ns.db.addonLooks[addon]
	local mine = look and look.chars[Me() or ""]
	if mine then mine.gone, mine.from = nil, nil end
end

-- The addon a found or added frame belongs to, or nil (the game's, or not
-- known: not loaded now). Remembered once known.
function ns.FrameAddon(name)
	local db = ns.db
	if name:sub(1, #UNNAMED) == UNNAMED then
		return name:sub(#UNNAMED + 1)
	end
	local found = db.foundFrames[name]
	if found then
		return found.addon
	end
	if db.frameAddons[name] then
		return db.frameAddons[name]
	end
	local frame = _G[name]
	if type(frame) == "table" then
		local source = NamedOwner(frame, name)
		if source and source ~= GAME then
			db.frameAddons[name] = source
			return source
		end
	end
	return nil
end

-- An addon's own fade animation on one of the frames below (an alpha animation
-- on the frame itself: SilverDragon's popup fading out after a while) sets
-- its alpha every frame it runs, against the fade: it flickered. So while
-- the frame's faded the animation is stopped, and played again from the start
-- once the frame's back (a popup's timer starts over then).
local FADE_CHECK = 0.1 -- seconds between looks at those animations
local fadeGroups = {} -- frame -> its fade animation groups
local stopped = {} -- group -> true: stopped while its frame was faded
local fadeTicker

local function Faded(frame)
	for _, entry in ipairs(ns.managed) do
		if entry.frame == frame then
			return entry.alpha < 1
		end
	end
	return false
end

local function FadesFrame(group, frame)
	for _, anim in ipairs({ group:GetAnimations() }) do
		if anim:GetObjectType() == "Alpha" and (anim:GetTarget() or group:GetParent()) == frame then
			return true
		end
	end
	return false
end

local function OnFadePlay(group)
	if Faded(group:GetParent()) then
		group:Stop()
		stopped[group] = true
	end
end

local function CheckFades()
	for frame, groups in pairs(fadeGroups) do
		local faded = Faded(frame)
		for _, group in ipairs(groups) do
			if faded and group:IsPlaying() then
				group:Stop()
				stopped[group] = true
			elseif not faded and stopped[group] then
				stopped[group] = nil
				group:Play()
			end
		end
	end
end

local function WatchFades(frame)
	if fadeGroups[frame] or type(frame.GetAnimationGroups) ~= "function" then
		return
	end
	local groups = {}
	for _, group in ipairs({ frame:GetAnimationGroups() }) do
		local ok, fades = pcall(FadesFrame, group, frame)
		if ok and fades then
			groups[#groups + 1] = group
			group:HookScript("OnPlay", OnFadePlay)
		end
	end
	fadeGroups[frame] = groups
	if #groups > 0 and not fadeTicker then
		-- (Profiled here: this file loads before the profiler.)
		fadeTicker = C_Timer.NewTicker(FADE_CHECK, ns.Profiled("Found frames' own fades", CheckFades))
	end
end

-- An addon's unnamed frames, once its row is unticked: faded with each scan
-- in its own group ("extra:@<addon>"), followed when they set their own
-- alpha (they're its own frames). Whose each is, is worked out once.
local owners = setmetatable({}, { __mode = "k" })
local function ScanUnnamed()
	local db = ns.db
	local any = false
	for name in pairs(db.extraFrames) do
		if name:sub(1, #UNNAMED) == UNNAMED and not db.ignoredFrames[name] then
			any = true
			break
		end
	end
	if not any then
		return
	end
	for _, frame in ipairs({ UIParent:GetChildren() }) do
		if not IsForbidden(frame) and not ns.IsFaded(frame) and not frame:GetName() then
			local owner = owners[frame]
			if owner == nil then
				owner = UnnamedOwner(frame) or false
				owners[frame] = owner
			end
			local key = owner and UNNAMED .. owner
			-- (One a supported addon's row takes (Support/) is that row's to fade, not
			-- this group's: PathLab's services bar sat in "@Pathlab" for a player who'd
			-- unticked it before its rows, so its own row never got it, q6b52.)
			if key and db.extraFrames[key] and not db.ignoredFrames[key] and not ns.IsWindow(frame, nil)
				and not Covered(frame, nil) then
				ns.AddFoundFrame(frame, "extra:" .. key, true, true)
				WatchFades(frame)
			end
		end
	end
end

-- Frames you added or unticked here that an addon made: they're its own, so
-- they're faded as ones that set their own alpha (followed at once, hooked),
-- or a frame whose addon fades it in and out flickered. (Found before the
-- page's own scan of added frames, which would take them plainly; the
-- game's frames never are.)
local function ScanAdded()
	local db = ns.db
	for name in pairs(db.extraFrames) do
		local frame = _G[name]
		if type(frame) == "table" and type(frame.GetObjectType) == "function" and not IsForbidden(frame)
			and not ns.IsFaded(frame) and not db.ignoredFrames[name] and ns.FrameAddon(name)
			and not ns.IsWindow(frame, name) then
			ns.AddFoundFrame(frame, "extra:" .. name, true, true)
			WatchFades(frame)
		end
	end
end

local FIND_EVERY = 20 -- seconds between looks for found frames
-- Looks in the background each addon gets (across logins: db.smartFindLooks),
-- 15 minutes' worth; then it's known, and looked at only by hand (the tab, its
-- button). One installed later gets its own.
local SETTLE_LOOKS = 45

-- The loaded addons the background still looks for: not supported, not this
-- one, not yet given their looks.
-- (Our own: the release and dev copies and the dev helpers. CinematicCalibration,
-- loaded only by a calibration test, was "new" every dev session: the
-- session's named-frame walk, ~44 KB/s for its first minute; /perf garbage
-- 2026-12-03. ns.perfOld.ownAddons: looked at as before.)
local OWN_FOLDERS = { Cinematic = true, CinematicDev = true, CinematicCalibration = true, CinematicRecorder = true }
function ns.NewAddons()
	local new, looks = {}, ns.db.smartFindLooks
	local skipOwn = not (ns.perfOld and ns.perfOld.ownAddons)
	for _, folder in ipairs(LoadedFolders()) do
		if folder ~= ADDON_NAME and not (skipOwn and OWN_FOLDERS[folder]) and (looks[folder] or 0) < SETTLE_LOOKS
			and not ns.IsSupportedAddon(folder) then
			new[#new + 1] = folder
		end
	end
	return new
end
local login = CreateFrame("Frame")
login:RegisterEvent("PLAYER_LOGIN")
login:SetScript("OnEvent", function()
	for name, found in pairs(ns.db.foundFrames) do
		if not found.dismissed then
			Follow(name, found.follow)
		end
	end
	ns.ApplyJoins()
	ns.AddScanner(ns.CheckJoins)
	ns.AddScanner(ScanUnnamed)
	ns.AddScanner(ScanAdded)
	-- Smart Find in the background (its tick on the Find frames tab): a look
	-- now and then, so frames that come and go (another addon's popups) are
	-- caught while they're up. Only while an addon is new to it (NewAddons),
	-- and not in fights.
	-- (Each look a slice of the top-level frames a frame, in a coroutine,
	-- rather than all of them in one frame: it took 2.5 ms in one go.)
	local lookedByName = false
	local function Look(new)
		ns.FindFoundFrames()
		if not lookedByName then
			-- (Done once a session; cut short by a fight, the next look tries again.)
			lookedByName = ns.FindNamedFrames() and true or false
		end
		local looks = ns.db.smartFindLooks
		for _, addon in ipairs(new) do
			looks[addon] = (looks[addon] or 0) + 1
		end
	end
	local driver = CreateFrame("Frame")
	-- The addons whose version changed since they were last looked at (LookForUpdates): asked once after login,
	-- and again when an addon that loads on demand comes in. stats: the last look's cost, for its test.
	local checked, stats = false, nil
	local loads = CreateFrame("Frame")
	loads:RegisterEvent("ADDON_LOADED")
	loads:SetScript("OnEvent", function(_, _, addon)
		if type(addon) == "string" and not addon:find("^Blizzard_") then checked = false end
	end)
	local function Resume()
		if InCombatLockdown() then return end -- (waits out a fight)
		local from = stats and debugprofilestop()
		local ok, err = coroutine.resume(findThread)
		if from then
			local ms = debugprofilestop() - from
			stats.ms, stats.slices, stats.worst = stats.ms + ms, stats.slices + 1, math.max(stats.worst, ms)
		end
		if not ok then
			ns.Log("guess", "background look failed: " .. tostring(err))
		end
		if not ok or coroutine.status(findThread) == "dead" then
			findThread = nil
			stats = nil
			ns.SetOnUpdate(driver, nil)
		end
	end
	-- Starts the look when one is due (its first slice next frame). Whether it did.
	function ns.CheckAddonUpdates()
		if findThread or InCombatLockdown() then return false end
		checked = true
		local due = DueForLook()
		if not due then return false end
		stats = { ms = 0, slices = 0, worst = 0 }
		ns.updateLookStats = stats
		findThread = coroutine.create(function()
			-- (the globals kept changing under it: at the next tick)
			if not LookForUpdates(due) then checked = false end
		end)
		ns.SetOnUpdate(driver, Resume)
		return true
	end
	function ns.CheckingAddonUpdates() return stats ~= nil end
	C_Timer.NewTicker(FIND_EVERY, ns.Profiled("Find found frames", function()
		if findThread or not (ns.db.smartFindBackground and ns.db.handleAddonFrames) or InCombatLockdown() then
			return
		end
		if not checked and ns.CheckAddonUpdates() then return end
		local new = ns.NewAddons()
		if #new > 0 then
			findThread = coroutine.create(Look)
			local ok, err = coroutine.resume(findThread, new)
			if not ok then
				ns.Log("guess", "background look failed: " .. tostring(err))
				findThread = nil
			elseif coroutine.status(findThread) ~= "dead" then
				ns.SetOnUpdate(driver, Resume)
			else
				findThread = nil
			end
		end
	end))
end)

-- /cine debug guess <frame>: why the guesser lists a frame or passes it by.
function ns.ExplainGuess(name)
	local function Say(text)
		ns.Print(("guess %s: %s"):format(name, text)) -- (printed lines go in the log too)
	end
	local frame = _G[name]
	if type(frame) ~= "table" or type(frame.GetObjectType) ~= "function" then
		Say("no frame by that name")
		return
	elseif IsForbidden(frame) then
		Say("forbidden: off limits")
		return
	end
	local function Label(other)
		if IsForbidden(other) then
			return "(forbidden)"
		end
		return (other:GetName() or other:GetDebugName()) .. (ns.Flag(other:IsShown()) and "" or " (hidden)")
	end
	local chain, parent = {}, frame:GetParent()
	while parent and #chain < 6 do
		chain[#chain + 1] = Label(parent)
		if parent == UIParent or IsForbidden(parent) then
			break
		end
		parent = parent:GetParent()
	end
	Say("parents: " .. (#chain > 0 and table.concat(chain, " < ") or "none"))
	-- (Looked at: UIParent's own frames, and what's just inside the big,
	-- unsized or unnamed ones.)
	local holder = frame:GetParent()
	local looked = holder == UIParent
	if not looked and holder and not IsForbidden(holder) and holder:GetParent() == UIParent then
		local _, _, width, height = Rect(holder)
		local area = width and width * height or 0
		looked = area <= 0 or area > UIParent:GetWidth() * UIParent:GetHeight() * HOLDER_SHARE
			or not holder:GetName()
	end
	Say(looked and "looked at: yes" or "looked at: no (only UIParent's frames, and what's just inside the big, "
		.. "unsized or unnamed ones, are)")
	local left, bottom, width, height = Rect(frame)
	local alpha = frame:GetAlpha()
	Say(("shown=%s visible=%s alpha=%s size=%s at %s strata=%s"):format(tostring(ns.Flag(frame:IsShown())),
		tostring(ns.Flag(frame:IsVisible())), Plain(alpha) and ("%.2f"):format(alpha) or "secret",
		width and ("%dx%d"):format(width, height) or "?", left and ("%d,%d"):format(left, bottom) or "?",
		frame:GetFrameStrata()))
	local game, source = GlobalSource(name)
	local owner, how = NamedOwner(frame, name)
	Say(("whose: %s (%s); made by %s; named after %s; global by %s"):format(tostring(owner), tostring(how),
		tostring(madeBy[frame] or "? (before Cinematic loaded, or not on UIParent then)"),
		tostring(NamedAfter(name)), game and "the game" or tostring(source)))
	-- (And what a look now makes of it.)
	local now = "no"
	for addon, entry in pairs(Collect().byAddon) do
		for _, item in ipairs(entry.frames) do
			if item.name == name then
				now = ("yes, under %s, row %s (%s)"):format(addon, item.row, item.why)
			end
		end
	end
	Say("a look now finds it: " .. now)
	local found = ns.db.foundFrames[name]
	Say(("faded by Cinematic %s; window %s (by name %s); draws something %s; a supported row takes it %s; "
		.. "kept shown by you %s; listed %s"):format(tostring(ns.IsFaded(frame)),
		tostring(ns.IsWindow(frame, name)), tostring(NamedLikeWindow(name)), tostring(Draws(frame, 2)),
		tostring(Covered(frame, name)),
		tostring(ns.db.ignoredFrames[name] or false),
		found and (found.dismissed and "no (taken off)" or found.byName and "yes (by name)" or "yes") or "no"))
end

-- Smart Find for a while (the Find frames tab's button): a look once a
-- second, onTick after each (and once more as it ends) for the tab's
-- countdown and list.
ns.SMART_FIND_SECONDS = 15
local run -- { ticker, left, onTick, paused } while on

function ns.SmartFindLeft()
	return run and run.left or nil
end

-- Whether a fight holds the clock (frames can't be read in combat).
function ns.SmartFindPaused()
	return run and run.paused or false
end

function ns.StopSmartFind()
	if not run then
		return
	end
	run.ticker:Cancel()
	local onTick = run.onTick
	run = nil
	if onTick then onTick() end
end

function ns.StartSmartFind(onTick)
	ns.StopSmartFind()
	run = { left = ns.SMART_FIND_SECONDS, onTick = onTick }
	ns.FindFoundFrames()
	ns.FindNamedFrames()
	run.ticker = C_Timer.NewTicker(1, function()
		if not run then return end
		-- (a fight holds the clock: nothing can be read in one, so the time isn't spent)
		run.paused = InCombatLockdown() and true or false
		if not run.paused then
			run.left = run.left - 1
			ns.FindFoundFrames()
		end
		if run.left <= 0 then
			ns.StopSmartFind()
		elseif run.onTick then
			run.onTick()
		end
	end)
	if onTick then onTick() end
end

-- Frame hider (Visions/FrameHider.lua; offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/framehider.lua < /dev/null
--   * the starting list (Cast bar, Profession window), Add, Remove, Reset, kept in db.hiderSets;
--   * Hide sets alpha 0 on the listed frames, again each call (the game puts the cast bar back to full);
--     Release puts them back: a window at the alpha it had, only if it is still 0; the cast bar through its row;
--   * two owners on one frame: it comes back after the last lets go;
--   * a window that is not open is left alone; a frame that does not exist is skipped;
--   * an alpha that reads secret (B251): held at 0 and put back as it was, never compared;
--   * the search: labels and names, what is on screen first, not what is already listed, a global name typed in full.
-- PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212 431
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local function RunClient(client)
	print("== " .. client)
	CinematicDB = nil
	local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
	local H = ns.FrameHider
	if not H then Check("Frame hider loaded", false) return end
	local db = ns.GetDB()
	db.hiderSets = nil
	local function Stand(name, alpha, shown)
		local f = { alpha = alpha, shown = shown ~= false, hides = 0 }
		function f:SetAlpha(a) self.alpha = a end
		function f:GetAlpha() return self.alpha end
		function f:Hide() self.shown = false self.hides = self.hides + 1 end
		function f:IsShown() return self.shown end
		_G[name] = f
		return f
	end
	local reapplied = 0
	local bar, win = Stand("PlayerCastingBarFrame", 1), Stand("ProfessionsFrame", 0.8)
	ns.ReapplyCastBar = function(f) if f == bar then reapplied = reapplied + 1 end end -- (the other bars are the load's stand-ins)

	-- a share, and an owner's keys kept as settings (Teleport Vision's, 2026-12-24)
	local tip = GameTooltip
	local tipAlpha = 1
	rawset(tip, "SetAlpha", function(_, a) tipAlpha = a end)
	rawset(tip, "GetAlpha", function() return tipAlpha end)
	db.teleportVisionHideCast, db.teleportVisionFadeTooltip = true, false
	Check("Teleport: its list is its settings", #H.ListOf("teleport") == 1 and H.Has("teleport", "castbar"))
	Check("Teleport: the same table while nothing changes", H.ListOf("teleport") == H.ListOf("teleport"))
	H.Add("teleport", "tooltip")
	Check("Teleport: adding the tooltip is its setting, not the account's list",
		db.teleportVisionFadeTooltip == true and db.hiderSets == nil)
	H.Hide("teleport", 0.5)
	Check("Teleport: half way", bar.alpha == 0.5 and tipAlpha == 0.5, bar.alpha .. " " .. tipAlpha)
	H.Hide("craft")
	H.Hide("teleport", 0.25)
	Check("two owners: the lower share", bar.alpha == 0 and tipAlpha == 0.25, bar.alpha .. " " .. tipAlpha)
	H.Release("craft")
	H.Hide("teleport", 0.25)
	Check("one let go: the other's share", bar.alpha == 0.25, bar.alpha)
	H.Release("teleport")
	Check("Teleport: both back", bar.alpha == 1 and tipAlpha == 1 and not H.Held(), bar.alpha .. " " .. tipAlpha)
	H.Add("teleport", "bags")
	Check("Teleport: a frame of the player's own", #H.ListOf("teleport") == 3 and #db.hiderSets.teleport == 1)
	H.Reset("teleport")
	Check("Teleport: Reset", #H.ListOf("teleport") == 2 and H.IsDefault("teleport"))
	db.hiderSets, reapplied, bar.shown, win.alpha = nil, 0, true, 0.8

	-- the lists
	local list = H.ListOf("craft")
	Check("the starting list: Cast bar, Profession window", #list == 2 and list[1] == "castbar" and list[2] == "profession" and H.IsDefault("craft"))
	Check("a key's label", H.LabelOf("castbar") == ns.L["Cast bar"] and H.LabelOf("SomeFrame") == "SomeFrame")
	Check("nothing saved until it is changed", db.hiderSets == nil)
	Check("Add: a new key goes on the end", H.Add("craft", "bags") and #H.ListOf("craft") == 3 and not H.IsDefault("craft"))
	Check("Add: kept in the saved settings, the starting list copied first", db.hiderSets and db.hiderSets.craft[1] == "castbar" and db.hiderSets.craft[3] == "bags")
	Check("Add: the same key twice is refused", H.Add("craft", "bags") == false and #H.ListOf("craft") == 3)
	Check("Remove", H.Remove("craft", "bags") and #H.ListOf("craft") == 2 and H.IsDefault("craft"))
	Check("Remove: a key not there", H.Remove("craft", "bags") == false)
	H.Remove("craft", "castbar")
	Check("Remove: an emptied list stays empty (not the starting one)", #H.ListOf("craft") == 1 and H.Has("craft", "profession"))
	H.Remove("craft", "profession")
	Check("the empty list hides nothing", (function() H.Hide("craft") return bar.alpha == 1 and win.alpha == 0.8 and not H.Held("craft") end)())
	H.Reset("craft")
	Check("Reset: the starting list again, nothing saved for it", H.IsDefault("craft") and #H.ListOf("craft") == 2 and (db.hiderSets == nil or db.hiderSets.craft == nil))

	-- holding
	H.Hide("craft")
	Check("Hide: the bar and the window go to 0", bar.alpha == 0 and win.alpha == 0, bar.alpha .. " " .. win.alpha)
	Check("Hide: held", H.Held("craft") and H.Held())
	bar:SetAlpha(1)
	H.Hide("craft")
	Check("Hide again: the bar the game put back is hidden again", bar.alpha == 0)
	H.Release("craft")
	Check("Release: the window at the alpha it had, the bar full and hidden (idle), put through its row",
		win.alpha == 0.8 and bar.alpha == 1 and bar.shown == false and reapplied == 1, win.alpha .. " " .. bar.alpha .. " " .. reapplied)
	Check("Release: nothing held", not H.Held("craft") and not H.Held())
	H.Release("craft")
	Check("Release twice: nothing more happens", reapplied == 1)
	-- put back only if it is still 0
	bar.shown = true
	H.Hide("craft")
	win.alpha = 0.5 -- (something else set it since)
	H.Release("craft")
	Check("Release: a frame someone else changed is left as they set it", win.alpha == 0.5, tostring(win.alpha))
	win.alpha = 0.8
	-- a window that is not open
	win.shown = false
	H.Hide("craft")
	Check("a closed window is left alone (not held)", win.alpha == 0.8)
	H.Release("craft")
	win.shown = true
	-- a frame that is not there
	H.Add("craft", "NoSuchFrameAnywhere")
	local ok = pcall(H.Hide, "craft")
	Check("a missing frame is skipped", ok)
	H.Release("craft")
	H.Reset("craft")
	-- two owners on one frame
	H.Register("other", { "profession" }, "Other")
	H.Hide("craft")
	H.Hide("other")
	Check("two owners: held by both", win.alpha == 0)
	H.Release("craft")
	Check("two owners: the first lets go, the window stays hidden", win.alpha == 0, tostring(win.alpha))
	H.Release("other")
	Check("two owners: the last lets go, it comes back", win.alpha == 0.8, tostring(win.alpha))
	-- a frame the player added by name
	local mine = Stand("CinematicMyFrame", 0.6)
	H.Add("craft", "CinematicMyFrame")
	H.Hide("craft")
	Check("a frame added by its global name is hidden", mine.alpha == 0)
	H.Release("craft")
	Check("...and put back", mine.alpha == 0.6)
	H.Reset("craft")

	-- an alpha that reads secret (B251). Lua 5.1 lets a table be compared with ==, so a secret read must go through
	-- issecretvalue before the next read, or it counts as missed.
	local function Bad() error("a secret number value", 2) end
	local SECRET = setmetatable({}, { __lt = Bad, __le = Bad, __sub = Bad, __mul = Bad, __add = Bad, __unm = Bad })
	local wasSecret, unchecked = issecretvalue, 0
	issecretvalue = function(v)
		if rawequal(v, SECRET) then unchecked = 0 return true end
		return false
	end
	-- (As the game: once set from a secret it reads secret for good; real: what is on screen.)
	local function Sticky(name, real)
		local f = Stand(name, 1)
		f.real, f.sticky, f.missed = real, true, 0
		function f:GetAlpha()
			if not self.sticky then return self.real end
			if unchecked > 0 then self.missed = self.missed + 1 end
			unchecked = 1
			return SECRET
		end
		function f:SetAlpha(a)
			if rawequal(a, SECRET) then self.real, self.gotSecret = real, true else self.real = a end
		end
		return f
	end
	local function Try(fn, ...) local fine, err = pcall(fn, ...) return fine, tostring(err) end
	local hurt = Sticky("CinematicMyFrame", 0.7)
	H.Add("teleport", "CinematicMyFrame")
	local fine, err = Try(H.Hide, "teleport", 0.9)
	Check("secret alpha: hidden without an error, at 0 from the start", fine and hurt.real == 0, err .. " " .. tostring(hurt.real))
	fine, err = Try(H.Hide, "teleport", 0.4)
	Check("secret alpha: again, still 0", fine and hurt.real == 0, err)
	fine, err = Try(H.Release, "teleport")
	Check("secret alpha: the same alpha given back", fine and hurt.gotSecret and hurt.real == 0.7 and not H.Held(), err)
	ns.NO_SECRET_ALPHA.CinematicMyFrame = true
	hurt.GetName = function() return "CinematicMyFrame" end
	hurt.gotSecret = nil
	fine, err = Try(function() H.Hide("teleport", 0.5) H.Release("teleport") end)
	Check("secret alpha: never handed to a frame whose addon does math on it", fine and not hurt.gotSecret and hurt.real == 1, err)
	ns.NO_SECRET_ALPHA.CinematicMyFrame = nil
	local turns = Sticky("CinematicMyFrame", 0.8)
	turns.sticky = false
	fine, err = Try(H.Hide, "teleport", 0.5)
	turns.sticky = true -- (a curve drew it mid-cast)
	local fine2, err2 = Try(H.Hide, "teleport", 0.25)
	Check("an alpha turned secret mid-cast: still faded", fine and fine2 and math.abs(turns.real - 0.2) < 0.001, err .. " " .. err2)
	fine, err = Try(H.Release, "teleport")
	Check("...and put back", fine and turns.real == 0.8, err .. " " .. tostring(turns.real))
	turns.IsShown = function() return SECRET end
	fine, err = Try(H.Hide, "teleport", 0)
	Check("a frame that won't say if it's shown: held", fine and turns.real == 0, err)
	H.Release("teleport")
	H.Reset("teleport")
	reapplied = 0
	local cast = Sticky("PlayerCastingBarFrame", 1)
	bar, cast.casting = cast, true
	fine, err = Try(H.Hide, "teleport", 0.9)
	Check("the cast bar, secret alpha: at 0", fine and cast.real == 0, err)
	fine, err = Try(H.Release, "teleport")
	Check("the cast bar, secret alpha: back at full, through its row", fine and cast.real == 1 and reapplied == 1 and cast.shown, err)
	Check("every secret read was asked about before the next", hurt.missed + turns.missed + cast.missed == 0,
		hurt.missed + turns.missed + cast.missed)
	issecretvalue = wasSecret

	-- the search
	local function Keys(q) local out = {} for _, r in ipairs(H.Search("craft", q)) do out[#out + 1] = r.key end return table.concat(out, ",") end
	Check("search: nothing typed, nothing listed", #H.Search("craft", "") == 0 and #H.Search("craft", "  ") == 0)
	Stand("ContainerFrame1", 1, true)
	Stand("BankFrame", 1, false)
	local r = H.Search("craft", "ba")
	Check("search: a word of the label (Bags, Bank) and one on screen is told so", Keys("bag") == "bags" and r[1] and r[1].group == ns.L["On screen now"],
		Keys("bag") .. " " .. tostring(r[1] and r[1].group))
	local bank = H.Search("craft", "bank")[1]
	Check("search: a window that is not open is a game window", bank and bank.key == "bank" and bank.group == ns.L["Game windows"], tostring(bank and bank.group))
	Check("search: what is on the list is not offered", Keys("cast") == "" and Keys("profession") == "")
	Check("search: a global name typed in full", Keys("CinematicMyFrame") == "CinematicMyFrame")
	Check("search: a name that is not a frame finds nothing", Keys("NoSuchFrameAnywhere") == "", Keys("NoSuchFrameAnywhere"))
	Check("search: at most the number asked for", #H.Search("craft", "a", 2) <= 2)
	Stand("PlayerFrame", 1, true)
	Check("search: a Standard Frames row by its label, on screen", Keys("player frame") == "row:player", Keys("player frame"))

	-- the picker: a click takes the frame under the mouse and brings the page back; a fight ends it, page left closed
	local opened, inFight, openWas, lockWas = 0, false, ns.OpenOptions, InCombatLockdown
	ns.OpenOptions = function() opened = opened + 1 end
	InCombatLockdown = function() return inFight end
	H.Pick("craft")
	local picker = _G.CinematicHiderPicker
	local onEvent = picker and picker:GetScript("OnEvent")
	Check("pick: on", H.Picking() and onEvent ~= nil)
	inFight = true
	onEvent(picker, "PLAYER_REGEN_DISABLED")
	Check("pick: a fight starting ends it, the settings stay closed", not H.Picking() and opened == 0, opened)
	H.Pick("craft")
	Check("pick: not started in a fight", not H.Picking())
	inFight = false
	H.Pick("craft")
	picker.over = "ProfessionsFrame"
	local before = #H.ListOf("craft")
	onEvent(picker, "GLOBAL_MOUSE_DOWN", "LeftButton")
	Check("pick: a click ends it", not H.Picking() and #H.ListOf("craft") >= before)
	ns.OpenOptions, InCombatLockdown = openWas, lockWas
	print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
end

-- The labels in the player's language (B155: read as the file loads, before the language is known).
local function InGerman()
	print("== forever, German")
	local ns = dofile("Tools/offline/load.lua")("forever", "Cinematic.toc", function() CinematicDB = { language = "deDE" } end)
	local want = ns.L["Cast bar"]
	Check("German is on", want ~= "Cast bar", want)
	Check("a frame's label is German", ns.FrameHider.LabelOf("castbar") == want, ns.FrameHider.LabelOf("castbar"))
end

RunClient("forever")
RunClient("retail")
InGerman()
os.exit(fails == 0 and 0 or 1)
-- luacheck: pop

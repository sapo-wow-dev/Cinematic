-- ForeverFaces' ready recipe (Tools/addon-kit/addons/ForeverFaces.md) and /cine debug
-- foreverfaces (dev copy only; ledger Tools/tests/foreverfaces.md): its 3D portraits sit
-- inside the game's unit frames, unnamed, so the page's scan can't list them; what a
-- player reported (2026-12-24) is that they stay up when the unit frame fades.
--   chain  the player frame hidden by its row: the 3D portrait's alpha up its parents
--          (every one named with its alpha and whether it ignores its parent's), then back;
--          first, every 3D portrait in the unit frames (party and boss too, when up) followed
--   target the same on the target frame, after one click on Target yourself
-- Into CinematicDB.foreverFacesSupportTestLog.
local _, ns = ...
local ADDON = "ForeverFaces"

local function Plain(value)
	return type(value) == "number" and not (issecretvalue and issecretvalue(value)) and value or nil
end
local function Settings()
	local db = rawget(_G, "ForeverFacesDB")
	return type(db) == "table" and db or nil
end

-- The game's portrait texture on a frame, then the 3D models its parent holds (the addon's:
-- unnamed PlayerModel children of the texture's parent).
local function PortraitOf(frame)
	local holder = frame and (frame.PlayerFrameContainer or frame.TargetFrameContainer)
	local texture = holder and (holder.PlayerPortrait or holder.Portrait)
	return texture or rawget(_G, frame and frame:GetName() == "PlayerFrame" and "PlayerPortrait" or "TargetFramePortrait")
end
local function ModelsOf(texture)
	local out, host = {}, texture and texture:GetParent()
	if not host then return out, host end
	for _, child in ipairs({ host:GetChildren() }) do
		if child.GetObjectType and child:GetObjectType() == "PlayerModel" then out[#out + 1] = child end
	end
	return out, host
end
local function Say(frame)
	local ok, name = pcall(function() return frame:GetName() or frame:GetDebugName() end)
	return ok and tostring(name) or "?"
end

ns.TestKit.DefineAddonReady(ADDON, {
	about = "its 3D portrait on your player frame",
	ready = function()
		local db = Settings()
		if not db then return false, "its saved table isn't there" end
		if db.enabled == false then return false, "it is turned off (type /ff)" end
		local texture = PortraitOf(rawget(_G, "PlayerFrame"))
		local models = ModelsOf(texture)
		for _, model in ipairs(models) do
			if ns.Flag(model:IsShown()) then return true end
		end
		return false, "no 3D model shows on your player frame yet"
	end,
	make = function(r) r:Sleep(0.5) end,
	putBack = function() return nil end,
	guide = { "If its portraits are off, type /ff and turn them on" },
})

local function Force(r, key, state)
	local force = ns.db.frameForce
	if not force then
		force = {}
		ns.db.frameForce = force
	end
	r:Keep("force:" .. key, force[key] == nil and "unset" or force[key])
	force[key] = state
	if ns.db.frameForceAt then ns.db.frameForceAt[key] = state and GetTime() or nil end
	ns.RefreshFrameForce()
end

-- spec: the game frame, its fade row and what to call it. The player's runs by itself; the
-- target's needs one click (Target yourself), your own portrait then shows on it too.
local function Chain(r, spec)
	local who = spec.who
	if not ns.AddonUp(ADDON) then
		-- (Runs 51 and 52 skipped on the wrong character: the skip says whose.)
		return r:Skip(("ForeverFaces isn't loaded on %s, level %s: log in on the character that has it"):format(
			tostring(UnitName("player")), tostring(UnitLevel("player"))))
	end
	if not r:AddonReady(ADDON) then return end
	if InCombatLockdown() then return r:Fail("in a fight") end
	if spec.needsTarget and not ns.Flag(UnitExists("target")) then
		r:WaitFor("Click Target yourself", { check = function() return ns.Flag(UnitExists("target")) end,
			buttons = { { kind = "targetself" } } })
		r:Sleep(1) -- (its model loads once the unit is on the frame)
	end
	local frame = rawget(_G, spec.frame)
	if not frame then return r:Skip(spec.frame .. " isn't there") end
	-- Every 3D portrait in the unit frames (player, pet, target, focus, party, boss), as many as
	-- are up: each one followed by Cinematic, or a face that stays up round a faded frame.
	ns.BuildManagedList()
	local total, followed = ns.CountPortraitModels()
	r:Verdict(total == followed, ("every 3D portrait in the unit frames is followed (%d of %d)"):format(followed, total))
	local texture = PortraitOf(frame)
	local models, host = ModelsOf(texture)
	r:Log(("%s portrait texture alpha %s, its parent %s holds %d model(s)"):format(who,
		tostring(texture and Plain(texture:GetAlpha())), host and Say(host) or "none", #models))
	local model
	for _, each in ipairs(models) do
		if ns.Flag(each:IsShown()) then model = each break end
	end
	r:Verdict(model ~= nil, "a 3D model shows on the " .. who .. " frame")
	if not model then return end
	-- The first run read every alpha as nil, so what each read is gets said here: its type, and
	-- whether the game keeps it secret, with the number kept apart from the word.
	local function Read(walk, method)
		local fn = walk[method]
		if not fn then return "no " .. method end
		local ok, value = pcall(fn, walk)
		if not ok then return "error: " .. tostring(value):sub(1, 60) end
		local secret = issecretvalue and issecretvalue(value)
		if secret then return "secret" end
		return type(value) == "number" and ("%.2f"):format(value) or (type(value) .. " " .. tostring(value))
	end
	local function Dump(label)
		r:Log(label)
		local walk = model
		while walk do
			local ok, line = pcall(function()
				return ("  %s: alpha %s, effective %s, ignores parent alpha %s, shown %s, visible %s"):format(Say(walk),
					Read(walk, "GetAlpha"), Read(walk, "GetEffectiveAlpha"),
					tostring(walk.IsIgnoringParentAlpha and walk:IsIgnoringParentAlpha()),
					tostring(ns.Flag(walk:IsShown())), tostring(walk.IsVisible and ns.Flag(walk:IsVisible())))
			end)
			r:Log(ok and line or "  (unreadable frame)")
			walk = walk ~= UIParent and walk:GetParent() or nil
		end
		r:Log(("  the game's flat portrait: alpha %s, shown %s"):format(texture and Read(texture, "GetAlpha") or "none",
			tostring(texture and ns.Flag(texture:IsShown()))))
		r:Log(("  Cinematic: %s faded by us %s, row forced %s"):format(spec.frame,
			tostring(ns.IsFaded(frame)), tostring(ns.db.frameForce and ns.db.frameForce[spec.row])))
	end
	-- Who sets an alpha while the row hides the frame: SetAlpha on the model, its parent and the
	-- frame, each call noted (the value when the game lets us read it, and the file and line that
	-- made it). The hooks stay on those frames, so they only note while armed; the notes wait in a
	-- list and are logged by the test, not from inside the game's call.
	local armed, notes, last = false, {}, {} -- (last[label]: the latest value written: a number, or "secret")
	local function Watch(target, label)
		if not (target and target.SetAlpha) then return end
		hooksecurefunc(target, "SetAlpha", function(_, value)
			if not armed then return end
			last[label] = issecretvalue and issecretvalue(value) and "secret" or value
			if #notes >= 60 then return end
			local shown = issecretvalue and issecretvalue(value) and "secret" or tostring(value)
			local ok, where = pcall(debugstack, 2, 2, 0)
			where = ok and tostring(where):gsub("\n", " | "):gsub("Interface\\AddOns\\", ""):sub(1, 160) or "?"
			notes[#notes + 1] = ("%s SetAlpha(%s) from %s"):format(label, shown, where)
		end)
	end
	Watch(model, "model")
	Watch(model:GetParent(), "its parent")
	Watch(frame, spec.frame)
	Watch(texture, "flat portrait")
	local function Flush(label)
		r:Log(label .. " " .. #notes .. " call(s)")
		for _, line in ipairs(notes) do r:Log("    " .. line) end
		notes = {}
	end
	r:Shot("ForeverFaces: " .. who .. " frame up", { before = 0.3 })
	Dump("up:")
	r:Verdict(ns.ModelFollowed(model), "Cinematic follows the 3D model (PortraitModels.lua found it)")
	armed = true
	Force(r, spec.row, "hide")
	-- No alpha to wait on, so a fixed wait for the fade to finish.
	r:Sleep(2)
	armed = false
	Flush("SetAlpha while the row hid the frame:")
	Dump(who .. " frame hidden by its row:")
	r:Verdict(ns.IsFaded(frame), "the " .. who .. " frame is on Cinematic's fade list")
	-- Our write onto the model comes from the frame's call, so it is a number we can read.
	local hid = last.model
	-- (The player frame fades to 0, the target frame to 0.05, so its mouse still finds it: run q1f61,
	-- last write 0.054. The face takes the frame's own alpha, so "hidden" is under 0.1.)
	r:Verdict(type(hid) == "number" and hid < 0.1, ("its 3D portrait is written down with the frame (last write %s)"):format(tostring(hid)))
	r:Shot("ForeverFaces: " .. who .. " frame hidden", { before = 0.3 })
	armed = true
	Force(r, spec.row, "show")
	-- (The player's fade in is slower than 1.5 s: 0.53 by then, run q1f61. Four seconds.)
	r:Sleep(4)
	armed = false
	Flush("SetAlpha while the row showed the frame again:")
	Dump("back up:")
	-- Back up: its own alpha again, which can be a secret one (what it read at the start).
	local up = last.model
	r:Verdict(up == "secret" or (type(up) == "number" and up > 0.95), ("its 3D portrait is back up (last write %s)"):format(tostring(up)))
	r:Shot("ForeverFaces: " .. who .. " frame back", { before = 0.3 })
	Force(r, spec.row, nil)
end
local PLAYER = { frame = "PlayerFrame", row = "player", who = "player" }
local TARGET = { frame = "TargetFrame", row = "target", who = "target", needsTarget = true }

ns.TestKit.Define({
	name = "foreverfaces",
	key = "foreverFacesSupportTest",
	title = "ForeverFaces support",
	about = "its 3D portrait fades with the player frame",
	needs = "Not in a fight",
	gamepad = false,
	settings = {},
	files = { "Dev/ForeverFacesSupportTest.lua" },
	context = function() return "ForeverFaces loaded " .. tostring(ns.AddonUp(ADDON)) end,
	putBack = function(extra)
		local force, said = ns.db.frameForce, nil
		for key, value in pairs(extra) do
			local row = type(key) == "string" and key:match("^force:(.+)")
			if row and force then
				if value == "unset" then force[row] = nil else force[row] = value end
				if ns.db.frameForceAt then ns.db.frameForceAt[row] = nil end
				said = "its rows"
			end
		end
		ns.BumpSettings()
		ns.BuildManagedList()
		ns.RefreshFrameForce()
		return said
	end,
	steps = {
		-- Runs 51 and 52 found it switched off for the character the game was on (ForeverFaces was
		-- off in every character's list at 12:08 on 2026-12-24): when it isn't loaded, the test
		-- switches it on itself, alone with Cinematic (solo), after one Reload; the last step
		-- puts the list back.
		{ key = "load", title = "ForeverFaces alone with Cinematic", seconds = 60, run = function(r)
			if ns.AddonUp(ADDON) then return r:Log("ForeverFaces is loaded already: left as it is") end
			if not ns.SoloAddons then return r:Abort("no solo here") end
			if type(CinematicDB.soloAddons) == "table" then
				r:Log("solo already on for " .. table.concat(CinematicDB.soloAddons.keep or {}, ", ") .. ": put back first")
				ns.SoloAddons("off", true)
			end
			ns.SoloAddons(ADDON, true)
			if type(CinematicDB.soloAddons) ~= "table" then return r:Abort("ForeverFaces isn't installed on this client") end
			CinematicDB.foreverFacesSolo = true
			r:WaitFor("Click Reload: ForeverFaces alone with Cinematic", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end },
		{ key = "chain", title = "the player frame hidden: its 3D portrait", handsOff = true, seconds = 30,
			run = function(r) Chain(r, PLAYER) end },
		-- (One click: Target yourself. Your own face then shows on the target frame, a second
		-- portrait of the same kind in a different frame.)
		{ key = "target", title = "the target frame hidden: its 3D portrait", seconds = 60,
			run = function(r) Chain(r, TARGET) end },
		{ key = "back", title = "your addon list back", run = function(r)
			if not CinematicDB.foreverFacesSolo then return r:Log("solo wasn't set by this test") end
			CinematicDB.foreverFacesSolo = nil
			ns.SoloAddons("off", true)
			r:WaitFor("Click Reload: your addons back", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end },
	},
})

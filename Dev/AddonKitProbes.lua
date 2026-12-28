-- The addon kit's probes (Dev/AddonKit.lua): each reads how one of our
-- features behaves on the game frame it uses. Dev copy only. One area per
-- block; step 4 of Tools/addon-kit-plan.md fills the rest in.
local _, ns = ...
local Probe = ns.AddonKit.Probe

-- Every page switch above a setting on, for the probe's run (the switch tree:
-- a page off turns all of it off).
local function SwitchesOn(r, switch)
	while switch do
		r:With(switch, true)
		switch = ns.PageSwitchOf(switch)
	end
end

local function Call(object, method, ...)
	if type(object) ~= "table" then return nil end
	local fn = object[method]
	if type(fn) ~= "function" then return nil end
	local ok, a = pcall(fn, object, ...)
	if not ok then return "error" end
	return a
end
local function Round(value)
	if type(value) ~= "number" or (issecretvalue and issecretvalue(value)) then return value end
	return math.floor(value * 100 + 0.5) / 100
end
local function Family(name) return (name:gsub("%d+", "#")) end

-- Generated probes ------------------------------------------------------------
-- Made from the code's own lists when the probes run, so a row, link part,
-- hook or conflict added later is probed with nothing written here (part G).

-- Every game frame a Standard Frames row fades (ns.COMBAT_SHOW): there, up,
-- seen, its alpha with CineMode off, its parent, refusing addon code. An
-- addon that hides, replaces or reparents one shows here, and its Support
-- file says so (ns.AddonKitExpect(addon, "frame.<row>", "<Frame>.shown", ...),
-- or "frame.*" for a whole UI).
local function FrameProbes()
	local done = {}
	for _, item in ipairs(ns.COMBAT_SHOW or {}) do
		local names = {}
		for _, name in ipairs(item.frames or {}) do
			if type(name) == "string" and not name:find("^Cinematic") then names[#names + 1] = name end
		end
		if item.key and #names > 0 and not done[item.key] then
			done[item.key] = true
			local touches, seen = {}, {}
			for _, name in ipairs(names) do
				local family = Family(name)
				if not seen[family] then seen[family] = true touches[#touches + 1] = family end
			end
			Probe({
				id = "frame." .. item.key:gsub("[^%w_]", "_"), v = 1, generated = true, touches = touches,
				about = "the game frames the " .. item.key .. " row fades: there, up, seen, alpha, parent",
				run = function(r)
					for _, name in ipairs(names) do
						local frame = _G[name]
						local exists = type(frame) == "table" and Call(frame, "GetObjectType") ~= nil
						r:Set(name .. ".exists", exists)
						if exists then
							r:Set(name .. ".shown", Call(frame, "IsShown"))
							r:Set(name .. ".visible", Call(frame, "IsVisible"))
							r:Set(name .. ".alpha", Round(Call(frame, "GetAlpha")))
							r:Set(name .. ".forbidden", Call(frame, "IsForbidden"))
							local parent = Call(frame, "GetParent")
							r:Set(name .. ".parent", type(parent) == "table" and (Call(parent, "GetName") or "unnamed") or "none")
						end
					end
				end,
			})
		end
	end
end

-- Each frame link part (UI/FrameLinks.lua): whose frame it uses and why.
local function LinkProbes()
	for _, group in ipairs(ns.LINK_GROUPS or {}) do
		for _, part in ipairs(group.parts or {}) do
			Probe({
				id = "link." .. part.key, v = 1, generated = true, touches = {},
				about = "frame link " .. part.key .. ": the game's own frame, or which addon's",
				run = function(r)
					local who, why = ns.LinkResolve(part.key)
					r:Set("owner", who or "game")
					r:Set("why", why or "none")
				end,
			})
		end
	end
end

-- Each game function and method our code hooks (Dev/AddonKitTouches.lua, made
-- by touchpoints.py --update): still the one we hooked, as at login. An addon
-- that puts its own in its place after our hook silently drops our hook.
local hookSnapshot
local CAMERA_DIAG = { CameraZoomIn = true, CameraZoomOut = true, SetView = true, ResetView = true }
local hookChangedAt = {}
local function HookTarget(hook)
	local target = _G[hook.target]
	if hook.method then
		if type(target) ~= "table" then return nil end
		return target[hook.method]
	end
	return target
end
local function HookProbes()
	for _, hook in ipairs(ns.AddonKit.HOOKS or {}) do
		local id = "hook." .. (hook.target .. (hook.method and ("." .. hook.method) or "")):gsub("[^%w_.]", "_")
		if not ns.AddonKit.byId[id] then
			Probe({
				id = id, v = 1, generated = true, touches = { hook.point },
				about = "our hook on " .. hook.target .. (hook.method and (":" .. hook.method) or "") .. " still in place",
				run = function(r)
					local now = HookTarget(hook)
					local was = hookSnapshot and hookSnapshot[hook]
					r:Set("state", now == nil and "gone" or (was == nil and "new") or (now == was and "same") or "replaced")
				end,
			})
		end
	end
end
-- Every touch point (Dev/AddonKitTouches.lua): a frame's state, or a function
-- or table still the same one as at login. A family (ChatFrame#) on its
-- members 1-20: how many there are, and the first one's state.
local touchSnapshot = {}
local function Member(point, i) return _G[(point:gsub("#", tostring(i)))] end
local function TouchProbes()
	for _, point in ipairs(ns.AddonKit.TOUCHES or {}) do
		Probe({
			id = "touch." .. point:gsub("[^%w_]", "_"), v = 1, generated = true, touches = { point },
			about = "touch point " .. point .. ": the frame's state, or the global the same as at login",
			run = function(r)
				local family = point:find("#") ~= nil
				local first = family and Member(point, 1) or _G[point]
				if family then
					local n = 0
					for i = 1, 20 do if Member(point, i) ~= nil then n = n + 1 end end
					r:Set("members", n)
				end
				local kind = type(first)
				local isFrame = kind == "table" and Call(first, "GetObjectType") ~= nil
				r:Set("kind", isFrame and "frame" or kind)
				if isFrame then
					r:Set("shown", Call(first, "IsShown"))
					r:Set("visible", Call(first, "IsVisible"))
					r:Set("alpha", Round(Call(first, "GetAlpha")))
					r:Set("forbidden", Call(first, "IsForbidden"))
					local parent = Call(first, "GetParent")
					r:Set("parent", type(parent) == "table" and (Call(parent, "GetName") or "unnamed") or "none")
				end
				if not isFrame and first ~= nil then
					local was = touchSnapshot[point]
					r:Set("sameAsLogin", was == nil and "new" or (was == first and "same") or "replaced")
				end
			end,
		})
	end
end
local login = CreateFrame("Frame")
login:RegisterEvent("PLAYER_LOGIN")
login:SetScript("OnEvent", function()
	hookSnapshot = {}
	for _, hook in ipairs(ns.AddonKit.HOOKS or {}) do hookSnapshot[hook] = HookTarget(hook) end
	for _, point in ipairs(ns.AddonKit.TOUCHES or {}) do
		local first = point:find("#") and Member(point, 1) or _G[point]
		if first ~= nil then touchSnapshot[point] = first end
	end
	-- Who replaces the camera functions after login (2026-12-21, the baseline
	-- stage reads them "replaced", the addon stage "same"): the first moment
	-- each one differs from the login one, for diag.camerahooks below.
	for _, label in ipairs({ "login+0s", "login+2s", "login+10s", "login+30s" }) do
		local wait = tonumber(label:match("%+(%d+)s")) or 0
		C_Timer.After(wait, function()
			for _, hook in ipairs(ns.AddonKit.HOOKS or {}) do
				if CAMERA_DIAG[hook.target] and not hookChangedAt[hook] and HookTarget(hook) ~= hookSnapshot[hook] then
					hookChangedAt[hook] = label
				end
			end
		end)
	end
end)

-- Diagnosis: the four camera functions. Owned, so it is never a difference:
-- when each first differed from its login one (before the first probe, or at
-- which timer), and where the current one is defined if the game lets us ask.
Probe({
	id = "diag.camerahooks", v = 1, owned = true, touches = { "UIParent" },
	about = "when the camera functions stopped being the login ones, and by what",
	run = function(r)
		for _, hook in ipairs(ns.AddonKit.HOOKS or {}) do
			if CAMERA_DIAG[hook.target] then
				local now = HookTarget(hook)
				local was = hookSnapshot and hookSnapshot[hook]
				local info = type(now) == "function" and debug and debug.getinfo and debug.getinfo(now, "S")
				r:Set(hook.target .. ".same", now == was)
				r:Set(hook.target .. ".firstDiffered", hookChangedAt[hook] or "not by login+30s")
				r:Set(hook.target .. ".source", info and (tostring(info.short_src) .. ":" .. tostring(info.linedefined)) or "unknown")
			end
		end
	end,
})

-- The addons' own rows: each Addon Conflicts row (theirs on, the pick) and
-- each feature that stands aside for an addon. Owned: rows the baseline
-- lacks are the addon's own, not differences.
Probe({
	id = "addons.conflicts", v = 1, owned = true, touches = { "UIParent" },
	about = "every Addon Conflicts row: is theirs on, and what's picked",
	run = function(r)
		for _, row in ipairs(ns.CONFLICTS or {}) do
			r:Set(row.id:gsub("[^%w_.:]", "_") .. ".theirs", ns.ConflictTheirsOn(row))
			r:Set(row.id:gsub("[^%w_.:]", "_") .. ".pick", (ns.ConflictPick(row)))
		end
	end,
})
Probe({
	id = "addons.yields", v = 1, owned = true, touches = { "UIParent" },
	about = "every feature that can stand aside for an addon: does it now, and for whom",
	run = function(r)
		local features = {}
		for feature in pairs(ns.FEATURE_YIELDS or {}) do features[#features + 1] = feature end
		table.sort(features)
		for _, feature in ipairs(features) do
			r:Set(feature:gsub("[^%w_.:]", "_"), ns.FeatureYieldedTo(feature) or "ours")
		end
	end,
})

-- 3D portraits in the game's unit frames (PortraitModels.lua): a model we don't follow
-- stays up round a faded frame (EllesmereUI 2026-12-19, Forever 3D Portraits 2026-12-24).
-- Not owned: the baseline has none, so any left unfollowed is a difference.
Probe({
	id = "portraits.models", v = 1, touches = { "PlayerFrame", "TargetFrame", "PetFrame", "FocusFrame" },
	about = "3D portraits in the unit frames: how many are not followed by their frame's fade",
	run = function(r)
		local total, followed = ns.CountPortraitModels()
		r:Set("unfollowed", total - followed)
	end,
})

-- And in any frame we fade: one hidden now with a 3D model of its still drawn
-- (FadeDetached.lua takes them; Farmer's window, run qe48b). The kit's rows
-- stage hides each of the addon's rows and asks the same (ns.ModelsLeftUp).
Probe({
	id = "fade.models", v = 1, touches = { "PlayerFrame", "TargetFrame" },
	about = "3D models still drawn inside a frame Cinematic has hidden",
	run = function(r)
		local left = {}
		for _, entry in ipairs(ns.managed) do
			local alpha = Call(entry.frame, "GetEffectiveAlpha")
			if type(alpha) == "number" and not (issecretvalue and issecretvalue(alpha)) and alpha <= 0.05 then
				ns.ModelsLeftUp(entry.frame, 0, left)
			end
		end
		r:Set("still up", #left)
		if #left > 0 then r:Set("which", table.concat(left, ", ")) end
	end,
})

-- (Made once everything has loaded: rows, parts and hooks are all known then.)
function ns.AddonKit.MakeGenerated()
	if ns.AddonKit.generatedMade then return end
	ns.AddonKit.generatedMade = true
	FrameProbes()
	LinkProbes()
	HookProbes()
	TouchProbes()
end

-- The game's state, which some frames follow whatever addon is loaded: a pet
-- out shows the pet frame and bar, a vehicle its bar. diff.py marks such
-- frames' differences "can't tell" when this differs from the baseline's
-- (the first game run's pet frame, 2026-11-25), instead of a FAIL. A game
-- window open: the first baseline ran with Settings open (the Run all click),
-- and the game dims every micro button to half while it is, so two addons'
-- runs showed 15 differences neither made.
Probe({
	id = "context.state", v = 2, touches = { "UIParent" },
	about = "pet out, vehicle, mounted, in a group, in a fight, in an instance, Settings or the game menu open",
	run = function(r)
		local settings, menu = _G.SettingsPanel, _G.GameMenuFrame
		r:Set("window", (settings and settings:IsShown() or menu and menu:IsShown()) and true or false)
		r:Set("pet", UnitExists("pet") and true or false)
		r:Set("vehicle", UnitInVehicle and UnitInVehicle("player") and true or false)
		r:Set("mounted", IsMounted and IsMounted() and true or false)
		r:Set("group", IsInGroup and IsInGroup() and true or false)
		r:Set("combat", InCombatLockdown() and true or false)
		local inInstance = IsInInstance and IsInInstance()
		r:Set("instance", inInstance and true or false)
	end,
})

-- Chat ------------------------------------------------------------------------

-- Show just those messages: our copy of a new line, drawn where the game's
-- chat window sits. With another addon's chat window over it the copy lands
-- under theirs, two lines a message (DaylightUI, 2979131; EllesmereUI,
-- 0bd9803): with any chat addon, a message brings up its window instead.
Probe({
	id = "chat.linesOnly", v = 1,
	touches = { "ChatFrame#" }, settings = { "chatPeekLinesOnly" },
	about = "Show just those messages: copies drawn (game's chat) or the window brought up (another chat addon)",
	run = function(r)
		SwitchesOn(r, "handleChat")
		r:With("chatPeekLinesOnly", true)
		r:Set("chatIsDefault", ns.ChatIsDefault())
		r:Set("linesOnly", ns.ChatPeekLinesOnly())
		r:With("chatPeekLinesOnly", false)
		r:Set("linesOnlyWhenOff", ns.ChatPeekLinesOnly())
	end,
})

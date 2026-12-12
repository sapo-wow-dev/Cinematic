-- Cinematic: ActionBar Auras, your buffs and debuffs shown on the action
-- button of the spell they come from (a green or red square, the time left
-- and the stacks). It puts them on whichever bars you use: the game's, or
-- another addon's.
--
-- Its squares aren't in the buttons. They sit in two unnamed holders of its
-- own with no parent (one for you, one for your target), only placed over
-- the buttons, so a bar faded out left them floating. They follow the bars
-- here, with no row or setting of their own:
--  * both holders take the opacity of the bar that's up the most;
--  * with one bar up and another faded out, the faded one's squares are
--    switched off one by one and back on with it. What the addon itself asks
--    for meanwhile is kept, and given back.
-- A square's own opacity is never touched: in a fight the game refuses every
-- call on one (rule forever.aurabutton.forbidden-in-fights), while the
-- holders and their switches still work (forever.auracontainer.*).
local _, ns = ...
local L = ns.L

table.insert(ns.ADDON_NOTES, {
	addon = "ActionBarAuras", label = "ActionBar Auras",
	works = L["Follows your action bars"],
	about = L["Its squares on your action buttons fade and come back with the bar they're on."],
})

-- Squares switched in one frame at most. (Each costs about 0.12 ms and 10 KB:
-- run qbc5f. Six bars hidden at once would be 9 ms in one frame.)
local PER_FRAME = 12

ns.WhenAddonLoads("ActionBarAuras", function()
	if not _G.EnumerateFrames then return end
	local SEEN = ns.BAR_SEEN
	local holders = {} -- { frame, set = its own SetAuraSlotEnabled, want = { button name -> what the addon asked } }
	local barOf = {} -- button name -> its bar (false: on no bar Cinematic fades)
	local bars = {} -- { chain = the faded frames it's in, count = squares the addon wants on it, seen }
	local held = {} -- each chain's entries: only their fades count
	local off = {} -- button name -> true: switched off by us
	local free = { chain = {}, count = 0, seen = true } -- (the buttons on no such bar: always up)
	local version, newNames -- (of ns.managed as last read; a button not seen before)
	local due, alpha = false, 1
	local Soon

	-- How much of a bar is on the screen, as our own fades have it (a bar
	-- addon's own fade alone isn't one of ours, and never told to us).
	local function Drawn(bar)
		local drawn = 1
		for _, entry in ipairs(bar.chain) do drawn = drawn * (entry.applied or 1) end
		return drawn
	end

	-- The holders' opacity; whether a bar went out of sight or came back.
	local function Follow()
		local top, any = 0, false
		for _, bar in ipairs(bars) do
			local drawn = Drawn(bar)
			local seen = drawn >= SEEN
			if seen ~= bar.seen then
				bar.seen = seen
				Soon()
			end
			if bar.count > 0 then
				any = true
				if drawn > top then top = drawn end
			end
		end
		if not any then top = 1 end -- (nothing it wants up: as the addon has them)
		if top ~= alpha then
			-- (Refused, it's tried again with the next fade drawn, and never
			-- stops the fades themselves: this runs inside them.)
			local taken = true
			for _, holder in ipairs(holders) do
				taken = pcall(holder.frame.SetAlpha, holder.frame, top) and taken
			end
			if taken then alpha = top end
		end
	end

	-- Which bar each button is on: the nearest frame up from it that Cinematic
	-- fades, and any such frame that one is in.
	local function ReadBars()
		version, newNames = ns.managedVersion, nil
		local entryOf, byEntry = {}, {}
		for _, entry in ipairs(ns.managed) do entryOf[entry.frame] = entry end
		wipe(bars)
		wipe(held)
		free.count = 0
		bars[1] = free
		for name in pairs(barOf) do
			local bar
			local frame = _G[name]
			while type(frame) == "table" and frame ~= UIParent and frame.GetParent and ns.Reachable(frame) do
				local entry = entryOf[frame]
				if entry then
					if not bar then
						bar = byEntry[entry]
						if bar then break end
						bar = { chain = {}, count = 0 }
						byEntry[entry] = bar
						bars[#bars + 1] = bar
					end
					bar.chain[#bar.chain + 1] = entry
					held[entry] = true
				end
				if ns.Flag(frame.IsIgnoringParentAlpha and frame:IsIgnoringParentAlpha()) then break end
				frame = frame:GetParent()
			end
			bar = bar or free
			barOf[name] = bar
			for _, holder in ipairs(holders) do
				if holder.want[name] then bar.count = bar.count + 1 end
			end
		end
	end

	-- The squares of the bars out of sight off, the others' back on. With
	-- every bar out of sight nothing's switched: the holders are at 0.
	local function Switch()
		if alpha < SEEN then return end
		local left = PER_FRAME
		for name, bar in pairs(barOf) do
			local hide = not bar.seen
			if hide ~= (off[name] or false) then
				if left <= 0 then return Soon() end
				off[name] = hide or nil
				for _, holder in ipairs(holders) do
					if holder.want[name] then
						pcall(holder.set, holder.frame, name, not hide)
						left = left - 1
					end
				end
			end
		end
	end

	-- (The next frame, so bars fading together have all been drawn.)
	local Look = ns.Profiled("ActionBarAuras", function()
		due = false
		if newNames or version ~= ns.managedVersion then ReadBars() end
		Follow()
		Switch()
	end)
	function Soon()
		if due then return end
		due = true
		C_Timer.After(0, Look)
	end

	-- In place of the holder's own call, not hooked after it: hooked, each
	-- target change would switch every hidden square on and off again.
	local function Take(frame)
		local holder = { frame = frame, set = frame.SetAuraSlotEnabled, want = {} }
		local want = holder.want
		holders[#holders + 1] = holder
		frame.SetAuraSlotEnabled = function(self, name, on)
			local wanted = on and true or false
			if (want[name] or false) ~= wanted then
				want[name] = wanted
				local bar = barOf[name]
				if bar then
					bar.count = bar.count + (wanted and 1 or -1)
					if bar.count == (wanted and 1 or 0) then Soon() end
				end
			end
			if barOf[name] == nil then
				barOf[name], newNames = false, true
				Soon()
			end
			return holder.set(self, name, wanted and not off[name])
		end
	end

	-- Its holders, once: made as its files load, with no name and no parent.
	-- (By their calls: GetObjectType says "Frame". About 20 ms over 15,000
	-- frames, in the loading screen, only with the addon on.)
	local frame = EnumerateFrames()
	while frame and #holders < 2 do
		if type(frame.AddAuraSlot) == "function" and type(frame.SetAuraSlotEnabled) == "function"
			and ns.Reachable(frame) and frame:GetParent() == nil then
			Take(frame)
		end
		frame = EnumerateFrames(frame)
	end
	if #holders == 0 then return end

	-- Each fade drawn or let go (Frames.lua).
	function ns.EntryDrawn(entry)
		if version ~= ns.managedVersion then Soon() end
		if held[entry] then Follow() end
	end
end)

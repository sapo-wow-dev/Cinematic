-- Support Lab replay: the clues run again on frames recorded in game (SLREC lines in the
-- supportLabLog), no game needed. Tools/supportlab/replay.py writes the records file and
-- runs this; it prints the same SL / SLGAP lines the in-game test does.
--   CINE_RECORDS=<file> python -I Tools/offline/run.py Tools/offline/supportlabreplay.lua
local load = dofile("Tools/offline/load.lua")
local path = os.getenv("CINE_RECORDS")
assert(path, "CINE_RECORDS: the records file replay.py writes")
local records = dofile(path)
local ns = load("forever", "CinematicDev.toc")
local SL = ns.SupportLab
local names = {}
for addon in pairs(records) do names[#names + 1] = addon end
table.sort(names)
for _, addon in ipairs(names) do
	local draft, cmp
	SL.Rebuild(addon, function(d, c) draft, cmp = d, c end, { folders = { [addon] = true }, records = { [addon] = records[addon] } })
	if draft then
		print(("SL|%s|score=%s|same=%d|missed=%d|differs=%d|extra=%d|asked=%d|right=%d|frames=%d|unseen=%d|sure=%d|ask=%d|leave=%d"):format(
			addon, tostring(cmp.score), cmp.same, cmp.missed, cmp.differs, cmp.extra, cmp.asked, cmp.right or 0, #draft.frames,
			cmp.unseen, draft.counts.sure, draft.counts.ask, draft.counts.leave))
		for _, c in ipairs(draft.frames) do
			print(("SLV|%s|%s|%s|%s|%s"):format(addon, c.name, c.verdict, tostring(c.row), table.concat(c.clues or {}, ",")))
		end
		for _, l in ipairs(cmp.lines) do
			if l.kind ~= "same" then
				print(("SLGAP|%s|%s|%s|hand=%s|auto=%s|row=%s|%s|votes: %s"):format(addon, l.kind, l.name, tostring(l.hand), l.auto,
					tostring(l.row), l.note or "", l.votes or "none"))
			end
		end
	end
end

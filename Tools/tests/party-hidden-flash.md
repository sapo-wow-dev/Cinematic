# Ledger: a hidden party frame flashes while a member fights (Papyrus, 2026-12-12)

Report (v2.1.55 or so, "since the last update"): a group member's frame shows
for ~0.3 s while out of combat, mostly when that member is in combat. Their
picture: one raid-style tile, see-through, a poison debuff on it, the HUD
otherwise hidden. Client: the picture looks like Forever (a guess).

## Read in the code
- The game's CompactUnitFrame_UpdateCenterStatusIcon (Forever export,
  CompactUnitFrame.lua:1518) ends with frame:SetAlpha(1, or 0.5 out of range).
  UNIT_FLAGS, UNIT_PHASE and a range change call it.
- Raid-style tiles are ownAlpha (Frames.lua OWN_ALPHA): the 0.25 s watch drops
  those (ns.FramesWatch), and unlike the plain party frames (HookPartyScripts)
  nothing follows the game's write. Ours goes back on at the next whole frames
  pass: up to 5 s (framesPass.SAFE, since v2.1.40; 0.25 to 1 s before).

## Offline (Tools/offline/raidtileputback.lua, real tick, both clients)
- Shown 0.15 to 0.30 s when your own power ticks after it, up to 3.45 s when
  nothing of yours happens; with the old timer 0.05 to 0.85 s.

## Open
| Q | Question |
|---|---|
| Q1 | In game, how long does a hidden tile show after a SetAlpha(1) on it? |
| Q2 | Does the game write a hidden tile's alpha as a member starts or ends a fight, and who (the game, BetterBlizzFrames)? |
| Q3 | Does a hook on the tile putting 0 straight back hold, with no error or blocked line? |
| Q4 | Why "since the last update" when the timer is from v2.1.40? Their version before isn't known. |

## Same on retail (checked 2026-12-12)
- CompactUnitFrame.lua is the same file, whole, in the Forever export and in
  retail 12.1.7.71423 (the installed build; public mirror Gethe/wow-ui-source,
  live). So a retail follower dungeon can stand in for a Forever party.
- Rule forever.party.notpresent-setalpha-in-fights (qf475): the game does the
  same to the portrait party frames on UNIT_FLAGS in fights; those have our
  script hooks, the raid-style ones don't.
- q3270 (Forever, needs a second player) removed unrun: replaced by retail.

Run 1: /cine debug partyflicker 6 on retail, a follower dungeon (Q1 to Q3). Dry run: Tools/offline/partyhiddenkit.lua.

## Runs
- qbe9b (retail 12.1.7, follower dungeon, Cinematic + BetterBlizzPlates +
  ActionBarAuras, no BetterBlizzFrames): 2 PASS, 2 FAIL as expected, 0 errors.
  - Q1: out of a fight a hidden tile stayed up 0.06, 0.33, 0.56, 1.45, 2.96 and
    4.22 s after a SetAlpha(1).
  - Q2: YES, the game (CompactUnitFrame.lua:1518): 4 members as the fight
    started, up 0.13 to 0.23 s each; more as it ended. At 18:48:07 it wrote three
    members' tiles with THEM in a fight and the player OUT of it (the report's
    case; those were put back by the test's hook, so not timed).
    Also the setup (:1884) wrote all five tiles once, 18:46:56.
  - Q3: YES: 15 of 15 put back in the same call, none drawn, 0 errors, 0 blocked.
- Open: Q4; Papyrus's own setup (no /cine log, client a guess); Forever not run
  (same game file). A fix by a hook must keep the out-of-range dim when the tile
  is up (ApplyAlpha leaves a secret alpha alone at full).

## The fix (2026-12-12, uncommitted)
Frames.lua ns.HookGameTile: the game's raid-style member frames use HookOwnAlpha,
idle while fully up. Card Tools/audits/2026-12-12-raid-tile-alpha-put-back.md;
raidtilewritematrix 48 cells both clients, raidtileputback 0.00 s (was up to
3.45). Step 6 now checks our own hook (its stand-in hook gone: Q3 answered),
and that the frames come back up after; partyhiddenkit passes with the fix and
FAILs its two hidden checks without it ("old").

Run 2: step 6 on retail with the fix. Q5: hidden the whole fight by our own
hook, 0.00 s each write, no error or blocked line? Q6: back up after?

- q797c (retail, follower dungeon, the fix in): 3 PASS, 0 FAIL, 0 errors, 0 blocked.
  - Q5: YES. 23 writes out of a fight, 88 through one (10 with the member in a
    fight and the player out of it, the report's case), each answered in the same
    call. The frames' alpha reads secret even at our 0, so the log goes by our 0
    written in the same moment; two writes in one moment could share a 0 there,
    tightened since (each write needs its own; partyhiddenkit passes).
  - Q6: YES, all 5 back up, seen in the shot (191622); hidden in 191516.
- Still open: Papyrus's own word; Forever not run (same game file).

# Heal Vision page preview

Built 2026-12-11 (session "Visions previewer in settings tabs"). Mock approved:
https://claude.ai/artifact/GPW1oyH7y3KdSni2uUPb4C

Code: Visions/HealVisionFrames.lua (CurvePoints shared by FadePoints and
ns.HealVisionCurveAt; ns.MakeHealVisionPreview at the end), Options.lua's
Heal Vision page (preview over both tabs, rows watched, ns.healVisionPage).
Test: /cine debug hvpreview (Dev/HealAurasTest.lua).

## Questions
- Does our curve give exactly what the game's C_CurveUtil curve gives on the same points? (step curve)
- Is the preview shown on the page, above the tabs, overlapping nothing?
- Does each member's opacity follow Rule's order (health line, fade range, tanks 100%, target, dead, offline, far)?
- Does it follow the role tab picked (a role's own settings)?
- Nameplates tab: plates, dead hidden, target shown?
- Pointing at a row outlines only who it covers?
- Scrolled: held at the top (Style's sticky)?
- Cost per tick (ms, bytes)?

## Offline (before run 1)
- luacheck clean; offline check.lua: no findings in these files (15 in another session's untracked BreathVision.lua).
- Menu Lab forever: no Heal Vision findings; preview 607x244 at the page's top, "Current role" 11 px under it, text column 223 wide.

## Runs
- qfb85 (run 1): 29 pass, 1 fail, 1 skip. Settled: curve = game's (0 of 2016 differ), placement/no overlap, every rule's opacity, role tab, plates tab, cost 0.115 ms/tick 0 bytes. Open: point step skipped (test box over the Tanks row: user issue); scroll FAIL, pin nil (the preview was already shown when StylePopout hooked OnShow, so pinning never started). Shot: the pop-out icon over the words' first line.
  Fixes: Hide/Show after StylePopout; words 36 px clear of the right edge; point step hands off (row checked to be the page's, ForcePoint).
- qe400 (run 2): 7 pass, 1 fail. Settled: point outline (row watched = the page's Tanks row, tanks only outlined), page placement again. Still FAIL: scroll, pin nil after the Hide/Show fix: my cause was a guess and wrong. Also seen in the code: UpdateSticky holds only if CornerScale > 0.1 (room above the page's view), and this hub layout has a thin path bar there.
  Run 3: pinprobe step logs every PinParts/UpdateSticky condition (parent chain, hubSearch, stackSpot, room above) for Heal Vision and, A/B, Bubble Style's preview.
- qf733 (run 3, probe): the pin IS made on Heal Vision (stackSpot, pin, pop-out, listed: all true); runs 1-2 logged pin.on, not pin (my misread). It never holds: target false. Room above the page's view = 44 px (hub top 1008, view top 964), so StylePages.lua's CornerScale = (44 - 12 - 4 - 14) / 244 ≈ 0.06 < the 0.1 UpdateSticky needs. Bubble Style: the same 44 px room (its page was switched off, so a weak A/B: no pin made). So the corner pin can't hold in this path-bar layout on any page; not this preview's bug.
  Not known: whether any Style page pins today; what "preview watch: caught a preview staying over the rows" (chat, during the probe) was about.
  Checked in the code: roomH = 44 - 2*6 - 4 - 14 = 14 px; 14/244 = 0.057 (Bubble 14/300 = 0.047). Scroll step now: pin made (PASS/FAIL), held only when the room's there, else a SKIP with the measured room.

## Reevaluation before run 4
- Broke: run 2 rested on a guessed cause (OnShow missed) read off "pinned nil", which was pin.on, not the pin; one run lost. The log now says "pin made" and "held" apart, and the room in px.
- Unknown: is the pin made on the page's first view (with the Hide/Show at build); what room the hub logs again (44 expected).
- **Covers:** the scroll step alone answers both (pin made: PASS/FAIL; room logged; held: SKIP with the room, since 14 px < the 24 the pin needs). The rest settled in runs 1-2, not rerun.
- q9722 (run 4): 0 pass, 1 fail "no preview": a test bug. "scroll" queued alone, the page shut (earlier steps opened it). Fix: Opened(r) helper, steps 3-8 open the page and its first tabs themselves when it's shut.

## Post-mortem (past 3 runs)
- Run 2 lost to a guessed cause (pin.on read as pin). Run 4 lost to steps that leaned on an earlier step's page. Both now in the test: pin and held logged apart; every step opens its own page. Lesson: a step queued alone must stand alone; check that before queueing a subset.

## Pin under the path bar (side session, 2026-12-11)
- Checked in the code: no Style page held either. The room over the page is 44 px on every hub (path bar since 2026-12-05); the Style previews are 150-300 tall, so the corner scale is under 0.1 everywhere. A 130 tall one would have held at 14 px: nothing usable.
- User's pick: hold the preview right under the path bar, over the top of the page's view, at half size or less (no more than 40% of the view's height). The settings scroll under it. StylePages.lua's PinSpot (the corner is still used where it has a 0.25 room); PageShots.lua no longer flags text under a card held that way.
- Next run: hvpreview scroll + stylestudio sticky, both checked by ns.DevPinHeld (Dev/StyleStudioTest.lua): held, scale 0.3 or more, card at the view's top, preview inside it, no page frame over it, room left at the card's height; ns.DevPinBack once scrolled back up.
- q9a65 (run 5): scroll PASS pin made, SKIP held (room 14 px). But its shot showed the preview lifted at about half scale over the Target/Mouseover/Dead rows. Handed to the pin session ("Style previews can't pin under the path bar"), which now owns the scroll step and StylePages.lua's pin. A noPin opt-out was tried and taken out, so the two sessions don't fight over one file.
  Correction (from the pin session): the half-size card over the rows in q9a65's shot is its new pin, held under the path bar as the user chose, and the rows scroll under it by design. It isn't stuck. Its scroll step (qbc60, ns.DevPinHeld/DevPinBack) checks the held card and that it goes back.
- qbc60 + q7773 (side session's runs 1-2): held under the path bar on Heal Vision and on 19 Style pages, at 0.50, the card at the view's top, the preview inside it, no page frame over it, back on its page after. Each run had one failure: the preview's room on the page was 1 px, not the card's height (Bubble, Tooltip and Nameplate Auras were right). Cause, from the code and the preview watch's trace: the preview's OnSizeChanged hook (StylePages.lua WidePreview) still closed the room to 1 px as the corner pin did, so SetRoom's "before" was wrong and every move frame added the card's height to the page's length (Unit Style's scroll went from 149 to 2090, Heal Vision's from 302 to 1312). Fix: one HeldRoom for both. New check: ns.DevPinBack checks the page's scroll range comes back to what it was.
  Shot 090421 (Style Themes): the card under the path bar at half size, the rows below it.

## Reevaluation before run 4
- Broke: the run-1/2 room check was right; the code had two places setting the room. Lesson, now in the test: the page's length is checked after the preview drops back.
- Unknown: whether the room is now the card's height on every page, and whether the page's length comes back.
- **Covers:** hvpreview scroll + stylestudio sticky again, the same checks plus the page length.
- qb414 + q7377 (side session's runs 3-4): all pass (10/10, 136/136). The room is the card's height and the page's length comes back on Heal Vision and every Style page that holds (16 that scroll far enough; Raid, Nameplate Style too short; the rest off in that profile). Shot 091121: the card under the path bar, the theme cards scrolling under it. Settled.
- Gap found by the "Nameplates style redesign" session (qe06e, q073c): Nameplate Quick, Auras, Layout and Cast Bar Style showed their previews with no pin. q7377's sticky step skipped any preview without a pin ("no preview showing"), so it passed. Their probe: stackSpot, scroll, hub and visible were all true, and a Hide/Show made the pin. So the preview's OnShow never came: those tabs build their preview as they're opened. Fix: StylePages.lua TryPin, run at once in OnShow and at StylePopout for one already shown (as AutoPop already was). The sticky step now FAILs on a shown preview with no pin.
- qa33f (side session's run 5): 173 pass, 2 fail. Every Style page now has a pin (the TryPin fix): Nameplate Layout held, Auras and Quick are short. Both fails were test bugs. Nameplate Auras scrolls 61, its spot was still in view and not held, but the old ">= 60 holds" guess expected a hold. Personal Style was still mid-move (t 0.51) after a fixed 0.4 s wait, on a heavy page; the trace shows it dropped a moment later. Fixes: the hold is expected exactly when the spot is past the view's top (else "not held" is checked), and ns.DevPinSettled waits on ns.StickyPreviewMoving (up to 3 s) instead of fixed sleeps.
- qcb51 (the "Nameplates style redesign" session's stylestudio lookc, after TryPin): 112 pass, 0 fail. Every Nameplate Style tab gets its pin at once; Layout and Cast Bars hold at 0.5 under the path line; Default, Quick and Auras correctly don't hold (they never scroll past the top).
- q7102 (side session's run 6): 1 fail. Action Style's page came back 3 px shorter (127 → 124). The other pages held, didn't hold where they shouldn't, and came back, but most were 1 px short (570 → 569). That's a real drift: SetRoom added each step's change to the page's length, measured from the spot's height, which reads back rounded. Fix: the page's length is set from its length at the lift (pin.childBase), not added up. The check now allows 1 px and logs to two decimals.

## Reevaluation before run 7
- Broke: run 5's two fails were test bugs (a fixed wait, a guessed scroll limit); the ±2 px tolerance hid a real drift until a 3 px case showed it.
- Unknown: whether every page now comes back to its length (within 1 px).
- **Covers:** stylestudio sticky alone (hold/no-hold, room, length, back) on every Style page; Heal Vision's scroll step uses the same checks and passed at qb414, so it isn't rerun.
- q1ed2 (side session's run 7): 176 pass, 0 fail. Every page comes back to its exact length (to two decimals). Shot 093716 matches the earlier ones. Settled.

# Uncovered frames finder (/cine debug uncovered)

Dev copy only: `Dev/Uncovered.lua`, its kit test `Dev/UncoveredTest.lua` (`/cine debug uncoveredcheck`),
offline `Tools/offline/uncovered.lua`; the game-code half `Tools/uncovered.py` (`Tools/uncovered-forever.txt`,
`Tools/uncovered-ok.txt`). Asked for 2026-12-14 after a player's LB prompt on the raid-style party frames
(RaidTargetingFreeSelection.raidTargetingFooter.inputLegend on CompactPartyFrame), which no tool listed.

## Questions

- Does it list what draws with nothing fading it, and parts ignoring a faded frame's alpha, in the real game? (open)
- Does it leave out ours, windows, tooltips, empty boxes? Ours: yes (qe287, q82c4).
- Is it cheap enough over frames? Yes: 653 frames, 163 ms over 34 frames, max 10.6 ms one frame (q82c4).
- Are its kept-list keys stable? Yes: a second look finds nothing new (qe287, q82c4).
- The LB prompt itself: needs a group with raid-style frames (not yet run in one).

## Runs

- qe287 (run 1): 9 pass, 1 fail. The stand-in ignoring the Personal Resource Display's fade not listed.
  Read as: the PRD isn't under UIParent. Wrong.
- qcb4a (run 2, test-bug): the step now picked a frame under UIParent: the PRD again, still missed; the new
  "looked at" check failed: the walk never reached the stand-ins.
- q82c4 (run 3, test-bug): walk made to go on inside a listed frame (a real gap, kept, pinned offline), and the
  step logs each frame down to the stand-in: PRD (faded) then the stand-in, nothing stopping the walk. Still not
  reached.

## Reevaluation before run 4

Broke: the finder's Call helper kept 4 answers of a pcall, so GetChildren/GetRegions gave at most 4: a frame's
5th child or part on was never looked at (the PRD has more than 4 children; the stand-ins were made last). Not a
test bug: every real look missed them too. Runs 1-2 blamed the test's place; the "looked at" check (run 2) and
the path lines (run 3) are what found it. The offline stand-in had frames with 4 or fewer children, so it never
showed. Fixed with List(); offline now has a faded frame with 6 children (the 6th ignoring its fade) and a frame
drawing only with its 5th part.
Unknown: how many more the real screen lists now that every child is looked at (the 4 found so far were from a
partial walk), and whether it stays under 50 ms a frame.
Covers: run 4 = decoys, real, again: the stand-in listed, the full walk's cost and list, keys stable.

## Rows for what it found (2026-12-16)

Triage of all 86 (Forever = game type camelot, family mainline, from the .toc lines; Tools/uncovered.py now
checks that itself): rows Group targeting prompt (LB) (Gamepad, follows the raid frames' Players), Raid warnings
(Menus & Info, Always), Text to speech button (chat part); external defensives with Buffs; center-screen widgets,
alternate power buff timers and archaeology bar with the Encounter bar; the rest in Tools/uncovered-ok.txt.
Run q9b1e's four were taken with CineMode off: the XP slot art and the minimap header's two are faded by our
stand-ins (StatusBars.lua, ns.DetachWhileFading), the bags' currency box has no place till a bag opens; the
finder now knows (offline: uncovered.lua). Offline: uncoveredrows.lua (both clients).
Open for the game: with CineMode on and the rows hidden, does each read alpha 0 (step rowsfade); where the
currency box sits; is the LB prompt faded once the game has made it (needs a group with raid-style frames).

- qcd67 (rows run 1, new-question): 18 pass, 0 fail, no errors. CineMode on, rows hidden (Elwynn, solo, gamepad):
  XP slot art, minimap tracking square and zone bar read 0; RaidWarningFrame, ExternalDefensivesFrame,
  UIWidgetCenterScreenContainerFrame, PlayerBuffTimerManager, ArcheologyDigsiteProgressBar, TextToSpeechButtonFrame
  (shown, 0), and both gamepad prompts' legends (already made by the game, solo: not shown) all faded by their rows.
  BackpackTokenFrame: no rect, on UIParent: draws nothing (left alone). q9b1e's four not listed. The look found one
  new: PersonalResourceDisplayFrame.PowerBar ignores its faded parent's alpha (atlas UI-HUD-CoolDownManager-Bar-BG):
  open, not this work. The prompt's fade while up in a group: offline only (uncoveredrows.lua).
- q9b1e (run 4, next-build): 11 pass, 0 fail. The stand-in ignoring the PRD's fade listed; the full walk looked
  at 1206 frames (653 before), 245 ms over 36 frames, max 17.5 ms one frame; the same 4 real ones listed
  (BackpackTokenFrame.Border, MainStatusTrackingBarContainer, MinimapCluster.Tracking.Background and
  .ZoneTextButton.StateTexture ignoring their faded frames); nothing new a second time. Open: the LB prompt in a
  group with raid-style frames (step lbprompt).

## The three left open by 3e99c76c (2026-12-16)

- PRD power bar (qcd67's one new): not a leak. The Personal resource bar row holds the display's power bars
  (Frames.lua personalPower: SetIgnoreParentAlpha(true) on purpose, alpha = its row's), so the finder saw a part
  ignoring its faded display. The finder now asks ns.IsHeldPowerBar (one lookup a frame looked at). Offline:
  uncoveredprd.lua on the real frames pass (both rows hidden: held, out, not listed; resource row Always: held,
  up, not listed; a part we don't hold still listed); fails without the fix. Game: step real logs the bar.
- LB prompt in a group: the game shows it whenever the gamepad UI is on in a group with raid-style frames
  (RaidTargetDPAD.lua UpdateVisibility), no LB press. Found offline: Players' In a group tick (groupShow) is on to
  start with, so grouped the Players row, and the prompt with it, stays up unless that's unticked too. Step
  lbprompt (expectation changed with the user's OK: was "listed", now "faded by its row, not listed, back up with
  Players on Always") hides Players in cineShow and groupShow. Offline replay of the real step:
  uncoveredlbkit.lua (good 5 pass; solo SKIP; a prompt that keeps its alpha FAILs).
- Retail's list: waits on the user's export (exportInterfaceFiles code).
- qc43b (run 6, new-question): 19 pass, 0 fail, 1 skip. Solo in Ironforge: lbprompt SKIP; the PRD display wasn't up
  (PowerBar not visible, not held): its check passed without the case; it stays proven offline (uncoveredprd.lua).
- q6737 (run 7, setup): Warsong Gulch: 0 pass, 2 fail, CineMode never came on. Not this work: a dev test's chat
  listener (Dev/DrunkCamTest.lua) compared a secret system line, 5 in 3 s, the guard stopped Cinematic, and the
  buff frame then errored tainted (also seen without a stop, qb2ea 2026-12-05): its own session.
- q2957, qd46c (runs 8-9): stopped before any step: another session's Support/Polestar.lua called ns.LeaveAlone at
  load (made in Frames.lua, later in the .toc); then the gamepad UI was off and the battleground ended. In a
  battleground Players' Battlegrounds tick (on to start with) keeps it up too: the step now unticks group,
  battleground and instance ticks (uncoveredlbkit.lua bg; fails without).
- q9cb2 (run 10, setup): 5 pass, 0 fail, no errors. Warsong Gulch, raid, gamepad UI on, CineMode on: the LB prompt
  shown, on CompactRaidFrameContainer, faded by its row (effective 0) with Players hidden, not listed; Players on
  Always: back at 1. Shots: hidden, no raid frames, no LB box; Always, raid frames with the LB box under them.
  The LB prompt in a group: settled. Open: retail's list (no export on this PC yet).

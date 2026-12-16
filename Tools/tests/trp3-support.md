# Total RP 3 support (Support/TotalRP3.lua, Dev/TotalRP3SupportTest.lua)

## Runs

- qfcfe (addonkit totalRP3, Forever): DONE 12 pass, 0 fail. Rows log: both
  rows hide, stay hidden, come back; 19 frames covered. diff.py: 6 declared
  differences, 0 FAIL. Open: shot 121026_194101 (target bar row hidden,
  effective alpha 0.00 logged) still shows TRP3's target box.
- q3dce (trp3support solo ready api showin back): every verdict PASS
  (plates held only ticked; stand-in's name 1.00 ticked, 0.00 unticked, 0
  others; unkept ask 0.0056 ms, 0 KB). Queue said CUT-OFF only because its
  last step reloads for your addons.
- q7a70 (trp3support solo ready barhide back): the bar stayed at alpha 1.00
  with its row hidden: the row was off (a new addon's rows start off,
  ns.DefaultNewAddons), so the hide did nothing. Then a Lua error: a game
  frame's GetScaledRect is secret on Forever. Test bug.

- q6a85 (run 4): row on, yet the bar stayed at alpha 1.00 and 8 TRP3 frames
  drawn over its spot (shot 121026_194908: box up). Test bug again: the probe
  forced the bare key "trp3TargetBar"; an addon row's force key is its group,
  "addon:trp3TargetBar" (the addon test's). Offline checks 20-22 now pin it:
  both bars managed under their own rows, aimed at 0 when hidden.
  Queue said CUT-OFF: only the last step's Reload.

- q291c (run 5): PASS. Row on, hidden by addon:trp3TargetBar: the bar at
  alpha 0.00 (glance bar too), 0 TRP3 frames drawn over its spot, shot
  121026_195453 shows the box gone; back at 0.74 a second later (fading in).
  Settled: the target bar row works.
- Not known: why qfcfe's shot 121026_194101 still showed the box while the
  addon test read effective alpha 0.00. Not seen again; run 5 says the fade
  itself works.

## The plate name blinking on hover (a player, 2026-12-12)

Game's plate name, in TRP3's color, blinks over ours as the mouse goes onto a
roleplayer. Read: UPDATE_MOUSEOVER_UNIT -> CompactUnitFrame_UpdateName (every
plate) -> name:SetVertexColor, no alpha -> TRP3's hook (NamePlatesBlizzard.lua
UpdateFontStringWidgetColor) sets its override color, alpha 1 -> our hold at 0
undone until the 0.5 s sweep (Plates/PlateParts.lua SWEEP).

| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| B1 | Does TRP3's real hook undo our hold on a repaint? | forever | YES, alpha 1.00 | offline trp3nameblink.lua 3 |
| B2 | TRP3's own plate update too (past hooks)? | forever | YES, alpha 1.00 | offline trp3nameblink.lua 6 |
| B3 | In game: does a mouse move bring it up, and for how long? | forever | YES, alpha 1.00 for 0.41 s | qc0e2 |
| B4 | Does a repaint with no alpha undo it on names TRP3 doesn't color? | forever | not seen in game: no such name near (offline: no) | qc0e2 |
| B5 | Put back in the same call: hidden on every frame? | forever | YES, 0.00 over 42 frames, after TRP3's own update too | qc0e2, trp3nameblink.lua 3, 6, 8 |

Fix (2026-12-12, the user's OK): Support/TotalRP3.lua hooks TRP3's
InitializeUnitFrame (then each name's SetVertexColor, after TRP3's own hook)
and UpdateNamePlateName. q3283 (a trial fix in the test) taken off unrun, the
run queued again on the real one: qc0e2, DONE 3 pass, 0 fail, no errors
(Stormwind, TRP3's color on a stand-in roleplayer's plate by TRP3's own calls).

## Reevaluation before run 4

- Broke: run 3 assumed the row was on, as in the addon kit run; the kit turns
  a new addon's rows on itself, the probe didn't. And it compared frame rects
  without checking for secrets.
- Unknown:
  - With its row on and hidden, is TRP3's target bar gone from the screen,
    or does a box stay (as in shot 121026_194101)?
  - If a box stays, which frame draws it (name, alpha, parent)?
  - Does the bar come back when the row shows again?
- Covers: yes. barhide now turns the row on (kept and put back), hides it,
  logs the bar's and its glance bar's alpha, lists every frame drawn over its
  spot (secret rects left out), screenshots, and checks it comes back.

## TRP3 lines ticks (Full title, Guild; 2026-12-16): runs q8cf0, q456d, q8f50

- q8cf0: ours PASS (both ticked: our line says title then guild in TRP3's colors); TRP3's two lines read hidden, but with the ticks off they also read hidden: TRP3 drew nothing (its subtext mode was Nothing here).
- q456d: same; one FAIL was a wrong verdict (it assumed TRP3 draws).
- q8f50: subtext set to Full title and guild, name-only on for the run (put back): TRP3's two lines still never drew (shown false, no text). Cause not known.

## Reevaluation before run 4
- Broke: the plan assumed that giving TRP3 display info with a Full title and guild and calling its plate update would make it draw its two lines. It didn't, so "do they double up" and "does our hide matter" were never observed.
- Unknown:
  - Which gate of TRP3's UpdateNamePlateSubText says no (plate shown, unit frame found/initialized, ShouldShowName, display info kept for the unit, name-only, subtext mode)?
  - When it passes, do TRP3's own lines show beside our name today (with our ticks off)?
  - With both ticked, are they hidden after TRP3's own update?
- Covers: the lines step now logs every gate as TRP3 reads it, then calls its subtext update by hand and reads its Full title. That answers 1 and, if it draws, 2; then the existing both-ticked half answers 3. If a gate can't be passed on a stand-in (for example ShouldShowName false because our name hides the game's), the log names it and the offline check (trp3support 32-33) stays the proof of the hide.

# Screen Effects demo: plan

Part of Tools/overview-eyes-plan.md (its last open row). Nothing built. 2026-12-18.
USER DECISIONS 2026-12-18: Screen Effects gets a demo, so its row gets an eye; the
demo shows the vignette only (not the glow or the haze).

## The demo: "screenEffects" in ShowMe's DEMOS (Profiles/ShowMe.lua)

- Shows: the vignette (dark edges), at your strength, with the Settings window faded
  and the Stop notice up, as the other demos.
- How: ns.PreviewEffect("vignette", seconds) (Atmosphere/Tint.lua:1342), the call the
  page's Preview button and slider already make. It shows "in CineMode or not".
- Length: 5 s (one effect: a 3 s preview is short with the window fading out and in).
  seconds = 5.5 (others add 0.5), checked by WelcomeWinTest's showMeEndedBy lengths.
- Fields: seconds, fade = true, start (PreviewEffect), stop (ns.StopEffectPreview()),
  running (ns.EffectPreviewing("vignette")), blocked.
- Blocked when the vignette is off or its strength is 0 (the Preview button's own rule,
  Options.lua:9779): "Turn on the vignette to see it." Eye greyed.
- Nothing forced on: it shows what you have, no setting touched.
- Row: Overview "Screen Effects", demo = "screenEffects". The row holds three effects
  but its eye shows one: the notice names it ("Playing Vignette" / "Darkens the edges of
  the screen.", the vignette slider's own tooltip text), so it is not read as all three.
  DECIDED 2026-12-18 (user): the demo's label is "Vignette".
- Also: IN_PROFILE.screenEffects = the page's switch keys (look up with
  ns.PageSwitchKeys("Screen Effects"), not guessed here); hidden where Atmosphere is not
  loaded (ns.PreviewEffect nil), as `layout` is hidden without Edit Mode. New English text
  (label, line, blocked reason) until the release.

## Tests (reuse first)

- Extend Dev/AtmosphereTest.lua (PreviewEffect already called at 406, 594) and
  Tools/offline/atmopreview.lua: demo started -> ns.EffectPreviewing("vignette") true;
  Stop clears it; vignette off or 0 -> ShowMeBlocked gives the reason; seconds match
  the preview's length plus 0.5; settings snapshot identical after.
- In game: one step in the Atmosphere kit test clicking the eye (ns.ShowMe("screenEffects",
  window, true)), a screenshot with the vignette up, reviewed.

## Performance

- Runs only on a click: nothing at rest, nothing per frame added, no garbage beyond
  the demo's one start/stop call.
- Drawing cost = what the page's Preview already costs (the idle tick woken and held
  busy for the preview's length, Tint.lua:1354-1358). No measure needed beyond the
  existing atmosphere profile.

## Existing players

No new saved setting, nothing forced on, nothing to restore after a reload. Not listed
in What's new until the eyes ship.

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

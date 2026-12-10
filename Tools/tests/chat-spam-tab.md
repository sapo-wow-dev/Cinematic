# Ledger: chat lines on a selected spam tab (Papyrus, 2026-12-10)

Player report (Discord #help, French Forever): in CineMode, some General and
Trade lines on a selected "spam" tab don't bring chat up while it's faded; on
hover the window has lines that were "skipped". Every channel at Always.
Their profile (CINE2 export, decoded offline) matches our tests: Général
Always with its rule cleared, all channel rows on. 13 other addons.

## Settled
- A docked tab that isn't selected never peeks (by design, 2026-11-21); the
  game picks window 1 at every load (q2d2b). Not Papyrus's case: their tab
  stays selected. Keep the chat tab picked added (8269dcc0).
- Prat runs our filter for the tab, then again on its one shared stand-in
  frame (Prat.DummyFrame); that second call does nothing ("window not shown").
- 8 lines through every window's OnEvent with Prat, 4 in one frame, 4 at
  0.1 s: 8 of 8 came up as their own line copies (q7f25 P).
- 18 real lines in 90 s in Stormwind with Prat, BetterBlizzFrames and LFG -
  How It Should Be: 18 of 18 came up (q00a2 J, after the check's trailing
  space fix; its 3 "misses" were on screen in the shots).

- With LayerSwap 1.14.81 loaded too (q7818): 8 of 8 burst lines and 20 of
  20 real lines came up (Trade, General, LocalDefense); no line's row
  resolved to another channel. Not shown: the filter order and joined
  channels (logged only when the prat step finds everything already on, and
  after its reload the step didn't run again), and whether hub lines reach
  our filter (39 other lines went through it, only 8 listed; LayerSwap read
  "Host off").

## Reevaluation before run 7
- Broke: we assumed the 3 of Papyrus's 13 addons with chat code we knew of
  were all that mattered. 10 weren't installed here, and LayerSwap (one of
  them) has a CHAT_MSG_CHANNEL filter, a hidden channel of its own and joins
  and leaves channels as you play. Runs 5-6 also spent one run on the
  check's own bug (raw text vs the trimmed window line).
- Unknown:
  - With LayerSwap loaded, do burst and real lines on the spam tab still all come up?
  - Does LayerSwap's hub channel reach our filter (filter order), and peek or not?
  - Does LayerSwap joining channels make a line's row resolve to the wrong channel (ChannelPeekName's cache)?
  - Do the other 9 missing addons (Baganator, BetterBlizzPlates, ForeverDungeonJournal, OpenMap, SimpleSpellEfficiency, Syndicator, TrinketMenu, WeakAuras, WeakAurasArchive) touch chat at all?
  - What exactly does Papyrus see skipped: which channel, how many, while what?
- Covers: P and J with LayerSwap answer the first three (filter order and
  joined channels logged at the prat step, every filter call and each line's
  row logged in J). The 9 other addons aren't installed (the user installs
  them; never downloaded here). Papyrus's own view needs their screenshots
  and /cine log (draft reply).

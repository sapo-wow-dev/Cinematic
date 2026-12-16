# Why window upgrades: plan (2026-12-16, BUILT uncommitted: 1, 2, 3, 5, 8)

Ask: cut support load. Players don't understand what CineMode hides or why, and we answer the
same questions by hand. Five upgrades to /cine why (UI/WhyPanel.lua, UI/Why.lua).
Mock: Tools/why-upgrades/mock.html (open in a browser; the buttons switch scenarios).

## 1. Verdict at the top ("Likely cause")
Replaces the plain "CineMode is ON" box text with one verdict and its buttons. First match wins:
1. CineMode is off -> says why (ns.CineOffReason), button "Turn CineMode On".
2. A fight or refused call on a frame (the Recent tab's "fight" lines, ns.NoteFight) -> names the
   frame and the addon, buttons "Show me where" and "Open Who changes it".
3. A frame set by the game or another addon is not the way we'd set it (the "SET BY THE GAME" /
   Addons rows) -> names it, link to the addon's page.
4. None of those -> "Nothing is broken. CineMode hides N parts on purpose. Look for the part
   below, or press Pick a frame on screen." (the by-design answer, which is most reports).
- Not known yet: how many real reports fall in each case. Read the last 20 support threads before
  fixing the order.
- Cost: one pass over the rows Gather() already built, at open and when the Recent version
  changes. Nothing per frame, nothing while closed. Cached by that version stamp.

## 2. "Show it" button on a hidden row
- Row open (detail) gets a button when we can say exactly what it changes: "Show it: ticks
  'Mounted' on Player frame's Show in". The line under the button says the change BEFORE the click.
- It writes the same setting the menu writes (same function, so profiles and the sweeps see no
  difference), and shows "Undo" for the session. No click, no change: existing players' settings
  are untouched (memory rule).
- Row kinds with no safe one-click change (set by the game, another addon owns it) get no button,
  and say who to ask. Not known yet: which row kinds map to one setting. Step 1 of the build is a
  table, built offline from the switch tree, of every hidden row -> the setting that would show it.
  A row with no entry gets no button (never a guess).
- Cost: nothing until a row is opened.

## 3. Search by the words players use
- Each row gets aliases ("health bar", "hp", "buffs", "chat", "map", "bags"...). The existing
  Matches() (UI/WhyPanel.lua:281) also tests them. Lowercased once, lazily, on first search.
- No match -> "Nothing called that. Pick a frame on screen" with the Pick button right there.
- English only till release (memory: no translations till release). Aliases are data in one file.
- Cost: a string find per row per keystroke over ~220 rows, same order as today; no new garbage
  beyond the lowercase table built once.

## 5. Compact report
- Copy report today lists every tab and every row (hundreds of lines). New default "Copy report" =
  header (version, client, CineMode state, right-now words) + Likely cause + problem rows only
  (hidden by CineMode when the player is looking for it, fights, refused, addons) + last Recent
  lines. About 30-60 lines. "Full report" button keeps today's output unchanged.
- The text is plain and fixed-format so the /support skill can read it and draft the reply.
  (Plain text, not an encoded blob: a player can read what they paste, and nothing is hidden.)
- Not known yet: whether the saved error log is reachable from the panel for a "Last errors" line.
  Check before promising it.
- Cost: once per click, same as today but less text.

## 8. "Comes back when" on a hidden row
- The reasons list already holds the off reasons ("Mounted", "In combat", "Has a target"...). The
  first off reason moves up into the row's second line: "Comes back: in combat, or with a target".
- Cost: none new, data is in item.reasons already.

## Tests (per change, per memory rules)
- Offline (Tools/offline, lupa, both clients): verdict order for each case, alias matches, Show it
  table: every entry names a real setting; compact report has no row outside its rules; Full
  report equals today's output byte for byte.
- Menu Lab: every new state drawn and layout-checked (build.py --menu-all).
- In game: ONE self-running /cine debug step per upgrade, hooked into the existing why test.
- Settings: none added, no migration. A Show it click is the only thing that writes.

## Order of build (one run, one commit; no phases)
Row data first (8, 2's table) -> 3 -> 1 -> 5 -> 2's button. All in one go, one test run.

## Built (2026-12-16), where it differs from the mock
- Offline check: Tools/offline/whyupgrades.lua (both clients pass). Not run in game: the layout (five filter chips
  beside Sort, the taller hidden rows, the verdict's second button) is unseen outside the mock.
- Show it = ticks the row's Always (ns.ShowRowAlways, UI/GridRows.lua), only for plain rows (no rule, no setting
  of its own for Always); the text says so before the click. Not the mock's "Show in > Has a target".
- Verdict: three cases (off, a fight in the last 10 minutes, nothing broken); the button, "See the fight", only on a fight.
- Problems chip only while a row has one; Sort reads "Sort" then so they fit. The Recent tab's fifth chip
  (Frame fights) had no button before (four chips were made for five filters); it has now.
- Comes back = the grid's column names (In combat, Tar enemy, Tar friendly, the places), only from the row's ticks.
- Short report; Full report button (ns.ShowReportText got an optional extra button).

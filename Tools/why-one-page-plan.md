# Why Is It Hidden?, one list (the build plan)

Built 2026-12-26, the picture taken out again on the user's word (count, Showing, Hidden), the Log and Report redrawn after it.
What it is now: `UI/WhyList.lua`, `UI/WhyChanges.lua`, `UI/WhyPanel.lua`; the runs: `Tools/tests/why-upgrades.md`, `why-changes.md`. Below: the plan as it was.

Status 2026-12-26: layout and title OK'd by the user. No `.lua` changed. Line numbers: the working tree that day.
Mock: `Tools/why-one-page-mock.src.html` (built by `why-one-page-mock-build.py`), https://claude.ai/artifact/5kazxNM888wtssgWuXLjh1
Read from the code; nothing here was run in game. **Check** = the build proves it.

Covers the `/cine why` window and Help's Why Is It Showing? page: both are `MakeView` in `UI/WhyPanel.lua`, so both change.
Not here: the card from Pick on screen (`UI/Why.lua`) and the Log panel (`UI/WhyChanges.lua`). They keep their look for now.

## What stays under it

The reasons, statuses and links are right and tested: only what draws them changes.

- Kept as they are: `why.Explain`, `InterfaceTops`, every `ns.WhyProvider`, `ns.WhyMoment`, the search words (`ALIASES`), both reports.
- Kept for the tests and reports: `ns.WhyGather`, `ns.WhyGatherView`, `ns.WhyWindowTab`, `ns.WhyChangesFor`, `ns.WhyVerdict` and the frame name
  `CinematicWhyWindow` (the Log docks to it). `WhyWindowTab(tab, key)` opens the line that tab became.
- Rewritten: `FillBanner`, `Fill`, `MakeView`, `MakeWindow`, the rows and the detail. In a new file, `UI/WhyList.lua`; `UI/WhyPanel.lua` keeps the
  gathering and reports. A new file needs a game restart, not a /reload.

## The window, top to bottom

**Title.** "Why Is It Hidden?", the word CineMode with its switch (`ns.MakeSwitchLook`), the x. The "Cinematic" line goes.
The switch is the player's own (`ns.IsCineModeOn`). CineMode can be on and resting, in a dungeon say: the switch stays on, and the picture says why.

**Picture.** 448 x 206, a scene from `ns.PreviewScene`, darkened. A box for each frame at its real place:
- Its place is `why.EntryRect`, already read for each frame on every fill (`RowEntries`): that call also keeps the place, so it isn't read twice.
- A line with several frames (raid members, buffs) gets one box round them all. A frame wider and taller than 60% of the screen gets none.
- Smaller boxes lie over bigger ones, so each can be clicked. No box: not on screen, or a place the game keeps secret in a fight.
- Lit: showing. Outline: hidden. Red edge: another addon fights over it. Gold: the line under the mouse or open. A click opens its line.
- Its middle says one thing, the first that's true:

| When | Big | Small |
|---|---|---|
| The mouse is on a frame or its line, or one is open | Its name | Showing, Hidden, or why it isn't there ("No target") |
| CineMode isn't running | CineMode is off (red) | `ns.CineOffReason()`, up to two lines |
| Another addon fights over a frame | The frame (red) | "ElvUI keeps showing it" |
| The Calm Timer runs | N showing, N hidden | Calm Timer, 4 sec left |
| Else | N showing, N hidden | `NowWords()`: out of combat, no target, in a city |

The numbers count frames with a line, not their parts: today's 106 counts parts.

**Search and Pick on screen.** Search looks through everything, not one tab. Nothing found: "Not found. Try Pick on screen."

**The list.**
- Red box, only during a fight: a line per frame in `ns.ChangeMarks()`, the newest three, then "N more". A refused call reads "The game refused a change".
- Box 1, the frames, in the left list's order and with its names (`ns.SHOW_PAGES`). A group of one opens at once; a bigger one unfolds.
- Box 2: Cameras, Cards, Visions, Atmosphere, Quality of Life, Addons, Game settings, Recent, each with what it's doing now at its right.
- Rounded boxes are `ns.RoundBox`, one per box, never per line. Lines are reused, one moving highlight.

**Foot.** Copy report, Log. On the Help page also Open as a window.

## Where today's sections go

The mock had 8 lines of frames; the real list has up to 17. It scrolls. A line the client or class can't have isn't listed.

A frame's line is the page its settings are on, by `why.FramePage` (its table, `SECTION_PAGE`, `UI/Why.lua:101`). Not today's `SECTIONS`: that list has no
chat, quests, buffs, player cast bar or highlight, so by the code those land under "Everything else" (`RowPlace`). **Check** in the matrix.

| Line | Its frames |
|---|---|
| Unit Frames | Unit frames, the cast bar, target circle and self highlight |
| Personal Resources, Action Bars, Gamepad Frames, Buffs & Debuffs, Swing Timer, Chat, Minimap, Objective Tracker, Timers, Menus & Info, Cooldown Manager | Their page's |
| Party & Raid | Raid frames, and both kinds of party frames |
| Nameplates & Names | Nameplates, as one row, its plates as parts |
| Range Hint | Its own (no page in `SECTION_PAGE` today) |
| Other Addons | `addon:` and `extra:` rows |
| Everything Else | What has no page: should be empty or nearly |

**Check (offline):** every row `InterfaceTops` gives, on both clients, is in exactly one line.

## A line

Dot, name, answer, arrow.

| Status today | Dot | Answer |
|---|---|---|
| shown, partly, game, on | green | What shows it |
| hidden, ready, held, off | gray | What brings it back |
| idle, unknown | hollow | "No target", "Not in a group", else "Not on screen" |
| in a fight | red | "ElvUI keeps showing it" |

- What brings it back: the reasons' `when` words, all of them and always in the same order, lit or not. They read "Tar enemy" today: they take the Show
  pages' words instead (`ns.ShowRow.WORD_NAMES`: "Enemy targeted"). The report and the Pick card then say the same.
- With CineMode off every line reads Showing.
- A group's answer: All showing, N hidden, All hidden.

**Open:**
- One line per reason, green dot if true now. A reason that stops it (a Style override, a rule, "Still drawn while it's hidden: ...") comes first. The plain
  "nothing ticked on its row applies" is dropped: the gray dots say it. Long ones wrap.
- A reason with a page of its own stays a link to it, as now.
- Parts, with their number: unfolds to a dot, a name and an answer each. A part's own reasons open under it.
- Always show, then Settings > and Log >. Log only for a frame, as today.

**Always show** is today's Show it and Undo as one switch, with the same code (`ns.ShowRowAlways`, `ns.UndoShowRowAlways`), so it changes the same settings:
- It's there when `ns.CanShowRowAlways` allows it, or when it was turned on here this session. Off puts everything back as it was.
- **Differs from the mock**, which has it on every frame. No switch for a frame with a rule, one already on Always, one whose Always is a setting of its own,
  or a part: the way there is Settings >. Turning off an Always we didn't set could undo more than the player expects.
- After a /reload, one turned on here is a plain Always, so no switch either.
- Today only the last one can be undone. Several can be on now, so each keeps its own undo. **Trap:** turning on A writes its follower B's old answer; if B is then turned
  on too, A's undo would wipe B's. Undo skips a follower that was turned on here itself.

## What goes

| Gone | Instead |
|---|---|
| Seven tabs, their filters, Sort by status | One list |
| The Likely cause box, its texts and big button | The picture's middle, the switch, the red box. The report still gets its "LIKELY CAUSE" line |
| See the fight | The red line, its Log > |
| The Calm Timer bar and its link | A line in the picture |
| Show me where it is | The frame lights in the picture |
| The hint line and its tooltip | Nothing |

`whySorted` is no longer read. Its default goes; a saved value does no harm. `whyPage`, the page's switch, stays. No migration.

## The name

"Why Is It Hidden?" everywhere a player reads it: window, Help page, minimap button's menu, the "is off" message, the report window. The page id stays `Why showing`,
so links, favorites and `/cine find` still work, and the search still finds it by "why is it showing". Old What's new entries stay as they are. The guidebook page changes its title and
pictures, not its address. The nine languages come at the release.

## Performance

Today, while the window is open, a fill every half second explains every frame and all their parts. It must not get dearer now that the whole list is in one place.

- Parts are only gathered for the open frame, while searching, and for a report: less work than today.
- Box 2: all eight once at opening, then one of them per fill, so each is at most 4 seconds old. The open one on every fill.
- A search gathers everything once, then filters that on each key.
- The picture reads no place twice. A box is only moved or recolored when its place or state changed. Hovering changes two boxes and two texts, no fill.
- About 40 boxes, so no `ns.RoundBox` on them (18 textures each): a fill and an edge texture, their corners cut by one mask with `SetTextureSliceMargins`
  (known to work on both clients: `Tools/engine/rules/ui-frames.lua`). **Check:** a mask each for 40 boxes; if that's dear, one small rounded texture.
- Closed: nothing runs, as today.
- Measured in `Tools/sim` before and after: time and garbage per fill, with the list shut, a frame open and a search. Not above today's.

## Tests

**Before the change**, on today's code: a matrix (`Tools/offline/whylistmatrix.lua`) of every row's status, reasons, links and report text, per client, in the city, with a target, in a fight,
CineMode off and resting, with an addon fighting. After it only the `when` words may differ.

**Offline, new** (`Tools/offline/whylist.lua`):
- every row in one line; the order; groups of one; the red box's three; each line of the picture's table;
- boxes: several frames as one, the 60% rule, a secret place, a shrunk frame, small over big;
- Always show: on and off gives back the same settings for every row that has it, A then B in every order, with followers;
- searching finds what it finds today, from every old tab.

**Offline, changed:** `whyupgrades.lua` (top line, Show it, filters), `whychanges.lua` (filters), `lazysearch.lua` and `check.lua` (the name). `whylinksmatrix.lua` must pass as it is.

**Menu Lab:** the Help page in both clients and the long languages. Then beside the mock, every difference listed.

**In game, one run:** `Dev/WhyTest.lua` extended, not a new test. `TabFit` and `ChipFit` go with the tabs and chips. It opens each group, a frame, its parts, turns Always show on and off, searches, and compares
each box with its frame's real place. Shots with CineMode on, off and a staged refused call (`ns.NoteBlocked`, as today). Forever first with the gamepad off and on, then retail.
One real action at most: a target or a fight, if the log lacks one.

## Order

1. The matrix on today's code.
2. The `when` words, and places kept by `RowEntries`.
3. `UI/WhyList.lua`: picture, list, open line. The window, then the Help page.
4. The old drawing code, `whySorted` and unused texts out. The name. Guidebook, What's new.
5. Offline checks, Menu Lab, the measurement, then the game run. One commit.

`UI/WhyPanel.lua` and `Dev/WhyTest.lua`: look at `git status` first, `WhyTest.lua` had uncommitted changes on 2026-12-26.

## Decided here, easy to change

- The Help page gets the new name too: one name per thing.
- The Pick card keeps today's look. It's the next thing that won't match.
- Box 2 stays in view under the frames, not behind + More.

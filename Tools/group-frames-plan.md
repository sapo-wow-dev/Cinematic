# Party & Raid page: simple cards (replanned 2026-12-20)

Mockup: `Tools/group-frames-mock.html` (Now next to Simpler, every state).
The first build is in UI/GroupFrames.lua and Options.lua, uncommitted. The
rule for the redo: **a card shows only what the player can act on.**

## Why players get lost (from the #help thread, 2026-12-20)

1. Three grids on two tabs (party, raid, raid-style party): which one does
   the game, or their addon, use?
2. With ElvUI, v2.1.68 tags the party grid "Not in use" and greys it (fixed in
   1593eb46, not released).
3. "Hide it" meant clearing four columns on up to three rows.
4. Nothing said which frames are on screen.

The first build fixed these, then piled on lines nobody asked for.

## What the player said about the build (screenshots, 2026-12-20)

- "It's too much." Simple is better.
- The green dot on the tab: too much.
- The Heal Vision button shows even when Heal Vision is not on.

## The card

```
[ In a party ] [ In a raid ]          opens on the group you are in, no dot
In a party (?)  [x] Same as raid frames
Drawn by the game's raid-style party frames
Show in                                               the default Show in row
  Players   Always [ ]  Combat [-]  Target [-]  Location [-]
Heal Vision also sets these frames' opacity           only when it really does
+ Parts
+ Settings for the old-style party frames             one line, never greyed
```

Goes: the tab dot, the green "(on screen now)", the "Showing now" line, its
**Hide them** button, the Never / In combat / Always / Choose when picks, Undo
(nothing is overwritten now), the Heal Vision button. The rows are the default
Show in row (`ns.ShowTable` under a "Show in" header), as every page has.
`Group.Set`, `Group.Restore`, `Group.State` and the picks in UI/GroupFrames.lua
are deleted.

Stays: the tab that opens on the group you are in (a solo player gets the
party tab), who draws the frames, the Show pick, Parts, the other kind of
party frames as one line, "None of the frames Cinematic knows is showing your
group" when nothing known holds the group.

- **Why it's showing** moves into the **?** tooltip next to the title, shown
  only for the card of the group you are in. It is asked when the tooltip
  opens, not when the page is laid out.
- **Same as raid frames** ticked: no Show in rows on the party card. The raid
  card's rows decide.

## The game's raid-style setting, said and changeable (2026-12-20)

"Same as raid frames" was vague. The party tab, while the game draws the
party frames, gets the nameplates' Respect pattern (`ns.GameOptionFrame`'s
faint gold "Your game options" frame, `ns.AskGameSetting` for the warning):

```
Your game options
[x] Use Raid-Style Party Frames  On
```

- Says what the game has now: Edit Mode's `UseRaidStylePartyFrames` of the
  active layout (`ns.RaidStyleParty()` reads it). Not there when an addon
  draws the party frames.
- A click asks first: "This turns the game's Use Raid-Style Party Frames off,
  in the game's own Edit Mode, for the layout you are using. You can change it
  back here or in Edit Mode." Accept writes it; Cancel changes nothing; in a
  fight nothing is written and a line says so (as the plates' do).
- The old checkbox becomes "Use the In a raid rows" (same key,
  `raidStylePartySame`, same default), shown only with raid-style on. The
  card follows the game's value as it changes (EDIT_MODE_LAYOUTS_UPDATED).
- **Unknown, probed in the build run, never assumed:** whether an addon can
  write that setting at all. The product never has (only dev tests save
  layouts, `C_EditMode.SaveLayouts`). The retail log has `useCompactPartyFrames
  = nil`, so it is no CVar there. A preset layout (Modern, Classic) can't be
  edited: the write may need a copy of it, which is more than a tick should
  do. Probe: read the setting, write it in a custom layout, read back, taint
  and BLOCKED counts, restore; in a preset layout, the same. If it can't be
  written cleanly the frame stays a read-out with a button that opens Edit
  Mode (a secure click), no write.

## Heal Vision line: the cause and the fix

`ns.HealVisionAny` (Core.lua) is true when any of Heal Vision's boxes is
ticked. It ignores Heal Vision's page switch (`handleHealVision`), its Unit
Frames tab, and the addon that yields the frames. So with Heal Vision off and
boxes still ticked, the card said it dims the frames. `ns.HealVisionHere`
(Core.lua) checks all of those; it also reads the rule and the current place,
so it can be false right now while Heal Vision is on. The line should say
what Heal Vision does to these frames, not what it does this second: show it
when the switch, the tab and the yield check pass and a box is ticked. One
helper, `ns.HealVisionFramesOn()`, in Core.lua next to the two, used by the
card only.

## Detection (unchanged)

`ns.GroupFrames`: Drawer(kind), Now() (the group you are in, from the screen:
a visible frame holding a member among the faded rows' frames), Entry(page),
State(page), Set(page, pick) with its undo. Addon stand-ins via
`ns.AddRaidStandIn`. Can't tell: the card says so and offers nothing else.

## Saved settings

Same keys. No migration, nothing changes on update. Show reads the keys: a
mix or a custom rule reads as "Choose when...".

## Performance

- Layout: no longer asks `ns.why` anything (was one `ns.WhyLater` per layout
  of the visible card, a 0.5 s timer and a redraw). Now one ask when the **?**
  tooltip opens.
- No tab dot, so the roster watcher that moved it (GROUP_ROSTER_UPDATE in
  Options.lua) goes too, unless the tab choice still needs it: it only picks
  the tab when the page opens.
- Heal Vision gate: six setting reads when the page is laid out.

## Tests

- `/cine debug groupcards` loses "Showing now", the dot, picks and Undo checks; gains: no
  Heal Vision line with its switch off, the line with it on, the reason in
  the tooltip text. Retail first (a follower dungeon), Forever when the user
  is on it.
- `Tools/offline/partytagmatrix.lua`, `Tools/style-lab/build.py --menu forever`
  and `--menu retail`, luacheck.

## Still to decide

- Keep "+ Settings for the old-style party frames" under every card, or only
  on the tab of the kind in use? Kept in the mock.

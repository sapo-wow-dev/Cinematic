# Quest Vision menu: plan (nothing built)

Status: built 2026-12-25, not committed; offline checks and both Forever game runs pass, retail not run (ledger Tools/tests/quest-vision-menu.md).
Mock: `Tools/style-lab/out/quest-vision-menu-mock.html` (git-ignored: game art), built by
`quest-vision-menu-mock-build.py`. Medal at game size: `quest-vision-medal-closeup.py`, same folder.

## The ask

Redo the page after Craft Vision's ("think apple"), with better art and room for new ideas: few people use it.

## Today

Three tabs (Vision, Dialogue, Quest Item Button), about 45 settings. The page starts off. Turned on, it shows one small
gold diamond; the object glow, the item button and the dialogue each start off too.

## The page

One page on `ns.CardPage` (`UI/CardKit.lua`), no tabs. The picture stays put, five rows scroll under it, each with a
switch, one open at a time.

| Row | Opens |
|---|---|
| Marks | Medal, Gold !, Beacon, Icon, Diamond, Your own (the two icon pickers, Friendly and Enemy). Fills as you progress, Burst when it's done, Size, Also show (Nameplate, Name, Target frame) |
| Quest objects | Light, Ring, Flare. Hide the game's own icon |
| Quest Sense | Key, Lasts, Dims the world, Marks show only then |
| Quest item button | Size, Shape, Glow when ready. More: Cooldown, Seconds left, Its key, Hide if another addon shows one, Frame, Text |
| Dialogue | Look, Place, Portrait, Size. More: Opacity, Height, Quest card, camera, keys, link, controller, other addons, Text |

**+ More**: Questie's icons (only with Questie), Hide repeated talking heads, Quest icon by their nameplates or names.

The mock left these settings of today's out. They stay, on the row they belong to, under its More:

- Item button: Zoom the icon in, the glow's color.
- Dialogue: Space above the bubble, what it does while the camera turns, Shop window goes there too, List height, Card on
  the bubble's background, Numbers opacity. Each shows only for the Place or Quest card it works with, as now.

## The medal

- Near-black coin, gold rim, a bright icon by kind: sword (kill), bag (loot), bubble (talk). The kind comes from
  matching the tooltip's line to the quest log's objective. No match: the gold !.
- The ring fills with that objective's count, read from the quest log, which has it at the kill, in a fight too. It is a
  paused cooldown with our ring as its swipe; none and all are drawn without one. A mob on several quests: its first unfinished line,
  and the rim in two halves with its second one (left the first, right the second; the user, 2026-12-26).
- **Where the words are secret** (enemy mobs in dungeons and battlegrounds, tested on Forever): no count and no kind
  can be read. Then a medal with a plain full rim and the gold !, never a guessed number.
- The coin, rim and ring ship as our own drawn textures. The icon is the game's own,
  with a second copy added at full strength (brightest of three in the probe). No game art is shipped.
- Size: 28 on plates and 30 on the target frame at 100% (the diamond: 20 and 24).
- Burst: once, when an objective goes from unfinished to done. Not at login, not when a quest is dropped.

## Quest objects

Still one object at a time: the one the interact key would use. The game gives addons no list of the others. Light, Ring
and Flare are three drawings for the glow `Visions/QuestGlow.lua` already places.

## Quest Sense (new)

A key binding of ours lights your quest mobs, NPCs and the quest object for some seconds, and dims the rest.

- No key to start with: the row says "Not set". We never take a key the player uses.
- Dim: one texture on WorldFrame itself, so plates and marks stay bright over it (seen in game on Forever). The mobs
  darken with the world, and at 70% they nearly vanish: starts at 40%, goes to 60% at most.
- **In a fight** it lights the marks only. The object light needs interact settings the game locks in fights; if Quest
  objects is already on, it goes on working.
- It lights what has a nameplate, so what is near. It is not a map of the zone, and its tooltip says "nearby".

## New and existing players

**The page starts off. Turned on, all five rows are on** (the author, 2026-12-25): Marks (Medal, filling, with the
burst, on the target frame too), Quest objects, Quest Sense, Quest item button, Dialogue. Choices inside a row keep their
starting values: Also show's Nameplate and Name, and Marks show only then, start off. Reset gives the same: page off, rows on.

What that turns on with one click, to check in the game run:

- Quest objects holds the game's interact settings while on. The glow was turned off for everyone on 2026-11-05: players
  saw icons and plates over NPCs they faced and couldn't tell why. `QuestGlow.lua` hides those icons now; prove it on.
- Dialogue replaces the game's quest and gossip windows, and stays away while another addon has them.
- Quest Sense does nothing until it has a key: its row shows "Not set".

Existing players see the same as before. Once, for the live settings, saved profiles, reset points, backups and older
shared codes:

| They have | Becomes |
|---|---|
| Quest Vision on, icons never changed | Diamond (the small ! where the client has no diamond) |
| Quest Vision on, an icon picked | Your own, with their two icons |
| Quest mark off, but Nameplate, Name or Unit frame on | No mark: a tile only they see while it's picked |
| Quest Vision on, a row of it off (objects, item button, Dialogue) | stays off, written as their own choice; Quest Sense off too |
| Quest Vision off, icons never changed | as a new player: Medal and all five rows on, once they turn it on |
| Quest Vision off, an icon picked | Your own; all five rows on, once they turn it on |
| `questItemStyle` or `questTalkStyled` off | that look's settings written as their defaults, as they see it now |

With the page off, a saved "off" for the item button, object glow or dialogue isn't a choice we can trust: past updates
wrote it for everyone. So those go. Cost to know: a player who once used the page with some rows off, then turned the
page off, finds them on if they come back. Their looks (sizes, colors, places) stay.

The two style switches go with their tabs. Cost to know: a player who turned one off loses the values parked behind it.
Fills and Burst start off for everyone who gets Diamond or Your own.

## Work

1. `Core.lua`: the item button, object glow and dialogue default on; new settings (mark look, fills, burst, size, object look, Sense's four); the two style switches out.
2. `Visions/QuestMobs.lua`: keep kind and count beside the yes/no answer it already keeps; the medal, one function for
   plates, target frame, objects and the preview; the burst.
3. `Plates/PlateParts.lua`: the mark's frame takes the medal and its size; its spot rules stay (rares, raid markers).
4. `Visions/QuestGlow.lua`: the three drawings.
5. `Visions/QuestSense.lua` (new), `Bindings.xml`, both `.toc` files.
6. The page: a new file on CardPage. Out of `Options.lua` (about 350 lines), `Style/QuestItemStyle.lua`,
   `Style/QuestTalkStyle.lua`, and their entries in `Style/StylePages.lua`, `Style/GeneralStyle.lua`,
   `Style/Studio/Frames/VisionsWorld.lua`. Old links and `/cine find` open the row.
7. `Migrations.lua`: the table above. `Support/Questie.lua`, `UI/Why.lua`, `UI/WhyFeatures.lua`: the new names.
8. What's new, guides. Translations at the release.

## Performance

- Kind and count: read in the same tooltip read as today, kept by GUID until the quest log changes. No extra
  `C_TooltipInfo` calls. The log's objective list is rebuilt once per log change, only while something asks.
- Medal: about 4 textures and a ring per marked plate, made once per plate and reused; the ring set when the count
  changes, no loop. The burst animates for under a second, then stops.
- Sense: nothing until the key is pressed; no loop but its fade and one timer.
- Page off: no events and no loops, as now (`inertvisionsmatrix` pins it).
- To measure: 20 marked plates coming and going, old mark against medal, in `Tools/sim`.

## Tests

- Probe run in game: DONE 2026-12-25 (qe2c1, `Tools/tests/quest-vision-menu.md`).
- Offline: a matrix of the migration table, old code against new; kinds, counts and secret lines; the burst's yes and
  no cases; Sense in and out of fights; `questiegatematrix`, `questdonematrix`, `questiconscale`, `questglow*`,
  `questtalkloopmatrix`, `stylebacklinks`, `styletabs`, `hubcards`, `modules`, `loadparts`. Those that pin the old
  tabs change only with the author's OK.
- `upgrade-check.py`; Menu Lab on both clients, then `--menu-changed`; `rulewalk.py`.
- Then one game run per client: page turned on from off (all five rows on, no stray icons), the page beside the mock, each mark, the burst, Sense with CineMode on.

## Not checked

- The medal fading with its plate, and a mob on several quests in a fight: in the next game run.
- Retail: all of it, and the dim under plates there most of all.
- Classic Era: no quest lines on units, so counts would come from the quest log by the mob's name.
- Live creatures in the picture. The mock's are cut from screenshots; if live ones cost too much, still ones.

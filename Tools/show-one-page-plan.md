# Show, one list: Show and Show Advanced on 14 Interface pages, and Mouseover (build plan, nothing built)

Status 2026-12-26: every page of the mock OK'd by the user ("Good to go"): the 12 pages with their added settings and line switches, Nameplates & Names, Mouseover, Tooltips, Cursor, and no tabs. Ready to build once "Waits for" is clear. No `.lua` changed. Line numbers: the working tree that day.
Mock: `Tools/show-one-page-mock.src.html` (built by `show-one-page-mock-build.py`), https://claude.ai/artifact/Eu8CnpWjDrnp39uo6J8DRP
Read from the code and an offline list of every setting on both clients. Nothing here was run in game. **Check** = the build proves it.

Pages: Unit Frames, Personal Resources, Party & Raid, Action Bars, Gamepad Frames (Forever), Buffs & Debuffs, Swing Timer (not
retail), Chat, Minimap, Objective Tracker, Timers, Menus & Info; Nameplates & Names, one page for the two (its own section below). Mouseover, Tooltips and Cursor: a section of their own. Not here: Cooldown Manager
(its own page), Cameras.

## The page

- **No tabs** (next section). Show Advanced and every inner tab go too.
- One switch, by the title. A picture with three buttons under it (2026-12-26, in place of a row of seven moments): a fight or not, your
  target, the place; each click goes to its next choice. Low health and the like have a button beside them only while a line asks for them. Box 1: a line per frame. Box 2: a line per event. Then + More.
- A line says when its frame shows. Open: **Always / When... / Same as... / Never**, then only what that answer needs.
- A click on a frame in the picture opens its line. A chip clicked moves the picture to its moment.

## No tabs (2026-12-26, the user: "we added style to the left nav, so maybe we think about getting rid of tabs?")

| Tab today | After |
|---|---|
| Style (Unit Frames, Personal Resources, Party & Raid, Action Bars, Minimap, Nameplates), Name Style, Tooltip Style | The Style line in the left list has them all. A quiet link at the right of the title opens that page's part |
| Chat: Bubbles, Bubble Style | Off Chat. The look is Style > Chat Bubbles. The Bubbles tab's own settings are removed (Removed: the Bubbles page) |
| Objective Tracker: QoL | Two lines with a switch: Search box in objective tracker (`questSearchBox`; its three inside) and Other quests in objective tracker (`questOthers`; Start collapsed inside). Only where the tab is today |
| Menus & Info: Error Messages | In the Error messages line: Never show (the common ones as chips), Find an error, Hide outside CineMode (In combat, Out of combat) |
| Nameplates: Icons | An Icons line under Parts: the five as chips, each with its own When, and Size. Its switch is `handlePlateIcons` |
| Mouseover: Hover Groups, Tooltips, Cursor | Three lines in the left list, each with its own switch |

- Switches: `handleErrors` and `handlePlateIcons` fold as in rule 2. `errorsHideOutside` off = no Hide outside chip lit; `handleErrors` off with errors
  hidden = its chips unlit, and the first click on one turns it on and clears the rest.
- `handlePlateIcons` ships on with all five rows off: the line reads Off, and its switch turns all five on. Nothing is written before that click.
- **Check:** Find an error searches the game's whole list, as today, and shows what was seen since you logged in; the mock has only a box. DaylightUI's note stays.
- `SHOW_IN_TABS` (`Style/StylePages.lua:1375`) goes. Every old page id still opens the right line (`/cine find`, search, favorites, glows), and
  a Style page opened from a link has the Style page's way back.

## Objective tracker, not quest tracker (the user, 2026-12-26)

Done in the addon together with this redesign, not before (the user, 2026-12-26).

Its name in the game's Edit Mode (`HUD_EDIT_MODE_OBJECTIVE_TRACKER_LABEL`), and it lists more than quests: scenarios, timers, achievements. So
everywhere a player reads "Quest tracker", it's **Objective tracker** (page title: Objective Tracker). "Quest updates", "Just that quest" and "Other quests"
stay: those are about quests.

- About 40 texts: `Frames.lua` (the row, the hover group, a tip), `Options.lua` (the page, QoL, the camera modes' tip), `Style/InterfaceRecolor.lua`, `Style/Studio/Frames/GeneralBand.lua`,
  `UI/Why.lua`, `Support/` (EnhanceQoL, Horizon Suite, Questie, OneMoreQuest, Legacy Forever, Forever Dungeon Journal), the guides in `docs/`. The nine languages at the release.
- Only words change. Row keys (`quests`), settings (`questReveal*`) and files stay. The page's id is `L["Quest tracker"]` (`Options.lua:19166`) and `UI/Why.lua` links to it:
  the id stays "Quest tracker" as plain text, so favorites and links still open it.
- **Check:** a hover group's name is saved once a player changes any group (`ns.CopyHoverGroups`). A saved "Quest tracker" keeps showing the old name unless an untouched
  preset name is shown by its preset. Never write over a name the player typed.
- `/cine find` still finds it by "quest tracker". Old What's new entries stay as they are.

## Three rules the build rests on

**1. An update writes nothing.** No migration, no new default, no saved key renamed. The page reads today's keys and writes them only
on a click. So saved profiles, shared codes, backups and going back a version all keep working.

**2. The old switches stay saved, but lose their controls.** `handleChat`, `personalResources`, `minimapKeepOpen`, `tabOn:Chat/page:2`
and the rest still gate the game code as now. Why not turn them into "off" values once:
- Chat's also holds a scrolled-up chat open (`Frames.lua:18604`), which has no setting of its own.
- A section that's off isn't "Always": death and hide-the-UI fades still take an Always frame (`Frames.lua:19112`), not one let go (`Frames.lua:15235`).

So the page shows what they do, and folds one away at the first click that needs it on:

| Off now | The page shows | Turning one of its lines on |
|---|---|---|
| A Show Advanced switch or a Chat / Gamepad tab | Its event lines Off, its Also chips and limits unlit | Turns the switch on and writes its other settings off, so only that one comes on |
| One section of a page that has several (Cast bar, Highlight, Party or Raid) | Its frames Always | Turns the section on and puts its other frames on Always |
| All of the page's sections | The page off | The page's switch turns them all on |

The page's switch writes all of its sections' keys at once. It reads on while any of them is on.

**3. Show Advanced still wins over Show in** (user's rule, by design). What changes is that the line now says so.

## Reading a line

First match, in this order:

| Saved | The line says |
|---|---|
| Section off, page on | Always |
| `rowFollow` / `ns.FOLLOW_DEFAULTS` | Same as (that row) |
| `frameRules[key]` | The rule, in its colors (`ns.ColoredRule`) |
| `ns.IsCineShowOn` (Minimap, Waypoint: `ns.CINE_SHOW_SETTING`) | Always |
| No tick or rule of its own, in `ns.ROW_FALLBACK`, its leader has no rule, and it has no limits or chips of its own | Same as (leader) |
| Ticks | When: the chips' words |
| Ticks with no chip (Out of combat, In a camera mode) | When, as a rule (`ns.RowTicksRule`) |
| Nothing ticked | Never |

Then what else brings it up is added: `Health < 95%`, `Unread whispers`, `Every 5%`. A Never frame with a limit reads as When.
**A leader with a rule:** a follower takes its ticks, not its rule, so that follower is not "Same as". It shows its own ticks.

## Writing a line

- **Always:** `cineShow` (or its own setting). The ticks stay, so When... brings them back. A rule is kept in `rowWas` (below).
- **When...:** chips write the lists they always were. The quill opens the rule editor, with Reset to grid and Opacity while hidden,
  without Follow a row.
- **Same as...:** `ns.SetRowLeader`. The menu has the page's rows, and the row it started with if that's elsewhere.
- **Never:** ticks, rule and limits off. Before that they're copied to `db.rowWas[key]`, and When... puts them back. Only the page
  reads `rowWas`. It's the one new saved table.
- **A leader changed:** a follower that reads "Same as" gets `rowFollow` written, so it goes on following. One that reads anything else
  keeps its old ticks first, as today (`KeepFollowers`, `UI/GridRows.lua:873`).

**Health and power limits.** Three columns and two links (`UI/PersonalResources.lua:29`) become one slider and what's under its `>`:

| Control | Key |
|---|---|
| Health under | `...Always` (out of combat) |
| > In combat | the key itself. At 100% it's the In combat chip, not a slider |
| > After a fight | `...Calm` |
| > Fully shown at | `...Fade` (health only) |

The In combat chip is lit when the tick or either limit's In combat is on, and turning it off clears all three. A touched column's
links are written off, so no other column moves with it.

## Page by page

Rows are `ns.COMBAT_SHOW`'s (`Frames.lua:3330`), so a client without a frame has no line for it.

| Page | Frames (More) | Limits, Also, events | Old switches |
|---|---|---|---|
| Unit Frames | player, petframe, target, tot, focus, focustot, castbar (totemtimers, targetcircle, selfhighlight) | Health and power: `prHealthPlayer`, `prPowerPlayer`, `prPetHealth`. More: Wait at pull, Rage counts until 0, Mana text | showInUnits, showInPlayerCast, showInHighlight, personalResources |
| Personal Resources | prd, prdpower, prdmana | `prHealthPrd`, `prPowerPrd`, `prPowerMana`, `prdManaRecent`. The same More | showInPrd, prdKeepUp |
| Party & Raid | party, raidplayers, raidpets, raidmanager; their parts as chips | Group changes: `groupReveal*` | showInParty, showInRaid, handleGroupReveal |
| Action Bars | mainbar to right2, pet, stance (bar6 to bar8, art, totems, extra on retail) | More: spellbook, Hide keybinds, Hide macro names | showInBars |
| Gamepad Frames | the six gamepad rows | Button presses: `gamepadPress*`, `gamepadBarsFade*`. More: interact prompt | handleGamepad, tabOn:Gamepad/tab:1 and 2 |
| Buffs & Debuffs | buffs (buffcollapse on retail) | New buff `buffPeek*`, New debuff `debuffPeek*` | showInBuffs, handleBuffs |
| Swing Timer | swing, open from the start | `swingSmartShow`, `swingHideAfter`, `swingHideOffHand`, `swingRangedOnTop<CLASS>` | showInSwing, handleSwing |
| Chat | chat; its buttons, tabs and background as chips | Also: whispers, typing. Conversation, Game messages, Channels (`chat:`, `chan:` rows, each its own When). A message shows: `chatPeek*` | showInChat, handleChat, tabOn:Chat/page:2 to 5 |
| Minimap | minimap, belowminimap (waypoint on retail); the header's parts as chips | Also: Keep Open's. Reveal and Nearby Dots, each with Works in (`minimap:reveal`, `minimap:tracking`) | showInMinimap, handleMinimap, minimapKeepOpen |
| Objective Tracker | quests | Also: Quest timer. Quest updates: `questReveal*` | showInQuests, handleQuests |
| Timers | stopwatch, countdown, mirror, encounter, meters | Also: When it opens, While it runs | showInTimers, handleTimers |
| Menus & Info | xp, rep, micro, bags, topcenter, durability, errors, raidwarning, voice, flags | Every N%, For: `xpPeek*`, `repPeek*` | showInInterface, handleInfoBars |

Bubbles (`handleBubbles`) and Error Messages (`handleErrors`): see No tabs.

**Same words as now** (one name per thing): "Players" is "Raid frames" in the mock. The build keeps one of the two everywhere.

## Drawn in the second round

The first mock missed these. Compared since with every setting id on both clients: each has a place, or is one of the old switches above
or on a page's other tab (now folded in: No tabs). The mock's **Game** choice shows what only one client has.

| Setting | Where |
|---|---|
| The unit frames' 63 part rows | **Parts** chips in the frame's line, each with With it / When... / Never |
| Same as target (Target of target, Focus, Focus target of target) | The first Parts chip. Lit: no others. Off: their own, copied from Target's (`ns.CopyTargetParts`) |
| Party: Classic / Raid style, Shared / Separate | **Style** and **Settings** at the top of Party frames' line. The closed line says the style first (the user, 2026-12-26): "Classic · In combat", "Raid style · Same as Raid frames", "ElvUI frames · In combat"; read from the game each time the page is drawn, no copy kept. Shared: the open line has nothing else. Separate: its own When and parts (`rspartyplayers`), and a line Party pets (`rspartypets`) |
| The addon drawing the group; Heal Vision's link | The addon's name in Style's place; the link at the end of Raid frames' line. Only while true |
| Gamepad: Edit Mode layout | + More |
| Chat: Except lines with no bubble; Get notified of updates | + More: the first under Hide your messages, only while that's on; the second stays on Chat |
| Chat: Quick Join button; Typing's own When | A Parts chip; the Typing chip under Also |
| Minimap: Other icons, Use Questie DB, Not for Shortest Path | Reveal's chips; a switch that comes with Map pin |
| Minimap: Addon compartment; Hunting your prey, Quest waypoint (retail) | A Parts chip; an Also chip; a line of its own (`alwaysShowWaypoint` = its Always) |
| Minimap: Nearby ore, herbs and treasure, Mark where it is, Node icons | Reveal, only where the game answers a pretend mouse. **No client does today** (Forever stopped at 70862; retail and Classic Era never did): the mock's "Forever, older build" |
| Minimap: the Dot names list | Nearby Dots > Dot names, a view of its own |
| Objective Tracker: Scenario progress; retail's timers switch | Chips; a switch, said as "Quest timer" in the line |
| Buffs: Not while skyriding, Collapse buffs button (retail) | New buff; a line |
| Personal Resources: Show Cine Mana Bar, its mana limits (`prPowerMana`) (retail) | + More, the line goes with it; Mana under |
| Action Bars: Extra action and zone ability (retail). Menus & Info: Bags, Flag carriers | Lines; the last in + More |
| The game's own options: Personal Resource Display, Track Quest POIs | The gold frame, now at the end of + More |
| Self highlight's choice in the game (Circle, Off) | Beside its name; Off in red |
| Opacity while hidden | The rule editor's footer |
| Classic Era: focustot's own on/off (`unitPartsFocusToT`) | Its Never (not drawn: the mock has no Classic Era) |

Also kept from the grid: a frame lit on screen while the mouse is on its line (`UI/RowPeek.lua`), a Style override's word, a row
greyed while another addon draws it.

## Switches on the lines (third round, the user: "make it easy to toggle advanced sections on")

- Every event line (Reveal, Nearby Dots, New buff, Conversation, Group changes, Button presses, Quest updates...) has its switch on the
  line, left of the `>`. One click, without opening it. The On / Off pick inside goes.
- Off keeps its settings: the line says Off, opened they're dimmed, and on again they're as they were. On with nothing picked: all of it.
- A line with a setting of its own for this (New buff, New debuff) writes that. The others write their settings off and keep them in
  `rowWas`. A folded Show Advanced switch follows rule 2.
- A slider that can be Off (Health under, Rage under, Every, Until it ends...) has a switch too: on brings back its last value.

## Nameplates & Names, one page (2026-12-26, the user: "the nameplate and name section is very confusing")

**OK'd by the user 2026-12-26 ("Good to go"), as the mock shows it. Not built.**

Drawn first as two pages, each with its own list of the same people. Now one: a list of people, and for each what's over their head. In CineMode that is
their nameplate (its name in it), or just their name, or nothing: `ns.NAME_GROUPS`' own comment says why (a unit with a plate gets no name of its own).

From `CreatePlatesPanel` (`Options.lua:13043`), `ns.NAME_GROUPS` (`Effects.lua:23`), `Plates/FollowGame.lua` and both clients' setting ids.
One line in the left list, no tabs. Every setting stays its own: only the page is one.

| Today | Where |
|---|---|
| Two pages, two page switches (`handlePlates`, `handleNames`) | Two columns, Nameplate and Name, each with its switch on top. None by the title |
| The two grids | A line per kind, an answer in each column: Always / When... / Never. A click on an answer opens it under the line. No Same as: these rows can't follow another today. Two more chips: In PvP combat, PvP |
| A kind only one of them has (Enemies in, Minor, Your pet; Critters and pets, My name) | The other column is empty |
| Target, Mouseover | At the top, always out, as they go before the kinds below |
| Enemies in | The first line in Enemy, as on today's Enemy tab, with its yards in its name ("Enemies in 30 yd") |
| The rest of the kinds | Three sections: Enemy, Friendly, Friendly NPCs. Folded to start with (the user, 2026-12-26: "its a lot to scroll through"), then as you left them (`SectionState`, as today's kinds). Folded, the whole page fits without scrolling in English. A green dot by a folded one: something in it shows now. A click in the picture, search or `/cine find` opens the section with the line; folding closes the line in it |
| Tabs' switches (`tabOn:`) | Gone from the page. They fold as in rule 2: off reads Never on its lines |
| Minions, Minor | A line under their kind: out while that's open, or while an answer isn't the same |
| All names | + More. At the top of the list while it isn't Always, as it holds back the whole column |
| Guild names, Raid marker | + More |
| Dungeons & raids tab (`plateInstance*`) | A pick in the line of Friendly players, its Minions and Friendly NPCs. These, and the lines that go by them, have no Instances chip |
| Show within (yd) (`plateWithinFriendly`, `plateWithinNPCs`), Enemies in (`plateNearYards`) | One column, Range, with a pick on each of the three headings, in sight while folded: Enemy has Enemies in's yards (paler while that line is Never, as it does nothing then), Friendly and Friendly NPCs have Show within. Each keeps its own tip, as they differ: Enemies in brings near ones up, Show within fades far ones. By the person, not in either answer: it fades the plate and the name (`Effects.lua:3787`, `:3976`). Same steps as today, same reach: Minions, Recent allies and TRP3 players go by Friendly players', Service NPCs by Friendly NPCs'. Dimmed while Nameplate is off, as nothing runs then (`Effects.lua:6768`) |
| Render distance: NPCs, Players | A line under Parts that says both ("NPCs 60 yd · Players 60 yd"); a click opens the two sliders |
| Parts tab | The Parts line, chips each with a When, its switch the tab's |
| Use custom parts (`plateOwnParts*`) | In the Nameplate answer of each of the nine kinds, with Never too: a targeted bandit's plate goes by Hostile NPCs' parts (`PlateKindOf`, `PlateParts.lua:2085`), whatever that line says. "Same as Parts" is the first chip and the parts are there beside it, dimmed. A click on one makes them this kind's own, starting from what was shown; "Same as Parts" takes them back |
| "Using the Parts tab >" | The other way round: the Parts line has a Custom row with the kinds that have their own (a click goes to it) and + Add, a menu of the rest |
| Service NPCs: Kinds, Show, Far behind walls; TRP3 lines | In their Name answer |
| Settings tab | + More: Allow offscreen nameplates, and the gold frame with Show offscreen nameplates |
| What the game's options have (`RespectBox`'s line) | Nothing on the page while they're all on (the user, 2026-12-26: "when its on we keep the setting hidden below to help clean up, but we show it when its off"). One that holds a kind back shows on that kind's heading, in its column, folded or not: "Off in game: Minions" (NPC names set to some of them: "NPC names: " and which). Its kinds' answers say "Off in game" in red. Turned back on in its frame, the button stays until the frame is closed. Not while the column is off (`ns.follow.State`, `SubOff`, `NPCChoice`) |
| Your game options | A click on that opens the gold frame there: each option, still asking first. An option that holds a line off is in that line too, while it does. All of them, on or off, are always in + More: a gold frame, Enemy, Friendly and Friendly NPCs, a button for each column |
| Respect Blizzard setting (three a page) | In the same frame, one in each section's. Off: nothing on the heading, as nothing is held back; "Not respected" in + More |
| Always show nameplates off; names held back (`namesAlone`) | A line over the list, only while true, with the switch or button that fixes it |

**The picture:** seven people at most, each with their line's name under them. It changes to the enemies, the friendly players or the NPCs when you open a line whose person isn't in it.
**Parts, the write:** a click on a part while following copies the Parts line's rows over the kind's own, even over ones left from before (what you see is what you
keep changing), so not `CopyDefaultPlateParts` as it is, which keeps old ones. Clicking Same as Parts off goes by `CopyDefaultPlateParts`, as Use custom parts does today.
The same chips on Unit Frames' Same as target lines (Focus, Target of target): dimmed parts, a click makes them their own.
**Links:** both old page ids (`/cine find`, search, `handlePlates` and `handleNames` glows) open this page.
**Check:** Respect on, a game option off: the picture asks `ns.follow.RowOff`, never a copy of its table. Nameplate off with names alone: a plate still shows where the
game's own options show it (`Effects.lua:470`), which the mock doesn't draw.

## Mouseover (2026-12-26, the user: "Add all three tabs")

Three lines in the left list since the tabs went: **Mouseover** (the hover groups), **Tooltips** and **Cursor**. Each keeps its own
switch by the title (`mouseover`, `handleTooltips`, `cursorHide`).

**Hover Groups** (`CreateMouseoverPanel`, `Options.lua:23058`). The picture is the whole screen, faded: pointing at a frame brings up what comes with it, by the
addon's own groups; a click opens its group. A frame in no group comes up alone; those are listed in one line under the groups, In no group, folded with their count (the user, 2026-12-26).

| Today | Where |
|---|---|
| A group's card, On/Off, icon, frames as chips | A line: icon, name, its first frame and how many more, when it works if not always, its key, its switch |
| Members, parts menu, Add a frame | Chips with an x. One with parts opens them. + Add opens the search |
| Also bring this group up for | All ten as chips, no search |
| Works (its Show in row, `hover:<id>`) | Always / When... No Never: that's the switch |
| Stays after mouseover, Hover reach (bars only), Hide/show key (two), name, icon, Delete | In the open line |
| On their own | Under the list, only while there are some |
| Stays after mouseover (default) | + More |

A click on the icon opens today's picker (`ns.HOVER_GROUP_ICONS`; the mock only goes to the next one). `hoverGroups` is still copied from the defaults only at the
first change (`ns.CopyHoverGroups`), so opening the page writes nothing. Frames this client hasn't stay in the group, unlisted.
**Check:** the picture asks `ns.GetHoverGroups` and the game code's own rule, no copy of it.

**Tooltips** (`CreateTooltipPanel`, `Options.lua:20785`).

| Today | Where |
|---|---|
| Show tooltips (`tooltip:All`) | The Tooltips line: Always / When... / Never. Its rule can still tell kinds apart (`tipenemy`...) |
| Where they show (`tooltipCursorMode`) | Position, in that line |
| After hovering for, the 17 parts by two columns, No wait for | The Parts line. Open, the picture has On first hover and After N sec: a click on a tooltip's line shows or hides that part |
| `tooltipFullAfter` at 0 | The Parts line's switch off. The number goes to `rowWas` |
| Mouse still (`tooltipStillMode`, `tooltipHideStill`, `tooltipShowStill`) | A line: Hide or Show, After, each with its own seconds as now. Off: the switch. Saved at 0 seconds also reads Off |
| Filtered tooltips (`tooltipNeverShow`) | A line with how many; chips, and a box to type one |
| Fade in/out, the Show or hide tooltips key | + More |

**Cursor** (`UI/CursorHide.lua:966`). The Experimental warning stays, same words, same 5 seconds, over everything till it's accepted.

| Today | Where |
|---|---|
| Show in (`cursor:hide`), Gone after, its keys | The Cursor Hide line. The picture has one more moment, In a camera mode, where it works to start with |
| Replace cursor icon, its cursor, Game's cursor over things | A line with its switch. Open: today's icon browser, on the page (the mock has 13 cursors, the game many more) |

**Also changes:** `Dev/` tests and links that open "Mouseover groups", "Tooltips" and "Cursor Hide" keep their page ids.
**Tests:** new `mouseoverpagematrix.lua`: every default group and one of your own, each control, both clients; the saved settings the same before and after
opening; what the picture brings up against what the frames pass does. `tooltipFullAfter` and the still seconds at 0.
**Performance:** closed, nothing. The picture changes only when the pointed frame does. A group's chips are made when it's first opened.

## Removed: speech as a bubble (the user, 2026-12-26: "i want to get rid of this feature")

Two settings that hang together: **Hide speech you can see as a bubble** (`chatHideBubbled`, on by default) and **Show off-screen bubbles**
(`chatSpeechBehind`, off by default, needs the first), the bubble low on the screen for speech from behind you. Both go, with
Show emotes too (`chatSpeechEmotes`) and the bubble's 11 look settings (`speechBehind*`; its place, X and Y, is kept: below).

**After** (the user, 2026-12-26: "Stay quiet", always on with no switch): a say, yell or NPC line whose bubble shows on screen never brings
chat up. One with no bubble on screen does, by its chip in Conversation, and so does an emote. No bubble of ours for either.

| Player now | After |
|---|---|
| Both as shipped (switch on, off-screen bubbles off) | The same |
| Off-screen bubbles on | Speech from out of view, and emotes, bring chat up instead |
| The switch off | Chat no longer comes up for speech they can read in a bubble |

The last two change what a player set: a What's new line, and the user's OK on the `upgrade-declared.txt` lines.

| File | What |
|---|---|
| `UI/Speech.lua` | Goes, from both `.toc` files too. Two things in it are used elsewhere and move out first (below) |
| `UI/Chat.lua:1054` | **Stays:** the wait for a bubble (`PeekUnlessBubble`, `WatchBubbles`, `PeekOwnLine`), without its `chatHideBubbled` test. Goes: `SpeakOrPeek` (a line with no bubble: `PeekWindow`) and the emotes' branch. `ChatStaysUp` loses its `chatSpeechBehind` line. Bubbles switched off in the game, or their kind off: chat comes up, as now |
| `UI/Bubbles.lua:905` | `HideOffScreenBubble` goes too: only hiding a kind of bubble still used it (`:996`), and that goes (next section) |
| `Options.lua:11785`, `:17614` | Out: the Chat page's switch; the Bubbles tab's Show off-screen bubbles, its Style button, Show emotes too. The rest of the tab goes too: Removed: the Bubbles page |
| `Style/BubbleStyle.lua`, `Style/Studio/Frames/Names.lua` | The Behind Bubbles tab goes, so Bubble Style has no inner tabs, and it's reached from Style only |
| `Visions/EmoteVision.lua:178`, `:1003` | The echo of your own emote goes. The card's place is read from the old spot: see below |
| `Profiles/ShowMe.lua`, `Welcome.lua`, `ProfileChoices.lua`, `ProfileModules.lua:843` | The "Speech" tile, and the Quietest choice's line and its `pure-chat` part |
| `Slash.lua`, `Dev/DemoHub.lua`, `UI/Why.lua`, `Changelog.lua` | `/cine debug speech`, the demo, the Why words. Old What's new entries stay as history |

**Moves out of Speech.lua first:**
- `ns.SpeechLife`: how long Chat Cam's subtitles stay up (`Camera/ChatCamSubtitles.lua:123`).
- `ns.SpeechBehindSpot`: Emote Vision's card sits over that spot until it's moved. It must stay where it is for everyone, also for those
  who dragged the box, so the place is still worked out the same way and `speechBehindX/Y` stay saved and read.

**Tests:** new `speechgonematrix.lua`: each say, yell, NPC line and emote, chip on and off, bubble shown or not, chat hidden or up; your own
lines as before; the emote card at the same place before and after. Changed: `speechedges`, `barsfadeagainmatrix`, `windowsclearbars`,
`styletabsmatrix`, `inertuimatrix`, `Dev/RollSpotTest.lua`. `Tools/upgrade-check.py`.
**Performance:** the wait for a bubble (up to 0.3 s a line) stays as it is now for most players. No frames for lines of our own.

## Removed: the Bubbles page (the user, 2026-12-26: "Remove them")

Gone: the page's switch (`handleBubbles`), when Say, Yell, Party and NPCs show (`bubble:*` rows, `bubbles<Kind>Always`) and Keep bubbles on screen
(`bubblesOffTop`). The game's own chat bubble options decide again. **Stays:** the look (`bubblesStyle`, Style > Chat Bubbles), which never needed the page.
(The look and its page went too, 2026-12-27, the user: "Remove the look too".)

**Who notices.** The switch ships off, but the **Cinema** and **Shoulder Cam** setups turn it on (through `pure-chat`, for speech from behind you).

| Player now | After |
|---|---|
| Page off | The same |
| Page on | Say, yell and party bubbles go by the game's own options. A kind they had off shows again if the game has it on |
| Page on, Keep bubbles on screen on (as shipped) | A bubble at the very top can sit under the letterbox bar again |

- **The game's options must be put back once at the first login after the update.** The player's own `chatBubbles` and `chatBubblesParty` wait in `db.savedCVars`, and
  today only `ApplyBubbles` puts them back, when the page goes from on to off within a session (`wasOn`). With that code gone they'd stay on our values for good.
  So: `ns.RestoreCVar` for both at login, nothing if none is saved. This is the one thing the update writes, an exception to rule 1. Every profile's `handleBubbles` stays saved, unread.
- Chat Cam and the shoulder calibration hold `chatBubbles` too (`Camera/ChatCam.lua:1048`, `Camera/ShoulderCalibrate.lua:413`): put back before either starts.

| File | What |
|---|---|
| `UI/Bubbles.lua` | Out: `ApplyCVars`, `BubblesOn`, `BubbleKindOff`, `HideKindBubbles`, the whole lift (`Lift`, `LiftText`, the copy), the place and fight events. Stays: the look, `WhenBubble` and `IsBubbleOnScreen` (chat's wait) |
| `Options.lua:11757`, `:5089`, `:24324` | `CreateBubblesPanel`, its card and its call. "Chat bubbles" goes to "Bubble Style" in `MOVED_PAGES` |
| `Core.lua:1784`, `:2956`, `Frames.lua:1030` | The defaults, the four rows, and `handleBubbles` under `showInChat` |
| `UI/Chat.lua:1198`, `:1217` | Only the game's option is asked, not `BubbleKindOff` |
| `Profiles/ProfileModules.lua:590`, `:609`, `:846`, `ProfileChoices.lua:237`, `Profiles.lua:317` | `no-custom-bubbles` and `pure-chat` go, and the key in `advanced-pages-off` |
| `Profiles/ShowMe.lua:1262`, `UI/Why.lua:1526`, `UI/WhyPanel.lua:489`, `Slash.lua:626`, `Visions/EmoteVision.lua:178` | Their bubble tile, words and checks |
| `Style/BubbleStyle.lua:124`, `Style/Studio/Frames/Names.lua:592`, `:632` | Their tests of `handleBubbles` |

**What's new:** "Chat bubbles follow the game's own options again. Their look is under Style > Chat Bubbles." Plus the user's OK on the `upgrade-declared.txt` lines.
**Tests:** new `bubblesgonematrix.lua`: page on or off, each saved game value, Chat Cam running or not: the player's own value is back after one login and stays; the look
unchanged; chat's wait for a bubble unchanged. Gone or cut: `bubblehookmatrix`, `bubblesgatematrix`, parts of `inertuimatrix` and `stylebacklinks`, `rulewalk.lua:303`,
`Dev/GatingTest.lua:405`, `Dev/StyleLinksTest.lua`. `Tools/upgrade-check.py`.
**Performance:** less work: no look at bubbles every frame to keep them down, no reading of four rows on fights, targets and places.

## The picture

- Asks the addon's own rules with the moment's facts: `ns.RuleTest(key)(facts)`, or the ticks through `ns.CompileRule(ns.RowTicksRule(key))`.
  No second set of rules to go wrong.
- **Check:** `RowTicksRule` gives `calm` with `combat`, and In combat counts only while CineMode stays on in fights
  (`ns.StaysInCombat`). With that off, the In combat moment shows every frame.
- Drawn from the game's art only, as Style can be left out. Unlit frames stay as faint outlines.
- An event line open plays its event once.

## Files

| File | What |
|---|---|
| new `UI/ShowRow.lua` | Reads, says and writes a line; the switches' folding; `rowWas`. No frames, so it's testable alone |
| new `UI/ShowKit.lua` | On `ns.CardPage`: the line with its answer, chips, chips with a When of their own, event lines |
| new `UI/ShowPicture.lua` | Moments, clickable frames |
| new `UI/ShowPages.lua` | The pages as tables (Nameplates & Names is one, over two sets of settings); Mouseover's three in a file of their own, `UI/MouseoverPage.lua` |
| `UI/CardKit.lua` | Only what the lines need: a click area in the picture, an answer in color |
| `Options.lua` | Out: `Section`, `UnitBlocks` and the panels from Buffs to Swing. Stays: the HUD page for Cooldown Manager with Style left out, and "Other" |
| `Style/StylePages.lua:1361` | `SHOW_IN_TABS` goes (No tabs) |
| `UI/GroupFrames.lua` | `ns.GroupCard` goes, what it knows stays |
| `UI/CursorHide.lua`, `Options.lua` | `CreateCursorHidePage` (not its warning), `CreateMouseoverPanel` and `CreateTooltipPanel` go; the game code stays |
| `UI/PersonalResources.lua` | `CreatePersonalResourcesPanel` goes, the game code stays |
| `UI/Why.lua`, `UI/WhyPanel.lua` | Their links and "page is off" words name the line |
| `Cinematic.toc`, `CinematicDev.toc`, `LazyPageDefaults.lua` | The new files, after CardKit; the lazy lists made again |

**Old names keep working.** Page ids stay (`HUD:units`...). "Personal Resources", "PRD Keep Up", "Group Reveal", "Minimap", "Quest
tracker", "Chat", "Timers", "Buffs/debuffs", "Info bars" and "Swing timer" go into `MOVED_PAGES` (`Options.lua:22523`), so favorites, links
and `/cine find` land on the right line. Every `row:` and setting id stays findable, the folded switches at the line they gate.
**Reset page** puts back today's keys, the folded switches and `rowWas`.

## Waits for

Uncommitted work in the same files: `Options.lua`, `StylePages.lua`, `LazyPageDefaults.lua`, `Profiles/Welcome.lua`, `Slash.lua` (Style, Settings and
Overview pages). Build after those are committed.

## Tests

All built, then one game run, then one commit.

**Offline**
1. `showrowmatrix.lua` (new): every row, each of the states above, both clients. What the line says against what the frames pass does in each moment.
2. `showfoldmatrix.lua` (new): each old switch on and off, then each line clicked. Only the clicked thing may change.
3. Opening every page, Mouseover's three too, writes nothing: the saved settings are the same before and after.
4. The id list, before and after, both clients: none lost but the removed speech and Bubbles page settings.
5. Extended: `sectiongatematrix`, `grouprevealmatrix`, `minimapkeepopenmatrix`, `pagebynamematrix`, `pageswitchline`, `unloadedtab`, `favorites`, `hubcards`.
6. `Tools/upgrade-check.py` (nothing may change), `Tools/addon-kit/rulewalk.py`.
7. Menu Lab, Forever and retail at once, then the long languages. Each page beside the mock before any game run.

**In game**, extending `Dev/GroupCardsTest.lua`, `GameTimersTest.lua` and `RowPeekTest.lua`'s steps into one test on both clients: every page opened and shot,
every control used and put back, five frames checked live against their line (the player's by one short fight), the gamepad UI on
Forever moving over lines and chips.

## Performance

- Closed: nothing. No event, no loop, no change to the frames pass.
- Made at a page's first opening. **Measure:** time and memory against today's grid (Unit Frames alone has 63 part rows; chips are
  made when a line first opens).
- A click: one read of the page's rows for one moment, up to about 40 on Party & Raid. No loop except while an event plays.
- Row peek's 0.1 s look stays, only with the page open.

## Open

1. Done: the user OK'd every page, 2026-12-26.
2. Settled: "Raid frames", as in the mock the user OK'd (today's row says "Players"); the build uses it everywhere.
3. New words (Objective tracker, Hide outside CineMode, Nameplates & Names, Not respected, Off in game, Show within, When..., Same as..., Also, Also for, With it, Party pets, In no group, No wait for quest objective mobs) are English only till the release: their translated widths aren't checked.

## Mana and Power lines (mocked and OK'd 2026-12-26; built and tested in game the same day, run q4420)

The user, on a shaman: "its just so confusing when it says show maelstrom under 50% and its not showing", then "maybe a section
for mana and another for power".

**Today:** one share (`prPowerPlayer`) for every resource. For the ones that rest at 0 (`EMPTY_AT_REST`, `Frames.lua`) the number is
ignored: `RowRules` (`UI/PersonalResources.lua`) turns "below" into "not drained yet", and only with `drainWhenNotEmpty`. The page still
says "Maelstrom under 50%". (Wrong before: a shaman's mana isn't counted on
either game. Mana beside another resource counts only with the Cine Mana Bar up and a resource that rests full, a druid's energy.)

**Drawn** (the mock's Class pick: shaman, warrior, rogue, druid):
- A line per resource your class has: Mana, Energy, Focus "under"; Rage, Maelstrom, Runic Power, Insanity, Astral Power, Fury "over".
  Each has its own number. A druid has all of theirs, whatever the form; another form's has no mark.
- Over 0% = while you have any. In its `>`, 100% is Off.
- Gold on the slider = where the frame shows; the mark = where you are now, on the slider that decides now (in a fight, In combat's).
- "Rage counts until 0" goes; the line's switch does it.
- The closed line says the resource in use, then "+1" for the others. The picture gets a moment for it ("Some Maelstrom", "Low Mana").
- The same lines on the personal resource bar; other addons' power bars too (not drawn).

**Built** (`UI/PersonalResources.lua`, `ShowRow`, `ShowKit`, `ShowPages`, `ShowPicture`, `ShowScenes`):
- `db.prOwn["prPowerPlayer:RAGE"]` = a resource's own three numbers, written only when its line is touched, stamped with the row's three:
  the row changed since (a profile, a welcome choice), it counts again. Nothing is migrated.
- `prPowerLines`: an untouched line counts as it says (mana beside another resource; "over" by the game's hidden number). On for new
  installs and a Reset, off for players from before: there mana beside starts Off, and on Forever an untouched "over 0%" still goes by the old
  "it changed in the last 3 seconds" until the line is touched.
- Proof: `Tools/offline/powerlinesmatrix.lua` with `Tools/audit.py diff --base bda94b27`: 11,520 cells, 0 changed.

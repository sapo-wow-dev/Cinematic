# Card Vision, one page (build plan, nothing built)

Status 2026-12-26: the user asked for the plan after seeing the mock ("Write the plan... no addon code yet"). Not OK'd to build. No `.lua` changed.
Mock: `Tools/style-lab/out/card-vision-one-page-mock.html` (git-ignored: game art), built by `card-vision-one-page-mock-build.py` from
the `.src.html`. Read from the code; nothing here was run in game. **Check** = the build proves it.

## The ask

Card Vision in Craft and Emote Vision's style. "Think Apple."

## Today

Three columns, two scroll bars, 39 cards (34 on retail) plus Gains, each with a switch. "Only this card / All Danger cards" comes before
anything is changed. A card has four switches: its own, Options, Settings of its own, Sounds. Options off = the card doesn't show, as its own switch.

## The page

The picture stays on top. Under it one of three views, as `Visions/EmotePage.lua` does it.

- **Home**: the six groups, folded, each naming the cards that are on. Open: a switch for the group, and a switch and > per card; Gains
  is the last of Progress. Then Font (every card type's), and + More: clear of the chat, clear of the notch, Leatrix's two.
- **A card**, top to bottom:
  1. Look > (tiles, opening in place), Position (five little screens), Color, Size, Stays for.
  2. Its own options, Show in, In a fight, Sound.
  3. + More: Animation, Font, Layout (Style today), Outline and its color, Shadow, Capitals, Word per line, Icon and its picture; Small lines (font,
     size, color); Edge pulse and its color, Move across, Move up; in a bar: Align, With no letterbox, No bar size.
- **Gains**: its rows, Item quality, Position (Move, Reset once moved), Keep these lines out of chat.
- The picture: the real card (`ns.MakeCardPreview`), letterbox up, over a place per group (`ns.PREVIEW_SCENES`). Pointing at a card, a look or
  a position shows it, nothing saved. The words drag to one of the five spots; the Position row does the same for gamepad players.
- The eye plays the card in the picture, and on home the group's cards in turn. Seeing one on the real screen, as Test does now: a card row's own eye, on hover.

**This card, or all of them.** A change is the card's own. Once it has one, a line under the first box offers:

| Button | Writes |
|---|---|
| All Danger cards (4) | the card's own values onto its type (`cardLook<Field>_<type>`), and takes them off the card. A card with its own value keeps it |
| All Combat cards (8) | the card's own values onto every card of the group. The Sleeping bag left out, as now |
| Reset | the card's own values off |

Only fields changed on this card are written, never the whole look. No new setting for any of it.

### What the mock leaves out, and the build must have

- **Undoing a change to a whole type.** After "All Danger cards" the line is gone, and nothing on the page puts the type back. In Look, a type
  you changed has a gold dot on its tile, and "Reset Danger" sits under the tiles.
- **Undoing one setting** (the gold dots today): right-click the row's name, said on its tooltip; the name is gold while the card has its own.
- Any color (the game's picker), outline, small line and pulse colors, the icon picture (`ns.IconBrowser`), No bar size.
- "Your words" under Words when it's Custom; Subzone's and New zone's options greyed while the card they need is off, with the reason on the tooltip.
- The Sleeping bag (Forever): Color, Size, Show in; More: Font, Outline, Shadow, Align. No Look, Position, Stays or Sound.
- Each card's tooltip (`TIPS`), on its row and its name. RareScanner's note goes there too.
- Sliders start where every page's do (`UI/CardKit.lua`, 200 in), not at the right edge as drawn.

### Gone

The list's search, its filter and chip, the colored squares, the group pages, All cards as a row, Test, Next, the scope bar, Fine-tune as a box, and three
switches per card. The settings search and `/cine find` still open the right card.

## Existing players: the same cards as before

The three switches (`tabOn:Card:<id>:settings`, `:style`, `:sounds`):

| Switch off | Update step | Why |
|---|---|---|
| Options (`settings`) | the card's own switch off. Zone's also turns off `timeOfDayMessage` | same effect today. The login time of day asks for Zone's Options switch, not Zone's own (`Core.lua:9023`, `Recap.lua:263`) |
| Settings of its own (`style`) | the rule below | |
| Sounds (`sounds`) | **nothing: the key stays** | it becomes the Sound row's None |

**Why Sounds keeps its key.** Entering combat, Entering a PvP fight and Leaving combat share one list (`combatSounds`), and Boss's rules are in it too. One card's silence
can't be written into that list without silencing the others. Kept, None on one card is only that card's, and its rules come back when it's turned on.

**The rule for `style`.** Setting the card's values back to their defaults is wrong, for two reasons:
- Some cards ship with values of their own (`cardAlign_rested`, `cardOffsetY_revived`, `cardPulse_combatIn`...). Switch off = without those too.
- A card can follow another (Subzone, the flights and boats follow Zone; New zone follows Discovered). The switch skips the parent's values
  for that card, but its children still read them from it.

So, per save:
1. Read what every card shows now (`Resolve`, saved values, "general" kept as it is), with the switches as saved.
2. Each card with its switch off: every look field to the word `"default"`, the switch's key gone.
3. Parents before children: a field that now reads differently from step 1 gets step 1's value, on that card.

Tried on the real `Cards.lua` offline, 400 made-up saves per client, every field of every card: 0 saves changed with this rule, 399 (Forever) and
397 (retail) with plain defaults. With only one untouched card's switch off, plain defaults changed nine cards on Forever and seven on retail; the rule, none.

Costs, to be OK'd with this plan:
- A player with Settings of its own off loses the values parked behind it (as with Emote Vision).
- A value written by step 3 is the card's own from then on: it no longer follows its type.
- Settings of its own off **and** Enable Style off: the card can move to where it ships (Rested from the bar's left to its middle). Both off only.

**Where it runs**: `ns.CardPageForImport(store, base)` in `Migrations.lua`, once (`cardPageV1`), not on a new install: the live settings, saved
profiles (each with its `ns.RawProfileBase`: a profile holds only what differs), reset points, backups, deleted profiles' backups; and in `Profiles/Share.lua` for a code
older than the next `defaultsSince` (20270116 now). Cards of the other client in a save are converted too. The parent, type and shipped-look tables must
be readable with Visions switched off (`Cards.lua` is inside `ns.Module("visions")`): the step carries a small copy, and a check fails if it stops matching.
A card already off keeps its options; nothing else is written.

## Fixes found on the way (own commits, before the page)

Both done 2026-12-26 in one commit, with this plan. Not seen in game.

1. **Revived in the Top bar landed above the screen.** It ships 15% higher (`cardOffsetY_revived`), and `CombatVision.lua` added that in a bar
   too. Now a card whose words would all be past the edge stays in its bar. Any card moved that far had it. `Tools/offline/cardbaroffsetmatrix.lua`:
   "gone" before, in the bar after, both clients; `carddrawmatrix` unchanged. On the new page, picking a spot also puts Move up back to 0 on a card that
   ships with one, so Revived in the Bottom bar isn't drawn 15% above it.
2. **Death's tooltip and note** said "Only with the death camera on". Now "Only with Death Vision on", which is what the code asks.

## Settings on today's page (2026-12-26, `ns.PageSettings()["Card Vision"]`: 2856 on Forever, 2593 on retail)

The new page must record every one of them, for Reset page, the profiles' lists and the settings search. Without a control today, so easy to lose:
`cardThirdX` and `cardThirdY` (the lower third's spot, moved in Edit Mode), and every type's `cardLook<Field>_<type>`. `combatCueVolume` (Cue volume)
is in the Sound row's rules, once for all cards. The three switches' keys: only `:sounds` stays.

## Work

1. `Visions/Cards.lua`: `CardPartOff` keeps only `"sounds"`; the `settings` and `style` checks go here, in `CardMoments.lua:634`, `Recap.lua:263` and `Core.lua:9023`. The
   sounds keys' defaults move here from the page. The two fixes above.
2. `Visions/CardsPage.lua`: the page on `ns.CardPage`. Kept: `MakeCardPreview`, `CardsLink`, `OpenCardSettings`, `CardsOldPage`, `CardEventFlash`, the tips.
   Gone: the list, `LookGrid`, `OpenPicker`, `Parts`, `BuildOptions`' stacks. One set of look rows, filled for the open card, not one per card.
3. `Visions/CardOptions.lua` (new, both TOCs): each card's own options as a table, not code.
4. `UI/CardKit.lua`: the Show in box moves here from `EmotePage.lua:224`, used by both. **Another session has uncommitted work in this file: build after it lands.**
5. `Visions/CombatSoundRules.lua`: the rules editor opens under the Sound row. The fight cards' row says the list is shared, on its tooltip.
6. `Migrations.lua`, `Profiles/Share.lua`, `LazyPageDefaults.lua` (made again).
7. Old names keep opening the right place: `MOVED_PAGES` (`Options.lua:22541`), Death Vision's Look link, `Style/StylePage.lua`, `UI/Find.lua`, `UI/WhyFeatures.lua`.
8. Guide, What's new. Translations at the release.

## Performance

Nothing new in play: a card reads its look through the same `Resolve`, with one table read and one string fewer per field (the `style` check). The page is still built when first
opened, with fewer frames: one card's rows instead of 39 rows and every card's options at once. Look tiles: 22 small drawn screens, made when Look first opens. A loop runs
only while the eye plays or the words are dragged. Measure: opening the page, a card and Look, before and after. The update step runs once per save.

## Tests

- Offline, new: `cardpagekeep.lua`, the rule above on both clients (the made-up saves, profiles, backups, an older code, a new install untouched), and the copy of the tables.
- Offline, new: `cardonepage.lua`: every setting id the old page had is on the new one (list them **before** building); the three buttons; both resets; a drag to each spot.
- Offline, there now and touched: `cardpage`, `cardrows`, `cardfind`, `cardsearchmatrix`, `cardresetownmatrix`, `cardspots`, `cardpanelmatrix`, `cardoptionsplaced`, `cardspageswitchmatrix`,
  `bosssoundsmatrix`, `loginlinesmatrix`, `questdonesoundmatrix`, `questdoneleftmatrix`, `gainscardkit`, `sleepbagalignmatrix`, `pvpcardrowmatrix`, `hubcards`, `modules`. A changed
  expectation needs the user's OK.
- `upgrade-check.py` (its new lines in `upgrade-declared.txt` with the user's OK), Menu Lab on both clients, then `--menu-changed`, `rulewalk.py`.
- Dev tests using the page: `CardEventsTest`, `PvpCardTest`, `CheckupFixesTest`, `GainsCardTest`, `StyleLinksTest`, `BlockedLineTest`.
- One game run per client: home, a group, a card, Look, More and Gains shot beside the mock; one drag; one "All Danger cards" and its reset; Revived in the Top bar.

## Not checked

- Dragging the words inside the settings window, in game; the preview at 560 x 220 with its zoom.
- How a long card name or group line fits in German and Russian.
- The mock's font is a stand-in and its words are drawn about 1.5 times too big.

# Roll Vision looks from the game's own art: plan

Asked 2026-12-21, after Emote Vision's art looks. Mock (not in the repo, the
art is the game's): `Tools/style-lab/out/roll-art-mock.png`. Nothing built.

## The looks

The user picked **C** (2026-12-21): it is the default for new installs and resets.
**Built 2026-12-21: C alone**, as `rollLook` "classic" beside "plain" (today's
card, unchanged: the new icons, check and borders are Classic's only). The
Style tab has a two-choice row, not tiles. A, B and the lab below are not
built. Test ledger: `Tools/tests/roll-look.md`.

| Look | Art | Note |
|------|-----|------|
| A Loot history | `LootFrame\LootRollFrame`: card, timer track, border and fill, pick icons, winner's check, pending dot; `LootToastAtlas` quality icon borders | Made for this window. The card stretches to any number of rows |
| B Roll frame | `LootFrame\LootToast` (the game's roll popup, the same size as our card: 277 vs 280), rows in a worn tray | Looks like the popup it sits beside. Its head is a fixed height |
| C Classic | Emote Vision's parchment, worn rim and tray (`ns.EmoteCardBack`, `ns.EmoteWornEdge`) | One family with Emote Vision |
| Plain | Today's three: game's frame, flat, nothing | Kept |

Every look also takes, over today's card: the pick icons from the history sheet,
the pending dot in place of typed "...", the check for the winner, and the
quality border round the item's icon.

## Settings

- New `rollLook`: tiles at the top of Roll Vision's Style tab, as Emote
  Vision's. Style page in look C's theater preview.
- "Cards on" (`rollPanel`) applies to Plain only. Bar texture and bar color
  still apply: an art look's own bar is the default choice.
- Existing players keep today's card: a `Migrations.lua` update writes Plain
  where no look is saved (live, profiles, backups), as `emoteLookKeptV1`, with
  its line in `Tools/upgrade-declared.txt`. New installs and resets get the
  default picked below.
- A client without a sheet or atlas falls back to Plain.

## States every look has to draw

Rolling (bar, dots), revealing (numbers one by one), won, everyone passed,
tied, winner only, expanded raid card (8+ rows), footer lines, dock button and
X on the top card, two columns (8 cards), words instead of icons, and compact
(your choice still due: no icon, no bar). B has no compact head: it shows the
tray alone there.

The preview on the Vision tab and the Style tab's preview draw through
`FillCard`, so both pick the look up.

## Build

1. `Visions/RollWindow.lua`: a `ROLL_LOOKS` table; `StyleCard` / `StyleRow`
   dress a card by it (nine-slice for A and C, header plus tray for B).
2. `Style/RollStyle.lua`: the tiles.
3. Migration, default, `Profiles` key lists, locales at release.
4. A lab as Emote's: `Tools/style-lab/roll_dump.lua`, `build.py --roll`, every
   look in every state above, at text 70, 100, 140%; checks for words past the
   card or on the rim, and cut names.
5. `Tools/offline/rolllooks.lua`: looks, fallback, the update.
6. One game run (`rollfit`): the test rolls in every look, every shot opened.

## Performance

`Layout` runs 10 times a second while a roll is on. Art is dressed only when
the look changes (`styled ~= styleVersion`), textures made once per card (about
60 on a nine-sliced parchment card, 8 cards at most), nothing made per tick.
The bar drains by width and tex coords. `SetStateIcon` runs on every tick
today: with atlases it keeps the row's last state and skips an unchanged one.

## Not verified

- The mock's pieces were cut from the sheets by eye and measurement, its font
  is a stand-in (Marcellus), its scale is not the game's.
- Atlas names (`lootroll-*`, `looting_itemcard_bg`) come from the game's UI
  code on Forever; `C_Texture.GetAtlasInfo` in game confirms them. Which piece
  of the sheet each name is, is assumed from its shape.
- Retail: not looked at.

## Round 2: Emote Vision's quest window (2026-12-21, mock only, nothing built)

Asked after Classic shipped: the same details as Emote Vision's card. Mock (not
in the repo): `Tools/style-lab/out/roll-quest-mock.png`, beside the game's roll
popup and today's card. The popup is drawn from `GroupLootFrame.xml`, not a shot.

What Roll Vision takes from it:

| Emote card | On a roll card |
|------------|----------------|
| Face in the corner ring | The item's icon (tooltip on hover, as today) |
| Gold name in the title bar | Item name, in its quality color |
| Red X | Close; the dock button beside it |
| Parchment, one big line | "5 of 5 chosen", "Thrall won: Need" |
| Dark tray, red buttons | The player rows; no buttons (you roll on the game's popup) |
| Gold cast bar | Time left to roll (yellow, not the quality color) |

- Your choice still due (the popup is up): no ring, no parchment; title bar,
  "1 need", rows.
- Replaces Classic's card rather than adding a look: Classic has not shipped,
  and Plain stays for existing players. No new setting or migration.
- About 29 units taller a card (the parchment): three stacked cards about 90.

Build: `ns.EmoteQuestFrame` / `ns.EmoteQuestOk` (EmoteVision.lua) from
`RollWindow.lua`'s `StyleCard` / `FillCard`; its red close button, fonts and
cast bar; round icon mask. A client without the frame's art keeps today's
Classic card. Raid cards and two columns keep their layout.

Check: `Tools/offline/rolllooks.lua`, then one `/cine debug rolllook` run.
Cost: about 20 textures a card, made once; the parchment is cut again only when
the card's size changes, so nothing new per tick.

## Round 3: part of the game's drop popup (2026-12-21, B built)

Next to the popup the other looks read as a different window: it is near-black
with a thin grey border, ours is brown leather or parchment. This round uses
the popup's own art (`Interface\LootFrame\LootToast`): its inside, grey border,
recessed name box, icon border, die icons and yellow timer bar.

| Mock | While you choose | After you pick |
|---|---|---|
| A: one taller window | the whole card under the popup: icon, name box, rolls in a second box | the card alone, same place |
| B: drawer | only the rolls, narrower, hung under the popup (no name twice) | grows into A |
| C: popup size | 277x67 like the popup; picks counted where the buttons were | the winner's die and roll there |

Open: where the card sits. To read as an extension it has to sit against the
popup (a new place beside Left / Center / Right, or the only place for this
look); the game stacks several popups, which decides which way ours grows.
If built: replaces the unreleased Classic look, Plain stays, no new setting or
migration for the look. Cost: about 35 textures a card (border and boxes are
nine pieces each), made once; nothing per frame.

The card's inside is the bank's pitted iron (`BankFrame\Bank-Background`, tiled,
at 0.6), solid, with the two boxes at 0.65 so it shows through them: the
popup's inside under its boxes read as black boxes on a see-through card
(the user picked iron, 2026-12-21).

# Emote Vision menu: plan

Status: OK'd and built 2026-12-25 (`Visions/EmotePage.lua`); game runs in `Tools/tests/emotepage.md`.
Mock: `Tools/style-lab/out/emote-vision-menu-mock.html` (git-ignored: game art), built by
`emote-vision-menu-mock-build.py` from the `.src.html` and `emote-vision-menu-mock-dump.lua`. Its cards are laid
out by `Visions/EmoteVision.lua` itself, offline.

## The ask

Redo the page after Craft Vision's. "Think apple."

## Today

Four tabs, each with its own switch. Whether a card needs a nameplate decides which tab it is on. 20 moments, each a
fold with a When line, a list with > ^ x buttons and a separate picker window.

## The page

The card is the menu: the real card on top, staying put while the rest scrolls.

- **Home**: four groups (Help from others, Meeting people, Your group, Yourself), each naming the moments that are on;
  one open at a time, a switch and > per moment. Then Look >, Position (Move, Reset once moved), Show in (`emote:all`).
- **+ More**: Stays for; Ignore repeats for (0 = Off: one slider for the tick and its minutes); Only while you stand
  still; Gamepad answer button (Forever only).
- **A moment** (its >, or a click on a button of the card): back, name and switch under the card; Show in; its own
  extras; every emote as chips. Gold = on the card, a click adds or takes off, six at most. Drag the card's buttons to
  reorder.
- **Look**: tiles with the card in each look, pointed at = shown on top. + More: Size, Their face, Font, Word size,
  Outline, Shadow.
- The eye on the card plays the cards that are on, in turn. A moment's eye (on hover) shows the real card, as Test did.

Gone: the tabs, the paragraph, Next card / Pause, Test, 3/6 counts, > ^ x, the picker window, Back to the defaults
(the page's own Reset does it).
Moved: Ignore buffs from your group, onto Someone buffs you, as "From your group too" (the same key, turned round).
"Needs a nameplate" goes into those moments' tooltips.

Shown only to players who have it picked: Classic (old), with its Border row (no other look reads `emoteBorder`).

## Existing players: the same cards as before

Same keys. Three switches go, so once per profile (reset points too):

| Switch off | Becomes |
|---|---|
| `emoteVisionPlates` | its moments' own switches off |
| `emoteSettings` | its settings written as their defaults |
| `emoteStyle` | its look settings written as their defaults ("classic" where `emoteLookOldDefault`) |

Cost to know: a player who turned one off loses the values parked behind it. `emoteVisionRepeats` off = slider at Off,
its minutes kept.

`emoteStyle` also follows Enable Style (`styleGeneral`): with that off the card keeps its starting look, as now.

## Work

1. `Visions/EmoteVision.lua`: the page. The preview's card (`ns.MakeEmoteVisionPreview`) becomes the picture, with
   plate moments too; hit areas over its buttons for click and drag. The picker's list becomes chips.
2. `Migrations.lua`: the table above. `Core.lua`: the three switches out.
3. The page names Emote Vision Settings / Style / Nameplates go: `Options.lua`, `Style/GeneralStyle.lua`,
   `Style/StylePages.lua`, `Style/VisionsStyle.lua`, `Style/Studio/Frames/Visions.lua`, `Dev/PlateSwitchesPage.lua`.
   Old links open the new page.
4. Guides, What's new. Translations at the release.

## Performance

Nothing in play changes. The page is still built when first opened. Chips: a pool, rebuilt on a search or filter, not
per frame. The Look tiles are the cost to watch: 14 real cards, up to about 120 textures each on the worn looks. Make
them when Look is first opened, or keep today's simple drawn tiles if that hitches; measure first.

## Tests

- Offline: a matrix of the migration table, old code against new; `emotepagematrix`, `emotelooks`, `emoteallrow`,
  `gatetreematrix`, `stylebacklinks`, `styletabs`, `hubcards`, `modules`, `visionlooksgatematrix`. Several pin the old
  tabs: a changed expectation needs the author's OK.
- `upgrade-check.py`; Menu Lab on both clients, then `--menu-changed`; `rulewalk.py`; `build.py --emote`.
- One game run per client: the four views shot beside the mock, one chip added, one button dragged.

## Not checked

- Dragging the card's buttons inside the settings window, in game.
- Retail: the page and the card there.
- The mock's fonts are stand-ins, a long emote name shrinks where the game widens its button, and Font, Word size,
  Outline, Shadow and Move don't change the mock's card.

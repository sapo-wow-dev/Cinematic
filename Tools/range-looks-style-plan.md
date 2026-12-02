# Range Vision: a style page for every look

Status: PLAN, placement answered (2026-12-02): one page with a look picker; Range Hint Style becomes its Chevron and name look. Not built yet.
The user: "you can easily style each of these and they all have different
style settings ... each setting gets its own style page with an easy link to
it. similar to how we style cards".

## How cards do it (Visions/CardsPage.lua)

- One page, Card Style, serves every event: opened with an event picked
  (its row's Style button), the event's icon and name as its title, a preview
  at the top that plays the card, the event's own settings under it.
- Tabs on top lead back (Events) and across (Card Types: shared bases).
- Each event row has buttons to its Settings / Style / Sounds.

## The same for Range Vision

### The link

On each of Range Vision's four tabs:
- a palette button (ns.StyleIcon, the Style pages' own link) right of the
  **Out of range** list, opening the style page **of the look picked there**
  (None: greyed);
- one right of each in-range tick (Ripple, Ripple, One edge flash), opening
  that one's page.

On the style page, the gear (ns.SettingsIcon) leads back to the tab it came
from.

### The page

One page, **Range Look Style**, like Card Style: opened with a look picked.
- Title: the look's name and icon (Trail of dots, Lock-on brackets, ...).
- A **look picker** row under the tabs (all 16, grouped by tab) to move
  between looks without going back.
- **Preview** at the top: a small stage (a figure, a target with a plate,
  the screen's edges) playing the walk in (3, 2, 1 steps, in range) with the
  picked look, drawn by the real drawing code; plus **Test** for the real
  screen.
- The picked look's settings under it, each look its own (below). Reset puts
  back today's look for that one only.
- Range Hint Style (the chevron's page, its Mark / Text / Background /
  Motion tabs) becomes the **Chevron and name** look of this page.

### Each look's settings

Shared by every look (on each page, its own copy): **Color** (Use the mark's
color: on to start with, as now / its own swatch), **Opacity**, **Fade**
(in/out seconds).

| Look | Its own |
|---|---|
| Chevron and name | as today: Mark, Text, Background, Motion |
| Trail of dots / chevrons / Arc of dots | Size, Spacing, Most marks (1-4), Rise (how far up), Arc width (arc) |
| Ripple (under you / nameplate) | Size it grows to, Thickness, Length (seconds), Rings (1-2) |
| Lock-on brackets | Corner length, Thickness, Gap per step, Flash as they shut |
| Hanging dots | Size, Spacing, Most dots |
| Dotted underline | Thickness, Dot spacing, Gap under the bar |
| Name warms up | Far color, Near color (the mark's to start with) |
| Dim the nameplate | Darkness |
| Warm edge | Depth, Strength, Sides (all / top and bottom / sides) |
| Focus pull | Tint, Strength |
| Letterbox squeeze | Bar color, Height per step, Feather |
| Top edge | Height, Strength |
| One edge flash | Depth, Strength, Length |
| Camera breathes | How far (yards), Speed |
| Camera leans | Turn strength, Tilt strength, Speed |

### Rules it follows

- Style module gate: the page in Style (Load Style) and Visions (Load
  Visions) both; every default lives in Visions/RangeLooks.lua, so the looks
  draw as today with Style left out (as RangeHint does).
- Page switch gates all: the page's Enable Page off = every look's default.
- Default means reset; Reset per look and for the page.
- Menu as shown: every page opened from its link, r:Overlaps, a shot each.
- No text resizing while walking: no size follows distance (sizes are set,
  steps only move or hide marks).
- Font max 120 / Cyrillic swap for the chevron's words (as today).
- Hide unclickable: Camera looks' style on Forever and retail alike.

### Tests

- Offline: each look's settings read by its drawing (a change shows on the
  stand-in frames), Reset gives today's values, Style left out gives today's
  look, the link opens the picked look's page.
- In game (kit test, hands off): every link clicked from its tab, the page
  opened on the right look, nothing overlapping, the preview playing (a shot
  per look), Test on the real screen with CineMode on.

### Size

Big: the preview stage (drawing code made to draw on a preview frame as well
as the real screen) and 16 looks' settings.

## Answered (the user, 2026-12-02)

1. One page, Range Look Style, with a look picker (as Card Style), opened
   from a palette button by each tab's list and each in-range tick.
2. Range Hint Style becomes that page's Chevron and name look (its Mark /
   Text / Background / Motion tabs inside it); Range Vision's Look tab opens
   the page.

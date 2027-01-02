# Range Vision: Distance, its own group with a color for each range

Asked by Papyrus (Discord, 2027-01-02, client not given): several spells, the text's color changing with each one's range.
The user: "might need its own group within nameplates", "think apple". Mock: Tools/range-distance-colors-mock.src.html
(+ -build.py, into Tools/style-lab/out). Nothing built; waits for the user's OK.

## Today
Distance is a look of a row, so each row has one spell and two colors. A nameplate can have several Distance rows, but they
share one line of text, drawn in the first showing row's color (Visions/RangeMarks.lua, DrawFamily, "one line however many
rows show it"). In the page's strip a Distance row looks like one more spell icon.

## The group
Range Vision > Nameplate gets a picker beside its name: Looks | Distance.
- Looks: the page as it is, without the Distance tile.
- Distance: one line from 0 to 45 yd, colored up to each spell, the last color past them all. Click a color or a spell, change
  its Range and Color under it. + adds one (five at most). Then Show, Size and More (Text, Side, Line up, Show in).
- A range is a spell on your bars, Melee, or a plain distance (so "yellow at 20 yd" needs no spell; also the way to do Cone of
  Cold and Frost Nova, which the game can't check).
- Under you and Target frame draw the same Distance with the same code: the same group there, each with its own colors.

The rule: the color of the shortest range your target is inside; past them all, the out of range color.

## Built 2027-01-02 (uncommitted; the user: "Build it / I build it as mocked, Under you and Target frame too")
As below, but: the farthest range is the Distance row's own spell and in range color, only the closer ones are in the new setting
(rangeYards<Family>Ranges<CLASS>), so a player with one range has nothing new saved and In range means inside the farthest. A
plain distance is saved as its yards below 0. Show on Off: rangeYards<Family>Off. Checks: Tools/offline/rangedistance.lua,
rangedistancepage.lua; in game: Tools/tests/range-distance-colors.md.

## Build
1. Visions/RangeMarks.lua: read the steps with the settings (sorted once by yards), pick the color in Draw and in RangeMarksTick
   (today the tick changes only the words). Nothing known yet: the last color stays.
2. Setting: rangeYards<Family>Steps + class, text, "" to start with (spells differ by class, as rangePlaceSpell does). "" draws
   as today, from the row's spell and its two colors. The Distance stays a row underneath, so its When, Show in and
   Turn off in keys are kept as they are.
3. Visions/RangePage.lua: the picker, the range line, the rows. Distance rows leave the strip and its tile. The new part in a
   file of its own, Visions/RangeDistance.lua (RangePage.lua is 1763 lines; local and upvalue limits).
4. Visions/RangeStage.lua: the picture's words take the same color, by the same function.

## Existing players
- One Distance row: looks the same. Its group opens with two colors, its spell's and out of range's.
- Several Distance rows: the text looks the same until they change something in the group. The other rows' spells are offered
  there as ranges, in the color the text has now.
- Rows with a different When or Show in each: left as they are, both still count.
- When has more choices than Show (Coming into range, An attack is too far...): kept, and listed for who has one.
- Side is one setting for the icons and the distance (rangeSpot<Family>). It stays shared, so changing it in either group
  moves both. Own sides would be a change of their own.

## Cost
Off or one range: as today. The distance is already asked 4 times a second, 4 questions at most, and a range on one of its stops
(5, 10, 15 ... 40) needs no more. A spell between stops (33 yd by a talent): one more question, 0.0034 ms, shared with its
icon's. Nothing per frame, no tables made per check.

## Known, no probe needed
Spell and distance checks on your target are plain in fights on both games (q05f4, q84a9; rules forever.range.items-on-target,
forever.spellrange.melee-plain). On Retail only 5 to 15 yd were seen switching.

## Checks
- Offline, both clients: each range's color on a walk in and out; two spells of one range; a talent that moves a range past
  another; a spell with a least range; no answer yet; a new target; old saves with one, two and mixed rows unchanged (upgrade-check).
- Menu: build.py --menu for both, then --menu-changed (German and Russian: the name and the picker on one line).
- In game, one run: extend rangehint's walkin step with three ranges, reading the color against the distance. Forever, then Retail.

## Size
Medium, one session.

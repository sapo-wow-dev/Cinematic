# Range Vision: one page, new and improved looks (build plan, nothing built)

Status: plan, 2026-12-25. No `.lua` changed. How the addon works today is read from the code, not run in game.
**Check** marks what the build has to prove.

| Mock | Source | Artifact |
|---|---|---|
| The page | `Tools/range-vision-menu-mock.src.html` | https://claude.ai/artifact/PneUPhUdmYijFWvKewJLPW |
| Improved looks | `Tools/range-vision-improve-mock.src.html` | https://claude.ai/artifact/ExJjpbcEr458sunXREjbEz |
| New looks | `Tools/range-vision-ideas-mock.src.html` | https://claude.ai/artifact/WrM8vvVShHfTL494fGFxp6 |

## The ask

- The page is hard to understand. Redo it the Craft Vision way: a picture, one Spell row, the eight places, + More.
- Papyrus's requests: Auto by talents, a set range, cooldown and red on the spell icon, distance as numbers, icons on the nameplate and target frame.
- Always, with an Out of range color and an In range color.
- All eight new looks, and the current looks improved.
- The title row sits under the picture. Both stay put while the rest scrolls.

## The main rule: a new page over the same settings

The engine already has what the page needs: up to several rows a place, each with its own look, spell, When, Show for at least and
Show in (`ns.RANGE_SLOTS_OF`, `Visions/RangeHint.lua:77`). A chip on the new page **is** one of those rows. No key is renamed or moved.

| New saved setting | What | Starts as |
|---|---|---|
| `rangeOff<Place>` | The place's switch, its rows kept | false |
| `rangeHintInR/G/B` | The page's In range color | blue (0.36, 0.72, 1), Click's today |
| `rangeLook<Look>InOwn`, `InR/G/B` | A look's own In range color. Click and its ring have theirs already | off |
| `rangeSpellYards` | Set ranges, as text: `spell id:yards`, joined by commas | empty |
| `rangeIcon<Place>Size`, `Red`, `Cooldown` | The spell icon on Nameplate and Target frame | 100%, on, on |
| `rangeHintRed`, `rangeHintCooldown` | The same two for Under you's icon, which exists today without them | off |
| `rangeLook<Look>Motion`, `Arrive` | Only for looks with no such switch today | on |

New values: `always` for a row's When, `page` for a row's spell (Same as the page), `talents` for the page's spell.

The page's own spell is `rangeHintSpell<CLASS>`: the one-spell setting from before the rows, still saved but read only by old upgrade steps.
**Check** that those steps can't write over it when an old code is imported.

## What stands in the way today

1. **A look belongs to one row** (`COPY.Holder`). The mock has three spell icons on the nameplate. Icon and Distance have to be drawn per row.
2. **The spell icon is one frame, under you only** (`markRow`). Nameplate and Target frame have no icon and no distance.
3. **Too few rows:** Nameplate has 3 and Target frame 2. The mock allows 6.
4. **A place has no switch.** Today it's off by setting its look to None, which forgets the look.
5. **Colors:** a look has one color. Only Click has a second.
6. **Set ranges need a way to measure.** Proven on both games (The probe, below).
7. **Over 100 fine settings** live on the separate Look tab (`Style/Studio/Frames/RangeLooks.lua`). They need a home.
8. **No page has a picture that stays put.** `CreateScrollPage` scrolls everything.
9. **Both files are near Lua's limit of 200 locals.** New code goes in new files.
10. **The mock is taller than the game.** Nameplate Style has about 501 px under its header; the mock used about 584. The picture becomes
    140 high and 611 wide, as Nameplate Style's stage, not 192 by 560.

## The probe: the game can check set distances

Run on Forever 2026-12-25 (`/cine debug rangeitems`, q05f4, `Tools/tests/range-items.md`). **The Range slider goes in, on both games.**

- **Stops: 5, 10, 15, 20, 25, 30, 35 and 40 yd.** No item for 8. 45 isn't settled, so it's left out until a run shows it.
- **Works in fights:** plain answers, nothing hidden or blocked. The distances flipped in order on a walk up to the enemy.
- **0.0034 ms a question.**
- **Items' data has to be asked for** once, when a row first needs a distance. Until then, and when an answer is empty, the look keeps its
  last state and asks again.
- **Seen on beasts only.** Three items are kept per distance, in case one refuses a kind of enemy. The built feature's run tries another kind, and a
  class with ranged attacks to compare with.
- **Retail works too** (q84a9, same day): 5 to 45 yd including 8 and 45, in fights, same cost. The enemy started under 20 yd away, so only 5, 8, 10 and
  15 were seen switching; the built feature's retail run starts farther off. Retail's slider has 8 and 45 as stops, Forever's doesn't yet.

The items come from our own probe. RangeLens's code isn't copied.

## The page

Reuses `ns.RowKit` (`Style/RowKit.lua`): boxes, columns, lines, dots, rows of settings. That file is part of the Names page work, not
committed yet. **Build this after it lands.**

### Home

| Part | What it does |
|---|---|
| Picture | Today's preview (`ns.MakeRangeVisionPreview`), with the enemy draggable and each spell's icon where its range ends. The eye plays or pauses. It keeps deciding through `ns.RangeWhenShows`, so it can't drift from the game |
| Spell | The page's spell. Opens the list: Auto, then the attacks on your bars, each with its yards |
| Where it shows | Eight places, each with a small picture, a switch and > |
| + More | Show in (today's All rows), Out of range color, In range color, Color by |

- **A place's switch:** off writes `rangeOff<Place>` and keeps its rows. On, with no look yet, picks its first look.
- **It shows on** when any of its rows has a look and it isn't off, so existing players see what they have.
- **Same as the page** is what a new row's spell starts on. Today every row only has its own.
- **Existing players:** when all their rows in use check the same spell, it becomes the page's and those rows follow it, so the Spell row
  works for them and nothing on screen changes. With different spells, each row keeps its own.

### A place

Picture, then the title row (back, name, switch), then what scrolls:

| Part | What |
|---|---|
| Chips | One per row, its spell's icon. + adds one (`ns.RangeRowAdd`), x removes it (`ns.RangeRowRemove`) |
| Tiles | Every look, drawn by `ns.MakeRangeLookScene`. A look another row has is dimmed with that row's spell icon; Spell icon and Distance never are |
| Card | Spell, Range, When, the colors, and the look's Art |
| Icon's own | Red out of range, Cooldown |
| + More | Show in, Show for at least, Size, then the look's fine settings |

Rows the mock left out, given a place here:

- **Which attacks count**, for An attack is too far and An attack goes off: today's list, right under When.
- **Fine settings:** each look's own groups from today's Look tab, under its More, minus color and size. Same settings, one page fewer.
- **The spell icon's words, background and motion:** under Spell icon's More, for Under you only.
- **Color by** (your color, the theme's, your class's, the spell's school): on home's More.
- **Under you's spot:** still Edit Mode, with the same line as today.
- **"Not running":** gone. The page can't make two rows share a look. A profile or import that does shows the second chip dimmed.
- **The page switched off:** rows go gray, as Craft Vision.

### When and the colors

| When | Colors shown |
|---|---|
| Always (new), Every click | Out of range color, In range color |
| Any other | Color |

- **Color** is the look's color today, whatever its When. So a row set to In range keeps the color it has.
- **In range color** paints Always's in-range state, and the moment of arriving in the improved looks.
- **The dots:** the look's own look first (gold art stays gold), then colors, then any color. Picking one on March, Halo, Arrows or Beacon
  also turns on its Tint, or nothing would change.
- **Always, in range:** Halo, Reticle, Brackets, Arrows, Beacon, Distance, the portrait ring and the icon stay up. Chevrons, Dots, March,
  Ripple and the screen edges arrive, then go.
- **No Always:** Faded portrait, Camera, Self highlight, Sound.

### Auto by talents

`ns.TalentTreePoints` (`Atmosphere/LowHealth.lua:604`) already reads the points in each tree on Forever; Vitals Vision uses it. Retail uses your spec.

- A short table names each tree's main attack (Frost: Frostbolt, Fire: Fireball, Arcane: Arcane Blast). The first one on your bars wins.
  None there, or no points yet: today's rule, the longest attack on your bars.
- Asked again on the talent events and when your bars change. Never on a timer.
- **It's a new value,** `talents`, the page's default. Existing players keep `auto`, listed as "Longest range" only for those who have it.

## The looks

### Improved

Out of range each one moves; coming into range each has a real arrival. The mock is the reference.

| Place | Look | Out of range | Arriving | Its switches today |
|---|---|---|---|---|
| Under you | Chevrons, Dots | light runs ahead; they roll | launch; burst into a ring | none: new Motion, Arrive |
| | Reticle | a scan down its rows | blue as it locks, a ring out | none: new Motion, Arrive |
| | Ripple | as today | closes in on you | none: new Arrive |
| | March | the lit arrow glows | all dash ahead | Moves; new Arrive |
| | Halo | as today | tightens, one echo | Moves, Spins, Flash |
| Nameplate | Brackets | drift | snap shut (this is Lock on) | Flash as they shut; new Motion |
| | Arrows | wind up | hit the bar | Nudge, Flash as they shut |
| | Beacon | bobs | falls, squashes, a ring out | Moves, Lands |
| Target frame | Faded portrait | gray, as today | color back with a sweep of light | none: new Arrive |
| | Portrait ring | as picked | closes, bursts outward | Animation, Closing flash |
| Screen edge | Vignette | breathes | opens past the edge | none: new Motion, Arrive |
| | Letterbox | a thin gold line | bars snap open | none: new Motion, Arrive |
| Click | Tracer, Bolt, Lightning | too far: breaks up before you | in range: lands, as today | none: new Arrive |
| | Ring | too far: breaks in pieces | in range: closes | none: new Arrive |

A switch a player turned off keeps that part still. Their sizes, colors, art and fades are read as today.

### New

| Look | Where it goes | Game art |
|---|---|---|
| Lock on | Brackets' new motion, not a look of its own | ours |
| Ready glow | How the Spell icon arrives | `HUD/UIActionBarFXx2` |
| Golden corners | Brackets, an Art | `CharacterSelection/TimerunningFXFlipbook` |
| Claws | Nameplate, a look. Starts on An attack goes off | `HUD/UIDruidComboPoints2x` |
| Spell circle | Halo, an Art | `SpellShadow/Spell-Shadow-Acceptable` |
| Cone | Under you, a look | `SpellShadow/ConeSplat_Static_90d_30yd` |
| Rune ring | Portrait ring, an Art | `Challenges/ChallengeModeRunes` |
| Beam | Click, a look | `AnimaChannelingDevice/AnimaChannelingDeviceLineAnima` |
| Distance | Under you, Nameplate, Target frame | words |

- The art is drawn from the game's files. None is copied into the addon.
- All seven files draw on Forever (q05f4) and retail (q84a9). A client without one doesn't list that look (`GameArt` already falls back).
- Beacon's ring in the mock is a stand-in; the game's own (`GAME_ART`) is used.
- The cone points up the screen from you. It isn't laid on the ground: an addon can't draw there.

### The spell icon, on every place

- One icon per row, from a small pool, drawn by one function for all three places.
- **Red** when out of range, as an action button. **Cooldown:** the game's own swipe from `C_Spell.GetSpellCooldownDuration`. Nothing reads the
  time, which is hidden in fights. The rule covers bars and text; `Frames.lua:15457` already hands one to a swipe. Seen drawing in a fight on both games (q05f4, q84a9).
- Several in a place sit in a line over the bar or beside the target frame, in the chips' order.

### Distance

A bracket the game can answer for, as "20–30 yd", never a single number.

- With items: the nearest two distances that differ. Without: the longest attack that doesn't reach and the shortest that does.
- Nothing known on one side: "over 30 yd" or "under 20 yd". Nothing at all: it doesn't show.

## Existing players

| Player has | They see |
|---|---|
| Never turned it on | Nothing changes. It stays off, and off the welcome window |
| Any rows | The same rows, as chips, same looks, spells, When, colors, Show in |
| Auto | The same spell, listed as Longest range |
| Different spells on different rows | Each row's own, as now |
| A place at None | That place off |
| Look tab settings | The same, under each look's More |
| **The Look page switched off** | The default looks, as now |
| An older shared code | As it looked when it was made |

One upgrade step, once per save, the way `ns.NamesAloneKeep` does it: live settings, saved profiles, reset points, backups, deleted profiles'
backups, and older codes as they're imported.

1. A spell setting that isn't saved gets `auto` written, because the defaults become `talents` (the page) and `page` (the rows). Then rows that all
   share one spell move to the page's, as above.
2. The Look page (or one of its four parts) switched off: the values they see are written and the switch turned on. The page that held that switch is
   gone, so left alone, nothing they changed would work. **What it loses:** settings saved behind the switch.

**What does change for them: the motion.** See "For you to decide".

## Performance

Today nothing runs per frame while a look rests: the game's range event wakes it, a slow check runs 4 times a second, and moving art uses the
game's own animation groups. The plan keeps that.

| Part | How often | Cost |
|---|---|---|
| Motion while out of range | Animation groups only, never our own frame loop | none of ours a frame. A vignette that breathes is one group fading its frame |
| Arrivals | Once per crossing, under a second | the same frame loop today's flash uses |
| Click breaking up | Once per click | no more pieces than today's landing, from a pool |
| Icon | On a change of answer; the swipe is the game's | one texture call a change |
| Cooldown | On the cooldown event, only while a row shows one | one question per icon shown |
| Distance from spells | On the range events of the attacks already watched | no new questions |
| Distance or a set range, by items | Asked, as no event covers them: 4 a second for Distance, 10 for a set range | halving the list takes 4 questions at most, kept once a check for every row. An item question is 0.0034 ms on Forever: under 0.06 ms a second for Distance, 0.04 for a set range |
| Auto by talents | Talent and bar events | one walk of the tree |
| More rows | 7 more: Nameplate 6, Target frame 6 | an unused row is skipped by one yes/no |
| Saved settings | The new rows add about 30 each (two a class, 13 classes) | about 210 more. **Check** login time |
| The page | Each view made as it's first opened | nothing runs while closed |

Measure before and after in `Tools/sim` and `Tools/perf`, new code against old in one session: at rest, walking in and out, four icons on a
nameplate, clicking fast. At rest has to stay within today's noise.

## Files

| File | What |
|---|---|
| `Visions/RangePage.lua` (new) | The page. Today's (`Options.lua:21170` to 22916) goes |
| `Visions/RangeMarks.lua` (new) | Icon and Distance, for the three places |
| `Visions/RangeArrive.lua` (new) | The new motion and arrivals |
| `Visions/RangeHint.lua` | More rows, the place switch, Always, talents, set ranges |
| `Visions/RangeLooks.lua` | Two colors, the new looks and arts, hooks into the new files |
| `Style/RangeHintStyle.lua` | The Look tab goes. Its links, favorites, search words and `/cine find` open Range Vision |
| `Style/Studio/Frames/RangeLooks.lua` | Stays: it describes every fine setting, and More is made from it |
| `Migrations.lua`, both `.toc` files | The upgrade step, the new files |

## Build order (one build, one test run, one commit)

The probe is the only separate game run: done, on both games.

1. **Probe:** done, on both games.
2. **Before and after check, on today's code:** each saved setup (yours, every built-in profile, every look, the Look page off, two rows on one look)
   gives the same rows, spells, When, colors and Show in. It has to pass against itself.
3. Engine: more rows, place switch, two colors, Always, talents, set ranges, the upgrade step. Run the check.
4. Icon and Distance on the three places.
5. The improved looks, then the new ones. After each: the Range Vision lab (`Tools/style-lab/build.py forever --range`), its findings and that look's frames
   beside the mock.
6. A pinned picture for `CreateScrollPage`, on this page only. **Check** the search's scroll to a row, and page shots.
7. The page. Menu Lab on both clients, then long English, German, French, Russian, Chinese and Korean.
8. Links, search words, What's new (one entry).
9. `upgrade-check.py`, `rulewalk.py`, Menu Lab, `--menu-changed`, the speed benches.
10. One game run on Forever, extending `/cine debug rangehint`. A short one on retail.

**The game run answers:** does the page match the mock and fit; does each look arrive when you cross, not before or after; do icons and their
cooldowns work in a fight; does Always change color both ways; does switching targets play nothing; are there any blocked actions.

**Checks that pin today's page or looks** and need new expectations, each listed for your OK: the offline `rangerows*`, `rangeplaces`, `rangecopies`, `rangehintstyle`,
`rangelooks`, `rangelookssnap` (its saved picture of every frame), `rangelookpick`, `rangethemematrix`, `rangethemereachmatrix`; in game, `RangeHintTest`,
`StyleStudioTest`. The rest of the `range*` checks must pass unchanged.

## Risks

- **Size.** 17 looks change and the page is new. The lab catches motion faults offline, but its game art is a stand-in, so the final look is judged in game.
- **Nameplates can't be measured in fights.** Everything new there hangs off the bar's own edges, as Arrows does.
- **Parallel work:** `RowKit.lua`, `Migrations.lua` and `Options.lua` have other uncommitted changes right now.
- **Themes** set Range Vision's color today (`StyleThemes.lua:180`). It stays the Out of range color; themes don't touch the In range one.

## For you to decide

1. **The improved motion for existing players.** Planned: everyone gets it. No saved setting changes, and each motion has its switch. Keeping the old motion as a choice
   means keeping two versions of every look.
2. **Settings behind a switched-off Look page.** Planned: written over with what the player sees now.
3. **Icon size, Red and Cooldown are per place,** not per icon as the mock has them. Planned: one line of icons in one size looks tidier and saves settings.

## Built 2026-12-25, uncommitted: upgrade lines and changed expectations approved by the user 2026-12-25 ("Do both")

Upgrade lines for `Tools/upgrade-declared.txt` (rangepagekeep.lua and rangekeepmatrix.lua: what shows stays the same):
- UPDATE rangePageV1: live and saved profiles, imports; each value written is what the player sees now.
- CHANGED rangePlaceSpell*: auto -> page: Auto follows the page's one Spell, which starts as their Auto.
- CHANGED tabOn:Range Hint Style/look:1-4: false -> true, and the looks' colors and sizes: the switch's effect is written into the settings.
- NEW ON rangeLook*Motion, rangeLook*Arrive: the improved looks, for everyone who has that look on.
- NEW ON rangeIcon*, rangePlaceAlways*4-6, rangeLookClawsOwn: only once an icon, a new slot or Claws is picked.

Changed check expectations: the brackets' arrival in rangelooks-snapshot.txt (8 lines, in both passes); 24 extra slots and 29 places in rangecopies.lua;
"page" and "talents" as the starting spell; the longer look lists; range-yards in rangesmallmatrix.lua; clicks that break up when too far;
Range Vision in place of Range Hint Style in the page lists; one page fewer in stylebacklinks.lua (20 looks, 26 pages).

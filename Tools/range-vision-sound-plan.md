# Range Vision: a Sound row (2026-12-12, BUILT, dev copy, not committed)

The user: "range vision option to trigger a sound queu / would probably only
be for coming in and out of range". The first mockup had its own short list of
sounds; the user: "why not user our sound pciker panel?". Redesigned around it,
then "Yes, build it".

History: the old Range Hint had a Sound tab (a soft cue as the mark came up),
built and removed 2026-11-25 by the user. Why isn't written down.
Dev/RangeHintTest.lua and Tools/offline/rangehintstyle.lua still check that
none of it is left (ns.RangeHintCue, rangeHintSound): those names stay unused.

## Page (Options.lua CreateRangeHintPanel)

- An eighth row, Sound, last on Alerts and on Show in. Both sounds None to
  start with; Show in ticked Always, as every row.
- Look: a popup of two lines, Coming in and Going out, each with its sound,
  a play button, Change (opens our Sounds panel beside it) and None.
- The Sounds panel is the Cards page's, in a one-sound way
  (ns.OpenSoundPicker): a pick replaces the last, its tick taken off is None,
  the groups Alerts, Chimes and Bells first. The cards' way is unchanged.
- Four pairs added to its Alerts group, for the cards too: Soft chime (206593,
  206823), Click (856, 857), Auction bell (5274, 5275), Latch (218229, 218517).
- Range: as the other rows. When: words only (In and out, Coming in, Going
  out), read from which sounds are picked.
- A speaker button where the other rows have their palette: plays them.

Settings: rangeSoundIn, rangeSoundOut (a sound's id, 0 is None),
rangePlaceAlwaysSound and the range:sound rules, rangePlaceSpellSound<CLASS>.
Sound isn't in ns.RANGE_PLACES: it shows nothing.

## Engine (Visions/RangeHint.lua CheckSound, CombatSoundRules.lua PlayOwnSound)

- Asked in Check with the other rows; a spell another row uses is asked once.
- Plays only as the same live enemy crosses. Another target, a first answer, a
  friend, a corpse, the Test and Edit Mode: silent.
- At most one a second. Crossed back inside it: silent. Ended on the other
  side: its sound as the second ends.
- Played at your Effects volume, not the cards' way: ns.PlayCombatSound raises
  the Ambience volume and stops the last cue, so a range sound would cut off
  a fight's.

## Cost

Both None: nothing asked, nothing registered (rangesound.lua checks it). On:
one more comparison in a check that runs on the game's range events, no extra
question when it shares a spell, no per-frame work, one PlaySound a crossing.

## Not known

- How each pair sounds, and whether it carries over a fight.
- Whether all eight exist on retail: the panel leaves out what a client lacks.

## Tests

- Offline: Tools/offline/rangesound.lua (both clients); the step's dry run in
  rangerowskit.lua, also with a sound the client lacks; rangelooks.lua counts 8 rows.
- Menu Lab: the row and its two popups (menu_dump.lua).
- In game: /cine debug rangehint sound. One action: an enemy targeted.

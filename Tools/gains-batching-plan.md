# Gains card: say it once, when you're done

Plan, 2026-12-21. Built the same day, not committed. Times are first guesses; the recorder run
(Dev/GainsFlowProbeTest.lua) sets them.

## The one rule

Gains are not queued one by one. They add up in a **tally**, and the card says
the tally **once, when what you're doing is over**.

## Never while

In combat, casting a gather or a craft, a loot window open, a mail or merchant
window open, dead, or on a loading screen.

## When a tally is over

| Doing | Over when | Card, for example |
| --- | --- | --- |
| Mining, herbs, skinning, chests | 4 s with no cast bar running and no loot. Two nodes close together = one card | Mined · Copper Ore x7, Rough Stone x3 · Mining 75 |
| Fishing | the line in the water counts as busy; 8 s after the last | Fished · Raw Brilliant Smallfish x5 |
| Crafting, disenchanting | the game says no repeats are left, or you stop it, then 2 s | Crafted · Linen Bandage x20 · First Aid 58 (+18) |
| Fights | out of combat, then 5 s with no loot. A new pull keeps adding | Loot · Linen Cloth x6, Wolfhide Gloves · 3s 40c |
| Mailbox (and auction pickups) | the mailbox closes | Mail · +12g 40s · 4 items |
| Merchant | the window closes; net money only, what you bought is left out | Sold · +3g 12s |
| Quest turn-in | 2 s after | Quest · Kobold Gloves · +4s · Stormwind +250 |
| Trade with a player | the window closes | Trade · +5g |
| Anything else | 3 s with nothing new | Found · Refreshing Spring Water |

A tally older than 3 minutes is said at the next quiet moment, so a long grind
still gets a card.

## Skill ups

- During an activity: never alone. The tally ends with one "Name 58 (+18)".
- Alone: only if that skill hasn't gone up for 10 minutes, or it matters (a
  multiple of 25, or it reached its cap: "Mining 75 · at your cap").
- Weapon skill and Defense: only those milestones.

## What leads

One line (the user's pick, 2026-12-21), never stacked.

Rare or better first, in its color. Then other items by quality and count,
three at most, then "+N more". Money, then reputation, XP, skill. A summary
stays up 5 s.

## Situations to get right

- Bags full, loot left in a corpse: nothing gained, nothing said.
- Guild bank and bank money: not a gain.
- A group roll you win after the card: its own short card, rare first.
- A rare drop mid-fight: held like the rest, leads the card after.
- Death: held till you're alive. /reload or logout: the tally is dropped.
- Dungeon fights: chat lines may be secret; if the recorder shows it, items are
  counted from bag changes instead.
- Mailed items may print no chat line: same fallback.
- Loot you use up right away, ammo, reagents spent: losses are never shown.

## Cost

Events only. One 4-a-second ticker while a tally is open or the card is up;
nothing with the card off. Bags are counted when a mailbox or a trade opens and
once after it closes.

## What the recorder showed (q93dd, Forever, outdoors)

- A vein: 4 taps, all from the same node, 0.3 to 0.5 s from one loot window
  closing to the next cast. Nothing said it was empty, so a quiet time decides.
- Fights: loot came from just before combat ended to 9 s after it (skinning a
  3 s cast), never 3 s apart. So 5 s of quiet holds them together.
- Loot and skill lines were readable. Money's chat line comes 1 s after the
  money; bag counts change up to 1 s after the loot line.

Not seen: crafting (the game's own UI uses GetRemainingRecasts, so the build
does too, with 2 s of quiet as the fallback), mail (counted from bag and money
changes while the mailbox is open, which works whether or not it prints
lines), a dungeon.

## Build

Visions/GainsCard.lua: the queue becomes a tally with an activity and a
closing rule; the card draws several pieces on its line. No new settings. The
feature is unreleased, so no migration. Offline: each row of the table replayed
from the recorder's log. One game test.

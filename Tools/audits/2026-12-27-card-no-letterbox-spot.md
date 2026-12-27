# Cards: top bar cards stay at the top with no letterbox up (fix card)
Fix: with no letterbox up, Quest progress and the other Ticker, Danger and Triumph cards, and a battleground's result, came up low on the left; their words now show at the top, where the bar would be
Found by: player case (2026-12-27, B225)
Code: Visions/Cards.lua STYLES; Visions/CardMoments.lua RESULT_LOOK; Migrations.lua CARD_LOOKS (the copy); Style/Studio/Frames/VisionsWorld.lua (the choice was missing there)
Clients: both
Base: HEAD

## Before / after
- Before: since v2.1.60, the lower third, for a new install or a Reset with no letterbox up (off for new installs since v2.1.67).
- After: the same spot as in the letterbox, words alone, no bar.

## Who relies on the old behavior
- Players who never picked a spot follow the shipped look ("default" or nothing saved), so the new one reaches them with no update step.
- Players from before v2.1.60 have "bar" saved (cardOwnBarKeptV1): their card is at the top in a bar of its own already; unchanged.
- A Lower third, Screen center or Don't show picked on the page: unchanged.
- Entering and Leaving combat (Don't show) and Error messages (words alone) have their own: unchanged.
- cardPageV1 reads a copy of the shipped looks (CARD_LOOKS): changed with them; cardpagekeep.lua fails if they differ.

## States (the matrix)
The card (one or two per type, the result card), what's saved for it (nothing, bar, third), a letterbox up or not.
Test: Tools/offline/cardnobarmatrix.lua forever
Test: Tools/offline/cardnobarmatrix.lua retail
Test: Tools/offline/cardownbarupdate.lua
Test: Tools/offline/cardsondefault.lua

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| card-no-bar | card=questProgress saved=nothing letterbox=none | low left | top left |
| card-no-bar | card=explore saved=nothing letterbox=none | low left | top left |
| card-no-bar | card=rested saved=nothing letterbox=none | low left | top center |
| card-no-bar | card=attack saved=nothing letterbox=none | low left | top center |
| card-no-bar | card=bossDown saved=nothing letterbox=none | low left | top center |
| card-no-bar | card=battleground saved=nothing letterbox=none | low left | top center |
| card-no-bar | card=battleground saved=third letterbox=none | low left | top center |
| cardsondefault | shipped look event=attack | third | words |
| cardownbarupdate | new install event=attack | third | words |
| cardsondefault | shipped look event=reputation | third | words |
| cardownbarupdate | new install event=reputation | third | words |
| cardsondefault | shipped look event=collect | third | words |
| cardownbarupdate | new install event=collect | third | words |
| cardsondefault | shipped look event=explore | third | words |
| cardownbarupdate | new install event=explore | third | words |
| cardsondefault | shipped look event=almost | third | words |
| cardownbarupdate | new install event=almost | third | words |
| cardsondefault | shipped look event=step | third | words |
| cardownbarupdate | new install event=step | third | words |
| cardsondefault | shipped look event=profession | third | words |
| cardownbarupdate | new install event=profession | third | words |
| cardsondefault | shipped look event=rested | third | words |
| cardownbarupdate | new install event=rested | third | words |
| cardsondefault | shipped look event=sleepBag | third | words |
| cardownbarupdate | new install event=sleepBag | third | words |
| cardsondefault | shipped look event=questProgress | third | words |
| cardownbarupdate | new install event=questProgress | third | words |
| cardsondefault | shipped look event=streak | third | words |
| cardownbarupdate | new install event=streak | third | words |
| cardsondefault | shipped look event=bossDown | third | words |
| cardownbarupdate | new install event=bossDown | third | words |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/cardsondefault.lua | a Ticker, Danger or Triumph card with no letterbox | third | words | the user, 2026-12-27: "new installs. and we need to fix it for existing users" |

## Risk
low: only players with no letterbox up and no spot picked, whose cards move to where the page says. In game: /cine debug cardevents questnobar.

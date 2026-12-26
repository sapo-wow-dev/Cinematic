# Style: Enable Style only over the game's own frames (fix card)
Fix: turning Enable Style off also took names over heads, the Zones' colors and the Visions' looks, all drawn by Cinematic (the user, 2026-12-25: "if someone disables style it will break a lot of things they dont intend").
Found by: the user, 2026-12-25
Code: Core.lua: PAGE_SWITCH, OWN_LOOKS, MasterOf, ns.NameStyleOn; Style/StylePages.lua: ns.StyleOn, ns.StyleReachesOwn, FromGeneral, ns.StyleLook, ns.VisionTextScale, ns.NamesUsualFont; Style/StyleThemes.lua: Active (own); Migrations.lua: styleOwnLooksV1; Profiles/Share.lua
Clients: both
Base: 510d8d2b47a24bab54e2d738624eae88046d5d01

## Before / after
- Before: Enable Style off: names over heads the game's text, far names shrinking on Forever, no service icons; Zones' own colors, holiday moods; Vitals, Roll, Emote, All Visions, card looks plain; the Visions' theme font and panels gone.
- After: all of those stay. Only the game's frames go back to the game's look (and Combat Text and Text on You, which stand in for the game's numbers).

## Who relies on the old behavior
- Players with Enable Style off now: no change. styleOffOld keeps the old reach for Zones and the Visions till they turn Style on; Name Style's own switch is written off, as on 2026-12-06 (ns.NameStyleKeepOff), so they turn names on themselves. No look or color of theirs is reset.
- Auto-Hide UI (turns Enable Style off, not Name Style): who has it keeps the game's names. Picked anew from now on, names keep their look, as from 2026-12-06 to 12-10.
- Style left out (Unload Style): unchanged. Names still go with it (step 2 of Tools/style-one-page-plan.md).
- Other addons: "Theirs" (Addon Conflicts) still stands a look aside.

## States (the matrix)
What each look shows by Enable Style, who had it off before, and Style loaded or left out.
Test: Tools/offline/styleownmatrix.lua forever
Test: Tools/offline/styleownmatrix.lua retail
Test: Tools/offline/namestylegatematrix.lua forever
Test: Tools/offline/namestylegatematrix.lua retail
Test: Tools/offline/farnamesgatematrix.lua forever
Test: Tools/offline/farnamesgatematrix.lua retail
Test: Tools/offline/guildlinestylematrix.lua forever
Test: Tools/offline/guildlinestylematrix.lua retail
Test: Tools/offline/visionlooksgatematrix.lua forever
Test: Tools/offline/visionlooksgatematrix.lua retail
Test: Tools/offline/atmospherelooksgatematrix.lua forever
Test: Tools/offline/atmospherelooksgatematrix.lua retail
Test: Tools/offline/holidaygatematrix.lua forever
Test: Tools/offline/holidaygatematrix.lua retail
Test: Tools/offline/stylepagegatematrix.lua forever
Test: Tools/offline/stylepagegatematrix.lua retail
Test: Tools/offline/gatetreematrix.lua forever
Test: Tools/offline/gatetreematrix.lua retail

## Meant to change
(style-own names, old=yes: the marker isn't what holds names; Name Style's own switch, written off, is.)
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| style-own | part=names style=off old=no module=loaded | plain | yours |
| style-own-retail | part=names style=off old=no module=loaded | plain | yours |
| style-own | part=nametheme style=off old=no module=loaded | plain | yours |
| style-own-retail | part=nametheme style=off old=no module=loaded | plain | yours |
| style-own | part=zones style=off old=no module=loaded | plain | yours |
| style-own-retail | part=zones style=off old=no module=loaded | plain | yours |
| style-own | part=holidays style=off old=no module=loaded | plain | yours |
| style-own-retail | part=holidays style=off old=no module=loaded | plain | yours |
| style-own | part=vitals style=off old=no module=loaded | plain | yours |
| style-own-retail | part=vitals style=off old=no module=loaded | plain | yours |
| style-own | part=roll style=off old=no module=loaded | plain | yours |
| style-own-retail | part=roll style=off old=no module=loaded | plain | yours |
| style-own | part=emote style=off old=no module=loaded | plain | yours |
| style-own-retail | part=emote style=off old=no module=loaded | plain | yours |
| style-own | part=allvisions style=off old=no module=loaded | plain | yours |
| style-own-retail | part=allvisions style=off old=no module=loaded | plain | yours |
| style-own | part=cards style=off old=no module=loaded | plain | yours |
| style-own-retail | part=cards style=off old=no module=loaded | plain | yours |
| style-own | part=damagefont style=off old=no module=loaded | plain | yours |
| style-own-retail | part=damagefont style=off old=no module=loaded | plain | yours |
| style-own | part=cardfont style=off old=no module=loaded | plain | yours |
| style-own-retail | part=cardfont style=off old=no module=loaded | plain | yours |
| style-own | part=rangefont style=off old=no module=loaded | plain | yours |
| style-own-retail | part=rangefont style=off old=no module=loaded | plain | yours |
| style-own | part=textscale style=off old=no module=loaded | plain | yours |
| style-own-retail | part=textscale style=off old=no module=loaded | plain | yours |
| style-own | part=themepanel style=off old=no module=loaded | plain | yours |
| style-own-retail | part=themepanel style=off old=no module=loaded | plain | yours |
| style-own | part=names style=off old=yes module=loaded | plain | yours |
| style-own-retail | part=names style=off old=yes module=loaded | plain | yours |
| style-own | part=nametheme style=off old=yes module=loaded | plain | yours |
| style-own-retail | part=nametheme style=off old=yes module=loaded | plain | yours |
| name-style-gate | styleGeneral=off module=loaded names=on | text=game class=no far=no | * |
| name-style-gate-retail | styleGeneral=off module=loaded names=on | text=game class=no far=no | * |
| far-names-gate | client=forever cine=on styleGeneral=off module=loaded testOff=no | held=false min=0.8 | held=true min=0.98 |
| guild-line-name-style | style=off page=on | * | * |
| vision-looks-gate | module=loaded styleGeneral=off | * | * |
| vision-looks-gate-retail | module=loaded styleGeneral=off | * | * |
| atmosphere-looks-gate | effect=tint style=loaded atmosphere=loaded styleGeneral=off look=on | look=default page=grey | look=saved page=on |
| atmosphere-looks-gate-retail | effect=tint style=loaded atmosphere=loaded styleGeneral=off look=on | look=default page=grey | look=saved page=on |
| holiday-gate | moods=on styleGeneral=off page=on | title=plain now=none reads=no tint=plain | title=holiday now=Feast_of_Winter_Veil reads=yes tint=lean |
| holiday-gate-retail | moods=on styleGeneral=off page=on | title=plain now=none reads=no tint=plain | title=holiday now=Feast_of_Winter_Veil reads=yes tint=lean |
| style-page-gate | enableStyle=off key=lowHealthStyle | off | on |
| style-page-gate | enableStyle=off key=rollStyle | off | on |
| style-page-gate | enableStyle=off key=emoteStyle | off | on |
| style-page-gate | enableStyle=off key=tintStyle | off | on |
| style-page-gate | enableStyle=off key=tintLook | plain | yours |
| style-page-gate | enableStyle=off key=emoteLook | default | yours |
| gate-tree-shape | switch=visionsStyle | styleGeneral | none |

## Expectations changed
OK'd by the user 2026-12-25 ("Yes, update them / I change what those nine tests expect, as in the table; no commit"). All with Enable Style off, Style loaded:
| Test | Was | Now |
|------|-----|-----|
| namestylegatematrix.lua | names: the game's text, class colors and far names not held | ours, held as with it on |
| farnamesgatematrix.lua (Forever) | far names' hold off | on, as with it on |
| guildlinestylematrix.lua | guild lines and titles in the game's look | Name Style's |
| atmospherelooksgatematrix.lua | the zone tint default, its page grey | yours, page on |
| holidaygatematrix.lua | no holiday moods | on |
| stylepagegatematrix.lua | Vitals, Roll, Emote, Tint looks off | on |
| visionlooksgatematrix.lua | Vitals, Roll, Emote, Card looks default; Visions' shared font and size not used | yours; used |
| namesoffwarning.lua | Enable Style off: names unstyled, the note shows | styled, no note |
| emotepage.lua | the look view covered | not covered |

visionlooksgatematrix.lua, Range Vision (left behind by 273fb1e9, not this fix): Enable Visions off: look saved, page on -> default, grey; Enable Style off with Visions on: default, grey -> saved, on. OK'd by the user 2026-12-25 ("Yes, update and commit").

gatetreematrix.lua: visionsStyle's master, Style loaded: styleGeneral -> none, both clients. OK'd by the user 2026-12-25 ("Yes, update it").

## Risk
Medium: anyone who turns Enable Style off from now on keeps names, Zones and Vision looks. Who had it off already sees no change (styleownlooks.lua, upgrade check).
Seen in game on Forever (Tools/tests/style-own.md, qe3a6): names and the zone tint after the click, and who had it off before.
Not seen in game: retail; a fight; a real Roll or Vitals card.

# v2.1.75: the matrix cells that changed since v2.1.74 on purpose (declaration only: no code fix)
Fix: none. The checkup's matrices compare the one-page settings and the last days' features with v2.1.74.
Found by: checkup 2026-12-26 (prerelease, "audit matrices vs v2.1.74"); the user 2026-12-26, old tests: "Update both".
Code: none
Clients: both
Base: v2.1.74

## Before / after
- The settings are one page each (bda94b27, 582e050f): a search, a page's name, its tabs and its picture lead there.
- Enable Style is only over the game's own frames (31ff8c34, the user 2026-12-25). Who had it off keeps what they saw (styleOwnLooksV1).
- Names past about 18 yards from the camera are smaller (6d731f38), on retail too.
- A target plate's look follows the enemy's till it has its own (60f403d1).
- The Cooldown Manager's pandemic mark has the icon's shape (Hex, Rounded).
- Turning to your target is off on a new install; nobody's own changes.
- A card's icon on the left no longer overlaps its words.
- Minimap and Personal Resources styles: a change made in a fight finishes as it ends (190ac130).
- The Weather page has Hide in fights, new and off to start (d6035154): on, no shorter view in a fight.

## Who relies on the old behavior
- Players: the changes above are what they see; each was read in the checkup's review.
- Other features: none known.

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| style-after-fight | client=forever what=in fight=yes | outside / outside / quiet | outside / inside / quiet |
| style-after-fight | what=mana | not / not / quiet | placed / placed / quiet |
| style-after-fight | what=mana fight=yes protected=yes | not / not / quiet | not / placed / quiet |
| style-after-fight | client=forever what=out fight=yes | inside / inside / quiet | inside / outside / quiet |
| style-after-fight | what=size fight=yes protected=yes | 1 / 1 / quiet | 1 / 1.5 / quiet |
| atmosphere-looks-gate | client=forever style=loaded atmosphere=loaded styleGeneral=off look=on | look=default page=grey | look=saved page=on |
| atmosphere-looks-gate | client=forever style=loaded atmosphere=loaded styleGeneral=on look=on effects=off | look=saved page=on | look=default page=grey |
| atmosphere-looks-gate-retail | client=retail style=loaded atmosphere=loaded styleGeneral=off look=on | look=default page=grey | look=saved page=on |
| atmosphere-looks-gate-retail | client=retail style=loaded atmosphere=loaded styleGeneral=on look=on effects=off | look=saved page=on | look=default page=grey |
| card-draw | client=forever | barmeta,iconleft | barmeta |
| card-draw | client=retail | barmeta,iconleft | barmeta |
| card-draw | client=forever | iconleft | ok |
| card-draw | client=retail | iconleft | ok |
| cast-plate-profiles | own=none path=changed | changed=already | changed=no |
| cast-plate-profiles | own=set path=changed | changed=already | changed=yes |
| cast-plate-profiles | key=target | default | follows |
| cast-plate-profiles | key=target own=none path=oldstring | default skipped=0 | follows skipped=0 |
| cast-plate-profiles | key=target own=set path=oldstring | mine skipped=0 | follows skipped=0 |
| cdm-pandemic | shape=hex | border shown, sweep shown, ring none | border hidden, sweep hidden, ring Hex |
| cdm-pandemic | shape=rounded | border shown, sweep shown, ring none | border hidden, sweep hidden, ring Rounded |
| far-names-gate | client=forever cine=on styleGeneral=off module=loaded testOff=no | held=false min=0.8 | held=true min=0.98 |
| far-names-gate | client=forever cine=on styleGeneral=on module=loaded testOff=no | held=true min=1 | held=true min=0.98 |
| far-names-step | client=forever cine=on style=on place=outside fight=no | min=1 max=1 maxDist=10 minDist=10 held=true | min=0.98 max=1 maxDist=0 minDist=0 held=true |
| far-names-step-retail | client=retail cine=on style=on place=outside fight=no | min=1 max=1 maxDist=10 minDist=10 held=false | min=0.98 max=1 maxDist=0 minDist=0 held=true |
| findrank-top | client=forever | Action Bar Style [Action Style] (page) | Action Bars [HUD:bars] (page) |
| findrank-top | client=retail | Action Bar Style [Action Style] (page) | Action Bars [HUD:bars] (page) |
| findrank-top | client=forever | Buffs/Debuffs [Buffs/debuffs] (page) | Buffs & Debuffs [HUD:buffs] (page) |
| findrank-top | client=retail | Buffs/Debuffs [Buffs/debuffs] (page) | Buffs & Debuffs [HUD:buffs] (page) |
| findrank-top | client=forever | Chat Bubbles [Chat bubbles] (page) | Chat Bubble Style [Bubble Style] (page) |
| findrank-top | client=retail | Chat Bubbles [Chat bubbles] (page) | Chat Bubble Style [Bubble Style] (page) |
| findrank-top | query=chat | Chat [Chat] (page) | Chat [HUD:chat] (page) |
| findrank-top | client=forever | Cursor Hide [Cursor Hide] (page) | Cursor [Cursor Hide] (page) |
| findrank-top | client=retail | Cursor Hide [Cursor Hide] (page) | Cursor [Cursor Hide] (page) |
| findrank-top | query=dialogue | Dialogue [Quest Talk Style] (page) | Quest Vision [Quest Vision] (page) |
| findrank-top | query=exp | Experimental [Cursor Hide] | Experimental [Combat Text Style] |
| findrank-top | client=forever | Minimap [Minimap] (page) | Minimap [HUD:minimap] (page) |
| findrank-top | client=retail | Minimap [Minimap] (page) | Minimap [HUD:minimap] (page) |
| findrank-top | query=hide_nameplates | Hide delay [Name Style] | Size and distance, more > Hide delay [Name Style] |
| findrank-top | query=hp | Health & Resources [Personal Resources] (page) | Health [Vitals Vision] |
| findrank-top | query=letterbox_size | Size [Letterbox Style] | Letterbox [Letterbox] (page) |
| findrank-top | query=mouse | Cursor Hide [Cursor Hide] (page) | Mouseover [Mouseover groups] (page) |
| findrank-top | client=forever | Nameplates [Nameplates] (page) | Nameplates & Names [Nameplates] (page) |
| findrank-top | client=retail | Nameplates [Nameplates] (page) | Nameplates & Names [Nameplates] (page) |
| findrank-top | client=forever | Nameplates [Nameplates] (page) | Nameplate Style [Nameplate Style] (page) |
| findrank-top | client=retail | Nameplates [Nameplates] (page) | Nameplate Style [Nameplate Style] (page) |
| findrank-top | query=quest_talk | Dialogue [Quest Talk Style] (page) | Quest talk [Camera/Cameras] |
| findrank-top | client=forever | Quest Tracker [Quest tracker] (page) | Objective Tracker [HUD:quests] (page) |
| findrank-top | client=retail | Quest Tracker [Quest tracker] (page) | Objective Tracker [HUD:quests] (page) |
| findrank-top | query=rep | Reputation [Card Vision] | + Repeat [Camera Scripts] |
| findrank-top | query=roll | Roll Vision [Roll Style] (page) | Roll Vision [Roll Vision] (page) |
| findrank-top | query=tooltips_in_combat | Combat [Tooltips] | In combat [Tooltips] |
| findrank-top | query=unit_frames | Unit Frame Style [Unit Style] (page) | Unit Frames [HUD:units] (page) |
| findrank-top | client=forever query=xp | Experience [Chat] | Experience [HUD:chat] |
| findrank-top | client=retail query=controller | Game's window with a controller [Quest Vision] | Gamepad action bars [Mouseover groups] |
| findrank-top | client=retail query=gamepad | Gamepad XIV prompt [Advanced Frames] | Gamepad action bars [Mouseover groups] |
| inert-unit-styles | part=unit page=changed | hooks=11 events=12 work=24 look=ours/fitted | hooks=11 events=12 work=18 look=ours/fitted |
| lazypage-fail | page=HUD:bars stop=none other=during | no page | open=ok picks=ok note=no calls=back other=kept |
| lazypage-fail | page=HUD:bars stop=none other=none | no page | open=ok picks=ok note=no calls=back other=- |
| lazypage-fail | page=HUD:bars stop=partway other=during | no page | open=ok picks=ok note=yes calls=back other=kept |
| lazypage-fail | page=HUD:bars stop=partway other=none | no page | open=ok picks=ok note=yes calls=back other=- |
| lazypage-fail | page=Nameplates stop=none other=during | open=ok picks=ok note=no calls=set other=kept | open=ok picks=ok note=no calls=back other=kept |
| lazypage-fail | page=Nameplates stop=none other=none | open=ok picks=ok note=no calls=set other=- | open=ok picks=ok note=no calls=back other=- |
| lazytabs-switch | made=yes how=flipped | off | n/a |
| lazytabs-switch | made=yes pageSwitch=on tab=on how=flipped | on | n/a |
| name-measure-retail | client=retail state=fresh | pxPer 1.56 of drawn | pxPer 1.00 of drawn |
| overview-outside-cinemode | switch=off | no row | shows=Off does=Off |
| overview-outside-cinemode | switch=on tick=off | no row | shows=CineMode does=CineMode |
| overview-outside-cinemode | switch=on tick=on | no row | shows=Always does=Always |
| overview-outside-cinemode | page=Graphics+ switch=on | no row | shows=On does=On |
| page-by-name | then=line | another page | asked page |
| page-by-name | page=Error_Messages | no page | asked page |
| range-yards | set=none | Frostbolt (30 yd) nil | Frostbolt 30 |
| shoulder-turning | install=new | turning=on tab=unset | turning=off tab=unset |
| special-tile-click | tile=Shoulder Cam button=LeftButton | no tile | Shoulder Cam |
| special-tile-click | client=forever tile=Shoulder Cam button=RightButton | no tile | none |
| special-tile-click | client=retail Cam button=RightButton | no tile | none |
| special-tile-click | client=retail tile=Skyriding Cam button=LeftButton | no tile | Skyriding Cam |
| style-own | client=forever style=off module=loaded | plain | yours |
| style-own-retail | client=retail style=off module=loaded | plain | yours |
| style-page-gate | enableStyle=off | off | on |
| style-page-gate | load=all enableStyle=off key=emoteLook | default | yours |
| style-page-gate | enableStyle=off key=tintLook | plain | yours |
| style-page-gate | load=visions enableStyle=on | on | off |
| style-quick-pages | page=minimapStyle reach=off | no part | switch=off |
| style-tab-group-units | u=off c=off | greyed, 1: u, 2: - | no Style tab |
| style-tab-group-units | u=off c=on | greyed, 1: uc, 2: - | no Style tab |
| style-tab-group-units | u=on c=off | lit, 1: -, 2: u | no Style tab |
| style-tab-group-units | u=on c=on | lit, 1: -, 2: uc | no Style tab |
| vision-looks-gate | client=forever module=loaded styleGeneral=off visionsStyle=on | look=default page=grey shared=own scale=1 | look=default page=grey shared=own scale=1.2 |
| vision-looks-gate | client=forever vision=cards module=loaded styleGeneral=off look=on visions=on visionsStyle=off | look=default page=on shared=own scale=1 | look=saved page=on shared=general scale=1 |
| vision-looks-gate | client=forever vision=cards module=loaded styleGeneral=off look=on visions=on visionsStyle=on | look=default page=on shared=own scale=1 | look=saved page=on shared=visions scale=1.2 |
| vision-looks-gate | client=forever module=loaded styleGeneral=off look=on visionsStyle=off | look=default page=grey shared=own scale=1 | look=saved page=on shared=general scale=1 |
| vision-looks-gate | client=forever module=loaded styleGeneral=off look=on visionsStyle=on | look=default page=grey shared=own scale=1 | look=saved page=on shared=visions scale=1.2 |
| vision-looks-gate | client=forever module=loaded styleGeneral=on look=on visions=off visionsStyle=off | look=saved page=on shared=general scale=1 | look=default page=grey shared=own scale=1 |
| vision-looks-gate | client=forever module=loaded styleGeneral=on look=on visions=off visionsStyle=on | look=saved page=on shared=visions scale=1.2 | look=default page=grey shared=own scale=1.2 |
| vision-looks-gate | client=forever vision=emote module=loaded styleGeneral=off look=on visions=off visionsStyle=off | look=default page=grey shared=own scale=1 | look=default page=on shared=own scale=1 |
| vision-looks-gate | client=forever vision=emote module=loaded styleGeneral=off look=on visions=off visionsStyle=on | look=default page=grey shared=own scale=1 | look=default page=on shared=own scale=1.2 |
| vision-looks-gate | client=forever module=loaded styleGeneral=off visionsStyle=on | look=default page=grey shared=- scale=1 | look=default page=grey shared=- scale=1.2 |
| vision-looks-gate | client=forever module=loaded styleGeneral=off look=on visionsStyle=off | look=default page=grey shared=- scale=1 | look=saved page=on shared=- scale=1 |
| vision-looks-gate | client=forever module=loaded styleGeneral=off look=on visionsStyle=on | look=default page=grey shared=- scale=1 | look=saved page=on shared=- scale=1.2 |
| vision-looks-gate | client=forever vision=range module=loaded styleGeneral=on look=on visions=off visionsStyle=off | look=saved page=on shared=- scale=1 | look=default page=grey shared=- scale=1 |
| vision-looks-gate | client=forever vision=range module=loaded styleGeneral=on look=on visions=off visionsStyle=on | look=saved page=on shared=- scale=1.2 | look=default page=grey shared=- scale=1.2 |
| vision-looks-gate-retail | client=retail module=loaded styleGeneral=off visionsStyle=on | look=default page=grey shared=own scale=1 | look=default page=grey shared=own scale=1.2 |
| vision-looks-gate-retail | client=retail vision=cards module=loaded styleGeneral=off look=on visions=on visionsStyle=off | look=default page=on shared=own scale=1 | look=saved page=on shared=general scale=1 |
| vision-looks-gate-retail | client=retail vision=cards module=loaded styleGeneral=off look=on visions=on visionsStyle=on | look=default page=on shared=own scale=1 | look=saved page=on shared=visions scale=1.2 |
| vision-looks-gate-retail | client=retail module=loaded styleGeneral=off look=on visionsStyle=off | look=default page=grey shared=own scale=1 | look=saved page=on shared=general scale=1 |
| vision-looks-gate-retail | client=retail module=loaded styleGeneral=off look=on visionsStyle=on | look=default page=grey shared=own scale=1 | look=saved page=on shared=visions scale=1.2 |
| vision-looks-gate-retail | client=retail module=loaded styleGeneral=on look=on visions=off visionsStyle=off | look=saved page=on shared=general scale=1 | look=default page=grey shared=own scale=1 |
| vision-looks-gate-retail | client=retail module=loaded styleGeneral=on look=on visions=off visionsStyle=on | look=saved page=on shared=visions scale=1.2 | look=default page=grey shared=own scale=1.2 |
| vision-looks-gate-retail | client=retail vision=emote module=loaded styleGeneral=off look=on visions=off visionsStyle=off | look=default page=grey shared=own scale=1 | look=default page=on shared=own scale=1 |
| vision-looks-gate-retail | client=retail vision=emote module=loaded styleGeneral=off look=on visions=off visionsStyle=on | look=default page=grey shared=own scale=1 | look=default page=on shared=own scale=1.2 |
| vision-looks-gate-retail | client=retail module=loaded styleGeneral=off visionsStyle=on | look=default page=grey shared=- scale=1 | look=default page=grey shared=- scale=1.2 |
| vision-looks-gate-retail | client=retail module=loaded styleGeneral=off look=on visionsStyle=off | look=default page=grey shared=- scale=1 | look=saved page=on shared=- scale=1 |
| vision-looks-gate-retail | client=retail module=loaded styleGeneral=off look=on visionsStyle=on | look=default page=grey shared=- scale=1 | look=saved page=on shared=- scale=1.2 |
| vision-looks-gate-retail | client=retail vision=range module=loaded styleGeneral=on look=on visions=off visionsStyle=off | look=saved page=on shared=- scale=1 | look=default page=grey shared=- scale=1 |
| vision-looks-gate-retail | client=retail vision=range module=loaded styleGeneral=on look=on visions=off visionsStyle=on | look=saved page=on shared=- scale=1.2 | look=default page=grey shared=- scale=1.2 |
| death-cam-switch-forever | client=forever page=off scene=on visions=on | on -> on, undo: as it was | off -> on, undo: as it was |
| music-demo-forever | client=forever demo=atmoAudio music=off | didn't start | music=0 volume=0.40 kept=0.40 |
| music-demo-forever | client=forever demo=atmoAudio music=on | didn't start | music=1 volume=0.40 kept=0.40 |
| death-cam-switch-retail | client=retail page=off scene=on visions=on | on -> on, undo: as it was | off -> on, undo: as it was |
| music-demo-retail | client=retail demo=atmoAudio music=off | didn't start | music=0 volume=0.40 kept=0.40 |
| music-demo-retail | client=retail demo=atmoAudio music=on | didn't start | music=1 volume=0.40 kept=0.40 |
| show-list-reset-forever | client=forever page=Self Text Style row=own | reset | no-rows |
| show-list-reset-forever | client=forever page=Standard Frames row=own | reset | no-rows |
| show-list-reset-retail | client=retail page=Standard Frames row=own | reset | no-rows |
| rainview-page | page=on effects=on cine=on rain=yes fight=yes-hidden | in | out |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| the tests of 5f17f1cb | each named in that commit | | | the user 2026-12-26 |

## Risk
low: declarations and tests only.

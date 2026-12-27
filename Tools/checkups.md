# Checkups

A release's phase 1 (checks, upgrade check, code audit, player impact, commit
plan), done between releases on everything since the last checkup, committed
and uncommitted (/checkup skill). `python -I Tools/release-audit.py base`
reads this file: the release audit starts at the end of the last checkup.
Since 2026-12-10 an end may be a snapshot of the whole tree (`release-audit.py
snapshot`, local ref refs/checkups/<hash>): `since` tells the release whether
anything changed after it.
Each section's header is `## YYYY-MM-DD <start>..<end>`; each item
`- [finding open|fixed <hash>|dropped]` or `- [flag ask|decided: <choice>]`.

## 2026-12-09 v2.1.45..9ec7bfbb
Read: 9 parts, +4421 -471 shipped lines; 74 commits (from v2.1.45: v2.1.46-48 were quick releases, never audited)
- [flag decided: keep, tell players at release (a subject or What's new line)] With the letterbox up, cards in different spots play together and a card's sound is skipped while another spot has a card up (3fcccd39)
- [flag decided: keep, not told] Forever: the scene zoom-back is kept per character; the old saved distance is dropped once, one zoom-back skipped after updating (1471b74a)
- [flag decided: keep] The Settings sub-tab is remembered by number: Keybinds last -> Profiles once, Unloaded -> Keybinds once (497c657f)
- [finding fixed 13e61849] Core.lua:5297 lastFightAt is only stamped by a second-half run in a fight (none on a clock since b091cb5f): Exit Calm Timer when healthy reads a fight end seconds early -> stamp at the fight's end (PLAYER_REGEN_ENABLED / first run out of it). Only with no frame fading (the frames pass marks the half due every 0.5 s or less in fights otherwise)
- [finding fixed 964b2d46] Camera/Camera.lua:4118 the director asleep in a fight (SetLive(false) decides once, decideFightSeen true) stamps the fight's end when it next wakes, maybe minutes later: Calm Timer cameras wait from then (8fbe5d45) -> clear decideFightSeen on sleep or stamp at the fight-end events
- [finding dropped] Atmosphere/Music.lua:325 combatMusic.lastFightAt stamped only on runs in the fight (found fixing 13e61849): the music can't come back early, its mute is the Show in row (Frames.lua's RowOnNow), whose Calm Timer counts from PLAYER_REGEN_ENABLED (Frames.lua:15287, registered while the frames rest); the stamp only labels the mute fight or place for a volume you set yourself (not tested in game) (the user: log it dropped)
- [finding fixed 6c7b9b74] Visions/CardMoments.lua:427 the Error messages card ignores hideErrorsInCombat/OutOfCombat: hidden red errors come back as cards (8fb28efd) -> return false while the game's errors are hidden by us
- [finding fixed f6fbfa05] Profiles/Profiles.lua:775 SlotPartMatches skips hoverGroups: Classic group shows picked (gold) for every hover-groups setup (5c59149c) -> compare the whole table (nil/empty vs a table differs)
- [finding fixed 5f31cf62] Profiles/Welcome.lua:3195 OnClose on the agree page returns before afterClose2: the Addon Conflicts login window is lost that login -> run afterClose2 before the page-0 return
- [finding fixed ee30725e] Support/OneMoreQuest.lua:200 Apply restores only shown rows: a row OneMoreQuest hid while faded stays dim when reused (02f68438) -> restore hidden rows too (FadeRelative to 1)
- [finding fixed 8b6c0747] UI/NodeSweep.lua:2623 risk: after login the quest widths are not built ahead until the next quest/group event; dots unmatched meanwhile (3163c4d6) -> WarmQuestWidths() when a build isn't whole out of fights
- [finding fixed 8b6c0747] UI/NodeSweep.lua:2686 risk: after one dot ask the warm build runs on every quest/group/zone event with the sweep off -> gate WarmStep on the sweep's setting
- [finding fixed 4a3eba95] Visions/CardMoments.lua:490 risk: the error card's UIErrorsFrame:Clear() wipes other lines showing (quest "5/8") -> note it, or Clear only when nothing else was added lately
- [finding fixed 2f9abb14] Visions/CardMoments.lua:441 risk (cost): each red line out of CineMode runs Fire and CardAllowed with the card ticked -> return before Fire with no letterbox up
- [finding fixed a9c8bf30] Profiles/ShowMe.lua:1556 risk: stopping the Auto Cams demo partway leaves the zoom up to 4 yd out (9d4906c1) -> zoom back to zoomFrom in StopOrbit
- [finding fixed 3aafa93e] Options.lua:3331 risk: GuideTint recolors Blizzard's and other addons' settings-list lines to their font color (10514891) -> return early for lines not ours
- [finding fixed 3ce81575] Frames.lua FactsLookDue risk: the one look after an event misses late answers (settle 0.5 s) and held facts (b091cb5f) -> look while settling; skip the hold for the look
- [finding open] Camera/Director.lua:465 risk, not known: asleep while moving, Skyriding/glide and swim/fly starts seen up to 1 s late (b39b6c81) -> a skyriding/swim replay
- [finding open] Visions/Cards.lua:662 risk, not checked: a Ticker card and a centered card in one bar may overlap (3fcccd39) -> a Menu Lab or kit shot
- [finding fixed 245b7d30] Visions/CardMoments.lua:551 risk, not known: the Explore index saved per account until a patch may keep a bad first walk (929ac971) -> faction in the key, no save of a short walk
- [finding open] Visions/EmoteVision.lua:2626 risk, not known: Forever's "looking back" may miss your own wave if the line has the first name only (1471b74a) -> a Forever emote line
- [finding open] nits: NodeSweep QuestWidthsCurrent(questWidthsFont) always true; WhyFeatures card order from pairs; OneMoreQuest table per Apply and name strings per call; OneMoreQuest plate mark lag on mouse leave; cameraHeldSeen after a lost release; Welcome raw OnUpdate (NoticeUpdate); ShowWelcomeNew re-Read resets touched; Alt+Z counts as a close; /cine why can't name bar-spot cards; CardsPage.lua:926 missing space; the big CineMode switch still square
- [finding dropped] Camera/ShoulderCam.lua AuctionFrame via C_AuctionHouse.CloseAuctionHouse (Forever's API export has it)
- [finding dropped] Director.lua MouselookStarted/Ended run twice (the second returns early: harmless)

## 2026-12-09 9ec7bfbb..df77aa38
Read: 8 parts, +1336 -140 shipped lines; 30 commits
- [flag decided: keep, tell players at release] Forever: Quick Settings works out the debuff gap and spell name's drop from the game's sizes, not the preview: picks can shift by a unit; an old pick may read edited (not checked in game) (ba50667c)
- [flag decided: keep, tell players at release] Camera rules' weather words looked at every 5 s outdoors (was 1 s): a weather camera may start up to 5 s late if WEATHER_CHANGED misses a change (not known) (0e3650f4)
- [flag decided: meant and told] Addons gone from the left list, its pages in Interface (impact scan: LABEL GONE "Addons", PAGE GONE Addons General) (3b8a9c90)
- [finding fixed e82f4e27] Profiles/Welcome.lua:2490 bug: layout on with Cinema's own frames (pure/prd), flipping only the Shoulder Cam swaps to cinelayout/cinelayoutprd: Cinema's Smart Style rows lost, Customize says Custom (0f5e0d82, 4caceccf) -> swap within the family (pure<->prd, cinelayout<->cinelayoutprd) (the user: fix now)
- [finding fixed d50435c5] Profiles/Share.lua:279 risk: a code shared before c4fec265/ae0a64b4/130e8563 leaves those keys out (equal to its defaults) and imports with the new ones: Smart rows unticked, no target arrow, no class/role icons, Discovered and Zone cards on -> pin SMART_OLD, the icon keys and the card keys where unset on imports from an older version (the user: fix now)
- [finding fixed 66b642aa] Camera/Director.lua:884 risk (cost): a held trigger's mouse word registers UPDATE_MOUSEOVER_UNIT; only RowNeed unregisters it (on a settings change): every mouseover wakes the director for the session (0e3650f4) -> register/unregister in one place by rowNeed.mouse or heldNeed.mouse (the user: fix now)
- [finding fixed 1948bf6d] UI/TooltipParts.lua:1574 risk: a late fill that skips the wait sets revealed directly: the full look snaps in without the fade (691add91) -> Reveal() (the user: fix now)
- [finding fixed 423fc904] Plates/PlateQuickPage.lua:129 bug (checked in Blizzard's source, not in game): Classic's border is SetSize(healthBarBorderWidth, healthBarBorderHeight) centered on the container (Blizzard_NamePlateUnitFrame.lua:810-819); the page's Height only sets the container's height (PlateParts.lua ReanchorSized): borderH * tall puts the debuffs' gap off with Classic style and Height not 100% -> drop * tall on borderH
- [finding fixed ceb724dd] (EllesmereUI; Questie dropped: its redraw's RefreshHighlight sets every line it uses back to 1, TrackerLinePool.lua:356-361) Support/EllesmereUI.lua:526, Support/QuestieTracker.lua:321 risk (checked in their code, not in game): rows/lines hidden while faded keep the fade on reuse, as OneMoreQuest did (ee30725e); neither addon resets a line's alpha on reuse (Questie only on hover, TrackerLinePool.lua:347-361) -> the same branch: a hidden row with cinematicOwnAlpha FadeRelative'd to 1
- [finding dropped] Profiles/Layouts.lua:222 end-cap UpdateVisibility taint: Blizzard's MainMenuBarEndCaps.lua writes no fields (SetShown only) and every SetActive caller is out of fights
- [finding fixed c13b155d] nit: cinelayout/cinelayoutprd hidden without showWhenOn (Customize says Custom)
- [finding fixed d14bceac] nit: a broken Only if polled every second
- [finding fixed bcc0414c] nits: stale comments Director.lua:290/308; ns.endCapRechecks grows in the player copy; PlateIconsOnForOld swaps ns.DEFAULTS in place; dev helpers DirectorLooksCost/DescribeDoneQuests in the player copy; LettersHeight repeats its measured body
- [finding dropped] nit: DirectorFactsEvent Rouse without padOnly (directorfactsmatrix: the same director steps with padOnly or without; nothing to fix)
- [finding fixed 7c303be6] nit: default Smart row names on retyped/re-added rows (the user: "Start blank"; a re-added row's left-behind name too)
- [finding dropped] Atmosphere/Tint.lua:1160 death screen's step shortened at rest: only slower with the dev switch ns.perfOld.restPace
- [finding dropped] Core.lua:1338 new Smart row keys reach old players: SmartNew records every old default; the new row ids weren't in the old markOrder

## 2026-12-09 df77aa38..7e43a5a9
Read: the v2.1.49 release (8 parts, +890 -120 shipped lines since df77aa38); what it left open, carried to the next release
Checks: 22 FAIL (prerelease 14:22, after the fixes)
- [flag decided: keep old for existing players] Text on You's new Side/Motion/Merge defaults: saved profiles and old share codes keep Free, Up, Merge (a70f30cf)
- [finding fixed 6c3a3ed1] Profiles/ProfilerPage.lua:120 the second after you stop turning still reads "turning" (>= doingSince.at counts an input noted at the last sample) (profilerreadout) -> > instead of >=, or note the sample's own time
- [finding fixed 9ee023c3] UI/Find.lua /cine find "cinematic bars" ranks Your Cast Bar's Cinematic theme (69f76e9a) above Letterbox (findrank) -> weigh the theme row below the page
- [finding open] lazysearch: retail's 12 results depend on whether pages were made first ("Why Is It Showing?: Nameplates" vs "Game Settings: nameplateMaxScale"), since 782bda93; cause not known -> tie order at the cap
- [finding open] check fadecheap: with the user's live Forever settings, after Show just that quest one quest row draws 0.333 where v2.1.48 drew 0.167; likely ceb724dd (EllesmereUI rows no longer dim), not confirmed
- [finding open] check "fix cards' matrices vs the last release": 759 FAIL of 484 (501 at the first run); not known whether the new cards compared to v2.1.48 explain the rise
- [finding open] checks red since before v2.1.49 or stand-in limits: simbench, simcalibrate, simcoverage, simgarbage, simturn, simturnchurn, kitbatch8 (Dev/FavStarsTest.lua:408 format of a stub table), perftest (flashpin clock noise, settlecheck), platematch (quickthemes, quickgamenumbers, stylepage), loadparts step 2 (Cinematic page shown false), lazyaudit (--write would drop frameKeysReset and styleThemeReach*: wrong with QoL on)
- [finding fixed 2fabe168] check unloadedtab: passes but its last line isn't an all-passed line -> end on one
- [finding fixed 9ee023c3] check findrank-top: Profiles, Import and 8 Keybinds queries now land on [CineMode] (497c657f) -> needs the user's OK; card Tools/audits/2026-12-09-find-export-cinemode.md written, uncommitted
- [finding open] touchpoints: 238 lines since the baseline of 2026-12-03 (a2c3027f) -> read and --update
- [finding open] other addons: DaylightUI v2.7 (11 frames not covered), BattleTextForever v1.63 (BattleTextForeverMyActions) -> /addon-support each
- [finding open] 06a68e49's subject says bannertip; it also holds the QoL test setup for addonlistall, ahdressup, chatcopybuttonrest, hubcards, pagebar and the hoverplate fix (dev-only, not rewritten)
- [finding fixed 8b6c0747] UI/NodeSweep.lua:2623 risk: after login the quest widths are not built ahead until the next quest/group event; dots unmatched meanwhile (3163c4d6) -> WarmQuestWidths() when a build isn't whole out of fights
- [finding fixed 8b6c0747] UI/NodeSweep.lua:2686 risk: after one dot ask the warm build runs on every quest/group/zone event with the sweep off -> gate WarmStep on the sweep's setting
- [finding fixed 4a3eba95] Visions/CardMoments.lua:490 risk: the error card's UIErrorsFrame:Clear() wipes other lines showing (quest "5/8") -> note it, or Clear only when nothing else was added lately
- [finding fixed 2f9abb14] Visions/CardMoments.lua:441 risk (cost): each red line out of CineMode runs Fire and CardAllowed with the card ticked -> return before Fire with no letterbox up
- [finding fixed a9c8bf30] Profiles/ShowMe.lua:1556 risk: stopping the Auto Cams demo partway leaves the zoom up to 4 yd out (9d4906c1) -> zoom back to zoomFrom in StopOrbit
- [finding fixed 3aafa93e] Options.lua:3331 risk: GuideTint recolors Blizzard's and other addons' settings-list lines to their font color (10514891) -> return early for lines not ours
- [finding fixed 3ce81575] Frames.lua FactsLookDue risk: the one look after an event misses late answers (settle 0.5 s) and held facts (b091cb5f) -> look while settling; skip the hold for the look
- [finding open] Camera/Director.lua:465 risk, not known: asleep while moving, Skyriding/glide and swim/fly starts seen up to 1 s late (b39b6c81) -> a skyriding/swim replay
- [finding open] Visions/Cards.lua:662 risk, not checked: a Ticker card and a centered card in one bar may overlap (3fcccd39) -> a Menu Lab or kit shot
- [finding fixed 245b7d30] Visions/CardMoments.lua:551 risk, not known: the Explore index saved per account until a patch may keep a bad first walk (929ac971) -> faction in the key, no save of a short walk
- [finding open] Visions/EmoteVision.lua:2626 risk, not known: Forever's "looking back" may miss your own wave if the line has the first name only (1471b74a) -> a Forever emote line
- [finding open] nits: NodeSweep QuestWidthsCurrent(questWidthsFont) always true; WhyFeatures card order from pairs; OneMoreQuest table per Apply and name strings per call; OneMoreQuest plate mark lag on mouse leave; cameraHeldSeen after a lost release; Welcome raw OnUpdate (NoticeUpdate); ShowWelcomeNew re-Read resets touched; Alt+Z counts as a close; /cine why can't name bar-spot cards; CardsPage.lua:926 missing space; the big CineMode switch still square

## 2026-12-09 7e43a5a9..48161d56
Read: 3 parts, +155 -21 shipped lines; 4 commits
Checks: 21 FAIL, none from this slice (all already open, below the new ones)
- [finding fixed 270433ac] check prerelease: the whole run stopped (WinError 206): the Lua 5.1 compile put all 1147 .lua names on one command line (35119 chars, Windows caps 32767); repo growth, no one commit -> compile in parts (Tools/prerelease.py)
- [finding fixed 2fabe168] check kitbatch8 fadedemo: still wants the old welcome window's Fading UI tile, gone with the new window (7342a7f7, b8acdc98) -> point it at the new window or retire the step
- [finding fixed 2fabe168] check other addons: crashed on DaylightUI_UnitFrames\Auras.lua missing while the addon was being updated mid-run (the file is there now) -> skip a file that vanishes instead of a crash
- [flag decided: meant and told] Shoulder Cam's "Spot on screen" / "Spot zoomed out" are now "Side on screen" / "Side zoomed out", tooltips with them (a606a8f4, told in its subject; not on What's new)
- [flag decided: meant, nothing seen] one more OnUpdate in Core.lua (11 -> 12): the smooth wheel zoom's frame, shown only while a scroll slides (a606a8f4)
- [finding fixed] Camera/ShoulderCam.lua:3663 risk, not checked: Height on screen's tilt is given back at once on every pause (indoors, mount, Show in, yourself) while the offset eases, so the camera may jump (a606a8f4) -> ease the pad back with the pause blend; fixed in the Shoulder Cam page commit after c8420750: the pad eases with the offset to the tilt-off pad, then off (q3668: smooth in game, 18/18)
- [finding fixed 20c59257] nit: ShoulderCam.lua Height block builds ("%.2f"):format(...) on every ApplyShoulderCam while Height > 0 -> cache per height
- still open, seen again: lazyaudit (frameKeysReset, styleThemeReach*), lazysearch (12 vs 12), platematch, findrank (cinematic bars), kitbatch8 favstars, loadparts, perftest, profilerreadout, simbench, simcalibrate, simcoverage, simgarbage, simturn, simturnchurn, unloadedtab, fix cards' matrices (266 FAIL of 486, was 759 of 484), touchpoints (250, was 238)

## 2026-12-10 48161d56..20c59257
Read: 4 parts, +377 -119 shipped lines; 8 commits
Checks: 24 FAIL, none from this slice (pagecost failed in the full run, passes alone: load flake; shoulderclose is uncommitted work's new test)
- [flag decided: keep and tell players] Shoulder Cam page: "Side on screen" / "Side zoomed out" are now "Horizontal offset" / "Horizontal offset zoomed out", the "Shoulder" header gone, a Turning tab second (20c59257): name the renames in What's new or the release notes
- [flag decided: dev-only for now] Range Vision Arrows, Beacon and the Lock-on Art pick (c8420750): Visions/RangeLooks.lua is in CinematicDev.toc only; keep its subject off the player list at release
- [flag decided: meant and told] Height on screen's smooth wheel adds notches up as the game's does (67d955d3); offset sliders apply at once and Vertical offset eases (20c59257); loot rolls above moved bars (427c61f3); quest done card centered on new installs, existing players migrated off (3a67504a)
- [finding fixed 86c21d91] QoL/CenterPanels.lua:766 bug: Drag windows off and a bottom bar moved to the top or side lifts the rolls over it, off screen (427c61f3) -> only bars low and across from the rolls count, no lift past the screen's top; in game still open: Tools/tests/roll-spot.md Q9-Q11 (real bars' rects, extra action button / encounter bar / talking head overlap, retail)
- [finding fixed 87ea4a55] LazyPageDefaults.lua:73 + Camera/ShoulderCam.lua:5119 risk: the new tabOn:Shoulder Cam/page:turning starts on, so a player with page:1 off gets turning back (20c59257) -> seeded from page:1 once (Migrations shoulderTurningTabV1); nit: the saved open tab moved one on past Turning
- [finding fixed fbf4cd97] Visions/CardMoments.lua:355 risk: the done card (middle) and the count card (left) can be up together, the done card muted by OthersUp; nit: it ignores an Align of "right" (3a67504a) -> the count cut before a done card in another spot; the middle only from the Ticker's left end. Still open: the done card shares the middle with the combat and error cards (as Entering combat's own)
- [finding fixed 839a635d] Camera/ShoulderCam.lua:3725 risk, not checked: the tilt eases out over the whole pause, our own cameras' openings too (20c59257) -> give it back at once for our cameras; nits: Core.lua:4254 raw SetScript OnUpdate for the smooth wheel, zoomKeys.calls test counter in the player copy (fix chosen 2026-12-10). Tilt off at once for our cameras and eased back in after (qee23 5/5); zoomKeys.calls dev-only; the OnUpdate nit needed nothing: Core.lua's CreateFrame is ns.TimedFile's, so it's timed, and it runs only while a scroll slides
- still open, seen again: lazyaudit, lazysearch (12 vs 12), platematch, findrank (cinematic bars), kitbatch8 favstars + fadedemo, loadparts, perftest, profilerreadout, simbench, simcalibrate, simcoverage, simgarbage, simturn, simturnchurn, unloadedtab, fix cards' matrices (1431 FAIL of 486, was 266), touchpoints (267, was 250), other addons (7 FAILED)

## 2026-12-10 20c59257..b459d96a
Read: 9 parts, +720 -30 shipped lines; 16 commits
Checks: 26 FAIL; 2 from this slice (sweep, lazyaudit's hiddenAlpha); luacheck (_scratch, stylegameoffmatrix), profile modules (STYLE_GAME_OFF's built-ins) and inert forever (passes on a clean HEAD) are uncommitted work's
- [finding fixed 60059b75] check sweep forever + retail: Holiday moods on throws "compare number with table" at Atmosphere/Holidays.lua:169, the stand-in's stub answering GetNumDayEvents (91fe608c) -> a C_Calendar stand-in, or tonumber() there and in the scan loop
- [finding fixed 14fbe278] check lazyaudit: hiddenAlpha not in LazyPageDefaults.lua's links (3495379e) -> its line by hand; --write still wrong
- [flag decided: keep and tell players] EllesmereUI's, DaylightUI's and ElvUI's cast bars no longer hidden while idle in CineMode, only the game's (e07546cc; EllesmereUI's was likely stuck hidden as FlareUI's): name them in the release notes
- [flag decided: meant and told] Opacity while hidden + the Rule editor's button (3495379e); FlareUI bars, tracker, cast bar, buffs (f8117765, e07546cc); close zoom keeps the shoulder (be7efd3e, Forever measured only); Turning tab follows the first tab (87ea4a55); Holiday moods off by default, new TOC file, Zones list 74 px lower (91fe608c, e5af06c9); loot rolls (86c21d91); tilt for our cameras (839a635d)
- [finding fixed 626057ce] Visions/CardMoments.lua:429 bug: in the letterbox the done card is still silent: Cards.Cut only starts the count's fade, OthersUp counts it up (fbf4cd97) -> skip a slot whose cue has cutAt; a sound column in questdonematrix
- [finding fixed 4c8d1023] Frames.lua:16953 bug: Opacity while hidden > 0, the chat button strip flickers as a chat window fades: steps use the raw alpha, the full pass ns.DrawnAlpha (3495379e) -> DrawnAlpha in the steps
- [finding fixed 224ea5af] UI/GridRows.lua:609 bug: a follower row draws at its leader's opacity, its editor says "Same as CineMode (0%)" (3495379e) -> master returns ns.RowHiddenAlpha(key)
- [finding fixed 9e7b1424] Visions/TimeOfDay.lua:189 + Holidays.lua scan risk: ignore the Tint page switch; page off, title still "Feast of Winter Veil · Dawn" (91fe608c) -> gate with ns.StyleOn("tintStyle")
- [finding fixed 37aed36c] Profiles/Profiles.lua:509 risk: a profile switch never calls RefreshHolidays; Holiday moods on by profile shows nothing till /reload (91fe608c) -> call it in SettingsChanged
- [finding fixed 872c7504] Atmosphere/Holidays.lua:49 risk: Changed by table identity: every calendar event logs and refreshes tint and title while a holiday's on (91fe608c) -> compare id and name
- [finding fixed 6526c77c] Camera/ShoulderCam.lua:827 risk: our flight camera on a flight path cuts the tilt at once (the subject says flight eases); the death camera ("dead" vs "death") eases (839a635d) -> flight eases, death cuts
- [finding fixed e2cf01fc] Profiles/Profiles.lua:1361 risk: imports don't type-check rowHiddenAlpha; a non-number value errors every fade of that row (3495379e) -> numbers only in ProfileTableShaped
- [finding fixed 0595aaff] Support/FlareUI.lua:158 risk: FlareUI buffs' hover rect is the whole aura grid, empty part too (e07546cc) -> the shown icons' rect if it shows in play
- [finding open] Visions/ZoneCard.lua:128 risk, not known: a late calendar leaves the login zone card without the holiday name (91fe608c)
- [finding open] nits, not each checked: "Same as CineMode" vs "Same (%s)"; a faint frame's floor gone drops it in one frame; Turning migration not on profile strings imported later; rolls 277 wide vs holder 256; TimeTitleNow unused; holiday title order fixed, not L["%s · %s"]; ipairs table per holiday scan; FlareUI.lua header comment; ShoulderTestEase dev hook; TintStyle onChange writes the db directly; RowFadesFrames misses late frames
- [finding open] 9e7b1424's subject is the chat strip's (4c8d1023's); it holds the Holiday moods page gate (an index.lock race between two commits). Its own subject: "Holiday moods: with the Tint page or Enable Style off, the time of day no longer names the holiday and the calendar isn't read, as the tint already stopped; turning the Tint page back on brings the holiday back at once" -> name it in the release notes from this line (main not rewritten)
- [finding fixed a206dbc5] Frames.lua:15860 ns.UpdateHiddenFloor reads db.hiddenAlpha raw, not through the CineMode tab's Settings switch: the tab's switch off still leaves frames faint (3495379e); 14fbe278's subject ("goes off with the CineMode tab's Settings switch") holds for ns.Setting only, not for what's drawn -> through ns.TabHiddenAlpha (ns.PageSetting); a row's own value stays with the switch off (the user's pick)
- [finding fixed 03eb35b3] Style/TintStyle.lua Holidays line reads raw holidayMoods: with the Tint page off it says "No holiday today." (after 9e7b1424); Enable Style toggled alone or Addon Conflicts handing Tint to another addon isn't heard (the calendar re-read at the next RefreshTint) -> the line through ns.HolidayMoodsOn; not touched (others' uncommitted Style/ edits)
- [finding open] Rule editor's "Same as CineMode (30%)" when the 30% is the followed row's (224ea5af) -> "Same as <row>" wording, the user's call
- [finding open] check qolrefreshmatrix: fails at HEAD (forever 17 cells, retail 7), not from these fixes; cause not known
- still open, seen again: lazysearch, platematch, findrank, kitbatch8 favstars + fadedemo, loadparts, perftest, profilerreadout, simbench, simcalibrate, simcoverage, simgarbage, simturn, simturnchurn, unloadedtab, fix cards' matrices (268 FAIL, was 1431), touchpoints (276, was 267), other addons (7 FAILED)

## 2026-12-10 b459d96a..476a363a
Read: 8 parts, +773 -83 shipped lines (b459d96a..0cc4a1aa, 19 commits + uncommitted); landed meanwhile and read: 2a0c39e2, 45ccb716, eefc923c, Options.lua's main page top right (uncommitted)
Checks: 25 FAIL on 476a363a, none new from this slice: the ones still open below, fadebatch + fadecheap (red on v2.1.49 too: they read the user's live Forever settings, saved 11:02 mid-run), luacheck (Tools/offline/_scratch only, untracked junk)
- [flag decided: keep and tell players] the update turns the Combat Text Style page Off too when at the game's look (952d39f4's subject lists 9 pages, not it): name it in the release notes
- [flag decided: keep and tell players] Keep the shoulder when selecting yourself works on ElvUI's, EllesmereUI's, DaylightUI's and FramesForever's player frames too, not just FlareUI's (2a0c39e2 names FlareUI only; only FlareUI tested): name them in the release notes
- [flag decided: keep and tell players] retail scenarios in a capital count as Dungeon, not City, for the per-place options (45ccb716, eefc923c): say so in the release notes
- [flag decided: meant and told] Style pages at the game's look Off (952d39f4); Special Cams tiles, Experimental notice gone (4d28796a); Vertical offset 25% on new installs (f810ece5); Lowest point slider (1c4de394); City of Dalaran a dungeon, capitals by map (45ccb716, eefc923c); Opacity while hidden under the tab switch (a206dbc5, 14fbe278); quest done card's sound (626057ce); FlareUI stance/pet/totem bars (082f783f); Holiday moods on profile switch (37aed36c)
- [finding fixed 8f52606f] Style/StylePages.lua:325 bug: Smart's marks judged by dead plate*PartTargetArrow keys; a target arrow shown by Always or Show in, plates at the game's look, turned Nameplates Off at login and lost the arrow (952d39f4)
- [finding fixed 7910e727] Migrations.lua StyleGameOffForOld bug: reset points and backups not pinned; Reset or an old backup's restore turned off a dressed Style page (952d39f4)
- [finding fixed 192df92d] Style/StyleThemes.lua PagesOn risk: a General quick setting turned Minimap and Nameplates on, ignoring the Pages tab (952d39f4)
- [finding fixed f4f42fa6] Style/StyleThemes.lua risk: our themes read "with your changes" with Minimap or Nameplates off (952d39f4)
- [finding fixed b889be3a] nit: Undo after The game's theme left the Cooldown Manager page Off (952d39f4)
- [finding fixed 812ef9ca] Migrations.lua StyleGameOffOnce nit: marked done with Enable Style off, pages left On for good (952d39f4)
- [finding fixed 9559bf63] Profiles/Profiles.lua nit: a character's own profile and unticking Character profile skipped the settle (952d39f4)
- [finding fixed 15d40282] Profiles/Welcome.lua nit: the Cinematic layout off with Enable Style off left its pages On, marks gone (952d39f4)
- [finding fixed 30772cd8] Camera/ShoulderCam.lua BarsTop + Room risk: followed frames went over addon or vehicle bars; a frame on a plate set the room (1c4de394)
- [finding fixed f6d4c310] Camera/CameraManager.lua nit: a right click on a Special Cams tile opened its page (4d28796a)
- [finding fixed 996c4c7e] check drunkcam, hoverwords, minimaptarget: confirm asks already true waited forever since the kit's ask guard (aa55d911)
- [finding dropped] Options.lua ResetPage's settle on a part's Reset: its one caller passes no page, the settle never runs (checked)
- [finding dropped] Welcome.lua's Cinematic layout plate theme not refreshed on Forever: it is (PlateQuickPickTheme's refresh + CastQuickPickTheme's BumpSettings), now pinned by welcomestylepagesmatrix.lua
- [finding fixed e56d1280] Options.lua:20054 the Cooldown Manager spell icons' Reset resets nothing: CINEMATIC_RESET_PART calls ResetPage(nil, keys), pageKeys[nil] is empty (before this slice) -> pass the page's content
- [finding fixed 215b709a d43f24e2] Style/StylePages.lua handlePlateStyle risk: Name Style's All names outline and shadow aren't counted as a change (PlateRowLook.lua); a row with a Look of its own keeps the page On even with the marks shown nowhere (the user's call)
- [finding fixed bde8a94b] Core.lua IsInCity risk, not known: retail capitals told by map zone name; each capital's map name vs its area name not checked in game (eefc923c)
- [finding fixed 7158d181] not proven offline: the arrow drawn on real plates after the login settle (8f52606f); addon bars' edges in game (30772cd8); the login order of a character profile's settle (9559bf63)
- still open, seen again: lazyaudit, lazysearch, platematch, findrank (+ findrankmatrix), talknamesmatrix, fishingloopmatrix, kitbatch8 favstars + fadedemo, loadparts, perftest, profilerreadout, simbench, simcalibrate, simcoverage, simgarbage, simturn, simturnchurn, unloadedtab, inert forever, fix cards' matrices (326 FAIL with this checkup's 11 new cards, was 268), touchpoints (292), other addons (7)

## 2026-12-10 476a363a..7555e4a0
Read: 8 parts, +1744 -193 shipped lines (476a363a..7f0f608a, 44 commits + uncommitted, the cards-on work since committed 6d6e00ae); landed meanwhile and read: 8ddecc74 (dev-only Range Vision Self highlight), 4861e390 (Names off popup, QoL/Reload dialog fix), c4027c24 (CVar two holders, its own card)
Checks: 23 FAIL on 7555e4a0, 1 new from a landing (resetcvars, c4027c24); the rest open below or before
- [flag decided: keep and tell players] the welcome window's Auto Cams switch turns on the fish, RP walk, auto-run, quest and NPC-chat cameras for anyone who flips it, existing players too (94f18a24's subject says "a new player"): say so in the release notes
- [flag decided: retail only, fixed eb8aca10] the PRD waited for the first cast on every client (78df936d): Forever under the cast bar from the start again
- [flag decided: keep and tell players] in the top or bottom bar every card with a line over its name shows that word beside it, more than 1245cd99 names (the login Zone card's time of day, Recap's heading, Explore/Almost progress, a Boss card outside instances): from the code, not checked in game; say so in the release notes
- [flag decided: meant and told] every Cards page row on for new installs and Reset (6d6e00ae); Forever Immersion UI fading row (3a293999); gamepad UI's own layout and values (45a891a4); Shoulder Cam in the gamepad UI, its Gamepad tab gone (231e1733); Names a Style page again (d6797251); Keep the chat tab picked (8269dcc0); FlareUI buffs hover (0595aaff); settings list colors (3aafa93e); Reset... button (82bf0e62); gamepad menus in our window (1be1eda2); Names off popup (4861e390)
- [finding fixed 03c235e1] UI/NodeSweep.lua WarmStep bug: each build-ahead step queued a 1 s timer beside the next frame's, up to 20 chains on a 60-text log (8b6c0747)
- [finding fixed 67d5bf39] Profiles/Profiles.lua PadValuesBegin risk: an error before its End left the count up, the gamepad/mouse values stopped swapping for the session (45a891a4)
- [finding fixed 0c19f11a] Profiles/Profiles.lua KnownProfileSetting risk: padStash taken in any shape; a malformed one errored at every gamepad UI switch (45a891a4)
- [finding fixed f9f36041] Skin.lua:1021 raw OnUpdate on the gamepad menu window (1be1eda2)
- [finding fixed eb8aca10] check welcomeforever: WelcomeWinTest prdplace waited for a cast offline and never ended (78df936d); now retail only, skipped offline
- [finding fixed 196be0e4] check hubcards: Style General drew Names twice, the extra with no dot (d6797251); hubcards' wanted list changed with the user's OK
- [finding fixed a07ecee8] check lazyaudit forever: padEditModeLayout link missing (45a891a4), Shoulder Cam page:4 link stale (231e1733)
- [finding fixed 5859e7f2 0cc83817 3d4c1950 a97ba0e2] nits: FlareUI AuraNear n^2 walk; Skin PadMenuOn vs ns.GamepadUIOn; Gamepad Settings tip and Edit Mode dropdown on Classic Era (no Edit Mode; the page isn't made on retail); a refused gamepad centering temp now says so once
- [finding dropped] nits checked and not wrong: Forever Immersion's Ours asking for a reload again after the HUD page comes back on (it is needed); PadBarsWith writing Classic Era's gamepad bar rows (its Gamepad page can exist there); the chat tab What's new not saying Quality of life must be on (every Quality of life entry reads so); Frames.lua RemoveFrame keepAlpha (meant, run q9fc6); a player on their own layout left on Modern after the gamepad UI (the game did that before 45a891a4)
- [finding fixed f78e3f54] Locales/esES.lua: no Spanish for the "Forever Immersion support" What's new entry (3a293999) -> write it at release
- [finding fixed 707b9772] check resetcvars (both clients): 12 FAIL since c4027c24 (passes at c4027c24^) -> the offline driver was stale, not the code: c4027c24 added steps qol (a Reload) and twoheld, the driver still drove the old four steps; now it follows them (twoheld checked offline too), all passed both clients
- [finding open] check "fix cards' matrices vs the last release", 384 FAIL of 565 (worktree at e9bd32e8 plus uncommitted Camera/ShoulderCam.lua): 256 are pins failing on v2.1.49 as now (0 cells changed: talknames 32, hunterclass 32, panelstrips 32, nearlist 52, qolrefresh 24, wheelkeytab 16, scriptspeed 16, hunterpull 8, chathistory 6, errorsalpha 6, qoltickers 4, tickrest 3, fishingloop/camerapagesout/gatetree/inertui 2 each, scriptwatcher 1); no commit since the tag, the offline tests already open
- [finding open] same check, ~112 cells: matrices newer than v2.1.49 compared to it. Every 2026-12-10 card passes against its own Base; the rest is earlier steps of the same work (reach.py --run): city cells eefc923c (no card, meant: a capital by its map; 1012/594/501/2305 and the Stockade, City of Dalaran dungeon, lagged-in spots stay out on purpose, bde8a94b's Risk), quest dots 8b6c0747 then 03c235e1, Names dot 196be0e4, Undo b889be3a, welcome 15d40282, pad stash / import row 0c19f11a, e2cf01fc; FlareUI hover, Style quick pages, pad menu not run down. Proposed check change (needs the user's yes): compare each matrix to the later of the tag and its first card's Base
- [finding open] same check: shoulderoffmatrix (12 cells: Shoulder Cam on again sets the centering back to yours, pinned held) and suspendcamsmatrix (4 cells, part=shoulder now held=false loop=true) fail their own pins on HEAD; no earlier Shoulder Cam commit changes them, so likely bca0feaa or 29b9e62b (landed during the run), not proven. Not known: what a player sees, or whether the pins are stale -> look at release
- [finding open] other addons: DaylightUI v2.8.2 (12 frames not covered), BattleTextForever v1.64.0 -> /addon-support each; touchpoints 383 FAIL (292 before)
- still open, seen again: inert forever, lazyaudit (75: --write drops every default), lazysearch, platematch, fadebatch, fadecheap, kitbatch8 favstars, loadparts, perftest, simbench, simcalibrate, simcoverage, simgarbage, simturn, simturnchurn; inert retail, framesdirty, pacesplit red once under load, pass alone

## 2026-12-11 v2.1.50..c9e01c5a
Read: everything since v2.1.50 to d389e59a (the read point), committed and uncommitted; landed meanwhile and read: a918ded0, 3d34ecf4, e7e11971 (Controller Forever support), edf4f7f0 (Shoulder Cam tilt), 96d5b614 b5bb7995 146c9c6e c5331d43 (Nameplate Style holds), 8f59f2a2 0fa827a2 (Nameplate Style preview), 29f74bc2 (Dev: Shoulder sim zoom), d8e3b271 (Dev: 200-local room, no bugs found), 809beccf (Minimap quest arrow). Landed after the last read, NOT read: 5b9ac46e (Card Vision in the top bar around a Mac notch), 6f72f48d (Card Vision's Events tab re-layout, with Migrations.lua), 234d7499 and 5ec6ecb9 (dev): the release reads them
Checks: prerelease re-run on b8dded56: 53 FAIL, of them 35 red only while other sessions edited files mid-run (pass alone), manavision red only from another session's uncommitted Dev/ManaVisionTest.lua (committed code passes), luacheck only in another session's uncommitted Visions/CardsPage.lua; on committed code (clean worktree): matrices 65 of 621 tests FAIL (17 open before v2.1.50; 13 this checkup's new matrices compared to v2.1.50, each passing against its own Base; inertplatestyle fixed 99c13e2d; findrank pinned 4a577265; inertframes failing its pins at v2.1.50 too), touchpoints 419 FAIL (395 at the first run, open since 292), the rest below. Not re-run after the last fixes (each its own card and hook run)
- [flag decided: ignore faded bars, re-place on fade, fixed 67bb0076 bbdbeab2] windows near the bottom (Roll Vision's panels, the loot roll window, the speech box, center panels) lifted over action bars CineMode had faded out, and stayed put as the bars faded in or out
- [flag decided: keep and tell players] with the letterbox up, a card beside another stays silent and the Sleeping bag line hides (c530fbc5): say so in a subject or What's new
- [flag decided: meant and told] Shoulder Cam comes back while dragging (c45d0396, undoes the 2026-11-15 fix); Total RP 3 support (4e09e325 bd40f14f 39464335 2dfb702a; upgrade lines NEW ON addonsSeen/addonFrames trp3* are bookkeeping); New zone cards on for new installs only (92a8beae); 71930db5, 5804d4cb, e9aeb66d
- [flag decided: meant, pinned 4a577265] searches moved: aura/auras -> Nameplate Auras, nameplate size -> Game settings (c5331d43), zone card -> Card Settings (6f72f48d); findrankmatrix's expectations changed with the user's OK
- [flag decided: keep, noted] Minimap (809beccf): Forever players with Nearby ore, herbs and treasure on pay the quest-width build at login and on every quest, group, zone or pet event even if no dot asks (~0.4 ms a measured text, 3 a frame); the subject doesn't say so
- [finding fixed c0a46289] Addon clash finder blamed an addon when Cinematic's own code was the nearest caller (check addonclash and rule ui-frames changed, user OK)
- [finding fixed 02a2f749] Addon Conflicts: a clash row's words couldn't be translated
- [finding fixed ec31f2ed] Addon Conflicts: Ours -> Theirs stopped following a support file's frames
- [finding fixed 5db99e2d] Cards: a cut-in dropped both cards; Beside's retry cost in fights (50 repeats 8 ms / 5.66 KB a try -> 1 ms / 0.58 KB)
- [finding fixed 48c3d105] Cards: the row dropped the newest card, not a line
- [finding fixed 88fa1e71] Total RP 3: its row stayed with its Addon Support box unticked
- [finding fixed e619d939] DaylightUI: its chat box unticked didn't give back the Bubble Style page
- [finding fixed 61b34930] /cine find reopened the settings window shut just after it landed; PlaceInner past the canvas
- [finding fixed 6770e252] ShowHubPage guards (UI/PersonalResources.lua); luacheck leaves out Tools/offline/_scratch/
- [finding fixed bbdbeab2] Dev/RollSpotTest.lua's verdict counted faded bars (user OK)
- [finding fixed 1232bad7] checks discoveronce (broken by 92a8beae: New zone on) and prdkill (bbdeb76e's border step): drivers caught up, user OK
- [finding fixed 719caf2e] check rule walk: TRP3 and Controller Forever's new rows, baseline updated
- [finding fixed 431f2cd5] Controller Forever (e7e11971): its skins' first opacity change each session snapped back (let go without keeping the alpha)
- [finding fixed 4a03d524] Controller Forever: Edit Layout's Off never seen (gameWindowToggle never called); a frames rebuild per XP gain / roster change (20 -> 0 offline); Quest talk and Shoulder Cam yields with no setting -> Addons > Conflicts rows (Theirs to start), the page lists Controller Forever. Open in its card: Quest talk Ours under its Cinematic/Banner talk styles may show nothing (its UIParent fade, read in code); Shoulder Cam Ours may fight its camera views
- [finding fixed fee3b7f4] Nameplate Style: /cine resume didn't put the held plate settings back
- [finding fixed 899a9fed] Nameplate Style: a Style/Size picked in a fight never reached the game
- [finding fixed caacc8f5] Nameplate Style: any outside write to nameplateStyle/Size reset the pick for good; now only the game's Settings window (risk medium: the stack naming Blizzard_Settings not seen in game). Tick settings still reset by any writer (CVAR_UPDATE), outside the fix
- [finding dropped 42c86136] Nameplate Style: /cine stop in a fight leaving our values: not a bug (Suspend's fight-end retry puts them back); pin card. Logout in a fight saves ours, put back at the next login with Cinematic
- [finding fixed c4217121] Nameplate Style's Auras tab: Enable Page didn't gate its Place rows (Quick's settings): tip reworded, user's pick
- [finding fixed 213ee848] Shoulder Cam smooth zoom: one frame back at the hand-over from the old path. User kept it on every client (gating to Forever brought back the sim's retail sawtooth, 18 checks): retail/Era not measured, in game only
- [finding fixed d16e755e] checks stylebacklinks (c5331d43: Auras tab not listed) and lazysearch (e7e11971: past 12 rows; compared in full, Why Is It Showing?'s live list differs by when it was made, since v2.1.50: left out), user OK
- [finding fixed 87d5c0f4] Dev: the Shoulder Cam test's tilt steps (29f74bc2; tiltprobe too) left chat bubbles on and a stopped step's hold on
- [finding fixed 99c13e2d] Nameplate Style (c5331d43): its holds frame heard PLAYER_LOGIN/PLAYER_ENTERING_WORLD for good, every player ran ApplyStyleHolds at each loading screen (inertplatestyle 0/2/0 on every cell, both clients)
- [finding fixed 45d1de59] Minimap (809beccf) nit: WarmWanted asked CanCursorSweepMinimap before SweepWanted
- [finding fixed 1816a5d7] Nameplate Style previews (8f59f2a2, 0fa827a2): Quick, Auras, Layout and a Smart row's drawer fitted to the old plate Size after a change with the page closed. Open in its card: the outer stage height of Nameplate Style and Cast Bars may lag one redraw after a change while open (read only)
- [finding open] nits left: Controller Forever's shoulderCam yield pcalls every ShoulderOn tick; its rolls conflict ignores addonSupportOff; smooth zoom's unreachable goal asks for 4 s; ZoomGuard.lua:48 a string a frame; ShoulderCam.lua:1412 stale comment; ns.gamePlateAtLoad dev data in the player copy; db.savedCVarBits not restored with loadStyle off; Chapter cards never fit beside
- [finding open] QuestCam.lua ZoomTo wakes before setting zoomer.moving: offline the Chat Cam's zoom never ran from an idle quest cam; in game not known
- [finding open] kit gap: audit.py oldtests passes the client as addonclash.lua's toc argument (doesn't really run it)
- [finding open] 8f59f2a2: a Debuff Padding change also rebuilds the layout's measuring plate (a full template copy each time, never freed; already so for Style and Size); how many per change not known
- [finding open] 29f74bc2 (sim only): a small zoom ask isn't clamped to 1..39 in Tools/camera-sim/world.lua
- [finding open] the Why Is It Showing? page's live list is searched as made (lines differ by when it was made); left out of lazysearch
- still open, seen again: inert forever, lazyaudit, platematch, kitbatch8 favstars (Dev/FavStarsTest.lua:408), loadparts, perftest, simbench, simcalibrate, simcoverage, simgarbage, simturn, simturnchurn, talknames/fishingloop/camerapagesout matrices, other addons (7), touchpoints; fadecheap, framesdirty and 33 others red only while other sessions edited mid-run, pass alone

## 2026-12-11 v2.1.51..8e048f13
Read: 7 parts, +2641 -615 shipped lines; 15 commits + uncommitted (read point 8e048f13, on 5a57ca8b). Ended at the read point on the user's word ("commit what we have and move on"): what other sessions landed after it (8 commits by 11:10 then more, +2867 -186 at 10:20, still moving) is NOT read; /release reads it (since 8e048f13: changed).
Checks: 21 FAIL on 8e048f13 (not re-run after the fixes); 17 open before (below), 4 new
- [finding open] check stylebacklinks (both clients): Visions Style <-> Visions General no tab (5a57ca8b; another session's uncommitted All Visions work was changing it) -> settle with that work
- [finding open] check styletabs (both): its checks pass (346/323) but it prints no PASS lines, so prerelease reads it as failed; Visions Style "one Style tab" fails on the uncommitted All Visions work -> print PASS lines
- [finding open] check findrank: Atmosphere: Letterbox, Weather, Tint share a title (probably 5a57ca8b, not bisected) -> page titles
- [finding open] check gameplate: "the stage the tabs' one height (274)" (probably 6801ad7d, not bisected) -> check or code
- [flag decided: keep, tell in the release's commit text] Nameplate Style previews lost their Unit pick (6801ad7d); Quest Vision tabs renamed Dialogue / Quest Item Button, palette and gear icons gone, Combat Text its own icon (5a57ca8b); the frames follower looks every 0.25 s while Frames follow you is on (a3f7ad37)
- [flag decided: meant and told] looks as Style tabs on their pages (5a57ca8b); PRD back to its own place (a3f7ad37); Breath tab (3bc77e4e 502adfbf); Heal Vision preview (8b4e7e08); Follow HUD rework; upgrade NEW ON lowBreath* sub-switches (the Breath tab over them)
- [flag ask] Head sway: the user chose to leave it out of the release, but another session committed it (dc968005, 00d75f0e): revert or gate before /release
- [flag ask] 9dcde1e9 Breath tab on for new installs; What's new still says "Right-click the tab to turn it on" (true for existing players only)
- [flag ask] upgrade check: "5 dropped settings" not identified (its detail file was overwritten by a later run)
- [finding fixed 04c44995] Breath Vision compared the timer name before checking it was secret (BreathVision.lua:444)
- [finding fixed 3ace1151] Heal Vision's page preview ticked from a raw OnUpdate, a bad setting erroring every tick
- [finding fixed c82cf552] a held Style preview set the page back to its length at the lift (02a0071f)
- [finding fixed a2a01b2b] the merged Style tab greyed and right-clicked by its first look (Quest Vision); Unit Frames was right already (cast looks under Unit Style)
- [finding fixed 319bf221] What's new: Style > General > Pages
- [finding open] nits: Range page's Test button raw OnUpdate (Options.lua:19849, dev-only page); Range LookSet repaints twice; BreathVision.lua:582 a string a frame on its Style preview; Forever effects 175/234 now draw for any custom Vitals theme (ScreenEffects.lua:204); the Style tab's "All styles" link not kept over a page's off card (StylePages.lua:877); HealVisionFrames.lua's second preview (Tick) also a raw OnUpdate (another session's, uncommitted at the time)
- still open, seen again: inert forever, platematch, kitbatch8 favstars, loadparts, perftest, simbench, simcalibrate, simcoverage, simgarbage, simturn, simturnchurn, talknames/fishingloop/camerapagesout matrices (368 FAIL of 630 in all), other addons (7), touchpoints (503, was 419)

## 2026-12-11 8e048f13..e5a63485
Read: read point b8ef32a2 (start..R), then the landings to 2f6f3a56 (+852 -145, 3 agents) and to e5a63485 (6 commits, 1 agent); 71 commits + uncommitted
Checks: 20 FAIL on e5a63485 (43 at R, 29 at 2f6f3a56); all open before, below; matrices 474 FAIL of 660 (991 at 2f6f3a56): 23 open before (0 changed since v2.1.51), the rest changes since the tag no card declares against it
- [flag decided: feature's own switch only] Interface looks follow their feature's own switch, not the Show in rows above it (813c496b) -> 3e764180
- [flag decided: ship it, all three sections] Head Sway (Forever) ships with Sway, Fine tuning and Smoothing; the "to be trimmed before release" note no longer applies
- [flag decided: add + reword] What's new: Live Vision previews entry, Breath entry reworded for new vs existing installs (267da31d); Breath tab tip (1049606d)
- [flag decided: meant] upgrade check: the 5 dropped settings named and meant (tabOn:Shoulder Cam/page:4, the Style General pages 1/2, the Immersive profile's camAlways*); lowBreath* NEW ON decided at the last checkup
- [flag decided: leave to its session] Nameplate Style's new look (b729bfa3): scene backdrop gone on its stages, Guides off every session, icons-only tabs show no name; its session is still on it, the release says so
- [finding fixed 3e764180] Core.lua OneHeld: a look held by any Show in row above its feature (813c496b); look chain matrix
- [finding fixed dd5cb7da] Head Sway's "in use" note compared floats exactly; within 1e-6 now
- [finding fixed afa4a1ac] Breath Vision read the timer name and pause flag before checking they were secret
- [finding fixed db328388] Vision previews kept running behind a page's off card; Emote preview's band watch
- [finding fixed 7d68b589] nits: Enable Style line first in HeldLine, FlipLooks with no looks, "greyed" -> "grayed", DamageVision Create clamp
- [finding fixed 5f9658cf] checks hubcards (52bb78dd's frozen clock), lookfeature and styletabs print ALL PASS
- [finding fixed 3537d7f1] PLAYER_DEAD read the dead state (492e605c): a secret read left the Calm Timer shut after a resurrect
- [finding fixed 8f596afe] a Discovered card only queued saved the place "shown" (d43364fb); fixed by its session
- [finding fixed 94162220] Friendly NPCs Kinds read a checkbox label with no nil check (8d9a8964)
- [finding fixed 0826ed9c] Head Sway's tab said "Changes apply after a reload" while the Shoulder Cam's notice was waiting
- [finding fixed 659bfba8] Duel Vision preview: Won/Fled touched the next duelist's name (9a970174); spacing from Menu Lab's boxes, the ended state not drawn offline
- [finding fixed c3a12ff4 0283de9f] 16 plate/look checks and matrices read every look off: the stand-in's fresh install has each feature's own switch off since 813c496b (setup lines)
- [finding fixed ec0e8155] findshow read /cine find's window shut: its stand-in window ran no OnShow, and since 5a57ca8b Action Style sits under the Interface hub (test only)
- [finding fixed 6a34ea30] matrix pins updated to commits since v2.1.51, OK'd by the user: platepartsidle, platestyletab (813c496b), visionlooksgate (8e5c7a42), platefitsize (6801ad7d), stylenamesdot (5a57ca8b)
- [finding fixed 889d3177] the Service NPCs row's tip named Names' Kinds ticks; the row reads its own, all off to start (e97c5326, fcbaade0)
- [flag decided: meant and told] landed during the checkup: Range Vision a row per place with Look/Range/When popups, up to 3 click lines, eased looks (c617e965 c6362f8b); Service NPCs row, off to start (e97c5326 fcbaade0); "You come back to life" scene no longer at every Forever login (385c18c5); long translations fit on eight pages (c7dd4e2a)
- [finding open] not known, from the landings: c7dd4e2a FitInline only shortens a slider when positions exist at build time (Spanish Weather sliders); Service NPCs on neutral NPCs with the game's neutral plates off; Range beacon lift read once per hang
- [flag ask] matrices vs v2.1.51: meant changes with no card row against the tag: platepartsidle, platestyletab, lookchain (813c496b/3e764180), visionlooksgate (8e5c7a42), platefitsize (6801ad7d), stylenamesdot (5a57ca8b), discoverwait, zonecardhold (d43364fb 8f596afe 91fc773d), shoulderfollow, shoulderdrive (a3f7ad37), visionpreviewgate (db328388), headswaynotice (Head Sway new since the tag); pins already today's -> declare in cards, or accept at the release
- [finding open] check offline sweep retail: TREE WARN "swing (UI Manager hub): no switch of its own (page Swing timer)", failing since 813c496b made tree warnings fail -> the Swing timer switch's place (the user's call)
- [finding open] lazyaudit prints "hit a Lua error" while building every page (at HEAD before this checkup's fixes too; the check passes) -> trace it
- [finding open] translations: the 9 reworded tooltip strings (1cb14810), Head Sway and the new notice line, "grayed" keys: release step
- [finding open] nits: FolderTabs PaintTab gold-on-hover branch dead (b729bfa3); StylePages.lua bar.stale unused; per-hover color tables (Studio.lua:565, StylePages.lua:600); Frames.lua UnitHealthMax read twice; CardMoments double "again" log; PlaceChips 218 px gap on retail's Cast Bars stage
- still open, seen again: inert forever, gameplate (274), platematch, findrank, kitbatch8 favstars, loadparts, perftest, simbench, simcalibrate, simcoverage, simgarbage, simturn, simturnchurn, fadecheap (red mid-run before), talknames/fishingloop/camerapagesout matrices, other addons (7), touchpoints (610, was 503)

## Release v2.1.52 (2026-12-11), decisions on the checkup's open items
- [flag decided: meant, accepted at the release] matrices vs v2.1.51: the 12 matrices' meant changes (platepartsidle, platestyletab, lookchain, visionlooksgate, platefitsize, stylenamesdot, discoverwait, zonecardhold, shoulderfollow, shoulderdrive, visionpreviewgate, headswaynotice), no card rows; v2.1.52 is the next base
- [flag decided: leave it] 385c18c5's subject says WoW Forever; the alive-moment change applies on every client
- [finding fixed 1dc21e2e] HealVisionWhy claimed any child of a member (a kept-up debuff icon read HIDDEN)
- [finding fixed, this release] Style Studio Inset: the status line kept the full width and ran past the card on Layout (Studio.lua); verdict added to Dev/StyleStudioTest.lua's LookD, not yet run in game
- [finding fixed, this release] translations: all nine languages caught up (281 keys, 38 stale)

## 2026-12-11 v2.1.52..67518550
Read: 8 parts, +1523 -151 shipped lines at a0d47a8a (3 agents), then every player file change to the end by hand; 17 commits + uncommitted (the error text feature, its session still on it)
Checks: 18 FAIL on c92cbe7e, not re-run in full on 67518550 (6 player files changed after, all the error text feature's; errortext, errorcardmatrix and errorsalphamatrix pass on both clients and luacheck is clean there). 17 were open before; the 18th is the fix cards' matrices: no result (below)
- [finding open] check fix cards' matrices vs v2.1.52: stopped at prerelease's 1200 s limit twice, then run alone and cut off with the session after about a minute (50 matrix runs done, none failed) -> run Tools/audit.py prerelease alone to its end; raise the limit or find what's slow
- [finding fixed 0efff1d7] Roll Vision's Popup location default (Down -> Right, 56aefde9) had no carry-over: saved profiles, reset points, backups and shared codes would have switched; its subject also says the rolls move for everyone
- [finding fixed cbc988ae] with Roll Vision placing the loot rolls and Drag windows off, they couldn't be dragged (the user: let them be dragged)
- [finding fixed 830bebdf] Dock always went to Right; the button changed real settings in the welcome demo; an open page showed the old choice
- [finding fixed 557d17cf] settings search: 12 ms a frame went on after the settings closed, a pending Enter fired on other words; a page asked for from its own guarded draw looped forever (no page known to)
- [finding fixed 235806d4] panelstripsmatrix ran without Quality of Life and took the loot window for the rolls (setup only)
- [finding fixed, uncommitted] error text: an error with a blank in its text never hid through the shared kind; another addon flipping that kind after us; deleted profiles' backups not carried over; a 34 ms read of the game's texts moved off the first error; DaylightUI's own error text gets a note on the page
- [flag decided: the user's OK, as that session's code notes it] Hide error messages moved from Quality of Life to Menus & Info (uncommitted): with Standard Frames or Menus & Info off, errors hidden before show again till it's on. First fixed with an icon of its own, then changed back; no commit or What's new line tells players yet
- [flag decided: the user's pick, told in 0efff1d7] loot rolls open top left for everyone with Roll Vision on (56aefde9)
- [flag decided: add] What's new: Pick which error messages show (text in the release plan)
- [flag decided: meant and told] page switch by the page's name (4d3bd9ac); Restart graphics gone (9261d078); auctioneers (7b7bf9de); Chattynator support (e8e91e44); settings search (28323ccf 7a551261); raid and party frames (cfbd3daf 21584378)
- [flag decided: meant] upgrade check: handleErrors and errorsOutside* NEW ON do nothing till the page is used; hideErrorsInCombat / OutOfCombat dropped, carried over; rollPlace's default
- [finding open] not checked in game: a real loot roll, rolls in a group, dragging them by hand, the search fixes, a cast error in a fight, error text on retail or with DaylightUI
- [finding open] search speed run: Style pages still over 40 ms in one frame (Self Text Style 158 ms)
- [finding open] suspected only: a Style editor redraw during a paused first draw (Studio.lua, 28323ccf); the search's partial index prepared again up to 4 times a second; loot rolls over the target's auras with the game's default unit frames
- [finding open] Tools/tests/error-types.md still describes the icon of its own (finding A, question 8); docs/guides/quality-of-life.html:185 lists Hide error messages
- [finding open] translations: release step
- still open, seen again: inert forever, sweep retail (Swing timer), gameplate (274), platematch, findrank, kitbatch8 favstars (both), loadparts, perftest, simbench, simcalibrate, simcoverage, simgarbage, simturn, simturnchurn, other addons (7), touchpoints (620, was 610)

## 2026-12-12 v2.1.54..a29579c7
Read: 7 parts, +2242 -485 shipped lines at 48cd86df, then every player file change to the end by hand; 57 commits + uncommitted (dev and test files only, the Range Vision session's)
Checks: 23 FAIL on 78e86c00, not re-run in full on a29579c7 (only Range Vision, dev copy only, changed after; its checks and platelayout pass there on both clients). 2 of the 23, the profile check and rangelooks (both clients), pass when run alone since; 17 were open before; the last 3 are below
- [finding fixed 47e4d8d9] the Player frame's row following the Pet frame's, or the Totem timers', froze the game, again at every login (in v2.1.54 too, by the Pet frame)
- [finding fixed a71f3304] Reset page on Scenes cleared your own triggers' and copies' ticks and rules; on the unit frames' page it left a part's rule
- [finding fixed 32fd82a6] which scenes a camera had on (groupKept) wasn't kept per profile
- [finding fixed 18d8c572] the Sleeping bag's Reset all put its line left, not in the middle (the user: that line only, other cards reset as today)
- [finding fixed 5c44b68d] music muted in a fight came back at once after a /reload in it, with a nameplate setting waiting too
- [finding fixed dbb4abae] the settings list hooked PreClick on lines that aren't buttons
- [finding fixed 7f229b47] 46 of Range Vision's pictures would have gone out in the download; check-toc.py finds them now
- [finding fixed 7f229b47] checks cardlinestep, questiegate and bubblehookmatrix (tests only); two subjects reworded for players in Tools/commits.sh
- [finding dropped] Head Sway's tab new on Classic Era (its old gate already showed it there)
- [flag decided: meant and told, by the checkup, not asked] dungeon enemy plates (ff2be957), nameplate key and Options > Nameplates (436d3031), a section's Show in off (d45a83e3), Sleeping bag Align and Style tab (061ad933 4f7ed307), camera switches (423781c3), Totem timers row (305ea05b), Threat percent row (e38e6213), retail Head Sway (9a3934f2), Reset page (a8457140), scenes on to start with (6e3c95ef), finished objective left (1271c0e3), notch cards (da562881 55788ef4), ActionBar Auras (de85450b), Total RP 3 (526d89a7), health number (2526ed72)
- [flag decided: meant, by the checkup, not asked] upgrade check: cardAlign_sleepBag default -> center; sceneOffChat and sceneOffChatNearby off for new installs, existing players keep theirs
- [flag decided: accepted by the user 2026-12-12] matrices vs v2.1.54: changes no card row declares against the tag: followloop (the Totem timers' row is new, 305ea05b), resetyours (Scenes' built-in rows now reset, a8457140), partrows (v2.1.54's Range Vision page, dev copy only: the stand-in shows the error since f41dbbad)
- [finding open] check panelpagematrix: its process dies after 14 cells, no FAIL before it; cause not known -> its session (60c5cd5f)
- [finding open] check fadebatch: fails on v2.1.54's own code too
- [finding open] not checked in game: the five player fixes above; dungeon enemy plates in a raid, in a fight and on retail; Sleeping bag Left/Right with no letterbox beside a frame in the top corner
- [finding open] ActionBar Auras (read only): its squares may flash faintly as one of several hidden bars returns; it takes the first two AuraContainer frames with no parent, which could be another addon's
- [finding open] suspected only: Core.lua WriteBackCine has no limit for a writer it doesn't know
- [finding open] Tools/tests/tooltip-instances.md Q4 and Q5
- [finding open] translations: release step (58 missing in each of nine languages at 48cd86df, more since)
- still open, seen again: inert forever, sweep retail (Swing timer), gameplate (274), platematch, findrank, kitbatch8 favstars (both), loadparts, perftest, simbench, simcalibrate, simcoverage, simgarbage, simturn, simturnchurn, other addons (7), touchpoints (792, was 620)

## 2026-12-12 v2.1.55..e6893d10
Read: 6 parts, +599 -62 shipped lines at 944397b2 (3 agents), then every player file change to the end by hand; the commits + uncommitted (names with Nameplates off, its session still on it)
Checks: 20 FAIL on 499413ae, not re-run in full on e6893d10: two player edits came after (Frames.lua 0652bc55, a line in Options.lua), both read. On e6893d10: fix cards' matrices 729 runs, 0 FAIL (60 before, below), upgrade check, the tests of those two edits on both clients, luacheck, game and gamepad settings checks all pass. 18 of the 20 were open before
- [finding fixed f4633932] with nothing faded, the mouse leaving wasn't noticed at once, so the hover stay time started late (735f9a88, never released)
- [finding fixed 9f55c167] a shared profile with a broken reach or stay time in a Hover Group gave errors
- [finding fixed 823bbc3b] HealKit's holder added by hand as faded: its target and target's target rows started faded on Balanced. Those two only: focus and tanks were never in that holder
- [finding fixed c151b891] HealKit's "Ours" tip on Addon Conflicts said its frames are hidden; nothing hides them
- [finding fixed 40d44a19 8a7bdaa5] fix cards' matrices: the stay time's, HealKit's and soft targeting's meant changes were in no card; three landed cards still had Base: HEAD
- [finding fixed 79d61293] names with Nameplates off: would have turned the Names page off for players set up that way, saved profiles and shared codes not covered; names dropped in a fight; a table per group in the gate
- [flag decided: change nothing for existing players] names with Nameplates off: namesAlone = false for those with Nameplates off and Names on, till they turn the Names page on or press Show names (79d61293)
- [flag decided: OK both] tests changed: friendretakematrix's cells (4ff0d999), the 3 far names cells (79d61293)
- [flag decided: add] What's new: a stay time for each Hover Group (a09ac722), with the missing Spanish for HealKit and Whisper Messenger
- [finding open] check switchreload.lua (new, uncommitted, another session's): 148 differences between a switch and a fresh login, leads only; it has no PASS lines so prerelease fails it -> its session
- [finding open] names with Nameplates off: proven in game on Forever (q4ea1, qa929), retail offline only; in q4ea1 the settings window closed after Show names and no plates were held, never explained, not seen again in qa929
- [finding open] not checked in game: the logout put backs, the gamepad UI fix, Blank Slate's put back, HealKit, the four fixes above
- [finding open] retail and Classic Era saving a setting written at logout: proven on Forever only
- [finding open] nits: Whisper Messenger's icon can leave a hole in its open window in the death camera or Ultra immersive; a HealKit cooldown icon may flash on first use; a frame of either addon added by hand before keeps its own row, the new one does nothing; EllesmereUI's "Ours" tip has the HealKit tip's fault
- [finding open] translations: release step (24 missing per language at 944397b2, 23 in Spanish, more since: the names notice and button, HealKit's tip, which the script can't see)
- still open, seen again: inert forever, sweep retail (Swing timer), gameplate (274), platematch, findrank, kitbatch8 favstars (both), loadparts, panelpagematrix (stopped after 344 s), perftest, simbench, simcalibrate, simcoverage, simgarbage, simturn, simturnchurn, other addons (7), touchpoints (805, was 792)

## 2026-12-12 e6893d10..d2dbfc8b
Read: 9 parts, +200 -61 shipped lines, and Range Vision's four files whole (7,257 lines, new in the player copy; `areas` counts them +0, as they were dev files before), at 5f4a622a (3 agents), then every player file change to the end by hand; 22 commits + uncommitted
Checks: 17 FAIL on d49cba70, no player file changed after it. 16 were open before; the 17th, fix cards' matrices (49 cells), was rows no card declared against v2.1.55, declared in e68890b8, those three tests run again: 0 FAIL
- [finding fixed 243f7989] Range Vision: nameplate looks tested an answer the game can keep secret
- [finding fixed c7561572] Range Vision: asked how near your target is in fights on the Classic games where that isn't known to be allowed
- [finding fixed 6bb6f4d5] Range Vision: a ripple with no enemy
- [finding fixed 500dcf46] Range Vision: Camera breathes redrew every look each frame while it waited
- [finding fixed 94b36482] Range Vision: took no notice of the Theme tick; its card on Style > Pages had none
- [finding fixed 9250c1a5] Range Vision: frames running with it off, "yd" and "sec" not translated, a log line for every target, "grey"
- [finding fixed 2d6e85bf 94b36482] 18 checks broken by 48cec31c, 7f3d3b93 and d6141d1f (the game settings list was the one that would have stopped the release)
- [flag decided: fix all now] the Range Vision findings; [flag decided: yes, all 18] the changed expectations
- [flag decided: meant and told, by the checkup, not asked] Duel Vision with Emote Vision off holds friendly players' plates, invisible, in the open world (932d8a3c; its cost in a crowd not measured); one more slot in the Visions wheel, off by default (48cec31c)
- [finding dropped] Camera leans not given back at a logout: the game never saves test_ settings
- [finding open] Range Vision, suspected (B32, B33): quiet if the first range answer is none; the camera a little out after a /reload while breathed out
- [finding open] Range Vision, small: asks every place's Show in even when off; a hidden spell icon still redrawn; arriving draws for 1.4 s whatever the look; Halo makes a table a frame; on Classic Era some looks are listed but draw nothing; the theme's colors don't come if Style was left out at the first login after the update; a click line can start from a click that wasn't on a nameplate; Self highlight's preview is empty; no Allow outside CineMode (meant)
- [finding fixed 04adc004] check other addons: ControllerForever's new ControllerForeverHealStick and EllesmereUI's fishing key button draw nothing, listed as such (read in their code, not checked in game)
- [finding open] not checked in game: the six Range Vision fixes
- [finding open] translations: release step
- [finding fixed 2026-12-13] 14 checks open for several checkups, each run alone, none was a fault of the player copy: inert forever 0471791a, simgarbage and simturn 39d4c95e, simbench 1a0a545e, simturnchurn 22914a35, simcoverage 1142d9dc, simcalibrate d37eddab, platematch 7ffbf4bd, kitbatch8 d83e39d3, loadparts 3e96e35e, perftest 2bd0b60a, panelpagematrix f0735d60 (too long for its limit: four checks now), touchpoints d2781485, other addons 04adc004
- [flag decided: OK all 2026-12-13] their changed expectations, in each commit's Expectation-changed lines
- [finding open] the bench's recorded minutes are older than the code: 93 garbage rows and most turning rows are skipped till they're recorded again in game
- [finding open] ns.PlateLooksOn works its answer out again every 2 s with nothing changed: 0.63 KB/s in a city with the looks off
- still open, seen again: switchreload (142 differences, its session still on it)

## 2026-12-13 d2dbfc8b..fa1a32f2
Read: 6 parts, +2075 -1084 shipped lines at 1483e40c (3 agents), then every player file change to the end by hand; 54 commits + uncommitted
Checks: 3 FAIL on 4b5a0c3c (637 run), all three test only, below; a 4th, two fix card cells, declared after it (card and dev list only) and all 757 matrix runs again: 0 FAIL
- [finding fixed 0e218950] the Cinematic layout's lift moved the extra action button, talking head and loot rolls of a layout the player already had
- [finding fixed 411510a2] a Cinematic layout with frames moved was taken for the player's own on a second PC or after a reinstall, and a new one made
- [finding fixed 51ac8120] the power bars dipped out and back as a fight started or ended; their fade kept being worked out with the display off
- [finding fixed 93d1517c] the Shoulder Cam ran every frame with the Follow HUD off; resting, the last 0.01 of its slide came late
- [finding fixed 92d72260] B39: Leatrix Plus's square map and the quest area's outline; on retail, a minimap left blank (found by the card's matrix)
- [finding fixed bcc2aa27] a /reload with a group invite out; the why line for group changes with the Party and Raid pages off
- [finding fixed 8eb757ae] a layout's oldest name in a share code; the welcome window's Edit Mode card; ns.OwnPrdOn's comment
- [finding fixed ac407067] the settings pages' saved links without the Follow HUD tab
- [finding fixed bab675f4] 8 checks and lists still expecting the old Follow HUD, welcome window and layout; 500 matrix results of 227c09ad, b8adafea, d4883ca3, 7f6bcc86 and 9f55c167 in no card. None was a fault of the player copy
- [flag decided: tell players] picking Shoulder Cam or Cinema in Profiles gives something else than before (in 0e218950's subject)
- [flag decided: yes, update them] the changed expectations, in each commit's lines
- [finding open] checks fadebatch, fadecheap, simturnchurn: they replay with the user's live saved settings, changed since; the same FAILs on d2dbfc8b's code, so test only. Keep up off for the Personal Resource Display, or a plate look on, didn't bring them back -> give them saved settings of their own
- [finding open] suspected (B51): with an extra action button up in a fight, the cast bar and cooldowns may sit on the action bars till it ends
- [finding open] not checked in game: every fix of this checkup
- [finding open] translations: release step (the welcome window's two new tips among them)

## 2026-12-26 v2.1.74..a34121b0
Read: 41 parts, +67879 -56566 shipped lines (most of it the one-page settings) at 2cc59e6c (agents), then every commit after it by hand to a34121b0; 177 commits, committed code only
Checks: 19 FAIL on a34121b0 (1179 run, 36 min, in a copy of the committed code), none a fault of the player copy. Since then 15 pass, each run again by itself: 9 lacked the copy's git-ignored Tools/engine/api, 4 (Spanish, Italian and Portuguese Menu Lab, touch points) saved as meant, the v2.1.74 matrices declared (all in 5ddbe997), and simbench only skips Tools in a folder named Cinematic (it passed there). Left red: switchreload's lists and picks x2, Menu Lab extra-long English and ruRU, all below
- [finding fixed 991db662] the Range Vision update lost an Alerts tab turned off, and click rows' looks of an old shared profile
- [finding fixed df5130cf] Error Messages off, its Hide clicked: a Lua error, saved, and the player's list of kinds lost
- [finding fixed 1d39775c] Reset page left the Show in answers on 17 Interface, Mouseover, Cursor and Controls pages
- [finding fixed 61ade016] a Mouseover group deleted with its name box open renamed the next one
- [finding fixed 58cff1b6] Unit Frames: its rows turned back on also started hiding the frames under More
- [finding fixed 08429959] Auto Cams: words typed for a trigger were dropped or landed on another camera's
- [finding fixed 1368794a] Unit Frames, Party & Raid: the icon said off with a part of it on
- [finding fixed 99dc33f4] Style: My own after Theme or Off lost the look; a pick in a fight didn't wait for its end
- [finding fixed 07e02ca0] music demos left the game's volume at 0 when you walked (in v2.1.74 too, B214)
- [finding fixed df9e15dc] Death Vision: no dark with the death camera off, on new installs
- [finding fixed 51e3c0e1] the Links page's tabs past the page's edge in long languages
- [finding fixed 4cc5c9dd] the welcome window's Death Cam switch did nothing with Death Vision off
- [finding fixed 2276585e] /cine find import, export and dialogue
- [finding fixed 0848eb08] "Show just those messages" shown where another addon draws the chat
- [finding fixed c5808cd8] a page starred before the redesign showed its id for a name
- [finding fixed 5f17f1cb, 3ced38b4, a6fc3d2d, f58abad5, 5ddbe997] tests, Menu Lab layouts, matrix cells and touch points that still expected the old pages
- [finding fixed 55f82d63] four offline checks looped for ever while the dev-only Honor theme was on in the saved settings; three false alarms of the reload check
- [flag decided: keep their choice] chatHideBubbled off keeps say and yell coming up at once, with no switch on the page (051a833d)
- [flag decided: page switch off] Range Vision's Alerts tab off becomes the page's own switch off (991db662)
- [flag decided: correct all three] What's new: quest medals are for new installs, speech from behind you is gone (87f4ee41)
- [flag decided: update both] old tests follow the new pages; cut words in long languages accepted in the Menu Lab, overlaps and lines past the edge not
- [flag ask] tell players? The Auto-run and RP Walk cameras' glide back is gone, Follow Turns does it (86e1d3ed; it was on by default)
- [flag ask] tell players? Far names are smaller, 0.8 -> 0.67, also for who had picked 0.8, never under 14 px (6d731f38, 44ab3598)
- [flag ask] tell players? Enemy plates' 30 yards are now true yards; camera scenes ticked CineMode follow it
- [flag ask] tell players? Better Blizz Plates' quest icons moved beside the name (44b88984); Offhand keeps more of the UI on the game's monitor (fe095b61); letterbox off and the cards (666c7afe); the minimap's Size grows from its top right corner (4b175cf4); the Parchment dialogue is redone for everyone (8a33a207); Hearthside is real wood, and has a square cut (cbc6a7b6)
- [flag ask] tell players? Settings with no control any more: how long the UI waits to return, several Keybinds rows, Controls' returnDelay; the Overview's area choice writes over its pages
- [flag ask] What's new entries for the one-list Interface pages, the three dots menu and the demos: none approved yet
- [finding open] Menu Lab, invented extra-long English only: "Always / Combat" buttons overlap on Controls, Damage, Range Vision and Shoulder Cam, Mouseover > Minimap's "Objective boxes" 107 past the edge -> another session is redoing those rows
- [finding open] Menu Lab ruRU: Style Overrides > Target, one more overlap (B215)
- [finding open] check switchreload, sliders and picks, both clients: text shadows and places put back where its recording has no value to compare with, so it can't tell; test only, as far as read -> have the bench hold the game's own first value
- [finding fixed 5ddbe997] switchreload no longer found its own planted fault: its page wasn't drawn
- [finding open] suspected: Follow Turns' backUntil runs before its own checks and isn't cleared as it sleeps (CameraFollower.lua:229)
- [finding open] small: unfinished sentences in CardsPage.lua:336,382,384; NameIcons.lua has[plate] never reset; PlateGuild.lua:706 a pooled frame's text rise; PlateParts.lua:1227 a closure a call; raw OnUpdate PlateWithin.lua:63, PlatePageMore.lua:681; PlateHealthStyle.lua:640 cost; ActionBarStyle.lua:1111 garbage; RangePage.lua:292 a drag with the page off; MinimapStyle.lua:567 a preset's copy after Undo; CombatTextMenu.lua:60 "The game's" lost after off and on; Share.lua:455 old codes with a part unloaded
- [finding open] leftovers: FloatingText.lua:39,104 rangeHintStylePreview; Core.lua:506 unused defaults; FollowGame.lua TargetHeldBy has no caller; EmoteVision.lua:4329 and ShowHeads.lua:757 debug words; stale "below" texts in ShowHeads.lua, ShowMouse.lua and ShowPages.lua
- [finding open] not checked in game: every fix of this checkup; Death Vision's dark on screen
- [finding open] left for the release, not read here: 24edeab2, the uncommitted /cine why work (it drops the saved whySorted; its declaration is uncommitted with it), the Weather page's rows and whatever else lands after a34121b0
- [finding open] translations: release step

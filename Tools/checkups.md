# Checkups

The release code audit and player impact audit, done between releases on the
commits since the last checkup (/checkup skill). `python -I Tools/release-audit.py base`
reads this file: the release audit starts at the end of the last checkup.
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
- [finding open] UI/NodeSweep.lua:2623 risk: after login the quest widths are not built ahead until the next quest/group event; dots unmatched meanwhile (3163c4d6) -> WarmQuestWidths() when a build isn't whole out of fights
- [finding open] UI/NodeSweep.lua:2686 risk: after one dot ask the warm build runs on every quest/group/zone event with the sweep off -> gate WarmStep on the sweep's setting
- [finding open] Visions/CardMoments.lua:490 risk: the error card's UIErrorsFrame:Clear() wipes other lines showing (quest "5/8") -> note it, or Clear only when nothing else was added lately
- [finding open] Visions/CardMoments.lua:441 risk (cost): each red line out of CineMode runs Fire and CardAllowed with the card ticked -> return before Fire with no letterbox up
- [finding open] Profiles/ShowMe.lua:1556 risk: stopping the Auto Cams demo partway leaves the zoom up to 4 yd out (9d4906c1) -> zoom back to zoomFrom in StopOrbit
- [finding open] Options.lua:3331 risk: GuideTint recolors Blizzard's and other addons' settings-list lines to their font color (10514891) -> return early for lines not ours
- [finding open] Frames.lua FactsLookDue risk: the one look after an event misses late answers (settle 0.5 s) and held facts (b091cb5f) -> look while settling; skip the hold for the look
- [finding open] Camera/Director.lua:465 risk, not known: asleep while moving, Skyriding/glide and swim/fly starts seen up to 1 s late (b39b6c81) -> a skyriding/swim replay
- [finding open] Visions/Cards.lua:662 risk, not checked: a Ticker card and a centered card in one bar may overlap (3fcccd39) -> a Menu Lab or kit shot
- [finding open] Visions/CardMoments.lua:551 risk, not known: the Explore index saved per account until a patch may keep a bad first walk (929ac971) -> faction in the key, no save of a short walk
- [finding open] Visions/EmoteVision.lua:2626 risk, not known: Forever's "looking back" may miss your own wave if the line has the first name only (1471b74a) -> a Forever emote line
- [finding open] nits: NodeSweep QuestWidthsCurrent(questWidthsFont) always true; WhyFeatures card order from pairs; OneMoreQuest table per Apply and name strings per call; OneMoreQuest plate mark lag on mouse leave; cameraHeldSeen after a lost release; Welcome raw OnUpdate (NoticeUpdate); ShowWelcomeNew re-Read resets touched; Alt+Z counts as a close; /cine why can't name bar-spot cards; CardsPage.lua:926 missing space; the big CineMode switch still square
- [finding dropped] Camera/ShoulderCam.lua AuctionFrame via C_AuctionHouse.CloseAuctionHouse (Forever's API export has it)
- [finding dropped] Director.lua MouselookStarted/Ended run twice (the second returns early: harmless)

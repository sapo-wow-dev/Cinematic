# Second WoW Forever account for a real party member

Goal: a real party member who can walk 50+ yards away and back, so
`/cine debug partycolor` (B121) can run in WoW Forever. Research only, read
2026-12-22 with the built-in browser (pages read, nothing typed or clicked).
No account was created.

## 1. Separate Battle.net account, or the owner's?

Either works; the pages say:

- A Free Trial WoW account is made by the Battle.net desktop app when you pick
  World of Warcraft and a region ("This will create a free Free Trial
  account"). Source: Blizzard Support, "Creating a New World of Warcraft
  Account" (https://us.support.blizzard.com/en/help/article/11555).
- One Battle.net account can hold up to 8 WoW accounts; extra ones are added
  on the Games & Subscriptions > Account Management page, and the drop-down
  over PLAY picks which one to log into. Same article (11555).
- Playing two WoW accounts of one Battle.net account on one PC: launch the
  first, press Alt+Tab to the Battle.net app, pick the other WoW account,
  click Play. Source: "Launching Multiple World of Warcraft Clients"
  (https://us.support.blizzard.com/en/help/article/13238). That article also
  says game time (and the expansion, if wanted) is needed for each WoW
  account you play; the Forever trial page (below) says the trial is free.
- NOT found on any page: whether the Forever trial can be added as a second
  WoW account under the owner's Battle.net login (the shop page only says
  "Battle.net Account, and Battle.net desktop app required"). Also not found:
  how the Battle.net app behaves with TWO different Battle.net logins on one
  PC (article 13238 only covers "Different Computer", where the first system
  is logged out of the app but WoW stays logged in). Step 6 below checks it.

User's plan (a new Battle.net account with sapowowdev@gmail) is the cleaner
fit for "free trial", because the owner's account already owns Forever.
Fallback if the app can't hold two logins at once: log the main in, start
Forever, then in the app switch login and start the trial (WoW stays running,
per article 13238's behavior on a second system; verify).

Trial page: https://us.shop.battle.net/en-us/product/wow-forever-free-trial
("Play free up to level 10", Windows PC only, Forever only, "Internet
connection, Battle.net Account, and Battle.net desktop app required").

## 2. Trial limits (Blizzard Support, "World of Warcraft Free Trial Limitations",
https://us.support.blizzard.com/en/help/article/3226, updated about 2 weeks ago)

WoW Forever column:

| Can | Cannot |
| --- | --- |
| Create characters, play up to level 10 | Form a party: "you can only be invited to one" |
| Earn up to 100 gold | Trade, mail, Auction House |
| Add player-character friends | Guilds |
| Chat in Party and /say only | Whisper non-friends; any other channel |
| Visit public neighborhoods and houses | Real ID, Warband Bank, own house, pet battles, character services |

- So: the MAIN character must send the invite; the trial character accepts.
  Once in the party, nothing on the page stops it walking away (no movement
  or distance limit is listed). Level 10 cap. The page also notes there
  is no Random Dungeon Finder in WoW Forever.
- The Social panel is blank on a Forever trial ("working as intended"), so
  friend-list based invites won't be available; invite by name from chat or
  right-click on the unit frame / target (the main must be able to target
  the trial character, so both must be in the same place).
- The /say message note: characters 10+ levels above the trial character
  don't see its /say. Use /party after joining.
- Faction balance note (page 387195, "Can't Make a Character in the PvP
  Ruleset in WoW: Forever",
  https://us.support.blizzard.com/en/help/article/387195): error "This
  faction is currently unavailable on this ruleset due to population
  imbalance"; "Customer Support cannot assist with bypassing this
  restriction." Per Icy Veins (below), it only concerns the PvP ruleset; on
  Normal, Roleplaying and Hardcore both factions can be created.

## 3. Same faction and "realm"?

Forever has no realms; it has rulesets
(https://www.icy-veins.com/wow-forever/news/rulesets-replace-realms-in-wow-forever-heres-how-it-works/,
quoting Blizzard, Sept 2026):

- "Players can group, run dungeons, and raid with others who have chosen the
  same ruleset. Cross-ruleset grouping is not supported."
- "Horde and Alliance players still cannot group together."
- So the trial character must be the SAME RULESET and SAME FACTION as the
  main character. A cross-faction party member is not possible at all
  (no party is formed), so there's no open-world behavior to plan around.
- Ruleset can't be changed after creation.
- DECIDED (user, 2026-12-22): the main character is PvP ruleset, Alliance.
  So the trial character must be an Alliance character on the PvP ruleset.
  That is the exact case the balance note covers: on PvP, an account can
  only create characters of one faction (the trial account has none yet, so
  it picks Alliance), but if Alliance is the over-populated side the game
  may refuse with "This faction is currently unavailable on this ruleset due
  to population imbalance", and support can't bypass it. Nothing on the
  pages says which faction is limited now; the user finds out at character
  creation. If it is blocked, the plan stalls (the Normal ruleset can't group
  with a PvP main), and the answer is to wait for the limit to lift or use a
  friend/another route.
- PvP ruleset also means open-world PvP: a level-1 Alliance character can be
  attacked by Horde in contested zones. Create it in the Alliance starting
  area next to the main, and log it out when the test ends.

## 4. Two clients on one PC, same AddOns folder

- Two WoW clients at once is allowed by Blizzard's own page (13238); input
  mirroring across accounts is not (Blizzard multiboxing policy, quoted on
  https://warcraft.wiki.gg/wiki/Multiboxing, and forum posts; I did not find
  Blizzard's own policy page). Playing one character by hand and Alt+Tab to
  the other is the normal case. Do not use input-broadcast tools.
- Same AddOns folder: yes. The addons live in
  `...\World of Warcraft\_forever_\Interface\AddOns` (the install folder, not
  per account), where `CinematicDev` is a junction to `C:\dev\Cinematic`. Both
  clients read that folder. SavedVariables are per account:
  `_forever_\WTF\Account\<account>\SavedVariables` (the main one today is
  `LORDZEPPELIN`, with character folders under `91\`), so the trial account
  gets its own `CinematicDB`, separate from the main's. Seen on disk, not on
  a Blizzard page.
- The two clients share the same install, so "update" or "repair" in the
  Battle.net app should not run while the main client is open.

## 5. Cinematic on the second client and the dev test queue

- `Dev/TestQueue.lua` is dev copy only, loaded because `CinematicDev` is in
  the AddOns folder. It reads `Dev/TestQueueList.lua` (the same file on disk
  for both clients) at /reload and opens the picker when tests are waiting;
  done marks are kept in each client's own `CinematicDB` (header comment,
  "Each client's saved file keeps its own done marks"). So a second client
  with CinematicDev on would offer the same queued tests again, and a stray
  click there could run one on the wrong character and write a result line
  into the wrong account's file.
- Keep it off the trial client: at character select on the trial account,
  click AddOns and untick `Cinematic (Dev)` (and `Cinematic`, the release
  copy) for the trial character. Character AddOns lists are per character
  (`WTF\Account\<id>\<char>\AddOns.txt`, seen on disk), so this needs doing for
  each trial character; a brand-new character defaults to addons on.
  Unverified: whether a "for all characters" option exists on the Forever
  client's AddOns screen.
- The test itself needs the trial's unit frame data only through the main
  client's party (the main client reads the party member's name/color), so
  nothing needs to run on the trial client. Other addons need not be loaded
  there either; fewer addons also helps a second client's performance.
- Performance: nothing changes in Cinematic code. The cost to count is the
  second client's own CPU/GPU/RAM while the main runs the test (minimum specs
  on the trial page: 8 GB RAM, SSD, DX12 GPU). Run the second client windowed
  at the lowest graphics setting.

## Steps (U = only the user can do it)

1. Done: main is PvP ruleset, Alliance (the trial character must match).
2. U: In a normal browser, open the trial page
   (us.shop.battle.net/en-us/product/wow-forever-free-trial), sign up with
   sapowowdev@gmail, set the password and birth date, enter the
   verification code, accept terms, click Play For Free. (Account creation,
   passwords and codes are the user's.)
3. U: Install/start with the Battle.net desktop app; both logins use the one
   Forever install (no second 100 GB download expected; not verified).
4. U: Create the trial character at level 1 on the PvP ruleset as an
   Alliance character, any Alliance race, in a starting area the main can
   reach so it can be targeted. If creation says the faction is unavailable
   due to population imbalance, stop and tell me; nothing can bypass it.
5. U: At the trial account's character select, click AddOns and disable
   `Cinematic (Dev)` and `Cinematic` for that character. Enter the world.
6. U: Start the second client while the main stays logged in. If the
   Battle.net app logs the first login out, check the main WoW stays
   connected; if it doesn't work, use the owner's Battle.net login with a
   second WoW account instead (article 11555).
7. U: Main character invites the trial character (by name or target > right
   click > Invite); the trial accepts. The trial can't invite or form.
8. Me (after step 7): queue `/cine debug partycolor` and note in its test
   that the party member is a trial character; remind the user to walk the
   trial character 50+ yards away and back by hand (Alt+Tab, manual only).
9. U: After the test, log the trial client out. Don't buy game time on the
   trial account unless the 10-level cap becomes a problem (the test needs
   only level 1+).

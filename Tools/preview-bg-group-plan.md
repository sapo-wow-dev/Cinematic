# Nameplates & Names: the picture right in battlegrounds and dungeons (B241), and Dungeons & raids on Group members

Date: 2026-12-27. BUILT after v2.1.77: `Tools/offline/headsplacesmatrix.lua` passes on both clients. The battleground picture seen in game
on Forever (run q5e38); retail, and the choice in Group members, offline only.
Line numbers are from 2026-12-27: find the names again first.

## The problem

A player (Discord) and the user: the picture doesn't match the game. Reproduced offline on the default settings, with
In combat, No target, BGs & arenas: nothing over the friend, though the game would show their nameplate.

1. `MOMENTS.bg` (UI/ShowPicture.lua:53) is `{ "bg", "group" }`: no `flagged`, no `pvpfight`. The game always flags you in a
   battleground or arena (Effects.lua's `InPvPFight`), so In PvP combat counts there in every fight. In the picture, never.
2. The friend goes by the Friendly players line alone (`PLACES`, UI/ShowHeads.lua:1337), though the scene says you're grouped.
   In the game a friend there is mostly a group member, and Group members (Always to start with) shows them.

In v2.1.76 fault 1 is there too. Fault 2 is only in the new picture (three people), so it first ships with the next release.

3. Group members says "Always" while dungeons and raids hide their nameplates: a separate choice, Dungeons & raids, decides
   there. It starts at Hidden and is only inside Friendly players. This is what confused the player.

## Decisions

- Dungeons & raids shows inside Group members as well as Friendly players: one setting, both lines (the user, 2026-12-27).

- No new setting, no new words, no migration, and no player's setting changes.
- Out of a fight nothing changes from fault 1: a place's own tick (BGs) is asked before PvP flagged, in the picture
  (`TicksUp`, UI/ShowRow.lua:362) as in the game.

## The fix

1. UI/ShowPicture.lua
   - `MOMENTS.bg`: add `"flagged"`.
   - `pic.Moment`: once the facts are set, `pvpfight` true when `bg` and `combat` both are.
   - Shared by every Interface page's picture and UI/InterfaceDemos.lua (`SetFacts`). There it only moves rows whose rule
     says flagged or pvpfight, and the game agrees with both words in a battleground.
2. UI/ShowHeads.lua, `WhoOf`
   - The Friendly place with no line of its own open: `group` while `P.facts.group`, else `friends`. An open line still
     decides who stands there.
   - `AnyUp("group")` already counts Friendly players' answers too (`CROWD.group`), as a group member's plate does in game.
   - In dungeons the two rows go by the same Dungeons & raids choice (`INSIDE`), so nameplates there don't change.
   - `Paint`'s small line (`<Kirin Tor>`) is for `friends` only: give it to `group` as well, or it goes missing there.
     Check first that the game draws the guild line on group members.
   - Seen as a result: the friend is green, not blue, there, and can have the tank icon. Both are Group members' own look.

3. UI/ShowHeads.lua, the same choice in Group members
   - Where each line's fields are made (line 1117): `group` gets `Inside("Friends", true)` first, as `friends` does. Same key
     (`plateInstanceFriends`), same three choices, same label and tip. It shows with the line at Never too (`keep`).
   - Turning it on from either line does the same: `ns.EnablePlateRow` takes Group members as Friends already, and the old
     Instances tab's gate goes by its id (`inside:Friends`), so asking for it twice keeps one.
   - Search, `/cine find` and old links keep going to Friendly players. A line's fields are made as it's first opened, and the
     last one made may take the key in `P.controls` (check `P.Picks`), so the answer would depend on what was opened: the
     Group members copy must not register the key or its setting id, whichever is made first.
   - One line is open at a time, so the two are never on screen together; each reads the setting as it opens.
   - Left as they are: both Minions lines, Recent allies, TRP3 players and Your pet, which go by a dungeon choice too.

## Performance

A settings page's picture only: one more fact and one more comparison a repaint, no tables, no game calls. Nothing in play.
The second choice: a few more frames, made the first time Group members is opened.

## Checks

New `Tools/offline/headsplacesmatrix.lua`, under a minute, both clients (run the two at once):

- All 18 button mixes, with Group members, Friendly players and Enemy players each on: Never, Always, In combat,
  In PvP combat, BGs & arenas, Grouped, and a rule with `flagged` and with `pvpfight`.
- Expected from the game's code, not from a copy of `TicksUp`: the plates pass on a pretend unit in that place (a friend in
  your group, and one who isn't). `KeptHere` and `ShownInFights` are locals, so go through the pass. If that can't be driven
  offline, say so and compare with `ns.RowTicksRule`'s rule for the row, on the same facts.
- Must FAIL on the code before the fix for the case above, and pass after.
- Default settings, In combat, No target, BGs & arenas: a nameplate over the friend.

Then what it touches: `platesclearer.lua` (who stands where, each line open), `showrowmatrix.lua`, `showpagesmatrix.lua`,
`hordepeople.lua`, luacheck.

The choice in both lines, in `platesclearer.lua`:
- Set in one line, the other reads it, and back: Hidden, Shown, With a friendly target.
- Only `plateInstanceFriends` is written, plus the old Instances tab's switch when that was off, as today.
- The key leads to Friendly players with Group members opened first, last, or not at all; Reset page puts it back once.
- With it Shown, the picture's dungeon scene has a nameplate over the friend; Hidden, the name alone.

The menu (AGENTS.md, a settings page), with Group members open:
- `python -I Tools/style-lab/build.py --menu forever` and `--menu retail`, at once (about 1.5 min).
- Then `--menu-changed` (long English, German, French, Russian, Chinese, Korean, about 30 s): the three choices must fit.
- A change that's meant: `--update`, in the same commit.

In game: one kit run at most, added to `Dev/ShowPagesTest.lua` (it already clicks the 18 mixes): a shot of a battleground
fight and one of a dungeon. Not needed to prove the rule, only the look.

## After

- `python -I Tools/bugs.py fixed B241 <commit>`; the whats-new skill before the commit.
- The reply (`nameplates-by-location-reply.md`) says "in an upcoming update": put the version in once it's known.

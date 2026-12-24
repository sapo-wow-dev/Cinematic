# Look into the dungeonenemymatrix fails (47)

Run (repo root, forever client is what fails):

    python -I Tools/offline/run.py Tools/offline/dungeonenemymatrix.lua 2>&1 | grep FAIL

47 cases FAIL: 36 `dungeon-enemies` and 11 `dungeon-friends` lines. They
fail the same with the old defaults (`plateInstanceFriends/FriendlyNPCs =
"target"`) and with the new Hidden ones (commit ef62afcb), so the default
change did not cause them. At the time they were first seen, the working tree
had uncommitted edits in Options.lua, Plates/FollowGame.lua and Dev/ and
Tools/offline test files; the cause may be there or may be older. Not known.

What the lines show (each is `out, cine, mid, [after,] end`, three digits per
step = the three plate kinds; "pinned" = what the test expects):

- `dungeon-friends`, `friends=show place=dungeon`: cine and mid read `001`
  where the test pins `111` (ways `stay`, `fight`, `fightexit`, `cross`,
  `switch`, `key`, `keep`; also `own=off rows=kept place=world way=cross`:
  mid `001` vs `111`). After a fight, `after` reads `001` vs pinned `111`.
- `dungeon-enemies`, `own=off`: cine/mid/end all `000` where the test pins
  `111` or `011` (every `rows=kept|none`, `friends=hide|show`, place
  dungeon and world `cross`). Looks like the enemy plates are never forced on.
- `dungeon-enemies`, `own=on`: `way=key` mid `011` vs `111`; `way=fight`
  after `011` vs pinned.

To do:

1. Read the matrix (Tools/offline/dungeonenemymatrix.lua) and what it pins,
   and the code it drives (Effects.lua: the Friendly plates in dungeons and
   raids section near the PLATE_INSTANCE_KINDS use, FriendPlayersHere, the
   forced-plates path; Plates/FollowGame.lua for the Respect Blizzard setting).
2. Find out first which edit the fails start at: run the matrix on a copy of
   HEAD~N / the last commit where it passed (`many.py --in <old copy>`,
   never git stash), then bisect the uncommitted files by diffing them.
   Check `git log -- Tools/offline/dungeonenemymatrix.lua` for when its pins
   were last changed.
3. Decide per group: a real bug in the code (fix it, with the matrix as the
   test), or a pin that is out of date because of an intended change (the
   user's OK first, then the `Expectation-changed:` line in the commit).
4. Rerun the whole matrix plus friendplayersmatrix, platetabsmatrix,
   friendretakematrix, logoutletgomatrix. Zero fails.

Rules that apply: only checked facts (a guess goes in a "not known" list),
a test pins what each round settled, performance line in the reply, and the
files of the user's other work stay as they are (commit only your own paths
with `git commit -o -- <paths>`: the shared index has staged edits of
another job).

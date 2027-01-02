# The two questions every bug fix answers

The user (2027-01-02): "when we get a bug i often find myself having to ask 1 where else is this an issue 2 how do we
prevent this from happening again". So they're answered without being asked, by /fixbug, /support and /error alike.
`python -I Tools/bugs.py fixed` refuses a fix that lacks them.

Both start from the root cause. Not known yet: find it first, the search would look for the wrong thing.

## 1. Where else is this an issue?

1. **Say the mistake in general**, one sentence with no name of this feature in it. Not "LookEntries does math on a nil
   lookListAt" but "a cache whose first key can equal its unset version, so its value is read before it's ever
   built". If the sentence only fits this one line, go a step wider.
2. **Search for that**, not for the line:
   - the code shape, over the whole addon (Grep): the same call, the same guard missing, the same helper's other
     callers, copies of the block;
   - the features built alike: the sibling pages, rows, Visions, cards, cameras, themes, `Support/` files;
   - the known cases: `python -I Tools/bugs.py list --all`, `Tools/errors/known.lua` (each entry's `why.pattern`),
     `python -I .claude/skills/test/known.py <call>`.
3. **Then the states of the bug's own feature.** Go through each, and keep those the cause can reach: Forever and
   Retail; in and out of a fight; CineMode on and off; gamepad UI on and off; a new install and an old player's saved
   settings; the feature, its page or every page switched off; another addon owning the frame; a long name, or one in
   another alphabet; at login, after /reload, after a loading screen.
4. **Read each hit.** A search result is a place to look at, not a bug. Each gets one of:
   - **broken**: how it goes wrong there, file:line;
   - **safe**: what protects it;
   - **not checked**: why it couldn't be settled from here. Something a file read or an offline test settles isn't
     "not checked": settle it.
5. **Broken places with the same cause are fixed in the same change**, each covered by the test. One that needs another
   fix, or changes what players see elsewhere, gets its own row (`bugs.py add`) and is named to the user.

Many hits: group them by what protects them, count each group, name the broken ones. Never "looks fine elsewhere"
without the search that says so.

## 2. How do we stop it happening again?

First ask why it got by: which check, test or rule should have caught it, and why it didn't. That's often the answer.
Then take the **first** of these that fits, and say why not the ones above it:

| Kind | What | Where |
|---|---|---|
| `code` | the mistake can't be made: one shared helper that does it right (and the places using it), a default that's always set, a shape with no wrong order | the addon |
| `check` | a commit with the mistake is refused | `check` in a `Tools/errors/known.lua` entry (`baseline = true` when old lines stay), or a lint the pre-commit hook runs: `Tools/offline/secretlint.py`, `utf8lint.py`, `checklint.py`, `stepslint.py` |
| `test` | an offline test fails when it's back | a case in the area's `Tools/offline/*.lua` test or matrix first, a new file second; the whole class of states, not only this bug's |
| `note` | a rule someone has to read | `Tools/engine/rules`, a skill, AGENTS.md |
| `none` | nothing would catch it | say why |

- **Prove it catches this bug**: run the check or test on the code before the fix (it fails, for this reason) and after
  (it passes). `python -I Tools/audit.py diff` runs a matrix on both; for others, export the old file with `git show`
  into the scratch folder. Never a stash or checkout. A guard not seen failing isn't a guard yet.
- `code` needs a test too when behavior changed; the kind named is the strongest one.
- It has to cost little: a helper on a path that runs every frame keeps to AGENTS.md's Performance rules, and a new
  commit check stays under a second or so.
- Only an in-game run can show it: a case in the kit test that covers the feature (/test skill).

## Write it down

```
python -I Tools/bugs.py fixed <id> <commit>|uncommitted
    --searched "<the mistake in general; where it was looked for>"
    --where "<place: broken, fixed too; place: safe (why); ...>"  or "nowhere else"
    --guard "<code|check|test>: <file> <what it stops>"  or "note: ... because ..."  or "none: because ..."
```

One line, in double quotes, each option. No player names: the list is public. Giving the commit later needs only
`fixed <id> <commit>`. A bug with no row (dev-only, or never in a release) gets both answers in the reply only.

## Tell the user

After the cause and the fix, under these two headings:

- **Where else:** the mistake in one plain sentence, then a short table: place, broken / safe / not checked, why. Many
  safe ones: one line with their count.
- **Never again:** what now stops it, that it was seen failing on the old code, and why not something stronger when it
  isn't `code` or `check`.

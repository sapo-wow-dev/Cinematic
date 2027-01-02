---
name: fixbug
description: The user typed /fixbug, or describes something in Cinematic that's wrong (a wrong look, a frame stuck hidden or up, a setting that does nothing, a bug they or a test spotted), or asks where else a bug is an issue or how to stop it happening again. Finds the root cause, searches the whole addon for the same mistake, fixes every place, and adds what stops it coming back (a code change, a commit check or a test, seen failing on the old code). A player's message goes to /support and a Lua error or blocked line to /error; both answer the same two questions.
argument-hint: "[what's wrong, or a bug list id like B354]"
---

# /fixbug

A bug is done when three things are: its cause is fixed, **every other place with the same mistake** is known, and
**something stops it coming back**. The last two are [two-questions.md](two-questions.md): read it before step 3.

**Which skill**: a player's message, issue or `/cine log` is /support (it also drafts the reply). A Lua error, a blocked
line or a stack is /error (it also keeps `Tools/errors/known.lua`). Everything else starts here.

## 1. Take it in

- Believe the report: it did happen. Read every screenshot. CineMode is on: never blame it.
- `python -I Tools/bugs.py list --all`: already there? Work on that row. An id as the argument (B354): start from its
  "What we know" and "Next", and check they still hold.
- New, and players could hit it: `bugs.py add` (the script's first lines say how). Dev-only or never released: no row.
- Ask only for what could change the answer, in one question.

## 2. Find the root

- What we know first: `python -I .claude/skills/test/known.py <call> <frame> ...`, the area's ledger in `Tools/tests/`,
  `Tools/errors/known.lua`.
- Reproduce it offline when that can show it (`Tools/offline/`, `Tools/sim`). Needs the game: one kit test through the
  /test skill, written and queued right away.
- The root is the line that's wrong **and** why it was written that way. Since when: `git log -S`, and the first release
  that has it. Only checked facts: what's a guess is called one.

## 3. The two questions, before the fix

Answer question 1 in full, and plan question 2, by two-questions.md. Before, because the answer changes the fix: one
place gets a line, six places get a shared helper.

## 4. Say it, then stop

Short: the cause (file:line, since which version), **Where else**, the planned fix, **Never again** as planned, what it
costs (AGENTS.md, Performance). Then wait for the OK.

No stop when the user already said to fix it. Still ask when the right behavior isn't plain, or the fix changes what
players are used to.

## 5. Fix

- Changes behavior: through /audit (its card, a matrix on old and new code). The other places with the same cause go in
  the same card, as rows of **Meant to change**.
- The guard goes in the same change, seen failing on the old code.
- Then what the change touches: luacheck, `~/bin/luacompile.py`, its offline tests, AGENTS.md's list.

## 6. Close it

`python -I Tools/bugs.py fixed <id> uncommitted` with the three answers (or the commit, when there is one). It refuses
without them: answer, don't word around it.

Don't commit unless asked. Report: the cause, the fix, **Where else**, **Never again**, how it's tested, and a
"Performance:" line.

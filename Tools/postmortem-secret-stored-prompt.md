# Post-mortem prompt: a secret value stored, then used in arithmetic later

Paste this into a fresh session in C:\dev\Cinematic. Read AGENTS.md and the memory index first.
Rules that apply: never assume (only checked facts; guesses go in a "not known" list), tests first
(write and queue what can be tested, no findings before the log), existing players keep their
settings, a "Performance:" line in every change reply, nothing committed or pushed until I say so.

## What happened (checked facts)

- 2026-12-14, a player reported a Lua crash: arithmetic on a secret number value at Frames.lua:814
  (v2.1.56 or v2.1.57; those are the only tags where line 814 is that line, their exact version
  was never confirmed).
- Cause, fixed in f5b6d6be, shipped in v2.1.58: OnOwnSetAlpha checked the new `alpha` for secret
  before `math.abs(alpha - entry.applied)`, but line 823 had stored the raw alpha into
  `entry.applied` (`entry.applied = set`), which can be secret. ApplyAlpha's branch at Frames.lua
  ~521 (secret alpha, full visual, loose part or secretOwn) skips the write that would have
  replaced it, so the secret stayed and the NEXT plain SetAlpha did `plain - secret`. The same
  stored value was read unguarded at TakeOwnAlpha (Frames.lua:342) and ReapplyIfChanged (591).
- The guard at 814 was added by commit d789c611 ("Faded frames only re-faded when something
  changed their alpha") and refined by b8b22758 and 69b96272 (DaylightUI's secret range fade,
  secretOwn). Each added a guard for the value read NOW; none looked at what was stored for LATER.
- Test: Tools/offline/secretappliedtest.lua (5 checks; failed on 814 and 342 before the fix).
- Not covered by that test: line 591 (ReapplyIfChanged is a local, reached through party-frame
  hooks the stand-in could not drive).

## Questions to answer, each from the code, the history or a run (no guesses)

1. **Why did nothing catch it before a player did?** Check each, say yes or no with the file:
   - Tools/offline/wow.lua sets `issecretvalue = nil`. So no offline run has a secret unless the
     test makes one. Which existing offline tests make a stand-in secret (bufffadesecret.lua,
     secretease.lua, rangeplatesecretmatrix.lua, others)? Do any of them cover "secret set, then a
     plain value" in that order, on a hooked frame?
   - Tools/engine/rules and Tools/errors (the known errors DB): is there a rule or entry for "a
     secret stored on an entry and read later"? Did a similar error come before (search
     "secret number value", "secret" in Tools/errors and Tools/known-errors*)?
   - The audit kit (fix cards, matrices): did the commits d789c611, b8b22758, 69b96272 have a card?
     Did its matrix include an ORDER (secret then plain) or only single values?
2. **Where else is a value that may be secret stored and read later?** Make the list by search,
   not memory. Start from: every `GetAlpha()`, `GetEffectiveAlpha`, `GetScale`, `GetWidth`,
   `GetHeight`, `UnitHealth`-style reads and every hook argument (`SetAlpha`, `SetValue`,
   `SetStatusBarColor`...) whose value is written to a table field, upvalue or frame field, and
   then read later in arithmetic, a comparison (`<`, `>`, `==`, `~=` too: say which of these throw
   on a secret in this game build, from Tools/engine/rules or the game source export, not from
   memory) or as a table key. For each: the file:line of the store, the file:line of the read,
   whether a secret can reach the store (the client: Forever, retail), and whether the read is
   guarded. Report the unguarded ones as findings with the input that breaks them.
3. **What would have caught this at write time?** Evaluate, with the cost of each:
   - a luacheck-style or Python scan (Tools/) for "field assigned from a hook argument or API
     read without an issecretvalue check, and the same field used in arithmetic elsewhere";
   - a helper (`ns.Plain(value)`, there may already be Plain/Known helpers in FadeDetached.lua,
     Conflicts.lua, FrameGuess.lua: one name per thing, reuse the existing one) used at every
     store, so the rule is "store through the helper";
   - a stand-in secret in Tools/offline/wow.lua (the one from secretappliedtest.lua, erroring on
     every operator) that the kit can switch on for any test, plus a generic "feed every hook
     SECRET then plain then SECRET" check over all hooked frames.
4. **Process:** the fix commit was found from a player report within the same day. What in the
   audit or checkup skills would have asked "what does this store for later?" when a guard was
   added? Propose the one-line question for the skill, and where it goes.

## What to produce

- The findings list (question 2), worst first, each with file:line, the client, and a proposed fix
  (do not fix yet).
- The one check from question 3 that would catch the most with the least cost, built and run on
  the current tree: it must FAIL on the pre-fix code (git show f5b6d6be^:Frames.lua) and pass now.
  Never `git checkout` or stash in the repo (parallel sessions); read the old file with git show.
- A short "what changes in our process" list: each item names the file it changes.
- Performance: say how often any new check runs (offline only is preferred; nothing new in the
  shipped code unless a finding needs it, and then the cost per call).
- A reply to me in plain words, no commits. I decide what goes in and when.

# Prompt: review the whole addon for unguarded secrets and weak error handling

Review phase only. Read, measure and report. Change no addon code until the user says OK to the plan at the end.

## Why

Bug B72 (v2.1.59, Forever): `Camera/Camera.lua` indexed a chat edit box's secret text on every keystroke. 80 errors,
the error guard stopped Cinematic until a /reload. Fixed with `issecretvalue` (known error `chat-edit-box-secret-text`,
offline check `Tools/offline/typedemotesecret.lua`). A sweep of the `GetText()` reads on Blizzard frames found that one
and two unproven weak spots (`UI/Bubbles.lua:664` compares a bubble text, `UI/Chat.lua:1635` calls `:find` on a text
only type-checked as "string"). One slice of one API. This review covers the rest.

## Read first

`AGENTS.md`, the memory index (never-assume, believe-user-reports, performance-every-change, no-runaway-checks,
max-three-parallel), `Tools/errors/known.lua` (every secret entry), the engine rules (`Tools/engine`), memory notes on
secrets (forever-mana-secret, secret-health-clip, secret-text-adjust-points, chat-secret-blocked,
forever-fight-aura-apis, protected-anchor-lock, module-stand-ins-trap).

## What counts as a secret trap

A value the game hands back as secret (in a fight, in an instance or battleground, on restricted units or chat) and
that the addon then does one of these to: index (`:match`, `.field`), compare (`==`, `~=`, `<`), do arithmetic on,
concatenate or `format`, use as a table key, `tostring`, pass to `pairs`/`ipairs`/`#`, branch on in a way that needs
its value, or store and use later. Passing it straight to a game call that accepts secrets is fine. `type(x) ==
"string"` or `"number"` is NOT a guard (a secret keeps its type).

Kinds to cover, each its own pass:

1. Text: `GetText`, `GetStringWidth`, tooltip lines, `C_TooltipInfo` fields, chat messages, names, bubbles.
2. Numbers: health, power, absorbs, cooldowns, durations, positions and sizes (`GetLeft/Top/Width/Height`,
   `GetCenter`, `GetPoint`), alpha, scale, coordinates, map and camera values.
3. Units: GUIDs, names, `UnitIsUnit`, `UnitExists`, `UnitCanAttack`, class, level, reaction, plate unit tokens.
4. Auras and spells: `C_UnitAuras` results and event payloads (`UNIT_AURA` lists), `C_Spell`, cast events, combat log.
5. Events: arguments of every `RegisterEvent` handler and `hooksecurefunc` hook (the hooked game function's arguments).
6. Frames: reads of another addon's or the game's frames (`ns.Reachable`, `ns.Flag`, `IsShown`, `GetAlpha`) and
   anchors/protected frames in a fight.

## How (offline first, in this order)

1. Build the list of read sites per kind with Grep, never by reading files whole. Skip `.claude/worktrees`, `Locales`.
2. Judge each site: guarded (`issecretvalue`, `pcall`, `Plain`, `Readable`, `ns.Flag`, `ns.Safe*`), safe by flow
   (only passed on, only nil-checked), unguarded and can reach a secret, or unknown. Read the surrounding code and
   the caller before judging. Mark "unknown" rather than guess; say what would settle it (a log, an engine rule, a test).
3. For every "unguarded and can reach a secret": which game state makes it secret (a checked rule or a log, else "not
   known"), how often it runs (every frame, per event, per keystroke, per plate), what breaks (an error the guard
   stops the whole addon for, or only one feature), and the smallest fix.
4. Also look at how errors are handled, not only secrets: a `pcall` that hides a failure with no log line, a hook or
   OnUpdate not run through `ns.Guard`, a failure that repeats every frame (the safety stop is the last resort, not
   the plan), a state left half-changed after an error (a frame left hidden, a CVar not put back), an error with no
   entry in `Tools/errors/known.lua`. List each with its file:line.
5. Use up to 3 subagents at once, one per set of kinds, each told what is already ruled out and to report file:line
   with a one-line verdict per site. Offline checks several at a time only through `Tools/offline/many.py`.
6. Check that the repo's own history agrees: every `known.lua` secret entry and every fixed secret bug in
   `Tools/bugs.md`: is the same pattern still present elsewhere (the "pattern" field in each entry is the search)?

## The ratchet (design it, build it only after OK)

A check, like the `stepslint` ratchet: scan the addon for an API read from the kinds above followed within a few lines
by an index, compare or arithmetic on the result without a guard. It starts with today's known-safe sites on a list; a
new unguarded site fails it. State its false-positive rate on the current code before proposing it, and its cost
(it runs offline, never in the game).

## Report (one document in the notes folder, a short summary in chat)

- Counts per kind: sites read, guarded, safe by flow, unguarded, unknown.
- Every unguarded or unknown site: file:line, kind, trigger, frequency, what breaks, smallest fix, the offline check
  that would pin it (a stand-in secret that errors on index and compare, as `typedemotesecret.lua` does).
- The error-handling findings from step 4, ranked by what they cost a player.
- The ratchet design and its false-positive count.
- A plan in order of player impact: each fix with its test, what it could change for existing players (none, unless
  declared), and a Performance line (how often it runs, garbage, game API cost).
- A "not known" list. Guesses go there, never into causes.

## Rules

- Never `git checkout`, stash or reset. Commit nothing. Other sessions edit this checkout; leave their uncommitted files
  alone (check `git status` before editing anything, and edit nothing in this phase).
- Every claim about when a value is secret comes from an engine rule, a log or a test; otherwise it is "not known".
- No in-game run in this phase. If a site can only be settled in game, name the one run, what it answers, and the setup
  to check on disk first, and wait for the user's OK.

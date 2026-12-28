# Post-mortem: Why addon support misses 3D portraits
Date: 2026-12-28. Runs: 3 (budget 3), 2 wasted. Ledger: Tools/tests/modelfade.md

## Runs (from the queue's history)
  run 1 qa681 modelfade  | why first | answers: shared hook on models made while hidden; Polestar row model and ForeverAuras-style model go and come back; does a ModelScene follow its frame; walk cost in game | forever STOPPED pass=9 fail=1 skip=1  WASTED (stopped)
  run 2 q74c1 modelfade  | why test-bug | answers: do the pictures show nothing left; Polestar row model goes and comes back; does a ModelScene follow its frame; walk cost in game | forever CUT-OFF  WASTED (cut-off)
  run 3 q4f55 modelfade  | why setup | answers: do the pictures show nothing left; Polestar row model goes and comes back; does a ModelScene follow its frame; walk cost in game | forever DONE pass=16 fail=0 skip=0

## What went wrong
- qa681: the test turned Polestar on without its ready recipe, so its welcome window covered all 5 shots and no guide
  was open (no target row). Its last step also called GetEffectiveAlpha on managed textures, which have none.
- q74c1: only the Polestar folder was turned on; its guide packs are addons of their own, and Polestar reloaded the
  game mid-test to turn them on. No log saved.

## What would have caught it before the run
Reading Dev/PolestarSupportTest.lua's recipe (it closes that window) and Polestar's folder list before queueing.

## Changes made because of it
- .claude/skills/addon-support/SKILL.md, Phase 2 step 2: parts in their own folders go in addons / addonsLater, and
  any test showing an addon's frames calls r:AddonReady first.
- Tools/addon-kit/addons/Polestar.md, last line: its guide packs and the reload.
- Tools/engine/rules/ui-frames.lua: forever.modelscene.follows-parent-alpha.

## Cause
cause: setup

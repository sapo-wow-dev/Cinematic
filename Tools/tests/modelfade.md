# 3D models in the frames we fade (/cine debug modelfade)

A model doesn't take its frame's alpha (rule forever.playermodel.ignores-parent-alpha), so its face stays up alone
round a hidden frame. Missed four times: EllesmereUI, Spoken, Forever 3D Portraits, Farmer (run qe48b).

## Built 2026-12-28
- FadeDetached.lua takes every model under a frame we fade, by its kind, up to 4 deep; one made while the frame is
  hidden by a hook on the game's shared SetUnit / SetCreature / SetDisplayInfo / SetModel.
- ns.AddModelFade for addons that write their models' alpha themselves: Spoken, ControllerForever, DaylightUI,
  EllesmereUI's party portraits.
- Offline: Tools/offline/modelfade.lua (both clients). Fails on the code before.

## Open, for run 1
1. Does the shared hook fire for a model an addon makes (panel's late one, the auras' second one)?
2. Do Polestar's row model and a ForeverAuras-style model go and come back with their rows?
3. Does a ModelScene follow its frame's alpha? (Shot only: "1 panel hidden". Not covered by the code if not.)
4. What the walk's extra question costs a frame in game (step left).

Not covered by run 1: EllesmereUI's party portraits and DaylightUI's (read from their code), a real ForeverAuras
model aura (the user has none; its way of making one is copied by the step).

## Runs
- run 1 qa681 (Forever, level 1 hunter, Elwynn): 9 PASS, 1 FAIL, 1 SKIP, 0 errors. By the models' own alpha: open 1
  closed (the shared hook takes models made while hidden, test panel and aura), and the ForeverAuras half of 2. NOT seen:
  Polestar's welcome window covered every shot, so open 3 (ModelScene) is still open. FAIL = the test's own: a managed
  entry without GetEffectiveAlpha. SKIP: no Polestar target row, its guide wasn't open.
- Run 2: Polestar's ready recipe first, test frames over other windows, the row waited for, the last step guarded.
- Run 2's setup, told by the user before its log: Polestar asked for a reload to load a guide. Its guide packs are
  addons of their own (UI/Packs.lua:129-132 enables them, then ReloadUI) and the test only enabled Polestar. Fixed: the
  packs are listed in the test's addons / addonsLater, all on in the kit's one reload.
- run 2 q74c1: cut off at 13:50 by Polestar's own reload (above), no log saved. Answers nothing.
- run 3 q4f55 (Forever, level 1 hunter, Northshire): 16 PASS, 0 FAIL, 0 errors, all 7 shots opened. PROVEN: panel models,
  aura-style models and Polestar's own target faces go and come back with their frames, held down when Polestar writes
  them up. 3 closed: a ModelScene goes with its frame (nothing to build). 4 closed: 14332 parts under every managed
  frame, 38.4 ms to walk them all once, 2.5 ms (0.17 us a part) of it the new question; walks are split at 1.5 ms a frame.
  (The two boars in the Polestar shots are the test's own aura models, their row shown again.)
- Still from code only: EllesmereUI's party portraits, DaylightUI's and ControllerForever's faces; Retail offline only.

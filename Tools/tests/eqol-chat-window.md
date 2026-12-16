# EnhanceQoL chat window support (B44, B45)

Runs: q8089 eqolchat (first; 24 PASS 2 FAIL: prompt line stayed 1.00 under a hidden row), q7e58 eqolchat 1 2 4 11 (14 PASS, fix held), q0895 addonkit (12 pass, 20 skip; diff.py: 20 FAIL).

## Reevaluation before run 4
- Broke: q0895's diff showed 20 FAIL: 18 are chat rows its window replaces (parked game chat, buttons in its toolbar slots) that no ns.AddonKitExpect declared, because the Support file said "none yet". I assumed the kit's alone stage would see the game's chat unchanged; the ready recipe turns the window on, so it doesn't.
- Unknown: do the declared rows now pass (declarations may be recorded in game, so only a new run shows it)? Do PlayerFrame.alpha and PlayerBottomManagedFrameContainer.alpha (secret in the baseline, 1 now) repeat, or were they a baseline state? Does ChatFrameChannelButton.visible differ for a reason we haven't found (q8089 showed it still under ChatFrame1ButtonFrame)?
- Covers: this one kit run answers all three: the diff lists each row as declared or FAIL, and the two alpha rows repeat or not. It cannot answer the "Not known" list (Chat control visibility hooks, Why window names, its idle fade); those need their own test steps later.

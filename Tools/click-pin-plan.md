# Click pin: a mouse button as the Pin key (plan, 2026-12-23, not built)
Ask: Discord (Ghoowy), "mouse clicks as keybinds for the Pin Frame, CTRL+Left click or similar".
Why a plan: a game binding can't do it. Probes (Forever 71619, /cine debug pinframe ctrlclick midclick button4 button5,
queues qef49 q795b qa343 qc84a): SetBinding / SetOverrideBinding of CTRL-BUTTON1, BUTTON3, BUTTON4, BUTTON5 to
CINEMATIC_PINFRAME read back, but a real press with the mouse on the minimap ran Cinematic_PinFrame 0 times.
GLOBAL_MOUSE_DOWN did fire every time, with the button and the frame under the mouse (MinimapCluster).
Also: the game's own Key Bindings screen ignores BUTTON1/BUTTON2 (BindingUtil.lua ignoredKeys).

## What it is
One saved setting, pinClick: nil (off, default) or a chord string "CTRL-BUTTON1", "BUTTON3", "ALT-BUTTON4"...
A small frame listens to GLOBAL_MOUSE_DOWN only while pinClick is set. On a press whose button and Shift/Ctrl/Alt
state match exactly, it runs ns.PinFrameUnderMouse (the same pin, ripple and let go as the key).

## Where it goes: DECIDED 2026-12-23, option A (the user: "A: the two slots"). Mock: Tools/click-pin-menu-mock.html
The slots of the Pin row take a mouse chord as well as a key. The options below are kept for the record.
A (chosen): the Pin frame/group row on Keybinds > Frames. Its two slots keep taking keys. A mouse chord captured
on that row (Middle, 4, 5, or Ctrl/Alt/Shift + Left/Right) is stored as pinClick, not SetBinding (a binding never
fires over a frame, so today's Middle/4/5 capture on that row does nothing useful). No new control; the slot text
reads "Ctrl + Left click". While listening, plain Left cancels and plain Right clears as now; Ctrl+Left is captured.
B: a third slot on the row, "Mouse click".
C: a picker list of presets (Middle, Button 4, Button 5, Ctrl+Left, Alt+Left).

## Rules
- Plain Left or Right (no modifier) is refused: it would pin on every click. Say so on the row (no sentence on the page,
  menus-no-explaining-text: the capture just ignores it).
- Exact modifiers: Ctrl+Left must not fire on Ctrl+Shift+Left; plain Middle not on Ctrl+Middle.
- Same gate as the key: Cinematic_KeyOn("CINEMATIC_PINFRAME") (Keybinds tab switch off = does nothing).
- Over the world (nothing managed under the mouse) the click is silent: no "nothing under the mouse" chat line per click
  (the key keeps its line). ns.PinFrameUnderMouse gets a quiet flag.
- The click still does its job on the frame (Ctrl+Left on an item opens the dressing room, Shift+Left links it): the
  capture shows no warning, the chord is the player's pick; Middle, 4, 5 are harmless.
- In a fight: Lua alpha only, as the key (no protected calls).

## Touches
Core.lua ns.DEFAULTS (pinClick = nil, a comment), Frames.lua (listener next to ns.PinFrameUnderMouse; ns.SetPinClick,
re-register on change), Options.lua (the row's capture and slot text, MOUSE_KEYS area ~26589-26700; Reset page), profile
sharing (the key is a plain saved setting: check it travels), Locales untouched until release. No Migrations.lua: a new key
off for everyone, existing players unchanged.

## Clients
Both (GLOBAL_MOUSE_DOWN and ns.MouseFocus exist on retail); proven only on Forever, retail offline.

## Performance
Off: nothing registered, zero cost. On: one handler per mouse press (clicks, not frames), a compare of a stored button
name and three modifier booleans, no tables or strings per press, ns.MouseFocus only on a match. Costly APIs: none.

## Risks
- A hidden gap: GLOBAL_MOUSE_DOWN with the mouse over a frame that eats it (probes say it still fires on the minimap;
  check a bag, the world map and a secure action button in the test).
- Press on a button of ours (the settings window slot) must not pin: ignore while the Keybinds listener is on.
- Two presses (down on one frame, up on another) not an issue: only the press is used.

## Tests
- Offline (Tools/offline/pinframe.lua): chord matcher table (exact modifiers, plain Left/Right refused, off = unregistered),
  the row's capture stores pinClick and not a binding, Reset clears it, slot text.
- In game: extend /cine debug pinframe with step clickpin: the test sets pinClick = "CTRL-BUTTON1", ONE real Ctrl+Left
  click on the minimap, verdicts: minimap kept up, one ripple, pressed over the world is silent (a synthetic call).
  Middle, 4, 5 and a second frame (a bag) go through the same matcher synthetically with the real focus.
  Forever first; menu lab for the row (build.py --menu forever / retail).
- What's new entry (whats-new skill) with the commit.

## Size: medium (one session)

## Build notes (A)
- The slot stores a chord in pinClick (one value, so one slot holds a click; the other keeps its key). The slot text reads from pinClick when it holds
  one. Capturing a key in the slot that holds the click clears pinClick, and the other way round.
- Capture while listening: Middle/4/5 and Ctrl/Alt/Shift + Left/Right are taken as the click (WithModifiers, Options.lua ~26667); plain Left cancels
  and plain Right clears, as today. A plain click on another slot still starts listening.
- The "?" tip of the row says a click does the same (one short line, no new sentence block).
- Check at build: which slot holds the click when both are free (slot 2), how GetBindingKey-based slot text and Reset page handle a slot that is not a binding.

# padswitch: can a click turn the gamepad UI on?

Test: `/cine debug padswitch` (Dev/SoftTargetTest.lua). Forever, gamepad UI off at the start.

## Question

The user, 2026-12-05: "these tests can turn on the feature?" Known: SetCVar("InputDeviceInterfaceStyle")
from our code is blocked (rule forever.gamepad.interface-style-protected, run q6ff9).
Not known: a secure macro button (`/console InputDeviceInterfaceStyle 1`) clicked by the player,
or the same line typed in chat.

Game source (read 2026-12-05): the game's `/console` calls `forceinsecure()` before `ConsoleExec`
(Blizzard_ChatFrameBase/Shared/SlashCommands.lua), and the game's own box uses
`SetCVar("InputDeviceInterfaceStyle", Enum.InputDeviceInterfaceType.Gamepad)` (= 1;
Blizzard_SettingsDefinitions_Shared/Gamepad.lua). So the button is likely blocked too.

## Runs

- **q66f0** 2026-12-05 Forever, gamepad UI off at the start. Button clicked 06:49:51 ->
  InputDeviceInterfaceStyle = 1 that second, 0 blocked, UI reloaded by itself, on at 06:49:57.
  Typed `/console InputDeviceInterfaceStyle 1` in chat 06:50:36 -> 1, 0 blocked. My guess (blocked
  like SetCVar) was wrong. Flaw: the kit's gate (gamepad = false) asked to untick the box again after
  each reload (06:49:57, 06:50:42): two wasted trips. Fixed: a pick-up saved by a step (midRun) skips
  the gate. New rule forever.gamepad.interface-style-console-click.
- **q3823** 2026-12-05 Forever, PASS 1/1, 0 blocked. The gate's Turn on button 06:54:37 -> 1, reload.
  Step off's Turn off button 06:54:49 -> 0, reloaded by itself (on -> off reloads too). After it,
  "picked up mid-run: not asked again" (the midRun fix works). Settled: both directions work from a
  click; the gate offers them in every kit test.

# WhisperMessenger

Version read: v2.2.2 (Forever; its toc covers retail too), 2026-12-12. Read from
its code only: nothing here is proven in game yet.

## What it is
Puts your whispers in a messenger window of its own. What a player sees:
- `WhisperMessengerToggleIcon`: the floating icon (the "widget"), a Button on
  UIParent, 42 px, HIGH strata (UI/ToggleIcon/ToggleIcon.lua:42)
- its unread badge: an unnamed child of the icon, top right, a number, shown
  only while the count is above 0 (UI/Badge.lua, UI/ToggleIcon/ToggleIcon.lua)
- its message preview: an unnamed card, child of the icon (UI/ToggleIcon/
  PreviewCard.lua). Set to Detached, it sits on an unnamed 1x1 holder on
  UIParent instead (Core/Bootstrap/WindowRuntime/DetachedPreviewRuntime.lua)
- `WhisperMessengerMinimapIcon`: a Button on the Minimap, instead of or as well
  as the icon (UI/MinimapIcon/MinimapIcon.lua:110)
- `WhisperMessengerWindow`: the messenger window (ChromeBuilder.lua:61)
- `WhisperMessengerExportPanel`, `WhisperMessengerTwoFieldDialog`: popups
- a glow at the screen's edge, only with its window docked to an edge
  (UI/ToggleIcon/ScreenEdgeSurface.lua)

## How a player starts it
No installer. The icon is there from the first login, with one chat line as a
tip (Core/Bootstrap/FirstRunTip.lua). `/wmsg` or a click on the icon opens and
closes the window; `/wr` replies to the last whisper (Core/SlashCommands.lua).
Options are inside its window.

## What each part needs before it shows
- icon: `WhisperMessengerDB.settings.iconMode` "widget" (the default) or "both"
  (Core/Bootstrap/WindowRuntime/IconMode.lua)
- minimap icon: iconMode "minimap" or "both"
- badge: an unread message, and `showUnreadBadge` not false
- preview: a new whisper not yet dismissed, and `showWidgetMessagePreview` not
  false; it goes by itself after 30 s (IconSettings/Options.lua DEFAULTS)

## Set up for a test
- by code: `SlashCmdList.WHISPERMESSENGER("")` toggles its window
- by code: `WhisperMessengerDB.settings.<key>` (a reload may be needed)
- an unread whisper: a real one, e.g. the player whispering themselves (whether
  it counts its own whisper as unread isn't checked)
- out of reach: the icon's own calls (setUnreadCount...), in its private table

## The unread count, from outside
- the badge child's IsShown: no table handed out, so it's told by its shape
  (the icon's only child holding exactly one FontString). Off with
  `showUnreadBadge`.
- `LibStub("LibDataBroker-1.1")`'s "WhisperMessenger" object, `.unread`: only if
  another addon brings that library, WhisperMessenger doesn't ship it
  (UI/MinimapIcon/DataBroker.lua)
- `WhisperMessengerAPI.GetUnreadCount(name)`: one person's only, no total
  (Core/PublicApi/Queries.lua)
Muted chats and message requests aren't counted (UI/ToggleIcon/BadgeFilter.lua).

## Surprises
- The icon sets its own alpha as the mouse enters and leaves and on each unread
  update: 1 hovered or unread, else 1 - `widgetTransparency` (UI/ToggleIcon/
  IconLooks.lua). So its row needs hookAlpha.
- With the compact window (its default) the icon moves into the window's header
  while that's open, and back as it closes (CompactDockFlow.lua, IconRide.lua):
  faded then, the window would have a hole in its header.

Proven in game, Forever, q0266 (2026-12-12): the icon is up from login with no setup; the badge is the icon's one child with a single text; with its window open the icon sits in the header; `SlashCmdList.WHISPERMESSENGER("")` opens and closes it; `widgetTransparency` 0.4 = 60%; the minimap icon goes with our Addon buttons row. Shift-click on the icon marks all read (UI/ToggleIcon/IconClick.lua:17), proven qa962. A whisper to yourself (first and last name) arrives and counts as unread, qa962.

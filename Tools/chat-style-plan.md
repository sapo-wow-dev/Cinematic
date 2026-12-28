# Chat Style: plan (2026-12-28, OK'd and built the same day; what's proven: Tools/tests/chat-style.md)

Mock: `Tools/chat-style-mock.src.html`, built by `Tools/chat-style-mock-build.py`.
Place: Interface > Chat, a Style tab with its own switch. Everything starts as the game's.

| Setting | Choices | How |
|---|---|---|
| Channel names | Full, Name, Letter, Number, None | after the game adds a line, shorten the channel link that starts it, in its stored entry |
| Background | The game's, Soft, Rounded, None | our own textures, taking the game's color, opacity and fades |
| Tabs | The game's, Plain | the tab art hidden, a line under the picked tab |
| Text | font, outline, shadow | SetFont on the window, put back after the game resets it |

Left out: text size, background color and opacity (the game has them: right-click a chat tab), when chat,
its tabs and its buttons show (the Chat page has it), filters, links, a window of our own.

## Channel names
- hooksecurefunc on AddMessage, as Keep chat history does (UI/ChatCopy.lua). Never replace AddMessage, change
  CHAT_* texts or write fields on the game's frames.
- Change only the newest entry's message, before the window redraws. Not TransformMessages for each line: it walks
  every stored line and gives a changed one a new time, so old lines fade in again.
- Only a link at the start (after a timestamp). "Changed Channel: [...]" keeps its zone.
- A locked (secret) line is left whole.
- A channel with no letter of its own shows its number. General is Gen: Guild is G.
- None still lets the line's color tell the channel.
- Our message-only copy of a line (UI/Chat.lua) must show the same name.

## To prove in game, one run
1. The entry can be changed from the hook with no blocked action or error, whispers and pop-out windows included
   (EllesmereUI Chat's notes say an AddMessage hook breaks the game's pop-out copy: skip windows not open).
2. Which lines are locked, and where (its notes say dungeons, raids and PvP matches).
3. The short link still opens its right-click menu.
4. The font stays after /reload and a font size change; the background follows the game's hover fade and CineMode.
Retail needs its own run: its chat code wasn't read.

## Cost
Off or Full: nothing hooked. On: one text check for each line and window, at most one new string, no per-frame work.
Measure with Tools/sim on a busy Trade burst. The rest runs when a setting, a window or a tab changes.

## With other addons
Prat, Glass, Chattynator, ElvUI or EllesmereUI Chat running the chat: ours stands down (ns.AddonUp).

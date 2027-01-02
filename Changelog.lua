-- What's new > New features: the changes worth telling players about, each
-- added by hand (with the user's OK) as it's committed. Newest first by date
-- on the page, whatever the order here.
--   date    when it went in (YYYY-MM-DD)
--   title   a few words; text: a sentence or two, for players
--   page    the settings page it's on (English name, as ns.OpenOptions takes
--           it), for its icon and a Show me button; nil for none
--   client  "forever" or "retail": only listed on that client
-- Title and text go through L like the rest, so add them to esES.lua too.
-- (Every commit is on the All changes page, from ChangelogCommits.lua.)
local _, ns = ...

ns.CHANGELOG_FEATURES = {
	{ date = "2027-01-02", page = "Range Vision", title = "Range Vision: a color for each range",
		text = "Give the distance to your target up to five ranges, each with its own color, by spell or plain yards. Open Distance on Under you, Nameplate or Target frame, and click + to add one." },
	{ date = "2027-01-02", page = "Addon Support", client = "forever", title = "Skycoat support",
		text = "Skycoat's snow, rain and sand now show on your player frame too, and fade and come back with the frame they're on." },
	{ date = "2026-12-31", page = "Fishing", title = "Fishing: quick recast and lures",
		text = "Cast again with one click just after a cast. On Forever, your next click can put a lure on after a fish gets away. Both are off until you turn them on." },
	{ date = "2026-12-31", title = "Small changes to know about",
		text = "Talents button when inspecting is gone: it could make your action bars vanish in the next fight. " ..
			"Buff running out now has one list, Your buffs: switch a buff off and it never shows. " ..
			"With a Class theme on, a creature's name panel shows its side: red, yellow, green or gray." },
	{ date = "2026-12-30", page = "Style General", title = "Class themes",
		text = "Dress your screen in your class's own art: unit frames, minimap ring, cast bar and action bar ends, for all 13 classes. " ..
			"Click Class on the Style page to turn it on, then choose which parts to use. Off until you turn it on." },
	{ date = "2026-12-29", page = "Range Vision", title = "Range Vision: a look for each icon",
		text = "Pick one spell icon, a few or all of them, and change their size, border and spacing together. " ..
			"Positions are in pixels now, and icons sit closer together." },
	{ date = "2026-12-29", title = "Small changes to know about",
		text = "Name Style's sizes are real pixels now, so a number may read differently; your names look the same. " ..
			"Saved rules may read longer, like combat or calm, and work as before. " ..
			"If Buff running out is on, WoW Forever battlegrounds now show your weapon enchants too." },
	{ date = "2026-12-29", title = "Undo on every settings page",
		text = "Changed something you didn't mean to? Click the new arrow at the top of the page, or press Ctrl+Z, to take back your last edit." },
	{ date = "2026-12-28", title = "Small changes in this update",
		text = "The Reload button on the screen and Hide combat text out of combat are gone; the Reload key stays, and your windows still reopen. " ..
			"With Follow Turns, a view you drag with the mouse now stays until you turn with a key." },
	{ date = "2026-12-28", page = "Auto Cams", title = "Indoors camera",
		text = "Walk into a building or a cave and the camera zooms in close, " ..
			"then goes back to your own distance as you step out. Off until you turn it on." },
	{ date = "2026-12-28", title = "Small changes to know about",
		text = "Quality of Life is now a row on Cinematic > Settings, and turns on and off with no reload. " ..
			"The Vision Wheel is gone; your Visions and their keys stay. " ..
			"With Blackthornes Farmer's lights on, Quest Vision's glow steps aside: pick yours under Addon Conflicts." },
	{ date = "2026-12-28", page = "Chat Style", title = "Chat Style",
		text = "Give the chat window its own look: shorter channel names, a softer background, plain tabs and your own font." },
	{ date = "2026-12-28", page = "Addon Support", client = "forever", title = "Blackthornes Farmer support",
		text = "If you use Blackthornes Farmer, its windows, goal arrow, loot feed, XP bar and Farm HUD now have their own rows on the Addons page, so they fade and come back with the rest of your HUD." },
	{ date = "2026-12-28", page = "Addon Support", client = "forever", title = "Daylight Polestar",
		text = "Polestar's guide in its box on DaylightUI's tracker now hides and comes back with the Polestar guide row, its flyout tab too." },
	{ date = "2026-12-28", page = "Buffs & Debuffs", title = "Buff running out",
		text = "A long buff shows again on its own when it's about to end, so you remember to recast it. " ..
			"Off until you turn it on." },
	{ date = "2026-12-27", page = "Roll Vision", title = "Roll right on Roll Vision's cards",
		text = "Need, Greed and Pass on the cards, in place of the game's roll window. " ..
			"Off until you turn on Replace the game's roll window." },
	{ date = "2026-12-27", page = "Controls", title = "Mouse Look plays like a gamepad",
		text = "Set Clicks to Gamepad: a right click attacks, talks to or loots what you're looking at, " ..
			"and a left click targets it. You can set the cursor's height and size too." },
	{ date = "2026-12-27", title = "Clearer rule editor and Backups",
		text = "Your rule shows as chips you click to change. Backups has one line per profile, " ..
			"and lowering how many are kept deletes nothing until you close the window." },
	{ date = "2026-12-27", title = "Chat bubbles look like the game's",
		text = "The Chat Bubbles page is gone from Style. If you or a theme had changed how bubbles look, " ..
			"they're back to the game's own look." },
	{ date = "2026-12-26", page = "Standard Frames", title = "Interface: every page is one list",
		text = "Each line says when its frame shows, with a picture on top that shows the result. " ..
			"Click a line to change it. Your settings are kept." },
	{ date = "2026-12-26", title = "Demos and a new page menu",
		text = "Click the eye on a row to see what it does, on the Camera, Interface, Atmosphere and Visions pages. " ..
			"Search, Favorites and Reset are under the three dots at the top right of every page." },
	{ date = "2026-12-26", page = "Why showing", title = "Why Is It Hidden?",
		text = "Type /cine why to see what's showing, what's hidden and the reason for each. " ..
			"Click a line to keep it always showing. The Log says if another addon is changing the same frame." },
	{ date = "2026-12-26", page = "Controls", title = "Small changes to know about",
		text = "The Auto-run and RP Walk cameras now follow your turns through Follow Turns: turn it on under Controls. " ..
			"Enemy nameplates' 30 yards is now exactly 30 for every class. " ..
			"Far names are smaller: set their size under Name Style." },
	{ date = "2026-12-26", page = "Card Vision", title = "Card Vision's new page",
		text = "Every card on one page, with a picture on top that shows each change. Click a card to change its look, " ..
			"or drag its words where you want them. Your cards look as they did." },
	{ date = "2026-12-26", title = "Chat bubbles",
		text = "Chat bubbles follow the game's own options again. " ..
			"Bubbles for speech from behind you are gone." },
	{ date = "2026-12-26", page = "Card Vision", client = "forever", title = "Pet ability card",
		text = "A card when your hunter pet or demon learns a new ability, or when you learn one from a beast you tamed. " ..
			"On to start for new installs; if you had Cinematic before, turn it on on Card Vision." },
	{ date = "2026-12-26", page = "Style General", title = "Style's new page",
		text = "Pick a theme from the strip and see it live on top. Then choose Theme, My own or Off for each part of your " ..
			"interface, and undo a theme in one click. Your settings are kept." },
	{ date = "2026-12-25", page = "Quest Vision", title = "Quest Vision's new page",
		text = "New installs mark quest mobs with a medal that fills as you progress. If you had Cinematic before, " ..
			"your marks are as they were: pick Medal on Quest Vision to try it." },
	{ date = "2026-12-25", page = "Heal Vision", title = "Heal Vision: one page and a critical glow",
		text = "Drag a line on each role's health bar to choose when they show, with a sample raid drawn live on top. " ..
			"New, and off to start: a red glow on anyone in danger, hiding someone once a heal on the way will cover them, " ..
			"and always showing yourself. Your settings are kept." },
	{ date = "2026-12-25", page = "Emote Vision", title = "Emote Vision's new page",
		text = "One page, with your card live on top: click a moment to pick its emotes from every one the game has, " ..
			"drag the card's buttons to reorder them, and choose a look from the card drawn in each. " ..
			"Your cards look and show as before." },
	{ date = "2026-12-25", page = "Range Vision", title = "Range Vision: one page, new looks",
		text = "Everything is on one page with a live picture. Show your spell's icon or the distance to your enemy, " ..
			"set your own range, and try new looks like Cone, Claws and Beam." },
	{ date = "2026-12-25", page = "Death Vision", title = "Death Vision's new page",
		text = "One page for the moment you die: the darkness, the camera and the banner, with a live picture on top. " ..
			"The darkness and the banner now show with the camera off too, and the edges close in over the time you set. " ..
			"Your settings are kept." },
	{ date = "2026-12-25", page = "Damage Vision", title = "Damage Vision's new page and types",
		text = "Pick how your race on the damage meter looks from eight types, " ..
			"five of them new: Duel, Medal, Orb, Podium and Place call. Each is drawn live at the top of the page. Your settings are kept." },
	{ date = "2026-12-25", page = "Cooldown Manager", title = "Cooldown Manager's new page",
		text = "Your bars are drawn at the top: click a bar or a spell to pick when it shows and how it looks. " ..
			"Show, CDM, Settings and Style are now one page. Your settings are kept." },
	{ date = "2026-12-25", page = "Letterbox", title = "Simpler Visuals and Audio pages",
		text = "Letterbox, Weather, Screen Effects, Graphics Boost and Audio are now one page each, with the look and the settings together. " ..
			"On Audio, you can pick which cameras start music. What you see stays as it was." },
	{ date = "2026-12-25", page = "Nameplates", title = "Nameplates by distance",
		text = "Pick how close you need to be before friendly players' and NPCs' nameplates show in CineMode, " ..
			"from melee to 30 yards. You can also set how far away nameplates show at all." },
	{ date = "2026-12-25", page = "Name Style", title = "Name Style's new page",
		text = "Names have a new Style page: click a name to change it, and pick Game or Cinematic. " ..
			"Players' names can show their class and role icons too." },
	{ date = "2026-12-24", page = "Vitals Vision", title = "Vitals Vision's new look and page",
		text = "The low health edges are redrawn, softer and stronger, with a new cat orange theme for Feral. " ..
			"The page is now a live picture with a row each for the theme, health, mana and breath. Settings you changed are kept." },
	{ date = "2026-12-24", page = "Nameplate Style", title = "Nameplate Style's new page",
		text = "Click any part of the nameplate to change it (on WoW Forever, drag it too). Themes, sizes and " ..
			"what changes for your target, focus or aggro are all on one page. Smart's rows are under " ..
			"Your own rules there, and Reset page clears them and your layouts too." },
	{ date = "2026-12-24", page = "Teleport Vision", title = "Teleport Vision's new page",
		text = "One page for the whole moment: the portal, the screen's edges, the camera and what hides while you cast, " ..
			"with a live picture on top. The portal now shows on every Hearthstone and teleport, with the camera off too. " ..
			"The camera is turned on or off here now, not on the Scenes page." },
	{ date = "2026-12-24", page = "Advanced Frames", title = "One Addons page",
		text = "Every addon you have, on one page: what Cinematic fades, conflicts to settle and links. " ..
			"Scan an addon we don't support yet to find its frames and add them." },
	{ date = "2026-12-24", page = "Craft Vision", title = "Craft Vision",
		text = "Each profession gets its own effect while you craft, and a flourish when the item is done. " ..
			"Choose which professions show it and which items to skip." },
	{ date = "2026-12-23", page = "Controls", title = "Follow Turns",
		text = "The view holds while you turn with a key, then glides back behind you, standing, walking or mounted. Turn on the Follow Turns tab on the Controls page. The Auto-run and RP Walk cameras already did this." },
	{ date = "2026-12-23", page = "Addon Support", client = "forever", title = "HealForever support",
		text = "If you use HealForever, its party and raid frames now fade with the Party and Raid rows, and its focus group, buff buttons, loose list and more have rows on the Addons page. Heal Vision can fade them by health." },
	{ date = "2026-12-23", page = "Addon Support", client = "forever", title = "FishFry support",
		text = "If you use FishFry, its fishing bar and loot lines now have their own rows on the Addons page, so they fade and come back with the rest of your HUD." },
	{ date = "2026-12-22", page = "Quick Cams", title = "Screen wheel and Pin key",
		text = "The Quick Cams wheel can sit on your screen (off by default), with its own opacity, size and place. " ..
			"The new Pin frame/group key, on the Keybinds Frames tab, keeps the frame under your mouse and its group up until you press it again." },
	{ date = "2026-12-21", page = "Quick Cams", title = "Quick Cams",
		text = "One-off camera moves on a key each, or all on one wheel or controller macro: Spin, Look back, " ..
			"Zoom out, Turnaround, Hero shot, Reveal, Side view and Portrait. Set them up on the Quick Cams page." },
	{ date = "2026-12-21", page = "Shoulder Cam", title = "Action Zoom",
		text = "A new Wheel Zoom style where each scroll takes the camera to the next set distance, so you can't " ..
			"zoom all the way out by accident." },
	{ date = "2026-12-21", page = "Card Vision", client = "forever", title = "Boat cards",
		text = "Boats and zeppelins get cards: a countdown at the dock, a card when you set off and one when you " ..
			"arrive. On to start for new installs; if you had Cinematic before, turn them on on Card Vision. " ..
			"Share data on General can send when a boat left to your guild and party, and take theirs." },
	{ date = "2026-12-21", page = "Card Vision", title = "Gains card",
		text = "One line at the bottom of the screen sums up what you got once you're done: loot, money, skill, " ..
			"reputation and experience. On to start for new installs, with money, skill gains and reputation ticked; " ..
			"if you had Cinematic before, turn it on on Card Vision." },
	{ date = "2026-12-19", page = "Addon Support", client = "forever", title = "DungeonJournal support",
		text = "DungeonJournal's quest trackers, run tracker and arrow now hide in CineMode, each with its own row on " ..
			"the Addons page." },
	{ date = "2026-12-19", page = "Card General", client = "forever", title = "Leatrix Plus flight times",
		text = "The Flight departure card now shows how long a new route takes, using Leatrix Plus's flight bar. " ..
			"Turn on Show flight times in Leatrix Plus." },
	{ date = "2026-12-19", page = "Quest QoL", title = "Quest tracker search",
		text = "Find a tracked quest from a magnifier on the quest tracker, or from the Quest Log's search box. " ..
			"Both are on the Quest Tracker's QoL tab, off to start with." },
	{ date = "2026-12-18", page = "Addon Support", client = "forever", title = "ProcDoc support",
		text = "ProcDoc's proc alerts get a row on the Addons page, so they fade and come back with your other " ..
			"frames, in a fight too." },
	{ date = "2026-12-17", page = "Mouseover groups", title = "Hidden frames let clicks through",
		text = "In CineMode, a frame that's hidden or still fading in no longer takes clicks: they go through to the " ..
			"world, even for a Mouseover group turned Off. Once a frame is fully up it works as usual." },
	{ date = "2026-12-17", page = "Profiler", title = "Performance mode",
		text = "A new Performance mode tab on the Profiler page: three switches that make Cinematic's costliest loops " ..
			"run half as often (plate names, the Shoulder Cam standing still, cooldown icons). All off to start with; " ..
			"the Profiler's By feature tab shows what each one costs." },
	{ date = "2026-12-17", page = "Shoulder Cam", title = "Wheel Zoom",
		text = "A new Wheel Zoom tab on the Shoulder Cam page: a smooth mouse wheel zoom. Choose how far each notch goes " ..
			"and how long it glides, and it goes further when you scroll fast." },
	{ date = "2026-12-17", page = "Name Style", client = "forever", title = "Flat pixels names",
		text = "Name Style > Size by has a third choice, Flat pixels: every name is the same number of pixels high " ..
			"at any zoom, UI scale or distance. Set it with Letter height." },
	{ date = "2026-12-17", page = "Addon Support", client = "forever", title = "Heal Vision on HealKit",
		text = "Heal Vision now fades HealKit's party and raid frames by each member's health. It's the default (Both) " ..
			"in Addon Conflicts; pick Theirs to leave HealKit's frames alone." },
	{ date = "2026-12-17", page = "Mouseover groups", title = "Hover Groups: Off and Show in",
		text = "A Hover Group turned Off now stops the mouse bringing its frames up. Each group also has a Show in row, " ..
			"with the fights and places it works in, in place of the old When button." },
	{ date = "2026-12-16", page = "Addon Support", title = "Offhand support",
		text = "With Offhand spanning your window across two monitors, the letterbox bars, tint and screen effects now stay " ..
			"on the screen the game is on, not the second one." },
	{ date = "2026-12-16", page = "Nameplates", title = "Respect Blizzard setting",
		text = "Nameplates and names now follow your game's own options. If CineMode no longer shows a plate you used to see, " ..
			"its game option is off: tick it in the Respect Blizzard setting box on the Nameplates or Names tab, " ..
			"or untick the box to go by the rows alone." },
	{ date = "2026-12-16", page = "Shoulder Cam", title = "Mouse Look",
		text = "A key on the Shoulder Cam's Mouse Look tab hides the cursor and turns the camera with the mouse, " ..
			"no button held. Press it again for the cursor back." },
	{ date = "2026-12-16", page = "Addon Support", client = "forever", title = "EnhanceQoL chat window",
		text = "Its chat window, tabs and detached tab windows now fade with the Chat window row " ..
			"and come up for new messages and typing." },
	{ date = "2026-12-16", title = "Who changes it",
		text = "Click a frame in /cine why and a log opens beside it: which addon, the game or Cinematic is fading, " ..
			"moving or showing it, and when another addon is fighting Cinematic over it." },
	{ date = "2026-12-12", page = "Range Vision", title = "Range Vision",
		text = "See when your target is too far for your attack: chevrons under your character that go away as you walk into range, " ..
			"or a look you pick. It's off to start with: turn it on under Visions." },
	{ date = "2026-12-12", page = "Mouseover groups", title = "A stay time for each Hover Group",
		text = "Each Hover Group can now stay up its own time after your mouse leaves, " ..
			"so your quest tracker can stay longer while the rest goes quickly." },
	{ date = "2026-12-12", page = "Addon Support", title = "Whisper Messenger support",
		text = "Whisper Messenger's icon can now fade with the rest of your UI. " ..
			"It comes up when you hover chat, and stays up while you have an unread whisper." },
	{ date = "2026-12-12", page = "Addon Support", client = "forever", title = "HealKit support",
		text = "HealKit's party and raid frames, pets too, now fade with the rest of your UI. Its target, focus and tank frames, " ..
			"Quick Buff button and cooldown icons each get a row on the Addons page." },
	{ date = "2026-12-12", page = "Addon Support", title = "ActionBar Auras support",
		text = "The squares ActionBar Auras draws on your action buttons, timers and stacks included, " ..
			"now fade out and come back with the bar they're on." },
	-- (Retail's own: Forever had it 2026-12-11, below. The same words.)
	{ date = "2026-12-12", page = "Shoulder Cam", client = "retail", title = "Head Sway",
		text = "The camera follows your character's head, so the view bobs and sways as you move. " ..
			"Turn it on in the Shoulder Cam's Head Sway tab, then reload." },
	{ date = "2026-12-11", page = "Error Messages", title = "Pick which error messages show",
		text = "Choose errors that never show, like 'Out of range', with their sound and voice gone too. " ..
			"The red error text also has its own Show in row under Menus & Info." },
	{ date = "2026-12-11", page = "Addon Support", title = "Chattynator support",
		text = "Chattynator's chat windows fade with the Chat window row and come up when the Chat page lets a message through, " ..
			"while you scroll up and while you type. Its own chat log and copy box take over from Keep chat history and the Copy chat button (Addon Conflicts page)." },
	{ date = "2026-12-11", page = "Vitals Vision", title = "Live Vision previews",
		text = "The Vitals, Roll, Quest, Emote, Damage and Duel Vision pages open on a live preview of what each does with your settings. " ..
			"Point at a setting under it and the part it changes lights up." },
	{ date = "2026-12-11", page = "Shoulder Cam", client = "forever", title = "Head Sway",
		text = "The camera follows your character's head, so the view bobs and sways as you move. " ..
			"Turn it on in the Shoulder Cam's Head Sway tab, then reload." },
	{ date = "2026-12-11", page = "Style General", title = "Styles on their own pages",
		text = "Each feature's look is now a Style tab on its own settings page, next to its other settings. " ..
			"Style > General > Pages shows every look on one page." },
	{ date = "2026-12-11", page = "Vitals Vision", title = "Breath under water",
		text = "Vitals Vision gets a Breath tab: under water, dark water edges close in as your breath runs out, " ..
			"and the game's breath bar steps aside. On to start for new installs; if you had Cinematic before, right-click the Breath tab to turn it on." },
	{ date = "2026-12-11", page = "Addon Support", client = "forever", title = "Controller Forever support",
		text = "CineMode fades Controller Forever's gamepad bar and its stand-ins (cast bar, crosshair, meters...) " ..
			"with the rest of your UI, with no flicker, and the Addons page gets a row for each of its parts." },
	{ date = "2026-12-11", page = "Nameplate Style", title = "The game's nameplate settings",
		text = "Nameplate Style's tabs now hold the game's own nameplate settings too, from plate size to which plates " ..
			"show auras, with a new Auras tab. Yours are left alone until you pick one, and come back when you turn it off." },
	{ date = "2026-12-10", page = "Addon Conflicts", title = "Addon clash finder",
		text = "When another addon keeps fading a frame Cinematic fades too, and it flashes, Cinematic spots it, " ..
			"names the addon in chat and lets that addon have the frame. You can change that on Addons > Conflicts." },
	{ date = "2026-12-10", page = "Addon Support", title = "Total RP 3 support",
		text = "Total RP 3's toolbar and target bar can fade with the rest of your UI (Addon Support page), and a TRP3 " ..
			"players row in the Names grid shows names only on roleplayers in CineMode." },
	{ date = "2026-12-10", page = "Shoulder Cam", title = "Your own size per form",
		text = "The Shoulder Cam's Calibrate tab now lists Your forms, the one you're in first. Give a form or mount " ..
			"its own Horizontal and Vertical offsets, or type its size, over the page's sliders." },
	{ date = "2026-12-10", page = "Gamepad", client = "forever", title = "Shoulder Cam with the gamepad UI",
		text = "The Shoulder Cam now works with WoW Forever's gamepad UI on, and the gamepad UI gets its own Edit Mode " ..
			"layout (pick it on Gamepad Frames > Settings) and its own portrait and resource display settings." },
	{ date = "2026-12-10", page = "Quality Settings", title = "Keep your chat tab",
		text = "Tick Keep the chat tab picked on the Quality of life page and the chat tab you had picked, like a tab " ..
			"of your own for trade or channels, is picked again after a reload or login." },
	{ date = "2026-12-10", page = "Addon Conflicts", client = "forever", title = "Forever Immersion support",
		text = "Cinematic and Forever Immersion no longer fight over your UI, which made it flicker. A new UI fading " ..
			"row on Addon Conflicts picks which one fades your HUD." },
	{ date = "2026-12-10", page = "Tint Style", title = "Holiday moods",
		text = "During a holiday such as the Feast of Winter Veil, capital cities' tint leans to fit it, and the time " ..
			"of day shown as you enter the world names the holiday. Turn it on in Tint's Zones tab." },
	{ date = "2026-12-09", page = "Player Cast Style", title = "Spell name in your cast bar",
		text = "Your Cast Bar has Quick settings: put your spell's name inside the bar (or above it, or hide it), " ..
			"line it up at the middle or the left, and show the seconds left at its end. Its themes, Cinematic " ..
			"and The game's, set them all at once." },
	{ date = "2026-12-07", page = "Card Vision", title = "Error message card",
		text = "The game's red error lines, like \"Ability is not ready yet.\", show in the letterbox's top bar " ..
			"in place of the red text, only the newest one. Turn it on in Card Vision > Events > Combat." },
	{ date = "2026-12-07", page = "Advanced Frames", client = "forever", title = "OneMoreQuest support",
		text = "OneMoreQuest's quest tracker and quest item buttons fade with the Quest tracker row, and Show just " ..
			"that quest works on its tracker. An Addon Conflicts row picks its quest marks on nameplates, Quest " ..
			"Vision's, or both." },
	{ date = "2026-12-06", page = "Info bars", title = "XP and reputation bars apart",
		text = "The XP and reputation bars now hide and show on rows of their own, and can pop up for a few " ..
			"seconds each time they fill another few percent (you pick the step)." },
	{ date = "2026-12-03", page = "Druid", title = "Cat Form and Prowl on one key",
		text = "Druids: one key shifts you into Cat Form as you press it and casts Prowl as you let go. " ..
			"Turn it on in Quality of life > Druid." },
	{ date = "2026-12-03", page = "Cooldown Manager", client = "forever", title = "Tick pips for DoTs and HoTs",
		text = "Your damage and heal over time spells on the Cooldown Manager can show a pip for each tick left " ..
			"and the seconds to the next tick. Turn on Ticks in the Look view of the spell's row." },
	{ date = "2026-12-03", page = "Name Style", client = "forever", title = "Recent allies in light blue",
		text = "In CineMode, players on your Recent Allies list keep the game's light blue names over their heads, " ..
			"and their names stay up. Change it on Name Style's Recent allies row." },
	-- (forever: most of its switches move plate parts, which Nameplate Layout does on WoW Forever only.)
	{ date = "2026-12-01", page = "Nameplate Style", client = "forever", title = "Quick nameplate settings",
		text = "Nameplate Style has a new Quick tab: one switch each for common looks, like the name inside the " ..
			"bar, the spell name inside the cast bar, no cast bar or crowd control on top." },
	{ date = "2026-12-01", page = "Card Vision", title = "Quest progress card",
		text = "As a quest's objective counts up, \"Handful of Oats 5/8\" shows small in the top left of the " ..
			"letterbox, in place of the game's yellow line. Turn it on in Card Vision > Events > Your story." },
	{ date = "2026-11-30", page = "Advanced Frames", client = "forever", title = "SpellActivationOverlay support",
		text = "Its proc alerts get a row on the Addons page, and slide over with you with Shoulder Cam's Frames " ..
			"follow you." },
	{ date = "2026-11-30", page = "Minimap", client = "forever", title = "Named minimap dots",
		text = "Nearby Dots can now tell which ore or herb a dot is and show its name beside the minimap. The Dot " ..
			"names tab lets you pick which names bring the minimap up, and add your own." },
	{ date = "2026-11-29", page = "Emote Vision", title = "Emote Vision card stays put",
		text = "A card you drag now stays where you put it, even with its Look tab off. Its X, Y, Move and Reset are " ..
			"on the Works Everywhere tab, and Style Studio's Emote editor now sets only its size." },
	{ date = "2026-11-26", page = "Advanced Frames", client = "forever", title = "Gamepad XIV support",
		text = "Gamepad XIV's cross hotbars fade with the Gamepad action bars row, its chat box fades with your " ..
			"chat, and its interact prompt gets a row of its own." },
	{ date = "2026-11-25", page = "Combat Text Style", title = "Combat text by spell",
		text = "A new Spells tab on Combat Text Style gives any of your spells its own color, size and look, its " ..
			"crits and DoT ticks too." },
	{ date = "2026-11-25", page = "Advanced Frames", client = "forever", title = "Guidelime support",
		text = "Guidelime's guide window, its ongoing steps and its waypoint arrow get a row each, so you can hide " ..
			"the guide and keep the arrow pointing the way." },
	{ date = "2026-11-25", title = "A new rule editor",
		text = "The rule editor is rebuilt: words in categories you can search, suggestions as you type, and a " ..
			"line that shows which parts of your rule are true where you stand." },
	{ date = "2026-11-25", page = "Nameplate Style", client = "forever", title = "Nameplate layout",
		text = "A new Layout tab on Nameplate Style moves, sizes and re-hangs every part of the nameplates (name, " ..
			"level box, marker, auras, cast bar...), and can keep the plate balanced on its unit as parts come and go." },
	{ date = "2026-11-24", title = "Search Cinematic",
		text = "Type /cine find and a few words, or search in the settings, to get a list of every matching option; " ..
			"click one to go straight to it." },
	{ date = "2026-11-23", page = "Weather", title = "Weather on the screen",
		text = "Frost creeps in on the screen's edges in snow, rain runs down the lens, and lightning flashes with " ..
			"thunder in storms. Off to start with: turn each up on the Weather page." },
	{ date = "2026-11-23", page = "Cooldown Manager Style", client = "forever", title = "Shield drain ring",
		text = "Tracked buffs that absorb damage, like Power Word: Shield, can show a ring that drains as the shield " ..
			"takes hits, with the amount left in the middle. Turn it on per buff in the Cooldown Manager's Look, and " ..
			"pick its style and color on the new Cooldown Manager page in Style." },
	{ date = "2026-11-23", page = "Vitals Vision", title = "Low mana in Vitals Vision",
		text = "As your mana runs dry, the screen drains to a cold blue-gray and dark edges close in. " ..
			"Right-click the new Mana tab on Vitals Vision to turn it on." },
	{ date = "2026-11-23", page = "Quality Settings", client = "forever", title = "Dressing room at the Auction House",
		text = "Ctrl+Click an auction to see it on your character in a small dressing room beside the Auction House, " ..
		"which now stays open. Turn it on in Quality of Life." },
	{ date = "2026-11-23", page = "Weather", title = "Weather page",
		text = "Rain, snow and sandstorms have their own page in Atmosphere. Preview each one, and pick its color " ..
		"and how fast it comes in on the Style tab." },
	{ date = "2026-11-23", page = "Minimap Style", client = "forever", title = "Minimap Style",
		text = "A Minimap page in the Style hub: make the minimap square with a border in your theme's color, " ..
		"change its size, and hide its zoom buttons, zone bar or day and night dial." },
	{ date = "2026-11-22", page = "Cooldown Manager", title = "Cooldown Manager grid",
		text = "Make scenes, like dungeons in combat, and pick what each spell shows in each one, side by side " ..
		"in one grid. Tick several spells to set them at once, or copy one spell's row onto others." },
	{ date = "2026-11-21", page = "Self Text Style", client = "forever", title = "Text on You",
		text = "The game's floating combat text about you (hits, heals, misses, power, auras, Low Health) now has " ..
		"a page of its own on Style: a look for each kind, beside your character, and it can follow the Shoulder Cam." },
	{ date = "2026-11-21", title = "Favorites",
		text = "Click the star beside any settings page's search box to save that page, open at the tab you're " ..
		"on. Your favorites get their own line at the top of Cinematic's list." },
	{ date = "2026-11-20", title = "Try every feature",
		text = "The welcome window's Feature List now previews almost any feature in a few seconds. Open it with " ..
		"/cine welcome, then See all." },
	{ date = "2026-11-19", page = "Death Vision", title = "Death Vision",
		text = "The dim, cold screen and dark edges while you're dead now have a page of their own, with their " ..
		"strength, how far the edges reach in and a Test button." },
	{ date = "2026-11-18", page = "Card Vision", title = "Rest timers", client = "forever",
		text = "Lying in a sleeping bag shows your Well-Rested stacks in the top bar, with a bar filling up to 3/3. " ..
		"Resting by a Welcoming Campfire shows a bar filling up until Camp Benefits arrives." },
	{ date = "2026-11-18", page = "Why showing", title = "Why is it doing that?",
		text = "/cine why now covers everything Cinematic does, not just frames: the camera playing and which " ..
		"trigger won, each card and why it did or didn't show, your Visions, other addons, and a Recent list of " ..
		"what just came and went." },
	{ date = "2026-11-18", page = "Style Themes", title = "Make your own themes",
		text = "Turn any style theme into one of your own on Style > Themes: give it your colors, save your " ..
		"changes into it, and share it with friends." },
	{ date = "2026-11-18", page = "Style Themes", title = "Neon Coast theme",
		text = "A new style theme: a beach city at dusk, with sunset health bars, clean modern lettering, and names " ..
		"and damage numbers in sunset colors." },
	{ date = "2026-11-18", page = "Card Vision", title = "New zone card",
		text = "The first time you enter a zone like Westfall or Duskwood, its name slams onto the screen in huge " ..
		"white capitals. Comes with the new Headline style." },
	{ date = "2026-11-16", page = "Standard Frames", title = "A new Interface hub",
		text = "Every kind of frame has one icon, with when it shows, what brings it back and how it looks as its " ..
		"tabs, grouped into Combat, Nameplates and Info." },
	{ date = "2026-11-15", page = "Shoulder Cam", title = "Shoulder Cam",
		text = "An over-the-shoulder camera: you sit to one side of the screen and stay there as you zoom. Swap " ..
		"shoulders with a key, turn toward the NPCs you talk to and the enemies you target, and let your cast bar " ..
		"and resources slide along with you." },
	{ date = "2026-11-14", page = "Name Style", title = "Plate and name themes",
		text = "Nameplate Style and Name Style each have a strip of themes: one made from each main theme, plus " ..
		"Clean, Minimal, Bold, Subtle, Storybook, Subtitle and Lantern. Pick one there and it stays when you change " ..
		"the main theme." },
	{ date = "2026-11-14", page = "Name Style", title = "Names by kind",
		text = "Name Style has a row for each kind of name (your target, group members, players, service NPCs...). " ..
		"Give each its own font, colors, outline color, a glow or a band behind it, and the look of the line under it." },
	{ date = "2026-11-14", page = "Keybinds", title = "Key groups",
		text = "Keys for groups of frames on the Keybinds page's Frames tab: press one to hide its frames (the minimap, " ..
		"your action bars...), press again to bring them back, in CineMode or out. They start as your Hover Groups; " ..
		"change their frames or make your own." },
	{ date = "2026-11-14", page = "Advanced Frames", title = "Frames Forever and ShamanPower support", client = "forever",
		text = "Frames Forever's unit frames follow the Game Frames rows of the frames they replace. ShamanPower's " ..
		"totem bar fades with the Totem bar row, and its cooldown bar gets a row of its own." },
	{ date = "2026-11-14", page = "Nameplates", title = "Nameplates hub",
		text = "Nameplates have a hub of their own: which show, the new Icons page for class and role icons, and " ..
		"their looks. Each kind of plate can have its own parts, and each Nameplate Style row its own bar, border, " ..
		"name font and level box." },
	{ date = "2026-11-13", page = "Advanced Frames", title = "Lore Forever support", client = "forever",
		text = "Lore Forever's subtitles, floating player, new page note and pin card get rows of their own and fade " ..
		"with Cinematic. With Custom dialogue frames on, a Play button on the box with the NPC's words plays the " ..
		"quest's narration or stops it." },
	{ date = "2026-11-13", page = "Advanced Frames", title = "Spoken support", client = "forever",
		text = "Spoken's narrator windows and subtitles get rows of their own and fade with Cinematic. With Custom " ..
		"dialogue frames on, Spoken's Play button sits on the box with the NPC's words, to read the quest aloud or stop it." },
	{ date = "2026-11-13", page = "Cooldown Manager", title = "Cooldown situations",
		text = "The Cooldown Manager page can use different spell icon settings in different places, like " ..
		"dungeons out of combat. Add a row, pick where and when it's used, and change just what you need." },
	{ date = "2026-11-13", page = "Game settings", title = "Game Settings page",
		text = "Community > Game Settings lists the game's own settings Cinematic changes for a while, with ours, " ..
		"yours and the value now. Keep yours on any of them, or let Cinematic use ours again." },
	{ date = "2026-11-13", page = "Advanced Frames", title = "Support for 7 more addons",
		text = "BigWigs, TomTom, HealBot Continued and Titan Panel get rows of their own and fade with Cinematic. " ..
		"Platynator and Threat Plates nameplates fade in CineMode, and Prat 3.0's chat follows the Chat page." },
	{ date = "2026-11-13", page = "Advanced Frames", title = "Leatrix Plus support",
		text = "Leatrix Plus's square minimap header and its minimap button bag now fade with the Minimap rows, " ..
		"its flight bar gets a row of its own, and its faction-tinted tooltips are an Addon Conflicts choice." },
	{ date = "2026-11-12", page = "Addon Conflicts", title = "Addon Conflicts",
		text = "Where another addon has its own version of a Cinematic feature (DaylightUI, ElvUI, Naowh Forever, " ..
		"RareScanner), pick whose plays: theirs, ours or both. It's on the new Addons hub, which also holds your " ..
		"addon settings and addon frames." },
	{ date = "2026-11-12", page = "Advanced Frames", title = "ClassicUI Forever support", client = "forever",
		text = "ClassicUI Forever's action bars, bar art and quest watch now fade with Cinematic, and come back " ..
		"when you hover them." },
	{ date = "2026-11-12", page = "Card Vision", title = "Achievement progress cards",
		text = "Three new cards in the top bar: how much of a zone you've explored, an achievement with one step " ..
		"left, and an achievement's step done. Each shows at most once every 10 minutes; on in the Cinema profile." },
	{ date = "2026-11-12", page = "Advanced Frames", title = "MinimapButtonButton support",
		text = "MinimapButtonButton's button and the bar of addon buttons it gathers now fade with the minimap's " ..
		"Addon buttons row, and come back when you hover the minimap." },
	{ date = "2026-11-07", page = "Keyboard Map", title = "Keyboard Map",
		text = "See your keyboard on screen with what every key does: its spell's icon, cooldown and count, or the " ..
		"command's name. Hold its key to peek, tap it to keep it up, or type /cine keys. Hold Shift, Ctrl or Alt to " ..
		"see those keys." },
	{ date = "2026-11-06", page = "Quality Settings", title = "Chat history",
		text = "Tick Keep chat history on the Quality of life page and your chat windows bring back their last 200 lines " ..
		"after a reload or login, for up to a day, with the time each was said if you like." },
	{ date = "2026-11-06", page = "Style Overrides", title = "Style overrides",
		text = "Hide or show parts of the unit frames and nameplates from one tab, whatever their Interface rows say. Themes can use it too, and an overridden row says so." },
	{ date = "2026-11-05", page = "Style Themes", title = "Style themes",
		text = "A whole new look in one click: Silver Screen, Gilded Codex, Emberforge, Moonlit Glade and Frostbound " ..
		"each change your frames, fonts, panels and menus. Pick one on the Style hub's General page." },
	{ date = "2026-11-05", page = "Skyriding Cam", title = "Skyriding Cam", client = "retail",
		text = "Skyriding gets a camera of its own: it pulls back as you take off, tilts as you climb and dive, " ..
		"follows your turns, and answers Surge Forward, Skyward Ascent, Whirling Surge and Aerial Halt. Set each " ..
		"moment on its page." },
	{ date = "2026-11-05", page = "Triggers", title = "Triggers page",
		text = "Every trigger in one place, in the Camera hub: make your own and set what starts it, what ends it, " ..
		"an Only if rule, its timing and its priority, then use it in any scene. Ours take an Only if, timing and " ..
		"a priority of their own too." },
	{ date = "2026-11-05", page = "Nameplates", title = "Service NPCs",
		text = "In CineMode, vendors, trainers, flight masters, innkeepers and other NPCs with a title keep their " ..
		"names on their nameplates while guards and townsfolk stay hidden. Pick which kinds count, or show just " ..
		"their titles (<Repair Vendor>) in place of their names." },
	{ date = "2026-11-04", page = "Cursor Hide", title = "Cursor Hide (experimental)",
		text = "In CineMode, your cursor gets out of the way: it shrinks to a tiny corner, vanishes once the mouse " ..
		"has been still a while, or both. Moving the mouse brings it back. It's experimental: turn it on on its " ..
		"page, and /cine reset cursor puts your cursor back if it ever gets stuck. The " ..
		"Cinema profile uses it during flights, at vistas and while you're AFK." },
	{ date = "2026-11-04", page = "Vitals Style", title = "Game effect themes", client = "retail",
		text = "Six new Vitals Vision themes are built from the game's own full-screen effects, moving and closing " ..
		"in as your health drops: Cosmic void, Hellfire, Radiance, Frostbite, Fel flames and Spellfire. Find them " ..
		"under More themes." },
	{ date = "2026-11-03", page = "Emote Vision", title = "Emote Vision",
		text = "When someone buffs you, raises you, emotes at you, summons you or trades with you, or your group " ..
		"kills a boss or levels up, a small card shows who it was, with emotes to answer in one click. Pick each " ..
		"moment's emotes (voice ones too) and one of six card styles." },
	{ date = "2026-11-02", page = "Teleport Vision", title = "Tele Vision",
		text = "As you cast your Hearthstone, Astral Recall or a teleport, a portal opens around you in your class " ..
		"and spec's color, closing in as the cast fills, then the screen goes black as you're whisked away. It " ..
		"plays alongside the tele camera." },
	{ date = "2026-11-02", page = "Card Vision", title = "Story cards",
		text = "The Cards page has 13 new moments: level up, places discovered, flight arrivals, inns, " ..
		"achievements, reputation, new mounts and pets, profession ranks, story quests, dungeons cleared, rares, " ..
		"battlegrounds and kill streaks. Every card now belongs to one of four looks, so they match out of the box." },
	{ date = "2026-11-02", page = "Vitals Style", title = "Vitals swirls",
		text = "Vitals Vision's themes now have spiral arms turning over the screen as your health drops, " ..
		"quicker the weaker you are. Set them on the Style page's new Swirl tab, or try the swirl themes under " ..
		"More themes: Vortex, Abyss and Dungeon portal." },
	{ date = "2026-11-02", page = "Damage Vision", title = "Damage Vision",
		text = "Instead of damage meter numbers, see your race with #1 (or your lead over #2) as a bar, a race " ..
		"track or a ladder, plus a recap of how you did after each boss and dungeon." },
	{ date = "2026-11-01", page = "Advanced Frames", title = "Smart Find",
		text = "The Addon Frames page's Find frames tab can look for other addons' frames that nothing " ..
		"fades, say which addon made each and guess which row it should follow. Add them with a click." },
	{ date = "2026-11-01", page = "Why showing", title = "Why is it showing?",
		text = "Type /cine why, or pick it from the minimap button's menu, then click any frame to see why it's " ..
		"showing or hidden right now and which settings say so. It works on other addons' frames, Cinematic's " ..
		"own (like quest talk), and the last tooltip too. The Why Is It Showing? page in Community lists every " ..
		"row of frames at once." },
	{ date = "2026-10-31", page = "Cameras", title = "Every camera at a glance",
		text = "The Camera hub's General page now shows every camera, built in and yours, as an icon. Click one " ..
		"to open a tab with its script and the scenes that play it, and jump straight to either." },
	{ date = "2026-10-31", page = "Camera Scripts", title = "Camera scripts",
		text = "Every camera is now a script of steps (turn, zoom, sway, wait, follow...) on the new Scripts " ..
		"page in the Camera hub. Pick one to see how it moves, change its steps and settings there, or copy it " ..
		"to make a camera of your own." },
	{ date = "2026-10-31", page = "Story Vision", title = "Story Vision",
		text = "A new Vision for the words that fade in on your screen between fights: what you did last time " ..
		"as you log in (\"Last time: Darkshore · 3 quests done · reached level 24\"), the time of day, a place " ..
		"under attack, and the death banner, each with its own tick and a Test button. Combat Vision is now " ..
		"called Battle Vision." },
	{ date = "2026-10-31", page = "Scenes", title = "Scenes and shots of your own",
		text = "Make your own camera scenes on the Scenes page: an emote, a spell, a buff, a place, a moment or " ..
		"a key can start one, and a scene can have several triggers. The built-in ones are grouped by camera and " ..
		"take triggers of yours too. On My Shots, set how a camera sways and zooms, and share either with a " ..
		"friend." },
	{ date = "2026-10-30", page = "Help", title = "Help page",
		text = "Links to the guidebook, troubleshooting and the bug report form, how to send your log with " ..
		"/cine log, and the Profiler for a slow game, together in Community." },
	{ date = "2026-10-30", page = "Profiler", title = "Profiler",
		text = "See how much of your computer's time Cinematic takes, as a graph of the last five minutes, and " ..
		"record a while of play to see which parts cost the most. If Cinematic feels slow, Copy report and " ..
		"send it to us." },
	{ date = "2026-10-30", page = "Vitals Style", title = "Your own Vitals themes",
		text = "Change any Vitals Vision theme's art, colors, sparks and heartbeat, or make themes of your own " ..
		"from one, and rename or delete them. Reset theme puts one of ours back as it comes." },
	{ date = "2026-10-30", page = "Advanced Frames", title = "Find frames to fade",
		text = "Type part of a frame's name, or of the addon that made it, to find frames to fade. Hover a " ..
		"match to see it marked on screen, then click it to fade it." },
	{ date = "2026-10-30", page = "Profiles", title = "Profile backups",
		text = "Your own profiles are backed up once a day when they change and just before Delete or Reset, " ..
		"and deleted ones are kept for 30 days. Bring one back with Backups on the Profiles page." },
	{ date = "2026-10-30", page = "Combat Vision", title = "Boss cards",
		text = "A boss's name as a title card, as its fight starts or as you first target it or come near: on " ..
		"the screen, in a letterbox bar or low on the left like a film, with its dungeon and which boss it is. " ..
		"Its look has its own tab on Battle Vision's Style page." },
	{ date = "2026-10-29", page = "Cameras", title = "Chat Cam",
		text = "As NPCs talk, the camera zooms in and turns to whoever's speaking, then turns back and zooms " ..
		"out once they're done. On in the Cinema profile; turn it on for NPCs you talk to or those chatting " ..
		"nearby on the Cameras page." },
	{ date = "2026-10-29", page = "Personal Resources", title = "Mana cost",
		text = "While you cast, your mana bar's numbers can show what you'll have left after the spell." },
	{ date = "2026-10-29", page = "Quality Settings", title = "Reload key",
		text = "A key to reload the UI in one go, and after any reload the " ..
		"windows you had open (these settings at your page, bags, map, the game's windows) open again." },
	{ date = "2026-10-29", page = "Style General", title = "Style hub",
		text = "A page for the look of each part of your UI: unit, raid and arena frames, the bars under your " ..
		"character, cast bars, tooltips, chat bubbles, quest talk, the loot roll window, the quest item button " ..
		"and the letterbox, each with presets and a preview. A General page sets one bar texture, font and " ..
		"border they all follow." },
	{ date = "2026-10-29", page = "Combat Vision", title = "Battle Vision",
		text = "A cue as you go into a fight and come out of it: a word on the screen or in a letterbox bar, a " ..
		"pulse around the edges, an icon, and sounds you pick for each kind of fight, like horns for a raid boss. " ..
		"Its look has a page in the Style hub, with presets and a preview." },
	{ date = "2026-10-28", page = "Scenes", title = "Cameras page",
		text = "Camera Modes and Camera Triggers are now one Cameras page: a row for each trigger (an emote, " ..
		"a campfire, going AFK, a flight...) with the camera it starts, its music and CineMode, and where it " ..
		"can start. Copy a row to give a trigger a different camera in other places." },
	{ date = "2026-10-28", page = "Socials", title = "Socials",
		text = "A new page in the Community hub with links to the Discord, YouTube, CurseForge and GitHub, " ..
		"ready to copy." },
	{ date = "2026-10-27", page = "Nameplate Style", title = "Nameplate marks",
		text = "Marks and colors for your focus, the unit under the mouse and a target that's attacking you, " ..
		"not just your target, each with its own look, when it shows, and rows for just enemies or friends. " ..
		"Set them on the Style hub's Nameplates page." },
	{ date = "2026-10-27", page = "Name Style", title = "Name styles",
		text = "The names Cinematic draws on faded nameplates in CineMode have a page of their own: their " ..
		"colors, outline, opacity, size and height, with presets and a preview." },
	{ date = "2026-10-27", page = "Profiles", title = "A new welcome window",
		text = "Pick how much Cinematic does, Subtle, Balanced or Cinema, then Customize changes one part " ..
		"at a time: your layout, camera, look, Visions, chat and sound." },
	{ date = "2026-10-26", page = "Personal Resources", title = "Resource Display page",
		text = "Your player frame, pet frame and resource display have a page of their own: kept up while you " ..
		"recover or run low on mana, and held back at the start of a fight until your power changes." },
	{ date = "2026-10-26", page = "Nameplate Style", title = "Target Arrow",
		text = "A mark on your target's nameplate for when no target frame shows who you've got: an arrow, " ..
		"chevron, glow or brackets, colored by how they see you." },
	{ date = "2026-10-26", page = "Quest Vision", title = "Quest talk",
		text = "Talking to an NPC, their words show in a speech bubble over their head and your replies in a " ..
		"list below, instead of the game's gossip and quest windows. Pick a reply with 1-9, and Space to read on." },
	{ date = "2026-10-26", page = "Standard Frames", title = "New settings grids",
		text = "Every grid now has the same row: Always, then Combat, Target and Location dropdowns, Roles and " ..
		"Edit. Edit turns a row into a rule, for AND, NOT, Cities and more, with a dot showing whether it's on " ..
		"right now. Chat bubbles, tooltips, effects, music and the cameras now say where they show instead of " ..
		"where they hide." },
	{ date = "2026-10-26", title = "Menu look",
		text = "Pick HD or SD for Cinematic's settings and windows on the main page: flat and dark, or the " ..
		"game's own look. Auto follows your client, and your Character Models setting on WoW Forever." },
	{ date = "2026-10-26", page = "Your wheels", title = "Share wheels",
		text = "Share a wheel of yours as a line of text and import one from a friend, reading every command " ..
		"first. Icons now come from every icon the game has, like the macro window's, and you can add icons " ..
		"of your own to the marker and vision wheels." },
	{ date = "2026-10-26", page = "Master wheel", title = "Wheels page",
		text = "A new Wheels page shows every wheel and its icons, with its keybind right there, and lets you " ..
		"pick which wheels sit on the master wheel and in what order." },
	{ date = "2026-10-24", page = "Vitals Vision", title = "Vitals Vision",
		text = "As your health drops, dark edges creep in around the screen with art themed to your class " ..
		"and talents (blood, frost, fire...), a heartbeat that quickens and a flash on big hits, so you can " ..
		"tell how you're doing at a glance." },
	{ date = "2026-10-23", page = "Quality Settings", title = "Copy chat",
		text = "Tick Copy chat button on the Quality of life page and a small icon in a chat window's corner " ..
		"opens its lines, ready to select and copy with Ctrl+C." },
	{ date = "2026-10-23", page = "Advanced Frames", client = "forever", title = "Naowh Forever support",
		text = "Naowh Forever's top bar now fades in CineMode (a row on the Addon Frames page), and its " ..
		"RestedXP guide window fades with the Quest tracker row." },
	{ date = "2026-10-23", page = "Heal Vision", title = "Vision Helper",
		text = "The minimap button glows while a vision is doing something, and its menu lists the visions in " ..
		"use with a link to each one's page." },
	{ date = "2026-10-23", page = "Advanced Frames", title = "ElvUI, DBM and RestedXP support",
		text = "ElvUI's frames, Deadly Boss Mods' timer bars and RestedXP's guide window now fade in CineMode: " ..
		"ElvUI's following the Game Frames rows of the frames they replace, RestedXP's with the Quest " ..
		"tracker row." },
	{ date = "2026-10-23", page = "Nameplates", title = "Names on faded nameplates",
		text = "Names kept up over faded nameplates in CineMode now look like the game's own names over " ..
		"heads: colored by who they are, and smaller further off." },
	{ date = "2026-10-23", page = "Keybinds", title = "Vision wheel",
		text = "Hold a key to bring up a wheel of the visions and turn Heal, Quest, Duel or Roll Vision on or " ..
		"off, even in a fight. It's on the master wheel too, and each vision has a toggle key of its own on " ..
		"the Keybinds page." },
	{ date = "2026-10-22", page = "Roll Vision", title = "Roll Vision",
		text = "In a group, a window shows each item being rolled on, with everyone's pick and roll and the " ..
		"winner on top, so you needn't read the rolls in chat. Turn it off in the Visions page." },
	{ date = "2026-10-21", page = "Quest Vision", title = "Quest Vision",
		text = "Mobs and NPCs you still need for a quest keep their nameplates up, with a golden ! on their " ..
		"plate and your target frame. Optionally, the quest object in front of you glows so it's easy to spot." },
	{ date = "2026-10-21", page = "Keybinds", title = "Marker wheels",
		text = "Hold a key to bring up a wheel of raid markers and put one on your target, or drop a ground " ..
		"marker where you let go. A master wheel opens any of the wheels from one key. Set the keys on the " ..
		"Keybinds page." },
	{ date = "2026-10-21", page = "Profiles", client = "forever", title = "Retail profile",
		text = "A new Retail profile gives WoW Forever retail's look: Cinematic's own Edit Mode layout, with " ..
		"action bars 1 to 3, the micro menu and bags, and the XP bar each coming up on its own. Switch back " ..
		"to Default and your own layout returns." },
	{ date = "2026-10-20", page = "Quality Settings", client = "forever", title = "Talent calculator",
		text = "A calculator button on your talents window opens a talent planner that looks just like it, " ..
		"starting from your talents. Plan a build, see the level it needs, then copy it over to your talents " ..
		"window to apply." },
	{ date = "2026-10-20", page = "Heal Vision", title = "Heal Vision",
		text = "The party and raid frames show only who needs healing. Pick where it works on the Heal Vision page." },
	{ date = "2026-10-19", page = "Advanced Frames", title = "Custom Visibility Rules",
		text = "Give any frame, nameplate row or unit frame part a rule of its own instead of its ticks, like " ..
		"\"In combat AND (Open World OR BGs & Arenas)\". Click Edit on its row to build it with buttons." },
	{ date = "2026-10-19", page = "Advanced Frames", title = "FlareUI support",
		text = "FlareUI's unit frames, resource bars, buffs, quest tracker, party and raid frames fade in " ..
		"CineMode, following the Game Frames rows of the frames they replace." },
	{ date = "2026-10-19", page = "Minimap", title = "Minimap Reveal",
		text = "The faded minimap comes up when ore, herbs or treasure show on it, a quest of yours is " ..
		"done, or another icon appears, with a ping on the node if you like." },
	{ date = "2026-10-17", page = "Advanced Frames", title = "WeakAuras support",
		text = "WeakAuras' auras fade in CineMode; auras anchored to another frame fade with that frame." },
	{ date = "2026-10-17", page = "Advanced Frames", title = "Questie support",
		text = "Questie's quest tracker and its quest item buttons fade with the Quest tracker row." },
	{ date = "2026-10-17", page = "Standard Frames", title = "Unit frame parts",
		text = "Pick which parts of your frame and the target and focus frames show (portrait, name, " ..
		"level, frame art) for you and each kind of unit, to keep just the bars." },
	{ date = "2026-10-17", page = "Chat", title = "Update notices",
		text = "After an update with new features, a line in chat at login says so, with a link to " ..
		"What's new. Turn it off on the Chat page." },
	{ date = "2026-10-17", page = "Advanced Frames", title = "Horizon Suite support",
		text = "Horizon Suite's quest tracker fades with the Quest tracker row, without flickering on zone changes." },
	{ date = "2026-10-17", page = "New features", title = "What's new",
		text = "The last settings page lists new features, newest first, and every change made to Cinematic." },
	{ date = "2026-10-17", page = "UI Manager", title = "Settings in hubs",
		text = "Interface, Camera and Quality of life hold their pages behind a row of icons, " ..
		"with one search box for all of them." },
	{ date = "2026-10-16", page = "Graphics+", title = "Graphics+",
		text = "The game's own graphics settings one by one, past what its Graphics menu allows: " ..
		"ground clutter, view distance and more." },
	{ date = "2026-10-16", page = "Nameplates", title = "Duel Vision",
		text = "In CineMode the two players in a duel near you get their nameplates, each duel with its " ..
		"own color border and class icons." },
	{ date = "2026-10-16", page = "Chat", title = "Attacks on the screen",
		text = "\"Dun Algaz is under attack!\" shows in red where the zone name appears, with your " ..
		"faction's city bell." },
	{ date = "2026-10-16", page = "Quality Settings", title = "Windows you can move",
		text = "The game's windows open in the middle of the screen, can be dragged by their title bar " ..
		"and open where you last dropped them. The backpack too." },
	{ date = "2026-10-16", page = "Nameplates", title = "Plate Parts",
		text = "A grid that shows or hides each part of the nameplates in CineMode: health bar, name, " ..
		"cast bar, buffs, level and more." },
	{ date = "2026-10-16", title = "Reset addon",
		text = "A button on the main page puts Cinematic back to a fresh install." },
	{ date = "2026-10-15", page = "Keybinds", title = "Menu wheel",
		text = "Hold a key for a ring of the game's menus: character, spellbook, bags and the rest." },
	{ date = "2026-10-15", page = "Quality Settings", title = "Drag to equip",
		text = "Picking up a piece of gear opens the character window, ready to drop it on." },
	{ date = "2026-10-15", page = "Hunter", client = "forever", title = "Hunter helpers",
		text = "Smallest ammo stack first after Clean Up Bags, and a Fill quiver button at vendors." },
	{ date = "2026-10-15", page = "Keybinds", title = "Camera wheel",
		text = "Hold a key to pick a camera from a ring of icons." },
	{ date = "2026-10-14", page = "General", title = "Campfire Sit button",
		text = "By a campfire a button lets you sit, kneel or lie down, with a cozy camera of its own." },
	{ date = "2026-10-14", page = "Profiles", title = "Share profiles",
		text = "Export a profile as a line of text for a friend to import." },
	{ date = "2026-10-14", title = "Ten languages",
		text = "Spanish, German, French, Russian, Portuguese, Italian, Korean and Chinese, with a " ..
		"Language choice on the main page." },
	{ date = "2026-10-14", page = "Swing timer", client = "forever", title = "Swing timer",
		text = "The game's swing timer fades between fights, with a ranged bar on top." },
	{ date = "2026-10-13", page = "Tooltips", title = "Tooltips page",
		text = "Hide tooltips in combat or in CineMode, with a key to hold that shows them anyway." },
	{ date = "2026-10-12", page = "Advanced Frames", title = "Plater support",
		text = "Plater's nameplates fade in CineMode like the game's own." },
	{ date = "2026-10-12", page = "Advanced Frames", title = "Add mode and Bartender4",
		text = "Add any addon's frame by clicking it, and Bartender4's bars fade too." },
	{ date = "2026-10-12", page = "Cooldown Manager", title = "Cooldown Manager page",
		text = "The game's Cooldown Manager fades in CineMode, with an Immersive (CDM) profile." },
	{ date = "2026-10-12", page = "Profiles", title = "Profiles",
		text = "Built-in profiles to start from, picked in a welcome window, and as many of your own as you like." },
	{ date = "2026-10-12", page = "Camera Triggers", title = "Stand still camera",
		text = "Standing still for a while can start a camera, like a screensaver." },
	{ date = "2026-10-12", page = "Mouseover groups", title = "Mouseover groups",
		text = "Frames that come up together when you mouse over any of them." },
	{ date = "2026-10-11", page = "Fishing", title = "Fishing",
		text = "A fishing camera and settings of its own." },
	{ date = "2026-10-11", page = "Gamepad", client = "forever", title = "Gamepad mode",
		text = "WoW Forever's gamepad mode fades with the rest, with a page of its own." },
	{ date = "2026-10-10", page = "Advanced Frames", title = "EllesmereUI support",
		text = "EllesmereUI's frames fade in CineMode." },
	{ date = "2026-10-10", page = "Quest tracker", title = "Quest tracker page",
		text = "The quest tracker and quest timer fade, and come up when you accept a quest." },
	{ date = "2026-10-09", page = "Advanced Frames", title = "Details! and Cooldown Manager Centered",
		text = "Both fade with the rest of the UI in CineMode." },
	{ date = "2026-10-08", page = "Camera Modes", title = "Tele Cam",
		text = "Hearthstones and teleports get a camera move of their own." },
	{ date = "2026-10-08", page = "Camera Modes", title = "Flight camera",
		text = "Flights get a cinematic camera, with a fly-by and an arrival shot." },
	{ date = "2026-10-08", title = "Retail too",
		text = "One Cinematic for WoW Forever and retail." },
	{ date = "2026-10-08", page = "Camera Modes", title = "Quest cam",
		text = "Talking to a quest giver brings the camera in close, drifting gently once settled." },
	{ date = "2026-10-06", page = "CineMode", title = "Cinematic",
		text = "The UI fades and letterbox bars come in between fights. Combat, casting and opening " ..
		"windows bring it back." },
}

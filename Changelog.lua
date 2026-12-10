-- Seeker LFG's changelog, newest first. The release workflow turns the entry for the TOC's
-- version into the GitHub release notes (.github/scripts/release-notes.lua).
-- Each release: { version, date, sections = { { heading, { { lead, text }, ... } }, ... } }.
-- Add a new entry at the top for every release, with the same version as the TOC.

local _, ns = ...

ns.CHANGELOG = {
	{
		version = "1.4.0",
		date = "10 December 2026",
		sections = {
			{ "New", {
				{ "Post in LFG chat.", "While you're listed, Post in LFG chat on the List yourself page (or /seeker post) posts your listing in the LookingForGroup channel: \"LF3M Hyjal Summit, need 1 tank, 2 heal\" for a group, \"LFG Hyjal Summit: 60 Priest, heal\" on your own. Once a minute at most, and five minutes on you're asked if you'd like to post again." },
				{ "Your raid by class.", "In a raid, the List yourself page shows how many of each class you have, and pointing at it names them." },
				{ "Hide raids you're saved to.", "A new option (cog menu and Options) hides groups listed only for raids or dungeons you're saved to, instead of greying them out." },
				{ "Lockouts on the category buttons.", "The List yourself page's category buttons say how many of their raids or dungeons you're saved to this week." },
			} },
			{ "Easier", {
				{ "A tighter List yourself page.", "Playstyle and voice chat sit side by side, and New player friendly beside the description, which leaves room for What you've picked: for each activity you tick, how far its entrance is from you, what it gives you in XP, and anything in the way (a lockout, a missing key). Click a line to find it in the list, its x to untick it, or Clear and Untick the ones to check at the top. The line at the bottom now only says what's stopping you listing." },
				{ "The form remembers you.", "Not listed, the List yourself page starts with your last listing's playstyle and voice chat, so you rarely need to pick them again." },
				{ "List again only when you can go.", "List again leaves out raids and dungeons above your level, and is greyed out (saying why) when Onyxia's Lair is all it would list and you haven't got the Drakefire Amulet." },
			} },
			{ "Fixed", {
				{ "Raids at every level.", "The game offers raids at any level, so the List yourself page's Raids button said \"3 at your level\" below 60. Category buttons now count only what's at your level, as the activity list does, and say \"3 above your level\" when that's all there is." },
				{ "The status line keeps time.", "\"Searched 3m ago\" and listings' ages update every 15 seconds while the window's open, as they were meant to; they only changed when something else redrew it." },
				{ "Other languages start on Dungeons.", "A new character opens on the Dungeons category in every language, not only English." },
				{ "Lighter in raids.", "Raid roster updates come by the dozen; Seeker now handles each burst once, and does nothing for them while its window is closed." },
				{ "Raid-sized posts in chat.", "\"LF15M Hyjal\" is read as a group needing 15; counts over nine were missed." },
				{ "Forever's raids by their map.", "Hyjal Summit and The Barrow Deeps are known by their map IDs, so their distances and lockouts work in every language." },
			} },
		},
	},
	{
		version = "1.3.1",
		date = "9 December 2026",
		sections = {
			{ "Fixed", {
				{ "Error from hidden chat.", "The game sometimes hides chat messages from addons, and Seeker gave an error when it tried to read one. It now skips them, so an invite's answer, a whisper or a chat post that's hidden won't show in Seeker." },
			} },
		},
	},
	{
		version = "1.3.0",
		date = "3 December 2026",
		sections = {
			{ "New", {
				{ "Ready for raids.", "Barrow Deeps, Hyjal Summit and Onyxia's Lair open on 9 December. Seeker knows where they are, so players' distance from the entrance counts for them too, and picks them up from chat (\"LF3M Barrow need heal\")." },
				{ "When raids open.", "Until the game offers you raids, the List yourself page shows their button greyed out, with when they open." },
				{ "Fill a raid.", "Fill my group, Invite to fill and role alerts now go by the size of the raid you're listed for (10, 20 or 40), with more tanks and healers the bigger it is. Invite to fill asks up to five players at a time." },
				{ "Drakefire Amulet.", "Onyxia's Lair only lets you in with one in your bags. You're told when you haven't got it, before you list and on groups' tooltips." },
			} },
			{ "Tidier", {
				{ "No XP talk for raids.", "Raids have their own heading in the activity lists, and their tooltips leave out XP." },
			} },
			{ "Fixed", {
				{ "Ahn'Qiraj in chat.", "\"aq20\" and \"aq40\" find their raids." },
			} },
		},
	},
	{
		version = "1.2.1",
		date = "3 December 2026",
		sections = {
			{ "New", {
				{ "Search your activities.", "The List yourself page has a search box above its activities, and Browse's activity menu has one while it's open. Both know the usual short names (\"brd\", \"mara\"), and so does the results search in the filter panel." },
				{ "Search your whispers.", "The People tab's search box now covers Whispers too, by name or message." },
			} },
			{ "Fixed", {
				{ "How others will see you.", "Listed for the place you're in, the preview says \"inside\", as Browse does, instead of naming the zone twice." },
			} },
		},
	},
	{
		version = "1.2.0",
		date = "29 November 2026",
		sections = {
			{ "New", {
				{ "List again.", "Seeker remembers your last listing on each character (made here or in the game's own window): what it was for, its playstyle, voice chat and new player friendly. List again beside Create Listing on Browse, the List yourself page's List again button, /seeker relist, or a key (Keybindings > Seeker LFG) lists you the same way in one click. Dungeons you've outlevelled are left out." },
				{ "Which filters are on, at a glance.", "With the filter panel folded away, a line under the top bar names the filters that are on (\"Full XP · Healer · Hide full\"). Click it to open the panel, or Clear to turn them off." },
				{ "Clear filters.", "A list your filters have emptied says how many listings they hide, with a Clear filters button. Players and words you've hidden stay hidden." },
				{ "Players already inside.", "Cards for players (and groups) already inside their dungeon have a green edge, so they're easy to spot." },
				{ "Party ready.", "/seeker ready opens a small window showing where everyone in your party is and how many zones from the entrance, with a whisper button for each and Tell the party where to meet (\"Meet at the Maraudon entrance in Desolace\"). It closes once you're inside. To have it open by itself when your party fills for a dungeon, switch on Show who's where when my party fills in Options > AddOns > Seeker LFG." },
				{ "Invite to fill.", "With Fill my group's players showing (or any time you lead a party, or are listed alone), Invite N to fill on the Players list invites the players at the top who'd fill your open seats: scarce roles first, full XP, not already asked. It lists them and asks before inviting." },
				{ "Runs.", "The People tab's new Runs list keeps every dungeon or raid your group goes into: how long it took (a corpse run outside doesn't end it), who was in it, and who left early. Players who left a run early say so in their \"grouped with\" line." },
				{ "Quick replies.", "Whispers on the People tab have a Reply button: one click whispers one of four short answers (\"Sorry, we're full now. Good luck!\", \"Invite coming!\"). Change them in Messages." },
				{ "Listings per dungeon.", "The activity menu shows how many groups and players were listed for each dungeon at your last search (\"Maraudon 3/7\")." },
				{ "XP check before you invite.", "The Invite button's tooltip warns when a player would cost your party XP in your dungeon (\"Bob (47) would mean no kill XP in Deadmines for your party\")." },
				{ "Level-up news.", "On levelling up, you're told which dungeons now give you full XP (marked new in the activity menu) and which no longer do. It can be switched off in Options > AddOns > Seeker LFG." },
				{ "Old listings.", "Listings up for 20 minutes or more say so on their card (\"45m old\"), as their players have often moved on; Hide old listings in the filters hides them." },
				{ "How your listing is doing.", "While you're listed, the List yourself page and the minimap button's tooltip show how long you've been up and how many whispers it's brought (\"12m · 4 whispers (2 new)\"). The minimap tooltip also says what your last search found." },
			} },
			{ "Tidier", {
				{ "A roomier top bar.", "The results search box moved into the filter panel, so the category and activity menus are wider again and long dungeon names fit. The cog sits in the window's top-right corner on every tab." },
				{ "Less repetition on cards.", "Players in the dungeon's own zone show the zone in green without \"(same zone)\" on every card; a group's corner shows only how long ago it was listed when its seats already show its size; and \"+3\" after a dungeon now reads \"+3 more\" (the tooltip lists them)." },
				{ "Your old listing.", "After you delist on your own, your old listing no longer lingers greyed out in Players (List again repeats it)." },
				{ "A shorter bottom line.", "The group and player counts are in each list's heading, so the bottom line leaves them out and has room for what the dungeon means for your XP." },
				{ "List again moved.", "On the List yourself page it sits beside \"Not listed\", clear of the cog." },
			} },
		},
	},
	{
		version = "1.1.0",
		date = "27 November 2026",
		sections = {
			{ "New", {
				{ "Whispers while you're listed.", "Forever's group finder has no applications: players who want in whisper you. While you're listed, those whispers now gather on a new People tab, newest first, each with the player's class, level, roles and where they are (when Seeker knows; the map button finds out), their messages, and Invite, Whisper and Dismiss buttons. The tab counts the ones you haven't seen, and the List yourself page says how many there are. Someone who joins your group comes off the list. Cog > Collect whispers while I'm listed switches it off." },
				{ "Players you've grouped with.", "Anyone you're in a group with for a few minutes is remembered, with what you ran (the dungeon you went into, or what the group was listed for), when, and how many times. The People tab lists them with a search box, and their cards and tooltips say \"Grouped with you: Dire Maul, 2 days ago\", so good players are easy to find again. Add a note from the list, or forget someone." },
				{ "Lockouts on group cards.", "Groups for a raid or dungeon you're saved to show the game's lockout icon, and their tooltip says how many bosses you've killed. Groups listed only for ones you're saved to are greyed out at the bottom (Cog > Sort > Grey out groups for raids I'm saved to)." },
				{ "The seat you'd fill.", "On a group's card, the first open seat shows one of your roles they still need, lit green, and the tooltip says \"Room for you as Healer\". Your roles are the ones on the List yourself page. Cog > Light up the seat I'd fill switches it off." },
				{ "/seeker whispers and /seeker grouped.", "Open the People tab on either list." },
			} },
			{ "Alerts for the roles you need", {
				{ "Fewer, more useful alerts.", "Alerts no longer list everything new. In a party, you're told when a player lists who can play a role it still needs (\"Healer listed: Bob, level 50 (Maraudon, 2 zones away)\"). On your own, you're told when a group lists with room for one of your roles. Click a name to whisper them. Cog > Alerts > Anything new that passes my filters brings back the old alerts." },
			} },
			{ "Fixed", {
				{ "Alerts announced the same listings again.", "Every search could report most of what was already listed as new (\"32 new: ...\"). Listings are now recognised by their leader and activity, and one whose leader's name hasn't arrived yet isn't announced as \"?\"." },
			} },
			{ "Clearer tooltips and cards", {
				{ "How many zones away.", "Where a player or group leader is now says how many zones they are from their dungeon's entrance, coloured from green (in its zone) through yellow to orange (four or more), as do the group tooltip's members: \"Tanaris (2 zones away)\". Forever's own dungeons count too. Sort > Closest to the dungeon first puts the nearest at the top. Cog > Show how many zones away switches it off." },
				{ "A clearer dungeon icon.", "Players inside a dungeon show the game's round dungeon badge, larger, instead of the small map pin." },
				{ "Compact cards.", "Cog > Compact cards puts Browse's cards on two lines instead of three (the playstyle and description join the second line), so more fit." },
				{ "Drag the window's bottom edge to make it taller.", "The whole edge works now, not just the small grip in the corner, and lights up while you point at it." },
				{ "A List yourself button on Browse.", "While you're not listed, it sits beside the search button (where Delist is while you're listed), so you don't need to find the eye tab on the right. It starts with what you're browsing: browse Maraudon, click it, and Maraudon is already ticked." },
				{ "A listing's description stands out.", "It's now under a Description heading, in white, near the top of the tooltip, rather than a grey quote further down. Cards show the start of it at the end of their third line." },
				{ "Tidier tooltips.", "Each part has its own heading (Looking for, Where, Roles, Group), values sit right after their labels, roles are named beside their icons, and the tooltip's background is solid, so nothing behind it shows through its text." },
			} },
		},
	},
	{
		version = "1.0.0",
		date = "24 November 2026",
		sections = {
			{ "New", {
				{ "Groups and players from chat.", "Groups (LFM) and players (LFG) posting in chat channels for a dungeon now appear beside the group finder's listings, marked chat, with the same filters: \"LF2M SM Arm need heal\" shows as a group for the Scarlet Armory needing a healer. Their level and zone are found with the map button on their card. Cog > Chat posts switches it off, keeps it to the LookingForGroup channel, or announces new ones. English messages only." },
				{ "See whom you've asked.", "Cards now say when you've asked a group to join or invited a player (\"Requested 2m ago\"), and what came of it: replied, declined, already in a group, or joined." },
				{ "Fill my group.", "For leaders: one click (cog menu, your party card, or /seeker fill) shows the players who play the roles your group is missing, with full XP for it." },
				{ "Keep results fresh.", "Once results are 30 seconds old, your next click or key press with the window open searches again, so the lists stay current while you play. Cog > Keep results fresh switches it off." },
				{ "Notes on players.", "Right-click a card > Add a note (\"great tank\"): it shows on their cards and tooltips, wherever they turn up. /seeker note works too." },
				{ "Filter setups.", "Save your filters as a setup (\"Tanking on my warrior\") and switch back to it in one click: cog menu > Filter setups, or /seeker setup." },
				{ "Each character its own.", "What you browse (category and activities) and the level and role filters are now kept per character, so an alt doesn't open on your main's dungeons." },
				{ "Hide players.", "Right-click a listing > Hide to stop seeing that player's listings. Cog > Hidden lists everyone you've hidden; click a name to show them again. Players on your ignore list are hidden too (switch it off in Cog > Hidden)." },
				{ "Hide by word.", "Hide listings whose title or note mentions words you pick, such as \"wts, boost\": Options > AddOns > Seeker LFG, or /seeker hidewords." },
				{ "Sort Who by any column.", "Click a column heading on the Who page to sort by it, and again to reverse. The Who page's filters and sort are now kept between sessions, and Filter > Clear all filters resets them." },
				{ "Minimap button collectors and broker bars.", "Seeker's minimap button is now a standard one (LibDBIcon), so addons that gather minimap buttons into one bar pick it up, and Seeker shows in broker bars such as Titan Panel, ChocolateBar and Bazooka (click to open, right-click for options, and it says when you're listed). It's still the game's LFG eye, and keeps its place on the minimap." },
				{ "/seeker help.", "Lists every command. A command Seeker doesn't know now says so instead of opening the window." },
				{ "Ready for translations.", "All of Seeker's own text can now be translated (Locale.lua). It uses the game's wording wherever the game has it." },
			} },
			{ "The window", {
				{ "Taller window, more cards.", "The corner grip now makes the window taller, so both lists show more cards; Ctrl + mouse wheel still scales everything. /seeker reset puts it back." },
				{ "No more cut-off bottom line.", "When it doesn't fit, the bottom line drops its least important parts first (your keybind, then your party) instead of cutting off the end, and hovering it shows all of it." },
				{ "More room on cards.", "A card's buttons are shorter and sit beside its third line, so the dungeon and where the leader is stay readable while you point at it, and long names no longer run into a raid's role counts." },
				{ "One empty list, one wide list.", "When there are no groups (or no players), the other list takes the room." },
				{ "Easier to read.", "Greyed-out cards are greyed text and icons rather than faded, so they're still readable, and an option shows XP as a tick, question mark or cross beside the colour (Cog menu or Options), for when green and red are hard to tell apart." },
				{ "Smaller fixes.", "The side tabs never go off the screen's edge, a long warning on the List yourself page stays on one line (hover it for the rest), card tooltips say what right-click does, and the Who page's sorted column shows the game's own sort arrow." },
			} },
			{ "Like the game's own window", {
				{ "Each activity's own display.", "Rows show a listing's party the way the game shows that activity: its note (for activities listed by description), a player count, class icons, role counts or role seats, or nothing." },
				{ "The game's order.", "A new sort, Best fit for my roles: groups with a seat for a role you play first, then bigger groups, then ones needing a tank or healer; and players who fill a role your party lacks. Best XP first now uses it to break ties." },
				{ "The game's activity groups.", "Cog > Group activities by: the game's own groups (with one box to tick a whole group) or, as before, what they'd give you in XP. It applies to the Browse activity menu and the List yourself page." },
				{ "Delisted listings.", "A listing taken down since your search stays in the list, greyed out at the bottom and marked Delisted, instead of vanishing. Cog > Sort > Grey out listings outside the picked activities keeps those too, as the game does." },
				{ "Your listing's activities.", "Listings that share activities with yours name only those, in blue, and tooltips group activities as the game does with yours in blue. The minimap tooltip groups them too and shows your description." },
				{ "When you can't use the group finder.", "When the game doesn't let you use the group finder yet (your level, for example), Seeker says why instead of opening, as the game's window does. The Who tab still opens." },
				{ "Who list details.", "Hover a Who row whose name, zone or guild is cut off to see it in full." },
			} },
			{ "Fixed", {
				{ "Member locations, when you ask.", "Where a group's members are is now looked up only for the groups you ask about: point at a card and click its map button. It checks the group's zone first (one /who that usually finds everyone gathered there), then each member by their first name (the name /who knows them by), trying again when the game drops a lookup; the rest run as you click or press keys with Seeker open. Searching no longer looks up every member of every group. Tooltips say whether a member is being looked up, queued, or wasn't found (offline, or hidden from /who)." },
				{ "Alerts after changing category.", "Switching category (or loosening a filter) announced every listing as new. Each search now has its own memory, so only listings that turn up later are announced." },
				{ "Who results replaced.", "Coming back to the Who tab could show a single player from a background member lookup instead of your search. The page now keeps your results." },
				{ "No more opening the game's window first.", "The description box, Open the game's Looking for Group window, and searching your new listing all needed the game's window opened once. Seeker now loads it itself." },
				{ "Placeholders from the buttons.", "Clicking a placeholder in Messages put it in the box but didn't save it unless you typed something too." },
				{ "Playstyle while listed.", "The game doesn't change a listing's playstyle, so the dropdown is now greyed out while you're listed instead of seeming to work." },
				{ "Your party's level everywhere.", "The activity menu, the status line and the List yourself warnings now judge XP by your party's highest level, as the lists already did." },
				{ "Unsaved listing changes.", "Switching tabs while listed no longer throws away changes you haven't posted." },
				{ "Your own /who.", "A /who you type while Seeker is looking someone up now answers in chat as usual." },
				{ "Invite.", "Invite is greyed out, saying why, when you can't invite (not the leader or an assistant) or your raid is full. Inviting a sixth player offers to turn your party into a raid, as the game does. The Who page invites the way the game's Who list does." },
				{ "Smaller fixes.", "[name] in messages is your full name; long messages are never cut mid-character; expired lockouts no longer count as saved; the Search again key picks Dungeons first, as the window does; the cog's tooltip lists what's in it." },
			} },
		},
	},
	{
		version = "0.9.6",
		date = "24 November 2026",
		sections = {
			{ "Changed", {
				{ "Colour-coded locations.", "Every member's zone in a tooltip is now coloured for the group's dungeon: green with the dungeon's icon when they're inside it, white on the same continent, red on another continent." },
				{ "Your party's zones.", "Your party card reads each member's zone from the game's group roster, so it's known even when they're far away or in a dungeon." },
				{ "Lookups in progress.", "Members whose zone is being looked up say looking up... instead of ?, and the tooltip explains that lookups run as you click or scroll." },
			} },
			{ "Fixed", {
				{ "Blocked searches.", "Picking a category could fail with an action blocked error: the game can block a search an addon makes from inside a menu. Picking now lights up Search Again, and your next click in the window searches. Member lookups also leave the search menus, Search Again and the List yourself page alone." },
				{ "Full names for your party.", "Your party card and the listing preview showed only first names (\"Platinum\" instead of \"Platinum Andy\"). They now use the game's own name formatting, with surnames, as its party frames do." },
			} },
		},
	},
	{
		version = "0.9.5",
		date = "20 November 2026",
		sections = {
			{ "Changed", {
				{ "Search Again.", "The Search button is now the game's own Search Again button: the square button with the blue refresh arrow, as in its Looking for Group window." },
				{ "Your party, always shown.", "When you're in a party (or listed), a card at the top shows your party: everyone's level, role and zone, and whether you're listed and for what, even when your search doesn't cover your listing. The leader can List group or Edit listing from it." },
				{ "XP counts your party.", "With Count my level on, the XP colours now use your party's highest level, not just yours, since that's what a new member would group with." },
				{ "Party on the bottom line.", "The status line says when you're in a party or raid, how big it is, and whether you lead it." },
			} },
		},
	},
	{
		version = "0.9.4",
		date = "20 November 2026",
		sections = {
			{ "Fixed", {
				{ "Cards past the window's edge.", "Opening the filters could leave the lists drawing cards below the bottom of the window. They now recount what fits every time they redraw, and never draw outside the window." },
				{ "Picking one dungeon.", "The bottom line no longer raises an error when a single dungeon is picked in the activity menu." },
			} },
		},
	},
	{
		version = "0.9.3",
		date = "20 November 2026",
		sections = {
			{ "New", {
				{ "Friends and guildmates.", "Listings with your friends or guildmates in them show a badge, sort near the top, and say who in the tooltip." },
				{ "Alerts.", "When a search turns up new groups or players that pass your filters, they're listed in chat with a sound, and the game's icon flashes if it's in the background. Bind Search again (Keybindings > Seeker LFG) to search with the window closed. Change it in Cog > Alerts." },
				{ "Sort.", "Cog > Sort: best XP, newest, oldest, level either way, or biggest groups first." },
				{ "A clearer activity list.", "The activity menu is now sorted into Full XP for you, Above your level, Some XP and No XP for you, lowest level first, with level ranges in their own column. One click picks every dungeon with full XP for you." },
				{ "Warnings when listing.", "Dungeons you'd get no XP from are marked, and before you post you're told about those and any instance you're saved to." },
				{ "A fuller List yourself page.", "The category buttons fill the column and say how many activities are at your level (and how many give you full XP), and a preview shows how your listing will look to other players as you fill it in." },
				{ "Where every member is.", "The game only shares where a group's lister is, so Seeker finds the rest by itself: members of the groups in your results are looked up quietly as you use the window (the game allows one /who every few seconds, from a click or key press), groups you hover first. Zones are also remembered from listings, your friends list, your guild roster and any /who, and tooltips show each member's zone with how old it is." },
				{ "A calmer Browse page.", "Shorter cards fit more on screen, Players gets a bit more of the width than Groups, each card's corner shows the group's size and how long ago it was listed, a card's buttons show when you point at it, the level's colour is the one XP signal (the stripe is gone), hovering a filter no longer looks like switching it on, the class filter is a compact dropdown, Filters is a toggle that shows how many are on, and the bottom line says when you last searched, what's shown and your Search again key." },
				{ "The game's minimap eye.", "The minimap button is now the game's own LFG eye: still, then watching while you're listed. Its tooltip says what you're listed for, and right-click offers Edit listing and Delist." },
				{ "Options page.", "Every setting is also in the game's Options > AddOns > Seeker LFG." },
				{ "Self-test.", "/seeker selftest checks everything Seeker relies on in the game, for bug reports." },
			} },
			{ "Fixed", {
				{ "Any language.", "Far-away players are now spotted on every client language: a dungeon's continent comes from the game's map data, not its English name." },
			} },
		},
	},
	{
		version = "0.9.2",
		date = "20 November 2026",
		sections = {
			{ "Your own messages", {
				{ "Request to join, your way.", "Write your own Request to join message in the cog menu > Messages (or /seeker messages). It still opens ready to send in a whisper, so you press Enter." },
				{ "A message with your invites.", "Set an invite message and it's whispered to players when you click Invite. Leave it empty for a plain invite." },
				{ "Placeholders.", "[level], [class], [roles], [dungeon], [name] (you), [target] (them) and [zone] are filled in for each listing. Click one in the Messages window to add it, and a preview shows exactly what will be sent." },
			} },
		},
	},
	{
		version = "0.9.1",
		date = "20 November 2026",
		sections = {
			{ "Better tooltips", {
				{ "Everyone in the group.", "A group's tooltip now lists every member (leader first, with the crown), each with their level, role and where they are, read fresh from the game as its own tooltip does." },
				{ "The group's note.", "The listing's note now shows in the tooltip. It was missing before." },
				{ "Where each player is.", "Every player's zone and continent are on their tooltip line, red when they're on the wrong continent for their dungeon and green when they're already there." },
				{ "Sturdier.", "If one part of a tooltip can't be read, the rest still shows." },
			} },
			{ "Big groups", {
				{ "Condensed by role.", "Groups of more than five now show a count per role in the list instead of five seats, and groups of more than ten list their members under Tanks, Healers and DPS in the tooltip." },
			} },
		},
	},
	{
		version = "0.9.0",
		date = "20 November 2026",
		sections = {
			{ "First release", {
				{ "Groups and players side by side.", "Seeker LFG replaces WoW Forever's Looking for Group window, at the game's own size, with groups on the left and solo players on the right." },
				{ "Keep your XP.", "Kill XP is lost when the highest-level party member is more than 12 levels above the mob. Every listing is coloured by what it means for you (full XP, partial XP, no XP), and the Full XP / Any XP filter hides the rest." },
				{ "See where players are.", "Each player's zone shows under their name, in red when they're on another continent from the dungeon they listed for, and Hide far away drops them from the list." },
				{ "Everything the game's window does.", "List yourself or your group (playstyle, voice chat, description, roles, new player friendly), browse with the game's own search rules, invite, report, and a Who tab, all in one window." },
				{ "Filters.", "Level range, group needs a tank / healer / DPS, player can tank / heal / DPS, player class, hide full groups." },
				{ "Request to join.", "Forever has no applications, so this opens a whisper to the leader with your level, class, roles and the dungeon ready to send." },
				{ "Whisper Messenger.", "When it's installed, whispers open there instead (switch it off in the options)." },
				{ "Replace the game's window.", "An option opens Seeker wherever the game would open its own Looking for Group window. Hold Shift for the game's." },
			} },
		},
	},
}

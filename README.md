# Seeker LFG

**Looking for Group for WoW Forever, with groups and players side by side and filters that keep your dungeon runs earning XP.**

Seeker LFG replaces Forever's Looking for Group window with one that looks and feels like the game's own, but shows far more. It also does everything the game's window does, so you never need to open that window again.

![Groups and players side by side, with the filters open](https://raw.githubusercontent.com/rynmon/SeekerLFG/main/assets/screenshots/browse.png)

*Browsing for your own listing's dungeon: your party at the top, groups already inside the dungeon marked, levels coloured by the XP you'd get.*

## Why Seeker

- **Keep your XP.** Kill XP is lost when the highest-level party member is more than 12 levels above the mob. Every group and player is checked against that rule, and the level is coloured: green for full XP, yellow for partial XP, red for none. One click hides everything that would cost you XP.
- **See where people are.** Every player's zone is shown with how many zones they are from their dungeon's entrance ("Tanaris (2 zones away)"), coloured from green to orange, in red when they're on the wrong continent (someone in Kalimdor queued for the Deadmines), and with the dungeon's icon when they're already inside. Group tooltips show where every member is, too.
- **Groups and players side by side,** in the game's own style, with each party's roles at a glance.
- **Everything the game's window does:** list yourself or your group, browse, invite, report, and search /who.

## Browse

- **Groups on the left, players on the right.** Each card shows the name and level, the dungeon and zone, the playstyle, the party's roles (or the player's) and how long ago it was listed. Cards for players already inside their dungeon have a green edge.
- **Filters:** XP (full only, any, or all), level range, groups that need a tank / healer / DPS, players who can tank / heal / DPS, player class, hide full groups, hide far-away players, and a search box for names, classes, zones and dungeons. With the panel folded away, a line under the top bar says which filters are on, with **Clear**. A list your filters have emptied says how many they hide, with a **Clear filters** button.
- **Activities by XP:** the activity menu sorts dungeons into Full XP for you, Above your level, Some XP and No XP for you. One click picks every dungeon with full XP for you.
- **Friends and guildmates:** listings with them in get a badge and sort near the top.
- **Sort:** best XP, newest, oldest, level either way, biggest groups first, closest to the dungeon first, or the game's own order (groups with a seat for your roles first).
- **Zones away:** where someone is says how many zones they are from their dungeon's entrance ("Tanaris (2 zones away)"), the zone in green when they're in the dungeon's own zone, then yellow and orange further off. Forever's own dungeons (Alcaz Prison, Blackmaw Hold, the Drowned City and the rest) count too.
- **Compact cards:** Cog > Compact cards puts each card on two lines, so more fit.
- **Shown like the game shows them:** each activity's own display (the listing's note, a player count, class icons, role counts or seats), listings taken down since your search greyed out rather than gone, and activities grouped either by XP or by the game's own groups.
- **Tooltips:** every member with level, role and location, the group's note, playstyle, voice chat and bosses already killed.
- **Groups from chat:** groups and players looking for a dungeon in chat channels ("LF2M SM Arm need heal") appear beside the group finder's listings, marked chat, with the same filters.
- **Whom you've asked:** cards show when you've asked a group to join or invited a player, and whether they replied, declined or joined.
- **The seat you'd fill:** a group's first open seat shows one of your roles they still need, lit green.
- **Lockouts:** groups for a raid or dungeon you're saved to show the game's lockout icon, and ones listed only for those are greyed out at the bottom (or hidden, with **Hide groups for raids I'm saved to** in the cog menu).
- **Fill my group:** for leaders, one click shows the players who'd fill your group's missing roles, with full XP for it. **Invite N to fill** on the Players list then invites the ones at the top who'd fill your open seats (scarce roles first, full XP, not already asked), after showing you who.
- **Raids:** Barrow Deeps, Hyjal Summit and Onyxia's Lair are covered too. Filling your group and the role alerts go by the raid's size (10, 20 or 40), and you're warned when you haven't got the Drakefire Amulet that Onyxia's Lair needs.
- **Find a dungeon fast:** search boxes on the List yourself page and in Browse's activity menu, by name or the usual short one ("brd", "mara").
- **Where the players are:** the activity menu shows how many groups and players were listed for each dungeon at your last search ("Maraudon 3/7").
- **XP check before you invite:** the Invite button's tooltip warns when a player would cost your party XP in your dungeon ("Bob (47) would mean no kill XP in Deadmines for your party").
- **Old listings:** listings up for 20 minutes or more say so ("45m old"); **Hide old listings** in the filters hides them.
- **Level-up news:** on levelling up, you're told which dungeons now give you full XP (marked new in the activity menu) and which no longer do.
- **Notes and setups:** keep a note on players you've grouped with, and save filter setups to switch between ("Tanking on my warrior").
- **Request to join.** Forever has no "apply to group", so this opens a whisper to the leader with your request already written; press Enter to send it.
- **Hide players and spam:** right-click a listing > Hide to never see that player's listings again, hide everyone on your ignore list, and hide listings whose title or note mentions words you pick (Options > AddOns > Seeker LFG, or `/seeker hidewords wts, boost`).
- **Alerts for the roles you need:** in a party, you're told in chat (with a sound) when a player lists who can play a role it's missing ("Healer listed: Bob, level 50 (Maraudon, 2 zones away)"); on your own, when a group lists with room for one of your roles. Click a name to whisper them. Cog > Alerts can announce anything new that passes your filters instead. Bind **Search again** (Keybindings > Seeker LFG) to check without opening the window.

## List yourself

![Listing your group](https://raw.githubusercontent.com/rynmon/SeekerLFG/main/assets/screenshots/listing.png)

*Listing a group of three: pick a category, your role and a playstyle, and see how others will see you.*

Click **Create Listing** on Browse (or the eye tab) to start: from Browse, it starts with the category and dungeons you're browsing already picked. **List again** (the List again button beside Create Listing, the List again button beside "Not listed" on the List yourself page, `/seeker relist`, or a key in Keybindings > Seeker LFG) lists you as you were last time, with the same dungeons, playstyle and voice chat, in one click. Pick a category, tick what you're listing for, and choose a playstyle, voice chat, a description, your roles and "new player friendly". A preview shows how other players will see your listing. When you're in a group, you get the role dropdown and a role check, and only the leader can change the listing. While you're listed, the page (and the minimap button's tooltip) shows how long you've been up and how many whispers it's brought, so you know when to change your description. The page starts with your last listing's playstyle and voice chat.

**Post in LFG chat** (on the List yourself page while you're listed, or `/seeker post`) posts your listing in the LookingForGroup channel for players who look there rather than in the group finder: "LF3M Hyjal Summit, need 1 tank, 2 heal", or "LFG Hyjal Summit: 60 Priest, heal" on your own. In a raid, the page also shows your raid by class.

A small **Party ready** window (`/seeker ready`) shows where everyone in your party is and how many zones from the entrance, with a whisper button for each and **Tell the party where to meet** ("Meet at the Maraudon entrance in Desolace"). It closes once you're inside. To have it open by itself whenever your party fills for a dungeon, switch on **Show who's where when my party fills** in Options > AddOns > Seeker LFG.

![Choosing activities, sorted by what they'd give you in XP](https://raw.githubusercontent.com/rynmon/SeekerLFG/main/assets/screenshots/listing-activities.png)

*Activities grouped by XP for you, with each one's level range.*

Activities are grouped by what they'd give you in XP, so you can see straight away which dungeons are worth listing for. Dungeons you'd get no XP from, and instances you're saved to, are flagged before you post.

## Who

A /who search with class, race and zone filters, and an invite button for each player. Click a column heading to sort by it (again to reverse). Your filters and sort are kept between sessions, and your results stay put while Seeker looks up group members in the background.

## People

Forever's group finder has no applications: players who want to join whisper the leader. While you're listed, the **People** tab gathers those whispers, newest first. Each one shows the player's class, level, roles and where they are (the map button finds out when Seeker doesn't know), with Invite, Whisper and Dismiss buttons, and **Reply**: one click whispers one of your quick replies ("Sorry, we're full now. Good luck!"). The tab shows how many you haven't looked at yet.

Its other list, **Grouped with**, remembers everyone you've been in a group with for a few minutes: what you ran, when, and how many times. Search it by name or dungeon, add a note, or forget someone. Their cards and tooltips say so too ("Grouped with you: Dire Maul, 2 days ago"), along with how often they've left a run early.

**Runs** keeps every dungeon or raid your group goes into: how long it took (a corpse run outside doesn't end it), who was in it, and who left early.

## Your own messages

**Messages** in the cog menu, or `/seeker messages`, lets you write your own **Request to join** message, an **Invite** message that's whispered to players when you invite them, and four **quick replies** for the People tab's Reply button. These placeholders are filled in for each listing:

| Placeholder | Becomes |
|---|---|
| `[level]` | your level |
| `[class]` | your class |
| `[roles]` | the roles you've ticked, e.g. Tank/Healer |
| `[dungeon]` | the dungeon they're listed for |
| `[name]` | your name |
| `[target]` | their name |
| `[zone]` | the zone you're in |

`Hey [target], [level] [class] here, free for [dungeon]?` becomes "Hey Skeron, 21 Mage here, free for Deadmines?". The window shows a preview as you type.

## Install

Install it from CurseForge (the CurseForge app, with WoW Forever picked), or by hand:

1. Download `SeekerLFG-x.y.z.zip` from [Releases](https://github.com/rynmon/SeekerLFG/releases).
2. Unzip it into `World of Warcraft\_forever_\Interface\AddOns\` so that you have an `AddOns\SeekerLFG` folder.
3. Restart the game, then type `/seeker`.

## Using it

- Open it with `/seeker` (or `/slfg`), the minimap eye, or the addon compartment. The minimap eye watches while you're listed, like the game's own.
- The minimap button works with minimap button collectors, and Seeker also shows in broker bars (Titan Panel, ChocolateBar, Bazooka and the like).
- To use Seeker for good, open the cog menu and turn on **Replace the game's Looking for Group window**. The game's keybind and menu button then open Seeker, and holding Shift opens the game's window instead.
- Drag the window's bottom edge (or its corner grip) down to make it taller (more cards), or use Ctrl + mouse wheel to scale everything.
- Every setting is also in **Options > AddOns > Seeker LFG**.
- If you have **Whisper Messenger**, whispers open there.

| Command | What it does |
|---|---|
| `/seeker` | Open or close the window |
| `/seeker messages` | Your Request to join and invite messages |
| `/seeker settings` | The options page |
| `/seeker replace` | Switch replacing the game's window on or off |
| `/seeker blizzard` | Open the game's own Looking for Group window |
| `/seeker minimap` | Show or hide the minimap button |
| `/seeker reset` | Reset the window's position and size |
| `/seeker ignore <name>` / `unignore <name>` | Hide a player's listings, or show them again |
| `/seeker ignored` | List the players you've hidden |
| `/seeker hidewords <a, b>` | Hide listings that mention any of these words (leave empty to clear) |
| `/seeker fill` | Leaders: show the players who'd fill your group's missing roles |
| `/seeker relist` | List yourself again as you were last time |
| `/seeker post` | Post your listing in the LookingForGroup channel |
| `/seeker ready` | Where your party is, for its dungeon (the Party ready window) |
| `/seeker whispers` / `grouped` | The People tab: whispers while you're listed, or players you've grouped with |
| `/seeker setup [name]` / `setup save <name>` | Switch to a saved filter setup, or save your current filters |
| `/seeker note <name> [text]` | Your note on a player (no text removes it) |
| `/seeker chattest <message>` | Show how Seeker reads a chat message (for bug reports) |
| `/seeker selftest` | Check everything Seeker relies on in the game (for bug reports) |
| `/seeker debug` | Print what the game's group finder reports (for bug reports) |
| `/seeker help` | List every command |

## Good to know

- **Mob levels are estimates,** taken from each dungeon's suggested level range.
- **Member locations:** the game only shares where a group's lister is. To see where the other members are, point at the group's card and click its map button: Seeker checks the group's zone first with a quiet /who (which usually finds everyone at once), then any member it missed, about one every five seconds while you click or press keys with the window open (the game only allows /who on input). Only the groups you ask about are looked up. Seeker also remembers zones from your friends list, guild roster and any /who.
- **Descriptions** are typed into the game's own description box, shown inside Seeker's window. The game only accepts listing text typed there. Seeker loads that part of the game's interface itself, once you're out of combat.
- **Playstyle** is set when you list. The game doesn't let a listing's playstyle change, so delist and list again to change it.
- **Other languages:** Seeker uses the game's own wording where it has it. The rest is in English until it's translated; see `Locale.lua` to add a translation.

## Bugs and ideas

Open an [issue](https://github.com/rynmon/SeekerLFG/issues). For bugs, include the output of `/seeker selftest`.

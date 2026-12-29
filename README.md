# Guild Chronicle

A World of Warcraft: Forever addon that keeps a history of your guild. It adds one **Guild Chronicle** tab to the side of the Guild & Communities window, with three pages, and turns the window's **Roster** tab into a better member list:

- **Dashboard**: members, joins, departures, levels gained, active members and average level, with charts by day, level and class. Pick a period: since you were last on, 24 hours, 7 days or 30 days. **Who levelled up** lists everyone who gained levels, with a one-click gz in guild chat for one person or everyone.
- **Activity**: a searchable log of joins, leaves, kicks, promotions, demotions, level-ups, note changes and message-of-the-day changes.
- **Roster**: everyone in the guild, in the same columns as Blizzard's list plus their professions, one row per person with their alts folded underneath. Offline members are greyed out and show when they were last on. There are filters for each profession and for people away 14 days or more. Drag the column edges to resize them. Left click someone for Blizzard's member card, right click to whisper or invite. Officers can also right click to make them the **Guild Engineer**, **Guild Alchemist** and so on. The **Blizzard's roster** button brings back the original for promoting, removing and editing notes.
- **Raid SP**: a simple points ledger for raid loot. Award the raid, charge a drop to a player, apply decay, undo mistakes, announce standings and export as text.

## Good to know

- The game doesn't give addons old guild history, so records build up from the day you install it. Changes made while you're offline are picked up at your next login where the roster or guild event log shows them.
- Points are kept on your computer only. They aren't synced with other officers.
- It only writes in chat when you click something that does so, such as gz, announcing standings or charging a drop.

## Where professions come from

The newest of these is shown, and the tooltip says which:

1. Guildmates who also run Guild Chronicle share their own skills automatically.
2. The game's own guild list, where it includes professions.
3. Blizzard's Armoury, if an officer has set it up.

Addons can't reach the internet, so the Armoury arrives in one of two ways:

- **Connect**, in [Guild Recruiter](https://github.com/Kaeldrom/GuildRecruiter), for guilds with a shared server. It also carries guild crafter titles, so officers never need to be online together.
- **Your own small helper** on your PC ([Python 3](https://www.python.org/downloads/), Windows), described here. In the `GuildChronicle` folder run:

`python tools/armoury.py setup`

**Only one officer needs this.** Their addon passes the professions, item levels and talents on to every guildmate who has Guild Chronicle, who need no key and no Python. It happens when that officer logs in or reloads, and when a guildmate logs in while an officer with the data is online.

It walks you through getting a free API key from Blizzard, then fetches your guild twice a day (08:00 and 18:00). The key stays on your computer. New data shows after a login or `/reload`, and the very first time after restarting the game. Characters are listed from level 10, once they have logged out. `python tools/armoury.py stop` turns it off.

## Mains and alts

In chat, an alt's name is followed by their main's: `[Small Alt (Bigmain)]`. `/gch names off` turns that off.

The Roster groups each person's characters under their main, going by the public guild notes. These all work: `Bigmain's Alt`, `alt of Bigmain`, `main: Bigmain`, or just `Bigmain` if the rank has "alt" in its name. If two members share a first name, write the full name. The main's own note shouldn't name another character as its main.

## Guild crafters

Only officers can choose them: the Guild Master, ranks with "officer" in the name, and ranks that can use officer chat. Choices reach guildmates who have the addon when an officer who has it is online, or through Connect.

## Install

1. Download the zip from [Releases](https://github.com/Kaeldrom/GuildChronicle/releases) and extract it.
2. Put the folder in `World of Warcraft\_forever_\Interface\AddOns\` so you have `AddOns\GuildChronicle\GuildChronicle.toc`.

## Commands

| Command | What it does |
|---|---|
| `/gch` or `/chronicle` | Open Guild Chronicle |
| `/gch roster` | Open the Roster |
| `/gch label <name>` | Rename the points (default SP) |
| `/gch quality <0-5>` | Lowest loot quality recorded in raids (3 = rare, 4 = epic) |
| `/gch levels all` or `milestones` | Which level-ups go in the activity log |
| `/gch summary on` or `off` | The summary when you log in |
| `/gch charges on` or `off` | Tell the raid when a drop is charged |
| `/gch names on` or `off` | The main's name after alts in chat |
| `/gch playstyles on` or `off` | Show or hide Blizzard's Preferred Play Styles tab (hidden by default) |
| `/gch scan` | Check the roster and guild log now |

Works well alongside [Guild Recruiter](https://github.com/Kaeldrom/GuildRecruiter), which adds its own tab next to this one.

## Tests

`pip install lupa`, then run `python tests/test_guildchronicle.py`.

# Guild Chronicle

A World of Warcraft: Forever addon that keeps a history of your guild. It adds one **Guild Chronicle** tab to the side of the Guild & Communities window, with four pages:

- **Dashboard**: members, joins, departures, levels gained, active members and average level, with charts by day, level and class. Pick a period: since you were last on, 24 hours, 7 days or 30 days. **Who levelled up** lists everyone who gained levels, with a one-click gz in guild chat for one person or everyone.
- **Activity**: a searchable log of joins, leaves, kicks, promotions, demotions, level-ups, note changes and message-of-the-day changes.
- **Members**: everyone in the guild, when they were last seen, and a filter for people away 14 days or more.
- **Raid SP**: a simple points ledger for raid loot. Award the raid, charge a drop to a player, apply decay, undo mistakes, announce standings and export as text.

## Good to know

- The game doesn't give addons old guild history, so records build up from the day you install it. Changes made while you're offline are picked up at your next login where the roster or guild event log shows them.
- Points are kept on your computer only. They aren't synced with other officers.
- It only writes in chat when you click something that does so, such as gz, announcing standings or charging a drop.

## Install

1. Download the zip from [Releases](https://github.com/Kaeldrom/GuildChronicle/releases) and extract it.
2. Put the folder in `World of Warcraft\_forever_\Interface\AddOns\` so you have `AddOns\GuildChronicle\GuildChronicle.toc`.

## Commands

| Command | What it does |
|---|---|
| `/gch` or `/chronicle` | Open Guild Chronicle |
| `/gch label <name>` | Rename the points (default SP) |
| `/gch quality <0-5>` | Lowest loot quality recorded in raids (3 = rare, 4 = epic) |
| `/gch levels all` or `milestones` | Which level-ups go in the activity log |
| `/gch summary on` or `off` | The summary when you log in |
| `/gch charges on` or `off` | Tell the raid when a drop is charged |
| `/gch scan` | Check the roster and guild log now |

Works well alongside [Guild Recruiter](https://github.com/Kaeldrom/GuildRecruiter), which adds its own tab next to this one.

## Tests

`pip install lupa`, then run `python tests/test_guildchronicle.py`.

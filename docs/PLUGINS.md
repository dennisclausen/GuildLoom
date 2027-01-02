# GuildLoom plugins

[Set up automatic updates in WowUp](../README.md#install-or-update) for the whole suite. For manual installs, close WoW and extract the `-forever.zip` asset from the [latest release](https://github.com/dennisclausen/guildloom/releases/latest) into `_forever_/Interface/AddOns/`. Keep the ten folders side by side. Install the same version of all ten together, including when upgrading from a single-folder release. Leave your saved variables in `WTF` untouched.

## Where to switch a plugin

1. **WoW → AddOns → GuildLoom** controls which folders the client loads. Expand the GuildLoom group to see the nine plugins. Keep the parent enabled. Reload after changing a native setting. If a folder is missing, reinstall the complete ZIP with the client closed.
2. **GuildLoom → Plugins** or `/guildloom plugins` controls the loaded plugins for your membership. Search by name or feature, or choose a category. Alts on the same account and network share these switches. A compatible EllesmereUI also exposes the loaded modules in its settings.

The in-game switches take effect immediately. **Loot (experimental)** and **Loot rolls (experimental)** start off independently. Their folders can be checked in WoW while both stay inactive inside GuildLoom. The other seven plugins keep their existing defaults. The **Bugs & suggestions** switch applies to your whole WoW account so local error capture also respects it before joining a network. WoW's loading choices take precedence. Switching a feature off preserves its records and personal settings. Access and guild sharing rules still apply. Guests cannot manage plugins.

![English Modern plugin manager, offline rendering](plugins.png)

## What each folder provides

| Folder | Features | Shortcut |
| --- | --- | --- |
| `GuildLoom` | Access, profiles, chat, roster, HUD, calendar, groups, notices, ranks, titles, requests, map and settings | `/guildloom` |
| `GuildLoom_Loot` | Award history and [RCLootCouncil integration](LOOT.md) | `/guildloom loot` |
| `GuildLoom_Rolls` | [Group rolls, master loot notices, personal BiS alerts and statistics](ROLLS.md) | `/guildloom rolls` |
| `GuildLoom_BiS` | That's My BiS wishlists, priorities and notes | `/guildloom bis` |
| `GuildLoom_Polls` | Polls, votes and results | `/guildloom polls` |
| `GuildLoom_Management` | Guild applications, decisions and the local ledger | `/guildloom management` |
| `GuildLoom_Crafting` | [Crafter directory](../README.md#find-a-crafter), profession scans, rare and epic results, manual offers | `/guildloom craft [words]` |
| `GuildLoom_PvP` | Help requests, temporary map pins and waypoints | `/guildloom pvp` |
| `GuildLoom_Games` | Chess, ratings, leaderboard and tic-tac-toe | `/guildloom games` |
| `GuildLoom_Reports` | [Improvement suggestions, bug reports, private inboxes and local Lua errors](../README.md#bug-reports) | `/guildloom suggest`, `/guildloom bug`, `/guildloom reports`, `/guildloom errors` |

Finish a chess match and wait for confirmation before turning Games off. A player on an earlier version may still see a disabled opponent in the lobby until reconnecting. Disabling Crafting leaves trade chat available. Install RCLootCouncil separately for native loot voting. GuildLoom can import wishlists without that addon.

## Packaging

The parent and all children use `Group: GuildLoom` with the exact parent folder name, following [Forever's AddOnList implementation](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_AddOnList/AddonList.lua#L419-L482). Each child depends on the parent. Shared storage, permissions, routing and UI infrastructure stay in the core. Child addons register their own lifecycle callbacks. See the [extension API](LOOT.md) for additional integrations.

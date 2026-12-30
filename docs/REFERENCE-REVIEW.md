# Olympus reference review

The team recorded the [requirements](REQUIREMENTS.md) before examining how the reference project handled a shared guild roster, chat and message delivery on Forever. The review covered commit `d1b404ebe9b3af76591da80aa5f12e35426916f5`, version 1.6.8. GuildLoom uses no source code, assets, protocols or libraries from Olympus.

## Reference features and original design decisions

| Requirement | Olympus behavior | GuildLoom design decision |
| --- | --- | --- |
| Display multiple guilds together | Census combines online counts, guild statistics, classes, levels, zones and player interactions. The native guild roster supplies local data. | Focus the combined roster on individual characters currently online. |
| Shared chat | Dedicated channels and chat window, role-specific rooms, history, search and player interactions. | Use a shared WoW channel with native chat input and links. |
| Data from partner guilds | Each guild elects one client to publish reports. | Report the guild roster, including members without the addon, through a compact snapshot protocol of our own. |
| Forever connectivity | GUILD and WHISPER relays, bounded queues, deduplication, reconnection and expiry of incomplete transfers. | Use GUILD and WHISPER with dynamically discovered participants and optional contacts. |
| UI integration | Docking for different guild windows, multiple Blizzard layouts and player tooltips. | Provide a compact HUD, a roster on hover, an alliance window and a native Settings category. |
| Arbitrary guild names | The default project applies Olympus naming and access rules. | Allow a configurable guild list and alliance ID without product-specific privileges. |
| Two requested styles | Blizzard-style and HD layouts differ from the requested Classic and Modern themes. | Design both themes independently. Classic uses Blizzard borders. Modern uses flat panels and borders aligned to physical pixels. |

Olympus also includes offices, recruitment, finances, maps and games for its own community. The initial GuildLoom scope excluded reproducing those features. See the [project description and Census features](https://github.com/dnl-gentile/olympus-addon/blob/d1b404ebe9b3af76591da80aa5f12e35426916f5/README.md).

## Message delivery on Forever

The reference project reported a significant change between beta and launch. On live servers, `C_ChatInfo.SendAddonMessage` accepted calls over `CHANNEL` without delivering packets. The project later observed individual packets arriving, but considered the evidence insufficient to establish reliable delivery. For that reason, `Comm.SendNow` disables direct addon messages over `CHANNEL` on Forever and uses GUILD and WHISPER relays. These observations come from [the transport notes in Relay.lua](https://github.com/dnl-gentile/olympus-addon/blob/d1b404ebe9b3af76591da80aa5f12e35426916f5/Olympus/Relay.lua#L6-L36) and [SendNow in Comm.lua](https://github.com/dnl-gentile/olympus-addon/blob/d1b404ebe9b3af76591da80aa5f12e35426916f5/Olympus/Comm.lua#L955-L966). This review did not repeat the measurements in the game client.

Ordinary player chat uses a separate delivery path. The reference project sends channel messages in response to a [keypress](https://github.com/dnl-gentile/olympus-addon/blob/d1b404ebe9b3af76591da80aa5f12e35426916f5/Olympus/ChatHall.lua#L4-L15). It also reports that WoW may [block a timer-driven call](https://github.com/dnl-gentile/olympus-addon/blob/d1b404ebe9b3af76591da80aa5f12e35426916f5/Olympus/ChatHall.lua#L66-L73) to `SendChatMessage` and that `pcall` cannot reliably confirm delivery. GuildLoom therefore opens the native chat input with `/bund` and lets the player confirm each message. It never writes hidden, automatically generated presence updates as plain text in the channel.

These findings shaped GuildLoom's original design.

- The shared chat channel carries only messages entered by players.
- GUILD handles reporter election and distribution within a guild. WHISPER connects participating clients from different guilds.
- A remote guild report relies on the sending client's claim about its origin. An alliance ID or an approved guild list alone cannot verify membership.
- Discovery has limits. Optional contacts let clients connect if they cannot find each other automatically.
- The UI flags missing or stale reports. An unavailable reporter must never appear as a complete roster with zero players online.
- Channel numbers can change. Resolve the current number by name, clear queues when the guild or alliance changes and assemble each transfer in full before displaying it.

## Rosters and character identities

[`Roster.Scan`](https://github.com/dnl-gentile/olympus-addon/blob/d1b404ebe9b3af76591da80aa5f12e35426916f5/Olympus/Roster.lua#L221-L323) reads character names, levels, zones, online status and class tokens from `GetGuildRosterInfo`. A single participating client can therefore include guildmates who do not have the addon installed. A client in another guild needs a report to receive those details.

The reference project documents additional Forever behavior involving surnames and realm suffixes. GuildLoom must preserve spaces in character names. Truncating names to one word, as on some older Classic clients, would lose information. Realm handling and server timestamps still require testing with two real clients. The implementation target was Forever 1.60.1, build 71619, interface 16001. At the time of this review, the exact player environment and whether both guilds shared a faction and realm were still unconfirmed. See the [implementation contract](IMPLEMENTATION.md).

## License and independent implementation

Olympus uses the [MIT license](https://github.com/dnl-gentile/olympus-addon/blob/d1b404ebe9b3af76591da80aa5f12e35426916f5/LICENSE). Reusing substantial portions of its source would require retaining the original copyright and license notices. Renaming the software would leave that obligation in place.

GuildLoom has its own implementation, addon name, SavedVariables, prefix, configuration, UI, documentation and Git history. It embeds no Olympus images, names, lists of authorized users or runtime dependencies. This review records the reference material behind the technical decisions. Cryptographic implementations were outside its scope.

## Limits of this review

The findings apply to the source revision reviewed. Whether every reference feature works on the current Forever client remains unverified. GuildLoom requires separate [in-game testing](IN-GAME-TESTS.md) with at least two real clients from different guilds.

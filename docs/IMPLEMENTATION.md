# GuildLoom implementation

## Officer alerts in 0.8.0

The original [officer alert prototype](https://github.com/dennisclausen/guildloom/commit/37bc7046c1d772c5aaa6cb5a8fd72496ad1b13e2) predates closed alliances. This implementation keeps its rank rules, sound, debounce behavior and preview control and uses the current authenticated transport.

After confirming access, a non-guest roster reader can send `F|<alliance ID>|officer` to an authenticated guild reporter. Older implementations ignore this optional capability. Only a permitted non-guest destination advertising it receives the optional `!` suffix after the compact row status (`O`, `A` or `D`). Unmarked rows are valid on every client. A late capability causes a delta for changed markers. No marker grants privileges or changes access. Rank names, indices and notes never enter the compact rows.

Only a completely validated roster is compared with its predecessor. Local updates use the native guild roster and remote updates use the authenticated peer's guild. Stale data, protected or incomplete local rows, guest sessions, the player's own character and existing names do not trigger the sound. The two-second cooldown is local and shared across guilds. `GuildLoomDB.officerSound` controls playback and remains independent of reporting. The original German voice was generated with Sound, trimmed and encoded as mono Ogg Vorbis at 44.1 kHz.

## Chat emoji in 0.7.0

`Emoji.lua` installs one read-only filter for `CHAT_MSG_CHANNEL`. It matches the current channel index and, when provided, the base name against approved ChatGuard rooms. The filter only replaces the first payload field and leaves all remaining arguments in place. Rendering uses a fixed local texture, skips links and caps output at 16 icons. History receives the unmodified chat event. No extra network traffic or protocol changes are needed.

`EmojiUI.lua` binds a temporary smiley to the native editor after WoW parses its channel. The picker rechecks the active editor, channel, permissions and available space before inserting a shortcode. It never submits the draft. The local `chatEmoji` preference defaults to true. Regenerate the texture with `node scripts/emoji-atlas.mjs`. Its `--check` option compares the bytes and the Lua catalog order.

## Guided setup in 0.6.0

`Welcome.lua` adds optional setup pages and a five-topic tour to the existing access window. `Bootstrap.lua` checks saved membership before opening it. `GuildLoomAccess.welcome` holds one dismissal flag per realm and faction within the local account. A saved membership bypasses setup even when the flag is absent. The preview keeps style, HUD and sharing choices in memory until a successful activation. The activation callback applies those three preferences before starting transport.

The guide reuses the access forms, credential validation, membership permissions and asynchronous confirmation process. Pending invitations cannot advance the guide. Closing it clears the form and cancels any outstanding local claim. The issuer may already have recorded the redemption. Reopening the guide with active credentials goes directly to quick start. No guide action grants extra permissions.

## Language selection in 0.5.0

GuildLoom uses English by default. A WoW client reporting `deDE` automatically displays German. [Locale.lua](../GuildLoom/Locale.lua) loads before the other modules and exposes the shared translation table `ns.L`. Modules use English phrases as keys for labels, prompts and status messages. A missing translation falls back to the English key. Keep player input, guild and alliance names, chat content, saved IDs and network fields independent of the interface language.

The English commands are `/loom`, `/loomgroup`, `/loomtrade` and `/guildloom access`. The existing aliases `/bund`, `/bundgruppe`, `/bundhandel` and `/guildloom zugang` remain available. The [in-game checklist](IN-GAME-TESTS.md) covers mixed-language clients.

## Closed alliances since 0.4.0

The [access guide](ACCESS.md) and [README](../README.md) describe the current setup. GL-ACCESS introduced an explicit invitation step and temporary password-protected chat rooms. It retired automatic membership, public chat rooms, GL1 profile imports, `GUILD` relays and forwarding other authors' records. The [in-game checklist](IN-GAME-TESTS.md) covers members, alts and guests.

## Archive for 0.3.0 and earlier

The following sections document historical behavior, including the former public channels and transport protocols. See the [access guide](ACCESS.md) for current permissions and delivery rules.

### Loading the addon

GuildLoom 0.3.0 targeted Forever 1.60.1, build 71619, interface 16001. The [TOC](../GuildLoom/GuildLoom.toc) specified the load order and SavedVariables. WoW used a separate loader for `Bindings.xml`. The entry point in `Bootstrap.lua` initialized data on load and started the modules once at login. Each optional profession event had its own availability check.

### Configuration and data

`Core.lua` validated character names, including Forever surnames, and supplied a realm when necessary. The default Horde EU PvP setup connected `stories` and `ZDF Fernsehgarten` under the name “G‘schichten aus dem Fernsehgarten”. Other alliances could specify up to 32 guilds. The invitation code carried the display name, network ID, channel and guild list. The profile preview excluded local sharing settings, contact names, notes and display options from that code.

- `GuildLoomDB` held validated settings. GuildLoom backed up damaged settings in `GuildLoomRecovery`. Changes to the alliance, contacts or sharing rules reset the relevant connections and queues.
- `GuildLoomPersonal` held private favorites, notes and main character associations, separated by realm, faction and network.
- `GuildLoomData` held alliance hub records for each network. The addon set aside older applications, decisions and ledger entries received from other clients. New entries of those types stayed local. Earlier installations could retain copies.
- Online presence and voluntary map pings stayed in memory. Coordinates and calls for help expired after 120 seconds. Disabling zone sharing also disabled location sharing.

### Chat and peer discovery

`/bund` opened WoW's native chat input for the public channel in the selected chat window. Players pressed Enter to send. GuildLoom did not mirror guild messages. The officer room followed the player's own guild chat permissions.

Automatic discovery scanned the shared channel's members in rotating batches. Two active clients per guild looked for peers. Greetings within the guild announced reachable contacts. If the channel roster was unavailable, the two sides could list each other as contacts to establish a connection. A direct peer had to acknowledge the greeting. One reachable peer per guild could report online guild members who did not run GuildLoom. The handshake established connectivity without verifying guild membership.

### GLM1 presence protocol

`Protocol.lua` limited packets to 240 bytes and 12 fields. The allowed addon transports were `GUILD` and `WHISPER`. The network ID and guild list restricted incoming messages. `Transport.lua` elected a reporting client and sent to one peer per destination guild. Queues held up to 24 transfers and 4,096 packets. Instance restrictions discarded active transfers. The addon reconnected once the restriction ended.

- **H** carried the guild, version, reachability and a request or response flag. Within the sender's guild, the message could include up to four additional routes.
- **B/R/E** sent full rosters to older peers. The header and trailer had to agree on ID, count, source and timestamp.
- **D** carried a full roster or an incremental update starting in 0.3. Its fields were guild, revision, base revision, observation time on the server clock, part number, part count and payload. Base revision 0 indicated a full roster. The zone dictionary applied to one transfer. A plus sign inserted or replaced a row, and a minus sign removed one. Only a complete, validated sequence with a matching base could replace the visible roster. An empty update could confirm an unchanged roster.
- **Q** asked a specific sender for a full roster when the receiver lacked the required base. Requests and replies were rate-limited. Separate revisions per route kept direct and relayed rosters from invalidating each other. Each guild retained up to four incoming states. Once 120 seconds had elapsed since the previous full sync, the next transmission began with a full roster.

`RosterSync.lua` discarded incomplete transfers after 150 seconds. It allowed up to 12 concurrent transfers, two per sender, with at most 1,500 fragments per sequence. The model accepted up to 1,000 validated online rows. Relays preserved the original observation time. After 180 seconds, the roster state became unknown. The HUD distinguished missing data from an empty roster. Throttling, long names, frequent changes and many destination guilds could delay updates.

### Alliance hub and sharing

`Core.lua` mapped record types to categories. Only explicitly mapped categories could be sent. Each guild had separate rules for sending and receiving. GuildLoom stripped zones before sending or forwarding when sharing was disabled. Settings applied locally. Other clients could independently report their own guild's roster.

`Services.lua` used the GLMS1 prefix and bounded, length-prefixed messages. A version 2 record included the audience permitted at publication. Relays could only narrow that audience. Checks also applied to records delivered to late arrivals. Older records went through the current receive rules. Messages granted no permissions. Guild invitations, offices and ledger entries relied on local role and permission checks.

`Community.lua` handled group listings, requests, UTC events, sign-ups, polls and application filters. `Alliance.lua` managed profiles, chat windows, connection diagnostics, current statistics, optional map pings and recipe lists. The profession scanner used visible recipes and required confirmation before sharing. See the [README](../README.md) and [client checklist](IN-GAME-TESTS.md).

### Interface and testing

`UI.lua` provided the floating HUD, roster and settings. `SuiteUI.lua` and `AllianceUI.lua` provided the alliance hub and alliance options. Both styles supported the same actions. Modern adjusted border width to the effective UI scale. Classic used Blizzard frames. Offline tests covered Lua logic and simulated interactions. Rendering, chat, server throttling and native actions still required live verification.

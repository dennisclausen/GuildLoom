# GuildLoom requirements

## Version 1.22.2

- **GL-UI, GL-OFFI** – Keep the minimal HUD at 24 units high. Distinguish complete and partial coverage, make roster rows easier to follow and give officer arrivals a single gold pulse.
- **GL-ROLLS, GL-UI** – Prioritize actionable rolls, collapse completed and master loot rows outside the pointer and keep Classic layout, native confirmations and plugin preferences intact.

## Version 1.22.1

- **GL-ROLLS, GL-UI, GL-PLUGINS** – Suppress duplicate native group roll windows by default only when the HUD can handle the corresponding roll. Restore input and visibility on fallback, slot reuse and plugin shutdown. Preserve WoW's queue and confirmations.

## Version 1.22.0

- **GL-ROLLS, GL-UI, GL-PLUGINS** – Offer optional native group loot with manual actions, independent expiry warnings, local free rolls, member statistics, run recaps and a safe preview. Keep the default loot frames available.
- **GL-ROLLS, GL-PRIVACY, GL-ACCESS** – Keep observations local. Allow each character to share only their own outcomes with eligible players in confirmed guilds. Verify current master and raid membership for separate live drop notices.
- **GL-ROLLS, GL-BIS, GL-LOOT** – Combine local wishes, enabled imports and available previous awards. Distinguish conditional dice odds from incomplete master-loot interest.

## Version 1.21.1 (included in 1.22.0)

- **GL-LOOT, GL-PLUGINS, GL-PRIVACY, GL-UI** – Mark Loot as experimental. Only start its RCLootCouncil adapter, raid tracking and history sync after explicit per-network activation. Preserve saved choices, data and independent BiS functionality.

## Version 1.21.0

- **GL-LOOT, GL-PRIVACY, GL-ACCESS** – Allow an authorized main to opt into automatic history updates within a fixed network and guild audience. Recheck permissions before sending. Keep imports, alt participation and withdrawal transparent. Leave BiS publication separate.
- **GL-LOOT, GL-UI, GL-BIS** – Detect raids, link unique calendar matches, compare the last four raids, optionally group alts, show item history and copy an end-of-raid report. Keep attendance local and retain original recipients for history and export.
- **GL-PLUGINS, GL-LOOT** – Stop integration immediately when disabled or revoked, clean up only GuildLoom UI extensions and preserve native RCLootCouncil behavior through combat, reloads and reactivation.

## Version 1.20.1

- **GL-AUTO** – Avoid background whispers to unconfirmed saved contacts. Distinguish explicit departures from temporary gaps in channel data. Reconnect automatically when a previously missing player appears.
- **GL-ACCESS** – Defer personal and guest claims while the guild reports the issuer offline. Keep the original confirmation, scope and expiration checks.

## Version 1.20.0

- **GL-READER, GL-UI** – Provide one accessible window with eight destinations, individual drafts, unread counts, search, history navigation, filtered copy and a context-specific roster. Support a binding and direct entry from the roster or hub.
- **GL-ACCESS, GL-PRIVACY, GL-RANKS** – Keep native and network routes separate. Honor current guild, group, rank and channel restrictions. Save network chat only on a per-character opt-in. Never forward a native message.
- **GL-SUITE, GL-UI** – Issue one direct native party invitation from an explicit player action. Preserve separate event and request checks. Never replace another chat draft.

## Version 1.19.0

- **GL-RANKS** – Let the network owner define, name, reorder, customize and retire ranks independently of WoW guild ranks. Allow one rank per membership main across all guilds, with safe inheritance for alts. Keep title text separate. Record the actor and time for changes.
- **GL-ACCESS, GL-PRIVACY** – Preserve existing GL4 access. Only the owner may change policy. Constrain delegated assignments to subordinate members and permissions. Accept a complete, newer policy from a verified owner session and keep the last valid revision on disconnect.
- **GL-SUITE, GL-PLUGINS, GL-LOOT** – Support independently selectable administrative rights, chat and roster controls, feature actions and all eight plugins. Enforce rights when actions occur, while preserving local preferences, native WoW rules and sharing limits.
- **GL-UI, GL-OFFI** – Provide English and German rank management across all themes, roster and profile badges, opt-in chat labels and rank-specific login effects subject to local preferences.

## Version 1.18.0

- **GL-TOOLS, GL-UI, GL-SUITE** – Search across connected guilds using multiple literal words. Show one row per crafter, matching professions, counts and a path to whisper the character. Separate free-text offers from profession scans.
- **GL-PLUGINS** – Ship the directory in the optional Crafting plugin. Highlight only rare and epic crafted outputs reported by WoW. Preserve older unmarked lists without guessing their quality.
- **GL-PRIVACY, GL-AUTO** – Require explicit publication and withdrawal. Respect peer status, home guild, publication audience and live sharing rules during search, clicks and replay. Bound storage and reuse unchanged batches during sync.

## Version 1.17.0

- **GL-ACCESS, GL-AUTO, GL-PRIVACY** – Allow opt-in assistance by members in the same listed guild. Check the applicant, issuer, block list and policy through redemption. Never grant general invitation or management powers. Keep existing access, pins, opt-outs and cross-version data intact.
- **GL-WELCOME** – Start fresh installations without a specific network or partner guild. Keep historical defaults only for migration.
- **GL-UI, GL-OFFI** – Distinguish stale reports from zero counts on the HUD. Animate new arrivals after a fresh baseline with a separate officer treatment, silent preview and persistent switch. Avoid repeated notifications, initial login bursts and idle animation work.

## Version 1.16.0

- **GL-WELCOME, GL-UI** – Start a new network with a blank name, only the current guild prefilled and local key preparation. Retain the manual key path. Show the network, guild, owner and offering character before a player accepts a discovered network.
- **GL-AUTO, GL-PRIVACY** – Allow multiple online issuers, restrict discovery to the same listed guild and keep all invitation material in private whispers. Preserve explicit guild information markers and opt-outs. Do not silently enable discovery on upgrades.
- **GL-ACCESS** – Allow the owner to edit participating guilds without rotating credentials. Preserve existing invitations, original guild references, profiles, roles, alts and sharing exceptions. Offer optional reversible suspension after the membership main has left all listed guilds.

## Version 1.15.0

- **GL-UI, GL-WELCOME, GL-SUITE** – Offer Horizon, Obsidian, Ember and Classic during setup and in Settings. Preserve existing layouts and memberships. Update shared controls, HUD and windows on Save. Explain incomplete counts when hovering over the HUD.
- **GL-UI, GL-ACCESS, GL-PRIVACY, GL-AUTO** – Mark the local character and directly confirmed clients in the roster. Show a version only when reported for that character and session. Respect per-guild roster permissions, guests and blocks. Keep discovery compatible with older clients and avoid polling guild members.

## Version 1.14.2

- **GL-TOOLS, GL-UI** – Set up Privat in WoW's existing chat dock. Restore the selected tab and editor after creation. Reuse an existing Privat window in its current position.
- **GL-SUITE, GL-UI, GL-PLUGINS** – Show Chess, personal Elo and the leaderboard together in Games, independently of tic-tac-toe results and opponent availability. Preserve navigation when players toggle Games.

## Version 1.14.1

- **GL-TOOLS, GL-PLUGINS** – Install and update the full suite through one GitHub repository URL in WowUp. Ship one versioned Forever ZIP per release and give manual installers a stable link to the latest release.

## Version 1.14.0

- **GL-REPORTS, GL-ACCESS, GL-PLUGINS** – Allow the owner to appoint, replace or revoke a single main as suggestion recipient. Keep bug reports, optional diagnostics, invitation and administration privileges separate.
- **GL-PRIVACY, GL-UI, GL-TOOLS** – Identify the actual character before submission, check the appointment on both ends and stop stale deliveries. Provide an explicit review step for resubmission. Retain private inbox and sent history across upgrades and support both styles and locales.

## Version 1.13.0

- **GL-REPORTS, GL-UI, GL-TOOLS** – Provide an improvement form with its own draft and preview. Filter the owner's inbox and the sender's history by category. Keep types visible when copying and reloading.
- **GL-PLUGINS, GL-ACCESS, GL-PRIVACY** – Rename the existing plugin to Bugs & suggestions. Deliver suggestions as text only through the existing verified owner route. Retain the identity of pending 1.12.0 reports and make suggestions readable to older recipients.

## Version 1.12.0

- **GL-REPORTS, GL-UI** – Members can report a problem without a Lua exception. Show the final report and recipient before sending. Give the owner a private inbox with copy, resolve, reopen and delete actions in both visual styles and languages.
- **GL-PLUGINS, GL-TOOLS** – Package Bug reports under GuildLoom. Keep a bounded, local viewer for sanitized GuildLoom errors and system information during setup. Make diagnostics optional for every submission.
- **GL-ACCESS, GL-PRIVACY** – Enforce membership, owner identity and sharing settings on delivery. Acknowledge complete reports, retry pending submissions for seven days, suppress duplicates and allow cancellation. Exclude automatic player identities from exports.

## Version 1.11.0

- **GL-TOOLS, GL-UI** – Offer a native, movable Privat window for social chat and GuildLoom. Keep manual window selection, native player links and EllesmereUI rendering.
- **GL-AUTO, GL-PRIVACY** – Restore the named window and additional selected channel subscriptions. Keep existing WoW filters in other windows and never replay chat messages.
- **GL-ACCESS** – Remember valid local chat labels for the current network across character and faction changes. Explicit clearing restores the automatic label.

## Version 1.10.0

- **GL-PLUGINS, GL-UI, GL-TOOLS** – Ship seven optional modules in one ZIP. Group them under GuildLoom in WoW and expose one searchable manager in both styles and locales.
- **GL-SUITE, GL-COMMUNITY, GL-ACCESS, GL-PRIVACY** – Keep core activities available, preserve per-network preferences across alts, respect existing permissions and protect ongoing chess games.
- **GL-AUTO, GL-BIS, GL-LOOT** – Stop disabled work independently and preserve unrelated transfers and drafts.

## Version 1.9.0

- **GL-PLUGINS, GL-ACCESS, GL-SUITE, GL-UI** – Enable independent modules per network. Offer the same switches through the optional EllesmereUI API. Keep other modules available if a dependency is missing.
- **GL-LOOT, GL-COMMUNITY, GL-TOOLS** – Use native RCLootCouncil permissions, capture eligible awards, connect raids and player profiles, and show earlier awards and wishlist ranks when voting.
- **GL-BIS, GL-PRIVACY, GL-AUTO** – Preview local That's My BiS imports, export local RCLC awards by raid and share confirmed officer snapshots directly with permitted members. Keep notes and votes out of network messages and exports.

## Version 1.8.0

- **GL-ACCESS, GL-WELCOME, GL-PRIVACY** – Let one reusable invitation admit members of all listed guilds while the issuer is offline. Allow a guild to designate one online network issuer through a public marker. Verify guild membership, protect private invitations, honor cancellation and respect a previous departure.
- **GL-AUTO, GL-TOOLS, GL-UI** – Drop stale contacts when a character leaves or switches. Retain the saved display name and main across guildless alt logins and preserve explicit resets.
- **GL-SUITE, GL-TOOLS, GL-UI, GL-PRIVACY** – Rank network chess participants after their first rated game. Use one cumulative record per membership, honor game sharing rules and keep moves between opponents.

## Version 1.7.0

- **GL-COMMUNITY, GL-TOOLS, GL-UI** – Pick a pull date and time, default the invitation to 15 minutes earlier, allow a custom interval across midnight and offer editable meeting presets. Preserve RSVPs, legacy entries and UTC semantics across versions.
- **GL-SUITE, GL-UI, GL-TOOLS, GL-WELCOME** – Provide two-player chess in Games with optional clocks, legal move selection, results and a profile rating across alts. Keep the game alive while the board is closed.
- **GL-ACCESS, GL-PRIVACY** – Restrict challenges and moves to verified members who allow game sharing. Confirm terminal actions, reject duplicate turns and keep Elo local except for the opponent during a challenge.

## Version 1.6.1

- **GL-ACCESS, GL-AUTO, GL-PRIVACY** – Require the Access module at startup and use its membership and peer checks for every network operation. Exercise the same policy in the four core suites. Preserve earlier GL4 memberships and mixed-version communication. [Issue #27](https://github.com/dennisclausen/guildloom/issues/27)

## Version 1.6.0

- **GL-TOOLS, GL-UI** – Offer a local switch to show only an explicit display name in GuildLoom chat. Keep the active speaker's class color, level and player link in WoW and EllesmereUI. Preserve the existing default, main-only format, roster and HUD.
- **GL-UI, GL-SUITE, GL-TOOLS** – Show one primary view at a time across the roster, hub, options, access, profile and settings. Preserve searches and in-progress forms on Back. Keep overlays above their owner.
- **GL-UI, GL-ACCESS, GL-WELCOME** – Clear sensitive dialogs on handoff, keep the guide's own navigation and invalidate return paths on access loss.

## Version 1.5.0

- **GL-TOOLS, GL-UI** – Show a known level below the cap in gray after the sender in network chat. Preserve the character link, class color, body, channel label and native guild chat in WoW and EllesmereUI.
- **GL-UI, GL-ACCESS, GL-PRIVACY** – Let each player preview, save and clear a display name and choose a main from their own characters. Respect roster permissions, preserve access and action targets, and make both fields searchable in English and German in either style.

## Version 1.1.0

- **GL-ACCESS, GL-WELCOME, GL-PRIVACY, GL-UI** – Offer optional in-game master key generation during creation and rotation. Explain the limits, require deliberate input and preserve the recommended offline option. Only collect inside the pad while active. Keep previous input until the user accepts. Never submit the form automatically or persist the raw key. Preserve existing invitations and the separate rotation confirmation.

## Version 1.0.0

- **GL-WELCOME, GL-ACCESS, GL-PRIVACY** – Provide a recoverable first login and preserve access, sharing controls and contacts across supported upgrades and account scopes. Never disclose a key after a clipboard failure or accept a canceled request.
- **GL-TOOLS, GL-UI, GL-KEY, GL-EMOJI** – Keep both styles accessible on a small screen, make incomplete lists and connection help visible, and protect existing drafts during a reconnect. Keep the main binding and German command aliases.
- **GL-AUTO, GL-OFFI** – Support interrupted roster deliveries and multiple reporters. Apply guest permissions to the player's own guild as well as partner guilds. Test unbalanced delivery to twelve contacts from one guild.
- **GL-SUITE, GL-COMMUNITY** – Keep unrelated recipients moving after a send failure and avoid repeated scans of the same request and application lists. Check access again on the next query.

The [review](REVIEW-1.0.0.md) covers the evidence and pending live checks.

## Version 0.8.0

**GL-OFFI** plays a short spoken German “Achtung!” when a new officer appears in a fresh guild roster. Establish the initial list quietly, suppress self, promotions and repeated updates, and combine closely spaced logins into a single sound. Enable the sound by default, persist mute locally and offer a preview in both styles and languages. Respect native sound settings, membership and roster permissions. The [player guide](../README.md#officer-login-sound) defines the recognized ranks.

## Version 0.7.0

**GL-EMOJI** adds optional emoji to active network, group finder and trade chat. Provide a visual picker, text shortcuts and supported Unicode input. Keep the existing editor, permissions and explicit Enter action. Preserve native links, other channels and searchable history. Default to enabled on both new and existing installations. Store only the preference. The [chat guide](../README.md#chat-emoji) lists the supported codes.

## Version 0.6.0

**GL-WELCOME** introduces guided setup for new players and a replayable introduction for existing members.

- **First login.** Open the guide automatically on the first unconfigured login for each local WoW account, realm and faction. Respect existing credentials, including those used by guildless alts. Choosing to continue later suppresses the automatic guide across character changes, `/reload` and restarts within that scope.
- **Manual entry.** Open the guide with `/guildloom welcome`, `/guildloom setup` or `/guildloom hilfe`. Offer a welcome button in Settings. Keep `/guildloom access` available for direct access management. Replaying the guide must preserve active credentials, membership and permissions.
- **Guided choices.** Introduce network chat, the online roster and hover HUD. Offer separate paths for joining an existing network and creating one. Let players select Classic or Modern and review data sharing before connecting. Apply the same English default and automatic German localization as the rest of the addon.
- **Access and privacy.** Use the existing masked access forms and GL-ACCESS checks. Do not copy secrets into guide text, logs or guide preferences. A pending personal or guest invitation must wait for the issuer's confirmation. A failed or canceled request must never unlock network features. Offer the creator an optional first invitation step.
- **After setup.** Provide shortcuts to the roster, chat, network hub and configuration. Honor role and guest restrictions. Opening chat leaves sending to the player. Keep controls reachable on small screens in both styles.

The [first-login guide](../README.md#first-login) explains the player workflow. The [in-game checklist](IN-GAME-TESTS.md) covers setup, upgrades, role restrictions, language and replay.

## Version 0.5.0

GuildLoom uses English in its code, documentation and default interface. German WoW clients (`deDE`) automatically use the German interface. All other clients use English, including when a translation is missing. Both Classic and Modern follow the client language.

- **GL-UI** covers the roster, hover HUD, settings, access management, network hub, messages and keybinding. Test both languages and both styles.
- **GL-TOOLS** covers the English commands `/loom`, `/loomgroup`, `/loomtrade` and `/guildloom access`. Keep `/bund`, `/bundgruppe`, `/bundhandel` and `/guildloom zugang` available for existing users and macros. The offline key generator is `KeyGenerator.html`.
- **GL-ACCESS** continues to apply across languages. Keep credentials, protocol values, saved identifiers and permissions independent of the client language. Preserve network and guild names, character names and player-written text.

## Version 0.4.0

The [access rules](ACCESS.md) and [user guide](../README.md) describe the invite-only guild network. **GL-ACCESS** retired automatic enrollment, public chat channels, GL1 profile imports, `GUILD` relays and forwarding on behalf of other authors. The [in-game checklist](IN-GAME-TESTS.md) covers members, alts and guests.

## Original requirements through 0.3

This archive records the design as of December 30, 2026. The first draft predates the reference review. Later decisions reflect the review and the guilds’ requirements. The sections above supersede the archived access, transport and language requirements.

### Confirmed decisions

- Target WoW Forever 1.60.1, build **71619**, interface **16001**, as reported by the user through `GetBuildInfo()`.
- Use `/bund` for network chat. Never mirror `/g` automatically.
- Name the addon **GuildLoom** and host it at `dennisclausen/guildloom`. The user initially requested a private repository and made it public on December 30, 2026 for guild feedback.
- Send presence through `GUILD` and `WHISPER`. The reference review found that Forever’s public `CHANNEL` addon transport was unreliable. Use native WoW chat for public text.
- Share the full roster of visible online members by default. Each guild needs one reachable reporter. Users can disable sharing and configure fallback contacts when scanning the channel roster misses a peer.
- Both initial guilds play **Horde on EU PvP**. Verify that they can reach each other during live testing.

### Purpose and limits

Guilds should be able to form a network while keeping their WoW memberships and ranks. The initial configuration connects `stories` and `ZDF Fernsehgarten`. Users can choose the number of guilds, their names and the network name.

The addon cannot merge guilds on the server, fetch arbitrary guild rosters or bypass chat, realm or faction rules. Players in other guilds need to report their own presence or have a trusted member of their guild report it. The connection status must make coverage and gaps visible.

### Core features

The 0.2 expansion added more of the reference addon's features, an automatic Horde EU PvP preset, a Modern style matching the supplied charcoal UI, a configurable shortcut for the main window and a simple release process using Conventional Commits, SemVer and traceable requirements. The [feature matrix](FEATURE-MATRIX.md) lists the delivered features and gaps. Full parity remained out of scope for 0.2. The [Git workflow](GIT-WORKFLOW.md) maps requirement IDs to tests.

1. **Guild network setup.** Configure the network name, shared channel and any number of guilds. Provide a preset for the two initial guilds. Keep guild-specific exceptions out of the protocol. All clients must agree on the configuration and account for realm and faction.
2. **Shared chat.** Use a dedicated WoW channel with `/bund`, the native text box, chat links and familiar player interactions. Any future guild-chat relay would require explicit opt-in, loop prevention and clear disclosure to recipients.
3. **Online roster.** Identify characters by name and realm. Show guild, level, class, zone and online, AFK or DND status. Merge local guild data with reports from other guilds. Expire stale presence and remove entries on offline or logout notifications. Show source and age so users can judge coverage.
4. **Compact HUD.** Show an icon, the online count and a warning for missing reports. Default to 60% opacity at rest. Allow the full label and opacity to be set independently. On hover, show the network name and a list with level, class, guild and zone. Left-click opens the roster and right-click opens settings. Support scaling, hiding and moving in Edit Mode while locked during play. Preserve position and preferences across `/reload`.
5. **Main window.** Provide a sensible sort order, search by name, guild or zone and a guild filter. Support whispers and invitations through allowed WoW actions. For large guild networks, render a limited number of rows and allow scrolling.
6. **Two visual styles.** Classic uses Blizzard fonts, tooltip or dialog frames and warm accents. Modern uses flat dark surfaces, clear typography, thin physical-pixel borders and precise scaling. Create original visuals. Apply the selected style consistently to the HUD, windows and settings.
7. **WoW integration.** Include chat integration, slash-command help, a Blizzard Settings category and a practical default HUD position. Playing requires no companion app or external service.

### Transport and data quality

- Use a shared public custom channel for normal chat and an addon prefix on a suitable transport for presence, subject to Forever API support. Separate transport from presentation so client-specific code can change independently.
- Version the protocol. Check packet sizes and contents, assign unique IDs, stagger initial heartbeats, expire stale data, rate-limit traffic and bound queues. Never execute incoming Lua or use `loadstring`.
- The initial proposal covered self-reported presence only. The decision to share entire online guild rosters moved reporter election, optional sharing, bounded atomic transfers and visible freshness into 0.1. A stale report cannot establish complete coverage of a remote guild.
- The sending client supplies guild affiliation. An allowlist and network ID help prevent accidental mixing. Neither proves membership. Channel passwords alone cannot reliably authorize a participant.
- Players without the addon can use public channel chat and may appear in a native guild roster. Document that they cannot report their own presence through GuildLoom.
- Reconnect after login, reload, channel loss and configuration changes. If WoW blocks traffic in an instance, show the restriction and let presence expire normally.
- Avoid automatic guild invitations, unsolicited messages to unrelated players, global chat suppression and automatic forwarding of officer chat.

### Configuration and maintenance

- Use account-wide SavedVariables with a schema version. Fill missing defaults conservatively. Never persist an online state across sessions.
- Allow users to edit guilds, channel, network name, visual style, HUD lock and scale and reset the HUD. Validate the entire configuration before applying it.
- Provide clear German copy and status messages, with a codebase ready for English. Avoid external runtime libraries.
- Keep configuration, client compatibility, protocol, presence model, transport, chat and presentation modular. Track addon and protocol versions independently.
- Use original names, assets, documentation and project history. Reuse reference code only where a license permits it and preserve all required notices. Implement features independently when licensing is unclear.
- Start with a private repository in the connected GitHub account, preserve local Git history, produce a reproducible ZIP with the correct addon folder and run Lua, protocol and presence checks in CI.

### Acceptance criteria

- **Offline checks** cover Lua syntax, malformed and oversized packets, special characters, realm names, presence expiry, duplicate identities, guild allowlists, configuration validation and packet limits.
- **UI checks** cover both styles at different scales, hover transitions, search, scrolling, dragging, locking, settings and `/reload` in the game client. Mocks alone cannot establish rendering quality.
- **Two live clients in different guilds** must join the same channel and exchange messages in both directions. Check level and zone changes, AFK and DND, logout, reload, packet loss, joining and leaving.
- Check local guild members without GuildLoom separately from remote members with the addon. Report gaps in roster coverage.
- Test instances, combat, reloading during combat, realm and faction boundaries and server channel rules on the target client.
- Installation and quick-start instructions must let both guilds join with matching settings. Release packages must exclude credentials and private account data.

### Review and remaining client checks

The [reference review](REFERENCE-REVIEW.md) documents the source comparison. The [implementation notes](IMPLEMENTATION.md) describe the architecture. The build and chat mode were confirmed. The guilds reported a common realm and faction, with actual connectivity still awaiting verification. The original review did not run build 71619. See the [live checklist](IN-GAME-TESTS.md) for the remaining checks.

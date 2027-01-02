# GuildLoom feature matrix and acceptance checks

## Version 1.20.1

| Area | Offline evidence | Live check |
| --- | --- | --- |
| Solo membership | [Owner absence](../tests/solo.lua), [channel recovery](../tests/transport.lua) | Reload on a guildless alt, reconnect two members and check for stale whispers. |
| Invitations | [Issuer status](../tests/guild-join.lua) | Bring the issuer back during the redemption window. Verify a single confirmation. |

## Version 1.20.0

| Area | Offline evidence | Live check |
| --- | --- | --- |
| Chat reader | [Window](../tests/chat-ui.lua), [contacts](../tests/chat-people.lua) | Open from the binding, hub and roster. Verify unread badges, scroll position, filters and Back with two guilds. |
| Channel separation | [Inbox](../tests/chat-inbox.lua), [guild cache](../tests/chat-archive.lua) | Confirm native officer, group and whisper traffic stays private across membership, character and group changes. |
| Chat delivery | [Routes](../tests/chat-actions.lua) | Check numbered channel changes, native sends, a restricted editor and accented two-part names. |
| Direct invitations | [Player menu](../tests/ui.lua), [chat list](../tests/chat-ui.lua) | Invite a character who has no addon. Confirm one party invitation and an unchanged chat editor. |

## Version 1.19.0

| Area | Offline evidence | Live check |
| --- | --- | --- |
| Network ranks | [Rank rules and sync](../tests/ranks.lua), [editor](../tests/rank-ui.lua) | Create a rank, edit its permissions and assign it to a member of another guild. Verify the assignment survives a reload and a WoW guild promotion. |
| Offices and recruitment | [Rank actions](../tests/rank-features.lua), [network hub](../tests/suite-ui.lua) | Assign a title from a permitted main with a low WoW guild rank. Confirm the recipient gains no privileges. Record an application decision with network invitation rights. An actual guild invitation still requires WoW permission. |
| Shared records | [Feature permissions](../tests/rank-features.lua), [record sync](../tests/access-services.lua) | Remove creation rights while a notice is queued. After both clients receive the policy, verify the notice stays local. A reader can still sign up for an event, request a spot or vote when the relevant plugin is available. |
| Plugin access and private records | [Feature permissions](../tests/rank-features.lua) | Revoke and restore a plugin with its window open. Check that the user's previous enable setting and data survive. Verify a read-only ledger keeps existing entries private on the same device. |
| Loot sharing | [Publication permissions](../tests/rank-features.lua), [snapshot sync](../tests/loot-sync.lua) | Grant publication rights without invitation rights. Check the main can publish history and wishlists only for permitted plugins. Verify the alt cannot publish. |

## Version 1.10.0

| Area | Acceptance check |
| --- | --- |
| GL-PLUGINS, GL-UI, GL-TOOLS | One parent, seven child manifests, one ZIP. All seven cards fit in both styles. Search and categories combine. |
| GL-SUITE, GL-COMMUNITY, GL-PRIVACY, GL-ACCESS | Disabled domains disappear and stop syncing. Core chat and calendar survive a core-only login. Alts recover settings. A pending chess result prevents disabling Games. |
| GL-LOOT, GL-BIS, GL-AUTO | Disable Loot during a partial BiS transfer. The receiver requests only the missing chunk. |

## Version 1.9.0

| Area | Offline evidence | Live check |
| --- | --- | --- |
| GL-PLUGINS, GL-UI, GL-SUITE | [Plugin lifecycle](../tests/plugins.lua), [hub](../tests/suite-ui.lua) and [loot windows](../tests/loot-ui.lua) | [EllesmereUI, both styles and missing addons](IN-GAME-TESTS.md#raid-loot-on-190) |
| GL-LOOT, GL-COMMUNITY, GL-TOOLS | [Voting, history and raid filters](../tests/loot-council.lua) | [Native client with a raid](IN-GAME-TESTS.md#raid-loot-on-190) |
| GL-BIS, GL-ACCESS, GL-AUTO, GL-PRIVACY | [Imports and exports](../tests/bis.lua), [officer publications](../tests/loot-sync.lua) | [CSV round trip and two-guild delivery](IN-GAME-TESTS.md#raid-loot-on-190) |

## Version 1.8.0

| Area | Offline evidence | Live check |
| --- | --- | --- |
| GL-ACCESS, GL-WELCOME, GL-PRIVACY | [Reusable keys](../tests/member-key.lua), [guild sign-in](../tests/guild-join.lua), [access controls](../tests/access-ui.lua) and [welcome](../tests/welcome.lua) | [Two guilds, private keys and public markers](IN-GAME-TESTS.md#guild-access-and-standings-on-180) |
| GL-AUTO, GL-TOOLS, GL-UI | [Chat](../tests/chat-input.lua), [transport](../tests/transport.lua) and [profile restoration](../tests/profile-ui.lua) | [Switching to guildless alts](IN-GAME-TESTS.md#guild-access-and-standings-on-180) |
| GL-SUITE, GL-TOOLS, GL-PRIVACY, GL-UI | [Standings](../tests/chess-standings.lua) and [saved profiles](../scripts/check-upgrade.lua) | [Shared scores and filtering](IN-GAME-TESTS.md#guild-access-and-standings-on-180) |

## Version 1.7.0

| Area | Offline evidence | Live check |
| --- | --- | --- |
| GL-COMMUNITY, GL-TOOLS, GL-UI | [Picker tests](../tests/event-picker.lua) cover both styles, dates, custom times and meeting presets. [Upgrade checks](../scripts/check-upgrade.lua) exercise older viewers. | [UTC scheduling and sign-ups](IN-GAME-TESTS.md#event-planning-and-chess-on-170) |
| GL-ACCESS, GL-PRIVACY, GL-SUITE, GL-UI | [Chess rules](../tests/chess.lua) and [two-client matches](../tests/chess-match.lua) cover legal turns, clocks, reconnection limits and ratings. | [Chess in raid breaks](IN-GAME-TESTS.md#event-planning-and-chess-on-170) |

## Version 1.1.0

| Area | Offline evidence | Live check |
| --- | --- | --- |
| GL-ACCESS, GL-WELCOME, GL-PRIVACY, GL-UI | [Wizard tests](../tests/welcome.lua) cover explicit start, sampling boundaries, cancellation, acceptance, masking, save boundaries and rotation | [Test key setup](IN-GAME-TESTS.md#master-key-setup-on-110) in both styles, including external paste and the mouse option |

## Version 1.0.0

| Area | Offline evidence | Live check |
| --- | --- | --- |
| Join, upgrade and access | [Login](../tests/access.lua), [guide](../tests/welcome.lua), [past releases](../scripts/check-upgrade.lua) | Try a fresh main, guildless alt and guest on two real accounts |
| Online roster and alerts | [Authenticated load](../scripts/closed-benchmark.lua), [guest and officer cases](../tests/officer-sync.lua) | Confirm coverage, zone visibility and playback in both guilds |
| Editor, roster and settings | [Chat guard](../tests/chatguard.lua), [transport](../tests/transport.lua), [UI](../tests/ui.lua) | Compare Classic and Modern with the player's chat addons and original monitor scale |
| Hub and privacy | [Delivery](../tests/access-services.lua), [query cost](../scripts/hub-benchmark.lua) | Check invitations, reconnects and muted categories |

## Version 0.8.0

| Requirement | Behavior | What to verify |
| --- | --- | --- |
| GL-OFFI | Fresh guild officer arrivals play one spoken cue. | Verify silent baselines, coalescing, preview, saved mute and native sound effects. |
| GL-ACCESS, GL-PRIVACY | Authorized members can receive a yes/no officer marker. | Check both guilds, old clients, guest isolation, zone privacy and the independent local toggle. |

## Version 0.7.0

| Requirement | Behavior | What to verify |
| --- | --- | --- |
| GL-EMOJI | Messages in network, trade and group finder chat display 32 local emoji. | Check the picker, typing, Unicode, channel changes, item links, opt-out and text-only history. |
| GL-UI, GL-TOOLS | Both themes offer the roster smiley, native editor shortcut and `/guildloom emoji`. | Verify English and German on left- and right-aligned chat tabs. Confirm the player still sends with Enter. |

## Version 0.5.0

| Requirement | Behavior | What to verify |
| --- | --- | --- |
| GL-UI | English is the default. German WoW clients (`deDE`) use German automatically. Missing translations fall back to English. | Compare Classic and Modern across languages. Check the HUD, roster, access screens, network hub, messages, settings and keybinding. |
| GL-TOOLS | `/loom`, `/loomgroup`, `/loomtrade` and `/guildloom access` provide English commands. The offline key generator is `KeyGenerator.html`. | Check that `/bund`, `/bundgruppe`, `/bundhandel` and `/guildloom zugang` still work. |
| GL-ACCESS | Client language has no bearing on account access. | Verify that a language change preserves credentials, guild and network names, player content and alt access. Check communication between English and German clients. |

## Version 0.4.0

The [access rules](ACCESS.md) and [user guide](../README.md) describe the invite-only guild network. **GL-ACCESS** retired automatic enrollment, public channels, GL1 profile imports, `GUILD` relays and forwarding on behalf of other authors. The [in-game checklist](IN-GAME-TESTS.md) covers members, alts and guests.

## Version 0.3.0 archive

Applications, decision notes and ledger entries became local in 0.3. The 0.2 archive below describes their earlier behavior. For current instructions, use the [user guide](../README.md) and [client checklist](IN-GAME-TESTS.md).

| Requirement | Added in 0.3.0 | Test coverage |
| --- | --- | --- |
| GL-AUTO | Compact rosters, incremental updates and targeted resync | `tests/transport.lua`, `scripts/benchmark.lua` |
| GL-PRIVACY | Per-guild controls for sending and receiving, local administration and private notes | `tests/services.lua`, `tests/features.lua`, `tests/network.lua` |
| GL-UI | Balanced representation in the hover list, right-click actions, favorites, mains and alts, filters and sorting | `tests/ui.lua` |
| GL-COMMUNITY | Group listings, requests, raid events, RSVPs, polls and application filters | `tests/features.lua`, `tests/suite-ui.lua` |
| GL-TOOLS | Profiles, chat tab selection, diagnostics, activity, recipe scans and optional location reports | `tests/network.lua`, `tests/network-ui.lua` |

## Version 0.2.0 archive

As of December 30, 2026, the implementation was ready for review. **Live testing with multiple clients remained open.** The target was Forever 1.60.1, build 71619, interface 16001. The first guild network connected `stories` and `ZDF Fernsehgarten` on Horde EU PvP.

Offline checks covered logic and simulated interactions. Server delivery, rendering, WoW secret values, protected actions and multi-client behavior still required testing in the game. The [test results](TEST-RESULTS.md) apply only to the versions and commits identified there.

GuildLoom was implemented independently. The [reference review](REFERENCE-REVIEW.md) documents the comparison with Olympus 1.6.8 at commit `d1b404ebe9b3af76591da80aa5f12e35426916f5`. Shared feature names do not establish parity with the full reference suite.

### Shared foundation in 0.2

| Requirement | Implementation | Limits and manual checks | Code and tests |
| --- | --- | --- | --- |
| **GL-AUTO** · Startup without a contact list | Common defaults, automatic channel joining, bounded peer discovery and mutual handshakes. Peers elect and replace reporters and connection partners. Contacts serve as a fallback. | Each guild needs a reachable GuildLoom client. Server limits apply. Check discovery without contacts, handover after logout and reconnection. | `Transport.lua`, `tests/transport.lua` |
| Shared chat | `/bund` opens native input. Enter sends the message. GuildLoom keeps the draft while the channel connects. | Check chat links, input focus and delivery in both directions. No automatic `/g` relay or visible protocol messages from timers. | `Transport.lua`, `Bootstrap.lua`, `tests/transport.lua`, `tests/bootstrap.lua` |
| Online roster | Merge local online guild members with remote reports. Show level, class, zone and status. Support search, guild filters and whispers. | There is no API for arbitrary remote guild rosters. Missing reports and reports at least 180 seconds old count as stale. A `?` signals unknown coverage. | `Model.lua`, `Transport.lua`, `UI.lua`, `tests/run.lua`, `tests/transport.lua`, `tests/ui.lua` |
| **GL-SUITE** · Persistent shared entries | Versioned records store author, guild, source, revision and deletion markers. Transfers and catch-up sync over `GUILD` and `WHISPER` have size limits. | A remote report cannot grant WoW privileges. A saved record may still be missing on other clients. Test a third client joining late and reloading. | `Features.lua`, `Services.lua`, `tests/services.lua`, `tests/suite-ui.lua` |
| **GL-UI** · HUD and styles | Choose minimap anchoring or a free position, lock, scale and hover. Classic and Modern support class colors. Modern uses charcoal panels, thin black borders, compact sans-serif text and cyan accents. | Check fonts, edges, long names, screen boundaries and scaling in WoW. The 0.2 hover list showed up to 14 players. The full window supported scrolling. | `Core.lua`, `UI.lua`, `SuiteUI.lua`, `tests/ui.lua`, `tests/suite-ui.lua` |
| **GL-KEY** · Keybinding | Bind the main roster window under AddOns → GuildLoom. The addon assigns no default key. | Check the menu entry, binding conflicts and toggling in the client. | `Bindings.xml`, `Bootstrap.lua`, `tests/bootstrap.lua` |

### Six requested areas in 0.2

These checks describe the original release. See [version 1.19.0](#version-1190) for current network permissions.

| Area | Available workflow | Limits | Offline coverage |
| --- | --- | --- | --- |
| Roles and offices | The local guild master assigns custom office titles. Entries show player, title, author, guild and source. Authors can edit and delete their entries. | Offices leave WoW ranks intact. Remote titles grant no rights over other guilds. No royal, religious or author-specific privileges. | `tests/suite-ui.lua` covers the form, edits, WoW permissions and read-only remote entries. `tests/services.lua` covers provenance and remote claims. |
| Chat rooms | Network, group finder and trade chat use standard channels, native input and local history that users can copy. Officer chat stays within the player's own guild. | No privileged network-wide whisper rooms. Public channels lack confidentiality. A remote claim of officer status cannot unlock local officer chat. | `tests/suite-ui.lua` covers opening rooms. Native channel and history behavior require live testing. |
| Recruitment | Apply or use guild invite permissions to add a candidate to your guild. View, accept, decline or withdraw an application. Sending an invite takes a separate click and rechecks WoW permissions. | No automated JOIN whisper queue, mass outreach or recruiter handoff. Accepting an application never sends an invite automatically. WoW determines whether a player joins. | `tests/suite-ui.lua` covers forms, separate decisions and invitations, and permission checks. |
| Finances | Guild ranks 0 and 1 can record income and expenses down to the copper. Review known entries and balances, correct mistakes with reversals and copy CSV data. | Remote ledgers display their source and remain read-only. No verified bank balance, trade or mail tracking, dues collection or gold transfers. | `tests/suite-ui.lua` covers amounts, invalid input and CSV. `tests/services.lua` covers stored revisions and provenance. |
| Map | Group fresh reports by zone. View and copy names, guilds and levels. Open the world map and resolve known zones through the client’s map catalog. | No live pins, coordinates, layer data, leader markers or invented zone centers. Unresolved zones remain text. The map may stay on its current view. | `tests/suite-ui.lua` uses fresh roster data and a native map ID. Model and transport tests cover freshness. |
| Games | Play local tic-tac-toe or network chess with optional clocks. Inspect chess Elo in My profile. | No tournaments, spectators or stakes. | `tests/suite-ui.lua`, `tests/chess.lua` and `tests/chess-match.lua`. |

### Other workflows in 0.2

| Area | Available workflow | Limits |
| --- | --- | --- |
| Notice board | Publish notices, edit and delete your own entries, inspect the source and author and copy details. | No privileged global announcements, sanctions or automatic raid warnings. |
| Events | Pick UTC invite and pull times with an editable meeting point. Edit, sign up or invite manually. | No native calendar integration, local time conversion or automatic reminders. |
| Crafting | Post professions, offers and requests. Manage your own listings. | No automatic recipe or skill scans, order acceptance, escrow, fees or payments. |
| Network hub | Nine tabs with search, virtualized lists, details, forms, error messages and copyable exports. Both styles scale down on small screens. | Mock UI tests cannot verify native rendering. Controller and third-party chat addon compatibility remained unverified. |

`tests/suite-ui.lua` exercises these workflows through the actual Features and Activities APIs. A test mapping documents coverage. Check the recorded run for the release commit before reporting a pass.

### Reference features outside the 0.2 scope

| Reference area | GuildLoom 0.2 status |
| --- | --- |
| Census statistics for race, professions and inactivity, persistent player profiles | Online roster only. |
| Linked alts and verified player identity | Unavailable. |
| Role-specific whisper rooms, per-room mutes and chat addon integration | Standard topic channels and native officer chat within the player's own guild only. |
| Recruiter handoff, invitation rankings, observed join statistics and recruiting profiles | Application list and individual WoW invites only. |
| Dues, treasury rankings, bank, trade and mail snapshots, fee models | Manual ledger only. |
| Group finder board, RSVPs, fixed teams, deployment planning and war room | Events and notice board only. |
| Polls, moderation records, warnings and courts | Unavailable. |
| Sightings, Wanted/Slayer, continuous searches and layer switching | The roster reports zones. It does not measure player positions. |
| Portrait frames, nameplate badges, honors and profile effects | Original Classic and Modern UI without these extensions or reference assets. |
| Multiplayer arena, duel tournaments, Farkle/Bones, lottery and spectators | Local tic-tac-toe and head-to-head chess only. |
| Discord verification, external web aggregator and private editor | Outside the project. GuildLoom has no hidden dependency on these services. |

The review used the [Olympus README](https://github.com/dnl-gentile/olympus-addon/blob/d1b404ebe9b3af76591da80aa5f12e35426916f5/README.md), [ChatRooms](https://github.com/dnl-gentile/olympus-addon/blob/d1b404ebe9b3af76591da80aa5f12e35426916f5/Olympus/ChatRooms.lua), [Treasury](https://github.com/dnl-gentile/olympus-addon/blob/d1b404ebe9b3af76591da80aa5f12e35426916f5/Olympus/Treasury.lua) and [arena UI](https://github.com/dnl-gentile/olympus-addon/blob/d1b404ebe9b3af76591da80aa5f12e35426916f5/Olympus_Arena/PagesPlayer.lua) at the reviewed commit. GuildLoom excludes the reference artwork, named individuals and special community privileges.

### Acceptance and traceability for 0.2

Live acceptance required at least two real accounts from the initial guilds and a third client joining later. The checklist covered automatic discovery without contacts, native chat, reporter handover, reconnects, instances, data age, persistence after reload, local and remote editing rights, all forms, native invitations, ledger export, map resolution, game completion, both styles, minimap anchoring and keybindings. Unchecked items remained open.

**GL-AUTO**, **GL-SUITE**, **GL-UI** and **GL-KEY** connect requirements to implementation files and tests. The pull request records commit hashes and observed test runs. Commit messages use the `Refs:` trailer. The [Git workflow](GIT-WORKFLOW.md) describes the path from a feature branch through review and merge into `main` to the `v0.2.0` tag and one ZIP. See the [in-game checklist](IN-GAME-TESTS.md) for outstanding live checks.

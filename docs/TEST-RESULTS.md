# 1.22.2 test results

- Both Lua 5.1 suites passed 7,395 counted checks per language from source and again from the extracted ZIP. All 95 packaged files matched. Static checks covered 144 Lua files and 1,504 translation pairs. The offline key generator and emoji checks passed.
- [HUD](../tests/ui.lua), [arrival](../tests/officer-sync.lua), [roll display](../tests/rolls-hud.lua) and [native popup](../tests/rolls-windows.lua) tests verified the missing-report indicator, favorites, animation, compact rows, pointer stability and native fallback. All 34 mixed-version scenarios passed across 17 releases including 1.22.1. Closed network, roster and hub simulations passed.
- The offline renderer reported no layout warnings in 80 previews across four themes and two languages. Ten German Classic PNGs matched the same scenes rendered with the 1.22.1 code byte for byte. The previews use sample players and placeholder item art. [Live verification on build 71619](IN-GAME-TESTS.md#modern-hud-on-1222) is pending.

# 1.22.1 test results

- Both Lua 5.1 suites passed 7,364 counted checks per language from source and again from the extracted ZIP. All 95 packaged files matched. Static checks covered 144 Lua files and 1,504 translation pairs. The offline key generator and emoji checks passed.
- [Native popup tests](../tests/rolls-windows.lua) passed 26 checks in Lua 5.1 and Fengari. Cases include identical items, scrolling, reuse, protected and forbidden controls, partial input changes, rejected actions, preview, gamepad, transmog and plugin shutdown.
- Thirty-two mixed-version cases passed across 16 releases including 1.22.0. Closed network, roster and hub simulations passed. Eight offline settings previews reported no layout warnings. [In-game testing](IN-GAME-TESTS.md#single-roll-display-on-1221) remains pending.

# 1.22.0 test results

- Both native Lua 5.1 suites passed 7,338 counted checks per language from source and again from the extracted release ZIP. All 94 installation files matched the workspace. Static checks covered 142 Lua files and 1,503 localization pairs. The offline key generator and emoji checks passed.
- [Native](../tests/rolls-native.lua), [HUD](../tests/rolls-hud.lua), [sync](../tests/rolls-sync.lua) and [journal](../tests/rolls-journal.lua) tests contributed 353 checks per run. They cover delayed outcomes, two identical drops, a cancelled confirmation, free rolls, opt-in and withdrawal, character changes, receipt deduplication and experimental modules running independently.
- Thirty mixed-version cases passed across 15 GL4 releases. Closed network, roster and hub simulations passed. The journal and settings were previewed with simulated clients. [Live verification on build 71619](IN-GAME-TESTS.md#loot-rolls-on-1220) is pending.

# 1.21.1 local test results

- Both Lua 5.1 suites passed 6,985 counted checks each from source and again from the extracted ZIP. All 86 installation files matched the workspace. Static checks covered 131 Lua files and 1,437 localization pairs. Offline previews of the plugin manager reported no layout warnings in either language across four themes.
- [Adapter tests](../tests/loot-council.lua) verify zero native RCLootCouncil access before opt-in. [Sync tests](../tests/loot-sync.lua) verify that a default-off client ignores offers without requesting or storing history, then catches up after activation. [Plugin tests](../tests/plugins.lua) cover saved data and the EllesmereUI toggle.
- Thirty mixed-version upgrade cases passed. Six additional 1.21.0 simulations covered default, explicit-on and explicit-off settings in both locales. A stored award, grouping preference and automatic sharing consent survived. Only a previously explicit opt-in started Loot on login. A guildless alt inherited the switch without becoming a publisher.
- [Live checks on Forever build 71619](IN-GAME-TESTS.md#experimental-loot-on-1211) remain pending.

# 1.21.0 test results

- Both Lua 5.1 suites passed 6,961 counted checks each from source and again from the extracted Forever ZIP. All 86 installation files matched the workspace. Static checks covered 131 Lua files, 1,436 localization pairs, version metadata, key bindings and emoji sprites. The offline key generator test passed.
- [Sync](../tests/loot-sync.lua) covers confirmed destinations, late joins, mixed transfer formats, interrupted updates, plugin and rank changes, guildless alts, withdrawal, network isolation and 1,000-row histories. Oversized histories now keep the newest complete rows within the 144 KiB limit. Another drop during a running transfer reached the receiving client without duplicates.
- [RCLootCouncil](../tests/loot-council.lua) covers sparse raid slots, deferred combat cleanup, failed native APIs, foreign columns, stale callbacks and re-enabling. [Tracking](../tests/raid-tracker.lua) and [reports](../tests/loot-insights.lua) cover ambiguous schedules, overlapping teams, mixed-language instances, real recipients, chained main links, local attendance and tooltip opt-out. The six loot and BiS suites passed 567 checks per run.
- Forty simulated views covered history, sharing confirmation, four-raid statistics, reports and RCLootCouncil settings in both locales across four themes. There were no remaining layout warnings. These are offline previews with synthetic data.
- The upgrade check passed both host directions for 14 versions from 0.4.0 through 1.20.1. The 13-client, 1,000-character simulation reached a complete roster in 127 simulated seconds. [Live verification on build 71619](IN-GAME-TESTS.md#raid-loot-on-1210) remains pending.

# 1.20.1 test results

The [solo simulation](../tests/solo.lua) runs production login, transport and plugin code with simulated WoW APIs. The member plays on Forever EU PvP, Horde, with a saved contact in another guild. The table counts outgoing addon whispers to the absent owner over 315 simulated seconds. WoW determines which, if any, produce a visible error.

| Version | Normal solo login | Saved offline contact after reload | Disconnect without notice | Logout with stale channel row |
| --- | ---: | ---: | ---: | ---: |
| 1.7.0 | 0 | 23 | 10 | 21 |
| 1.8.0, 1.14.2, 1.17.0, 1.18.0 | 0 | 2 | 10 | 11 |
| 1.20.0 | 0 | 2 | 11 | 11 |
| 1.20.1 | 0 | 0 | 0 | 0 |

The [transport tests](../tests/transport.lua) also cover a stale row at initial login, when no departure has been observed. That row still gets an initial probe and one retry in the same interval. [Invitation tests](../tests/guild-join.lua) cover a known offline issuer, a late return and an issuer outside the local guild roster.

Review uncovered a reconnect failure when both clients briefly saw only themselves. After the fix, the two clients reconnected automatically without a new join notification. A separate simulation kept a stale row visible for 625 seconds after an explicit leave without sending another request. A real join restored the route.

Both Lua 5.1 suites passed 6,794 counted checks each on source and on the extracted release ZIP. All 84 runtime files matched the workspace. Mixed-version tests passed in both directions for 13 older releases, including 1.20.0. The 13-client simulation reached a complete 1,000-character roster in 127 simulated seconds. [Live verification](IN-GAME-TESTS.md#solo-membership) remains pending.

# 1.20.0 test results

- The English and German suites each passed 6,743 counted checks in Lua 5.1 from source and again from the extracted Forever ZIP. All 84 files across the core and eight plugins matched the workspace. Static checks covered 126 Lua files, 1,405 localization pairs, bindings, version metadata and the emoji atlas. The offline key generator check passed.
- [Reader controls](../tests/chat-ui.lua), [inbox](../tests/chat-inbox.lua), [native actions](../tests/chat-actions.lua), [guild cache](../tests/chat-archive.lua) and [people](../tests/chat-people.lua) cover eight destinations. Review found a copy dialog that could retain private text after leaving a group or guild. View invalidation now works with or without a draft. Tests cover new arrivals behind that dialog, restricted edit values, lost group events, channel renumbering and changes between mouse-down and click.
- 48 standard and 16 additional upgrade scenarios passed. Eight mixed extracted ZIP cases covered upgrading from 1.18.0 and the local 1.19.0 build in both host directions and locales. They checked access, custom rank delivery, a guildless alt, per-character network history and exclusion of native guild chat from saved history.
- Offline rendering reported no layout warnings in 40 reader views across four themes and both languages. The 13-client, 1,000-character simulation reached a complete roster in 127 simulated seconds. Neither result establishes live behavior.
- [Live verification on Forever build 71619](IN-GAME-TESTS.md#chat-and-direct-invitations-on-1200) is pending for both the new reader and the [rank system](IN-GAME-TESTS.md#network-ranks-on-1190). This release bundles both changes for users upgrading directly from 1.18.0.

# 1.19.0 test results

- Both Lua 5.1 suites passed 6,475 counted checks per locale from source and again from the extracted Forever ZIP. All 79 files in the core and eight plugins matched the workspace. Static checks covered 116 Lua files, 1,366 English and German localization pairs, TOCs, bindings and emoji. The offline key generator test passed.
- [Network ranks](../tests/ranks.lua) exercised a low WoW guild rank on the owner, custom permissions across two guilds, delegate hierarchy and owner confirmation, alt inheritance, compatibility grants, lost transfers and persistence. [Feature checks](../tests/rank-features.lua) covered publication, action and plugin permissions. [UI checks](../tests/rank-ui.lua) used the actual menu controls. Review caught hidden roster entries appearing in the member selector and a missed retry when an entire transfer was lost. Both cases have regression coverage.
- 48 standard and 16 additional [upgrade cases](../scripts/check-upgrade.lua) passed. The 1.17.0 and 1.18.0 cases include revoking a previous officer grant after upgrading through a guildless alt. Four mixed 1.18.0/1.19.0 extracted ZIP cases covered both owner directions and languages, recipe sharing, membership identity, a newly assigned rank and an alt round trip. The authenticated 13-client, 1,000-character simulation reached a complete roster in 127 simulated seconds.
- Offline rendering reported no layout warnings for 80 rank views and 32 roster, tooltip, profile and settings views across four themes and both languages. These previews use simulated clients and example data. [Live verification on Forever build 71619](IN-GAME-TESTS.md#network-ranks-on-1190) is pending.

# 1.18.0 test results

- Both Lua 5.1 suites passed 6,234 counted checks per locale from source and again from the extracted Forever ZIP. All 76 files across the core and eight plugins matched the workspace. Static checks covered 110 Lua files, 1,274 English and German localization pairs, TOCs, bindings and emoji.
- The [directory fixture](../tests/craft-directory.lua) used three authenticated characters in two guilds. It verified multiword matches, umlauts, profile changes, deduplication, quality filters, scoped replacement and withdrawal, plus a separate 1,010-batch ordering check. [Navigation](../tests/plugin-navigation.lua) covered search, whisper, preview and withdrawal without an active scan. [Delivery](../tests/access-services.lua) covered guild changes, muting, replay and original recipients.
- 46 standard and 16 additional upgrade scenarios passed, including 1.17.0 as owner and officer with saved recipes. Four mixed 1.17.0/1.18.0 extracted ZIP cases covered both languages, old and new recipe delivery, existing identity, alt and main. The 13-client, 1,000-character simulation reached a complete roster in 127 simulated seconds.
- An offline rendering check reported no layout warnings in 48 views across four themes and both languages. A synthetic Lua 5.1 directory with 40,000 recipe rows took about 12 ms for a broad follow-up search on the local machine after indexing. First indexing and sort changes cost more. Neither figure nor preview measures live client performance.
- [Live verification on Forever build 71619](IN-GAME-TESTS.md#crafting-on-1180) is pending, including profession API coverage and item quality delivery.

# 1.17.0 test results

- The English and German suites each passed 5,855 counted checks on Lua 5.1, from source and again from the extracted Forever ZIP. All 75 files in the core and eight plugins matched the workspace. Static checks covered the TOCs, 107 Lua files, 1,252 English and German localization pairs, bindings and emoji.
- [Discovery](../tests/discovery.lua), [policy](../tests/guild-policy.lua) and [marker](../tests/guild-join.lua) tests covered ordinary guild members assisting while officers were offline, explicit choices, pinned networks, lapsed permissions and blocks. Review found and fixed delegation without a known block list and missing assistance after automatic marker enrollment.
- [Login effects](../tests/officer-sync.lua) and [settings](../tests/ui.lua) covered first reports, reporter changes, expiry, grouped logins, separate audio and visual controls and cleanup of the animation update handler. All four theme previews use simulated clients. The gold line distinguishes a missing update from a real zero.
- 44 standard upgrade scenarios, 16 additional scenarios from 1.10.0 through 1.14.2 and four mixed 1.16.0/1.17.0 extracted ZIP tests passed. Returning via a guildless alt retained the account and profile. The 13-client, 1,000-character simulation reached a complete roster in 127 simulated seconds.
- [Live verification on Forever build 71619](IN-GAME-TESTS.md#guild-assistance-and-arrivals-on-1170) is pending.

# 1.16.0 test results

- [Discovery](../tests/discovery.lua) and [pinned guilds](../tests/guild-join.lua) covered choosing a network, two issuers, private delivery, retries, stale offers, membership changes and a partner officer. The full UI fixture clicked through to the correct account. The guild broadcast contained only a request nonce.
- [Policy](../tests/guild-policy.lua) and [onboarding](../tests/onboarding-ui.lua) covered 32 guilds, out-of-order delivery, officer permissions, suspended and restored mains, guildless alts, retained sharing exceptions, and member, guest and personal invitations issued before a list edit. Review fixes kept local titles out of invitations and key rotation, displayed the paused state immediately and kept maximum-length offers within the packet limit.
- Both locales passed the Lua 5.1 suite on the implementation. All 42 historical upgrade scenarios passed, including 1.15.0 as owner and officer. The largest roster simulation reached 1,000 characters in 127 simulated seconds. We also tested four mixed-client scenarios with the extracted 1.15.0 and 1.16.0 releases. Credentials, the chat label, profile and theme survived switching to a guildless alt and back.
- The package contains 74 files across the main addon and eight bundled plugins. All matched the source files. The locale check matched 1,239 English keys to German translations. The offline renderer reported no layout warnings in 32 previews covering join offers, creation, guild management and invitations. Native fonts and chat restrictions require [live verification on build 71619](IN-GAME-TESTS.md#network-setup-on-1160).

# 1.15.0 test results

- Native Lua 5.1 passed 5,686 checks per locale in English and German, from source and again from the extracted Forever ZIP. All 73 files in the core addon and eight plugins matched the workspace. The 40 historical upgrade cases and the roster and hub benchmarks passed.
- [Roster and settings](../tests/ui.lua) and [welcome guide](../tests/welcome.lua) covered swatch selection, live palette changes, cancellation, retained layout, the missing-report explanation and recycled roster rows. The review caught and corrected a stale close-button font size and a narrow German scale caption. Seventy-two offline views across four themes and both languages produced no layout warnings. These previews use mock frames and approximate the Classic font and native tooltip.
- [Access](../tests/access.lua) and [transport](../tests/transport.lua) covered guest permissions, alts, stale or malformed versions, blocked sharing and retries. The [largest simulation](../scripts/closed-benchmark.lua) delivered all 156 directed reports once each among 13 clients in two 500-member guilds over five simulated minutes. The first complete roster took 127 simulated seconds, the same as in 1.14.2.
- Four additional offline scenarios used both extracted 1.14.2 and 1.15.0 ZIPs, alternating the host in both locales. The old client appeared with an unknown version. After upgrading, both peers reported 1.15.0. The profile and saved theme survived switching to a guildless alt and back.
- [In-game verification on Forever build 71619](IN-GAME-TESTS.md#themes-and-roster-on-1150) is pending.

# 1.14.2 test results

- Lua 5.1 passed 5,621 checks per locale from source. All 73 files in the Forever ZIP matched the workspace. The 40 historical upgrade cases and the roster and hub benchmarks passed.
- [Privat setup](../tests/private-chat.lua) and [chat routing](../tests/chat-windows.lua) passed 72 checks. These cover the native dock, inactive tabs, previous editor and draft, existing detached windows, repeated setup, missing slots, combat and subscription failures.
- [Plugin navigation](../tests/plugin-navigation.lua), [chess](../tests/chess-match.lua) and [standings](../tests/chess-standings.lua) passed 251 checks. Opening the lobby with no opponents, returning to Games, filtering and scrolling history, switching plugins and loading an older Games folder were covered. Twelve offline previews of Games, Events and the notice board in both styles and languages produced no layout warnings.
- Four simulated upgrades from 1.14.1 to the extracted 1.14.2 package retained the chat destination, custom label, chess rating and Games preference on a guildless alt. Reusing an existing detached window preserved its position. Both mixed installs with the 1.14.1 Games folder opened chess.
- [In-game verification on Forever build 71619](IN-GAME-TESTS.md#privat-and-games-on-1142) is pending.

# 1.14.1 test results

- The new package name is `GuildLoom-1.14.1-forever.zip`. An isolated run of [WowUp 2.26.0's GitHub asset selection methods](https://github.com/WowUp/WowUp/blob/v2.26.0/wowup-electron/app/services/addon-providers/github-addon-provider.ts#L290-L330) matched the new ZIP for Forever, rejected the old unsuffixed name, picked a simulated later patch and skipped a draft. The test used the local package filename with GitHub release data and simple collection helpers.
- The extracted archive contains the same 73 files as 1.14.0. Only the version string in Core and the nine manifests changed. All files matched the workspace. Native Lua 5.1 passed 5,592 checks per language in English and German from source and again from the extracted ZIP. The 40 historical upgrade cases and the roster and hub benchmarks passed.
- [Desktop installation and automatic updating](IN-GAME-TESTS.md#wowup-on-1141) in the actual WowUp app and live checks on Forever build 71619 remain pending.

# 1.14.0 test results

Lua 5.1 passed 5,592 checks per language in English and German from source and again from the extracted ZIP. All 73 packaged files matched. Static checks covered 101 Lua files, all nine manifests, 1,192 translations and 32 emoji. The 40 historical upgrade cases, offline key generator and roster and hub benchmarks passed.

- [Feedback access](../tests/access-feedback.lua) passed 27 checks. These cover assignment and reset, owner-only authority, officer and guest restrictions, account persistence, blocking, backpressure, retries and both layouts.
- [Feedback delivery](../tests/feedback-delivery.lua) passed 32 checks. Three simulated players verified recipient-only delivery, owner absence, account alts, stale approvals, rejection of diagnostic attachments, stopped submissions and the order of updates during reconnection.
- [Inbox and forms](../tests/inbox-ui.lua) passed 326 checks. Reviewed the recipient name, explicit resubmission, draft retention and clearing the inbox after revocation in both languages and styles. Sixteen offline previews of four views across the styles and locales produced no layout warnings.
- 30 additional mixed-version checks ran against the 1.13.0 release with the new source and again with the extracted ZIP. Reverting to the older addon did not send a pending delegated suggestion to the owner. Reinstalling the current version resumed delivery to the intended contact. The 51 older 1.12.0 compatibility checks also passed.

[Live tests on Forever build 71619](IN-GAME-TESTS.md#feedback-recipient-on-1140) remain pending. The simulated sessions cannot verify actual WoW whisper delivery or rendering.

# 1.13.0 test results

Lua 5.1 passed 5,419 checks per language in English and German from source and again from the extracted ZIP. All 73 packaged files matched. Static checks covered 99 Lua files, all nine manifests, 1,183 translations and 32 emoji. The 40 historical upgrade cases and the roster and hub benchmarks passed.

- [Suggestions](../tests/suggestions.lua) passed 22 checks including delivery, UTF-8 limits, receipt identity, role enforcement, text-only payloads and preservation of old bug titles. All 59 [network report checks](../tests/network-reports.lua) also passed.
- [Inbox and form](../tests/inbox-ui.lua) passed 212 checks including separate drafts, slash commands, filtering before pagination, owner notes, deletion confirmation and account opt-out. Twenty offline previews covered English and German in both Classic and Modern.
- 51 additional mixed-version checks ran against the 1.12.0 release with the new source and again with the extracted 1.13.0 ZIP. Verified old pending reports, suggestions sent to older owners, lost receipts and recovery of the category after upgrading.

[Live tests on Forever build 71619](IN-GAME-TESTS.md#suggestions-on-1130) remain pending. Only the game can verify native chat delivery, clipboard shortcuts and rendering.

# 1.12.0 test results

Lua 5.1 passed 5,325 checks per language in English and German from source and again from the extracted ZIP. All 73 packaged files matched. The JavaScript Lua runner passed both locales. Checks covered 98 Lua files, all nine manifests, 1,166 translations, 32 emoji and the offline key generator. The 40 historical upgrade cases and the roster and hub benchmarks passed.

- [Network reports](../tests/network-reports.lua) passed 59 checks. A maximum-size report with UTF-8 content arrived once despite a lost receipt and character change. Unverified recipients, officers, malformed text, incorrect channels, blocked senders, duplicate chunks, incorrect content, expired submissions and disabled routes were covered.
- [Inbox and form](../tests/inbox-ui.lua) passed 140 checks. [Local viewer](../tests/report-ui.lua) passed 104. Both languages and styles, small screens, review before sending, preserving selections, canceling pending delivery and clearing on access loss were covered. Twelve offline previews of three views across the styles and locales had no layout warnings.
- [Local observer](../tests/reports.lua) passed 44 checks with simulated [WoW errors](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_ScriptErrors/Blizzard_ScriptErrors.lua#L43-L94) and [BugGrabber](https://repos.wowace.com/wow/bug-grabber/trunk/BugGrabber.lua) callbacks. No existing error history is imported.
- Two upgrades from the installed 1.11.0 package preserved the chat label, Privat tab and enabled or disabled Games preference. A guildless alt submitted a report, the main resumed delivery and the owner's selected text included the details without the automatic sender field.

[Live tests on Forever build 71619](IN-GAME-TESTS.md#bug-reports-on-1120) remain pending. Only the game can verify native error handling, transport restrictions, clipboard shortcuts and rendering.

# 1.11.0 test results

Lua 5.1 passed 4,974 checks per language in English and German from source and again from the extracted ZIP. All 67 files matched. Syntax and localization checks covered 89 Lua files and 1,114 translation pairs. All 40 historical upgrade cases and the roster and hub benchmarks passed. Two additional offline upgrades from 1.10.1 verified both saved and empty labels, editing on a guildless alt, an invalid paste, returning to the main and clearing before reload.

- [Window creation](../tests/private-chat.lua) passed 24 checks including movement, reuse, combat and full chat layouts. The adapter follows Forever's [native window creation](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_ChatFrameBase/Mainline/FloatingChatFrame.lua#L706-L754).
- [Routing](../tests/chat-windows.lua) passed 42 checks including late windows, changing slot numbers and additional selections through [WoW channel checkboxes](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_ChatFrameBase/Shared/ChatFrame.lua#L139-L187).
- [Chat style](../tests/chat-style.lua) passed 184 checks. [EllesmereUI chat](../tests/ellesmere.lua) passed 49 checks including simultaneous live display and a reused mirror. A separate local fixture using the 10.2.8 chat engine passed 112 checks.

[Live tests on Forever build 71619](IN-GAME-TESTS.md#chat-windows-and-labels-on-1110) remain pending. Only a live client can verify native placement, persisted WoW layouts, chat restrictions and third-party rendering.

# 1.10.1 test results

The new checks in [profile UI](../tests/profile-ui.lua), [window navigation](../tests/windows.lua) and [EllesmereUI chat](../tests/ellesmere.lua) reproduced a switch that changed the preview but reverted on close. All three passed after the fix. The suites now cover immediate updates in both directions, closing without Save, unrelated drafts, alt logins and the next line in both chat renderers.

Lua 5.1 passed 4,884 checks per language in English and German from source and again from the extracted ZIP. All 66 files matched. Syntax and localization checks covered 86 Lua files and 1,107 translation pairs. All 40 historical upgrade cases and the roster and hub benchmarks passed. Two additional offline upgrades from 1.10.0 verified both previous switch states, a change on a guildless alt and the return to the main.

[Live testing on Forever build 71619](IN-GAME-TESTS.md#chat-display-names-on-1101) remains pending.

# 1.10.0 test results

Lua 5.1 passed 4,867 checks per language in English and German from source and again from a fresh extraction of the ZIP. All 66 files across eight folders matched the sources byte for byte. Static checks covered 86 Lua files, all eight manifests, the binding loader and 1,107 translation pairs. All 40 mixed-version cases through 1.9.0 passed.

- The [plugin manager](../tests/plugins-ui.lua) passed 132 checks, including search, small screens and absent folders. [Navigation](../tests/plugin-navigation.lua) passed 30 checks including a core-only alt, restoring tabs after plugin restart, profession event subscriptions and a preserved BiS draft.
- [Games](../tests/games-plugin.lua) passed 19 checks including pending match results. [Plugin services](../tests/services-plugins.lua) passed 38 checks. [Loot synchronization](../tests/loot-sync.lua) passed 36 checks with a missing BiS packet and a mid-transfer Loot toggle.
- The roster and hub benchmarks passed. The unthrottled roster simulation had no gaps after initial synchronization. The 401-record hub test used one scan each for requests and decisions.

[Live tests on Forever build 71619](IN-GAME-TESTS.md#bundled-plugins-on-1100) remain pending. The previews use a simulated frame renderer. The tests cannot verify native AddOns grouping or optional third-party settings in the running client.

# 1.9.0 test results

Lua 5.1 passed 4,648 checks per language in English and German from source and again from the extracted ZIP. All 53 installed files matched the sources byte for byte. Syntax checks covered 76 Lua files. All 1,088 translation pairs, 38 mixed-version cases through 1.8.0 and the roster and hub benchmarks passed.

- [Plugins](../tests/plugins.lua) and [loot UI](../tests/loot-ui.lua) passed 32 and 228 checks covering module isolation, account switching, both styles, navigation, small screens and publication confirmation. The Classic hub now places long network names beneath the title.
- [RCLootCouncil](../tests/loot-council.lua) passed 40 checks using simulated native callbacks. Raid filtering runs before the 300-record import limit. The priority column follows the BiS switch and live awards keep their native IDs on reimport.
- [That's My BiS](../tests/bis.lua) passed 96 checks covering CSV, raw JSON, malformed input, atomic changes, tooltip hooks and export pagination. [Loot synchronization](../tests/loot-sync.lua) passed 36 checks including a dropped chunk, a late arrival, a disabled route, withdrawals, guest exclusion and switching networks.
- A separate two-client simulation imported 10,000 synthetic wishes locally and rejected that oversized publication. A 2,000-row publication reached one recipient in 103 simulated seconds with 820 chunks and one offer. This measures the test transport with short sample rows. Real delivery also depends on recipient count and WoW throttling.

[Live tests on Forever build 71619](IN-GAME-TESTS.md#raid-loot-on-190) remain pending. The mocks do not validate native RCLootCouncil rendering or award delivery, real item tooltips, EllesmereUI compatibility in combat, third-party website submissions or actual raid load.

# 1.8.0 test results

Lua 5.1 passed over 4,200 checks per language in English and German from source and again from the extracted 46-file ZIP. Syntax checks covered 64 Lua files. All 959 translation pairs, 36 mixed-version checks through 1.7.0 and the roster and hub benchmarks passed. The unthrottled roster simulation had no gaps after initial synchronization. The 1.7.0 upgrade checks include viewing a saved display name and chess rating from a guildless alt.

- [Guild sign-in](../tests/guild-join.lua) passed 53 checks including the designated officer in a second guild, changed guild information, cancellation, rejection and retry. [Reusable keys](../tests/member-key.lua) passed 32 checks including an offline issuer and delayed guild data.
- [Chat](../tests/chat-input.lua) and [transport](../tests/transport.lua) covered switching characters and a missed logout. [Profile UI](../tests/profile-ui.lua) passed 126 checks including the first view on a guildless alt and an intentional reset.
- [Chess standings](../tests/chess-standings.lua) passed 80 checks including three guilds, tied scores, offline rows, character switches, duplicate updates and permission changes.

[Live tests on Forever build 71619](IN-GAME-TESTS.md#guild-access-and-standings-on-180) remain pending. The simulated clients cannot confirm guild information availability, addon whisper delivery, chat errors or actual rendering in WoW.

# 1.7.0 test results

Lua 5.1 passed 3,978 checks per language in English and German, from source and again from the extracted 43-file ZIP. Syntax checks covered 58 Lua files. All 930 translation pairs, 34 mixed-version checks through 1.6.1 and the roster and hub benchmarks passed.

- The [event picker](../tests/event-picker.lua) passed 196 checks covering both styles, both locales, leap day, midnight, presets and edits. The [upgrade fixture](../scripts/check-upgrade.lua) checks that a 1.6.1 viewer sees both times and can respond.
- The [chess rules](../tests/chess.lua) passed 72 checks. The [two-client match suite](../tests/chess-match.lua) passed 118 checks including both board orientations, a dropped final move, simultaneous resignation, a delayed last-second move, revoked sharing and rating persistence across characters. The offline preview used simulated players.

[Live tests on Forever build 71619](IN-GAME-TESTS.md#event-planning-and-chess-on-170) remain pending. The client simulations do not establish live chat restrictions or packet delays in a raid.

# 1.6.1 test results

[Issue #27](https://github.com/dennisclausen/guildloom/issues/27) identified four suites that ran without the Access module. The converted tests passed against an unmodified v1.6.0 archive before removing the fallback paths. Both that baseline and the updated code passed 863 Lua 5.1 checks per language across [transport](../tests/transport.lua), [hub records](../tests/features.lua), [services](../tests/services.lua) and [network](../tests/network.lua).

The transport clients exchange invitations and verify each other. The [policy fixture](../tests/access-fixture.lua) activates real GL4 accounts and supplies controlled peer identities for isolated checks. The [startup test](../tests/bootstrap.lua) verifies that an incomplete installation leaves the network stopped. The [client tests](../tests/access.lua) exercise the full login and invitation flow.

Lua 5.1 passed 3,562 checks per language from source and again from the 38-file ZIP. npm checks covered Lua syntax, 851 English and German translation pairs, emoji assets, both test languages and the offline key generator. All 32 [mixed-version checks](#reproducing-the-gl4-upgrade-checks) passed for releases 0.4.0 through 1.6.0. The roster benchmarks and hub checks passed. The unthrottled roster simulation showed no gaps after initial synchronization. It does not measure live instance limits.

[Live verification on build 71619](IN-GAME-TESTS.md#access-and-upgrades-on-161) remains pending.

# 1.6.0 test results

The [chat tests](../tests/ellesmere.lua) verify a level 6 mage alt with a warrior main. The active speaker supplies both class color and level. The [profile checks](../tests/profile-ui.lua) cover previews, persistence and toggling the option without reconnecting. The extracted ZIP also passed a simulation with the EllesmereUI Chat 10.2.8 engine in both languages and both channel abbreviation modes, with no display name, with both names and with only the display name.

The offline client reproduced the issue in the 1.5.0 ZIP by opening the hub from the roster. Both roots were visible, with controls from the two windows interleaved. The 1.6.0 ZIP left only the hub visible. The renderer checked 44 views across English, German, Classic and Modern with no layout warnings.

The [navigation suite](../tests/windows.lua) passed 179 checks including the full roster → hub → sharing → access path, Back, unsaved drafts, native and standalone settings, blocked handoffs, raised dialogs and access loss. Lua 5.1 passed 3,539 checks in each language from source and again from the extracted 38-file ZIP. Syntax checks, 891 translation keys, 30 mixed-version upgrade cases through 1.5.0 and three 112-check EllesmereUI Chat simulations passed. [Live verification on build 71619](IN-GAME-TESTS.md#window-navigation-on-160) remains pending.

# 1.5.0 test results

The [profile tests](../tests/profiles.lua) cover saving, clearing, switching characters, mixed languages, roster permissions and access roles. Two review findings have regression tests. Blocking a selected alt now removes it from the saved profile and open picker without discarding unsaved text. A clear that exhausts the immediate send retries waits for the next peer verification.

The [interface tests](../tests/profile-ui.lua) cover both styles, both locales, the preview, character selection, search, real whisper targets and stale level data. The [chat tests](../tests/ellesmere.lua) check gray levels, player and item links, guild colors, moderation, unrelated rooms and hidden level values. A separate local simulation of the EllesmereUI Chat 10.2.8 engine passed 112 checks with default profiles and 112 more with a nickname and a level 19 speaker. The offline renderer checked 16 views across both themes and languages.

Lua 5.1 passed 3,298 checks per language from source and again from the 38-file ZIP. Syntax checks covered 49 Lua files. All 889 translation keys, roster and hub benchmarks and 28 mixed-version upgrade cases through 1.4.0 passed. [Live verification on build 71619](IN-GAME-TESTS.md#player-profiles-on-150) remains pending.

# 1.4.0 test results

The [HUD tests](../tests/ui.lua) cover both styles, long network names, a five-digit count, missing reports, an editor already open at login, interrupted moves, a simulated combat pause, lock restoration and persistence across a profile reload. A separate [access test](../tests/access-ui.lua) keeps the HUD hidden for chat-only guests. The implementation uses editor callbacks and mouse events without an update loop.

The offline renderer checked 32 views across both languages and styles, including the compact and full buttons, hover panel, setup and settings. With 12 players, the Modern mock measured 49 × 24 UI units in all three states and 341 × 36 in the full layout. WoW font metrics and user scale may differ.

Lua 5.1 passed 3,135 checks per language from source and again from the extracted 38-file ZIP. The JavaScript test runner, offline generator, 47 Lua syntax checks, 876 translation keys, roster benchmarks and 26 mixed-version upgrades through 1.3.1 passed. The packaged addon also passed the 112-check EllesmereUI chat simulation. [Live verification on build 71619](IN-GAME-TESTS.md#compact-hud-on-140) remains pending.

# 1.3.1 test results

The [display tests](../tests/ellesmere.lua) model a native chat frame and an EllesmereUI mirror. The tests cover the link target, player and item links, timestamp, custom guild RGB, display replacement, optional shortening, unrelated channels, message restrictions and mismatched line IDs.

A separate local Lua 5.1 simulation used the unmodified [EllesmereUI Chat 10.2.8 abbreviation functions](https://github.com/EllesmereGaming/EllesmereUI/blob/v10.2.8/EllesmereUIChat/EllesmereUIChat_Engine.lua#L715-L757) and [display bridge](https://github.com/EllesmereGaming/EllesmereUI/blob/v10.2.8/EllesmereUIChat/EllesmereUIChat_Engine.lua#L1040-L1114) with mocked WoW frames. The 1.3.0 ZIP reproduced **[1]** and **[10]** with the channel color. The 1.3.1 ZIP passed 112 checks across both locales and both letter modes, including **[GF]**, the preset name and a live guild color change. EllesmereUI code is not bundled.

Lua 5.1 passed 3,099 checks per language from source and again using the extracted ZIP. Node tests, the offline generator, 47 Lua syntax checks, 873 translation keys and 24 mixed-version upgrade cases passed. The package contains 38 runtime files. [Live verification](IN-GAME-TESTS.md#ellesmereui-chat-on-131) remains pending.

# 1.3.0 test results

Lua 5.1 passed 3,076 checks per locale from source and again from the extracted ZIP. Node tests, the offline generator, syntax checks for 46 Lua files and 873 translation keys passed. All 22 mixed-version upgrade cases passed, including 1.2.1 with each host role. The package contains 38 runtime files.

The [chat tests](../tests/chat-style.lua) exercise both filter APIs, the [channel name length check](https://github.com/Gethe/wow-ui-source/blob/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac/Interface/AddOns/Blizzard_ChatFrameBase/Mainline/ChatFrameOverrides.lua#L322-L367), [native link formatting](https://github.com/Gethe/wow-ui-source/blob/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac/Interface/AddOns/Blizzard_ChatFrameBase/Mainline/ChatFrameOverrides.lua#L666-L669) and [edit box insets](https://github.com/Gethe/wow-ui-source/blob/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac/Interface/AddOns/Blizzard_ChatFrameBase/Shared/ChatFrameEditBox.lua#L675-L728) through simulated clients. The settings previews in both styles and languages passed the offline layout checks. [In-game verification](IN-GAME-TESTS.md#compact-chat-on-130) remains pending.

# 1.2.1 test results

The [tooltip checks](../tests/ui.lua) reproduce the extra argument to `GameTooltip:SetText` in 1.2.0. The [native editor fixture](../tests/chat-input.lua) models the [slash callback and cleanup in build 71619](https://github.com/Gethe/wow-ui-source/blob/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac/Interface/AddOns/Blizzard_ChatFrameBase/Shared/ChatFrameEditBox.lua#L267-L274) and [deferred editor text](https://github.com/Gethe/wow-ui-source/blob/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac/Interface/AddOns/Blizzard_ChatFrameBase/Shared/ChatFrameUtil.lua#L488-L506). The old editor disappeared on command cleanup. The patched version opens one draft with zero peers, keeps a new whisper intact and cancels stale callbacks. A second simulated client receives the message after a manual delivery event.

Lua 5.1 passed 2,932 checks per language from source and again using the extracted ZIP. Node tests, the offline key generator, 864 translation keys and 20 mixed-version upgrade cases passed. The package contains 37 runtime files. [Live verification](IN-GAME-TESTS.md#native-chat-and-tooltips-on-121) remains pending.

# 1.2.0 test results

Lua 5.1 passed 2,862 checks per locale in English and German from source and again using the extracted ZIP. Node tests, the offline generator and format checks for 863 translated strings passed. All 37 runtime files and license notices were packaged. The 18 named-realm upgrade cases covered alternating host roles from 0.4.0–0.8.0, 1.0.0, 1.0.1, 1.1.0 and 1.1.1.

The EU PvP Horde simulation upgraded a 1.1.1 organizer and a member to 1.2.0 with empty realm strings. The organizer retained membership and administrative access. Both rosters synchronized during the mixed-version session. A guildless alt resumed the original membership. The previous invitation also worked for a new player.

The offline frame renderer checked 37 views in both styles and both languages. The pass caught overlapping chat and connection actions, a missing HUD glyph and incorrect key generator coordinates. After fixes, all 148 views passed the approximate layout checks. These previews use mock clients. [Live verification](IN-GAME-TESTS.md#modern-and-classic-on-120) is pending.

# 1.1.1 test results

Lua 5.1 passed 2,802 checks per language in English and German, both from source and against the extracted ZIP. The Node suites, validation of 863 translation keys and offline generator tests passed. All 31 runtime files were packaged. The 16 mixed-version upgrade cases used named realms with alternating host roles from 0.4.0–0.8.0, 1.0.0, 1.0.1 and 1.1.0.

The [access UI](../tests/access-ui.lua) and [welcome](../tests/welcome.lua) fixtures simulate a field that keeps rendering asterisks after changing its password setting. The [access tests](../tests/access.lua) simulate empty realm names, distinct surnames, login data delayed past 20 seconds, saved access, personal invitations, two guilds, a guildless alt and separate game environments. [Live verification on build 71619](IN-GAME-TESTS.md#forever-setup-on-111) is pending.

# 1.1.0 test results

Lua 5.1 passed 2,739 checks per language. The Node suites, localization checks and offline generator tests passed. The [welcome suite](../tests/welcome.lua) exercised both the recommended external-key flow and the opt-in in-game path. The mouse fixture is deterministic and demonstrates behaviour only. It cannot certify randomness or predict how the live client handles input.

The extracted ZIP passed 182 guide checks, first login, navigation and ten close/reopen cycles per language. All 31 runtime files matched their sources. The ten older upgrade runs passed along with four additional runs for 1.0.0 and 1.0.1 with alternating host roles. [Live checks](IN-GAME-TESTS.md#master-key-setup-on-110) are pending.

# 1.0.1 test results

The 1.0.0 login failure on Forever build 71619 was reproduced offline by requiring the [EditBox font flags](https://warcraft.wiki.gg/wiki/API%3AEditBox_SetFont) in the frame fixtures. The archived addon raised the error on its first invitation input. Closing the partial window reproduced the missing member rows error. The same simulated account opened the guide after updating to 1.0.1, reached the join form and could close and reopen setup.

Lua 5.1 passed 2,671 checks in each language, including interrupted construction, safe close, retry and the welcome icon. The Node suites passed, as did the ten upgrade scenarios below and two additional 1.0.0 scenarios with alternating host roles. Packaging verified 30 runtime files. [Live checks](IN-GAME-TESTS.md#first-login-on-101) remain pending.

# 1.0.0 test results

The [release review](REVIEW-1.0.0.md) contains the results, comparison with 0.8.0 and remaining live checks. Run `lua5.1 scripts/closed-benchmark.lua` for direct roster traffic, `lua5.1 scripts/hub-benchmark.lua` for query counts and `lua5.1 scripts/soak.lua` for the one-hour simulation. Since 1.6.1, `scripts/benchmark.lua` also runs with GL4 membership.

## Reproducing the GL4 upgrade checks

To reproduce the upgrade checks from the repository root, use a checkout with the published tags available. The following PowerShell commands export only the tracked addon folders to the ignored local test area. No user profiles are required.

```powershell
New-Item -ItemType Directory -Force .tools | Out-Null
foreach ($tag in (git tag --list 'v0.[4-8].0' 'v1.[0-9].0' 'v1.[0-3].1' 'v1.6.1' 'v1.15.0' 'v1.16.0')) {
    $folder = ".tools/upgrade-" + $tag.Substring(1)
    git archive --format=zip -o "$folder.zip" $tag GuildLoom
    if ($LASTEXITCODE) { throw 'Missing release tag' }
    Expand-Archive -LiteralPath "$folder.zip" -DestinationPath $folder -Force
}
lua5.1 scripts/check-upgrade.lua
```

To check a subset, pass unpacked version numbers as arguments, for example `lua5.1 scripts/check-upgrade.lua 0.4.0 1.0.0 1.6.0 1.6.1 1.7.0 1.8.0 1.9.0 1.15.0 1.16.0`. GitHub Actions checks those nine releases on every pull request and merge to `main`.

# 0.8.0 test results

On 2026-12-30 both local Lua 5.1 suites passed 2,437 checks each. The 35 [officer sync checks](../tests/officer-sync.lua) cover two authenticated guilds, guest permissions, quiet baselines, promotions, late capabilities, logout, rejoin, reload, local mute and zone restrictions. Transport tests cover exact rank matching, incomplete caches, cooldown and unavailable audio. UI tests cover preview and saved preferences in both styles. An additional local check loaded the actual v0.7.0 modules alongside the updated client and confirmed two-way roster exchange with each as organizer.

The Node checks, 840 localized phrases, both roster benchmarks and the offline generator passed. The bundled mono Vorbis clip decoded to 0.94 seconds at 44.1 kHz and was reviewed by ear. Actual in-game playback, timing and controls on build 71619 still need the [live checks](IN-GAME-TESTS.md).

# 0.7.0 test results

On 2026-12-30 both local Lua 5.1 suites passed 2,341 checks each. [Emoji rendering](../tests/emoji.lua) covers both chat filter APIs, event arguments, current channel membership, restrictions, links, UTF-8 input and expansion limits. [Picker tests](../tests/emoji-ui.lua) cover the 32 buttons in both styles, insertion at the caret and protection of unrelated or full drafts. Native chat and startup fixtures also check aliases, history and room permissions.

The Node suites, localization check (835 phrases), both roster benchmarks, key generator and reproducible atlas check passed. The [live checklist](IN-GAME-TESTS.md) still covers the actual chat editor, server delivery, other chat addons and the appearance of the texture on build 71619.

# 0.6.0 test results

On 2026-12-30 the two local Lua 5.1 suites passed 2,093 checks each, including 104 [welcome guide checks](../tests/welcome.lua) per run. Coverage includes unconfigured and returning players, deferred setup, language and character changes, both styles, a narrow viewport, the optional tour, joining, creation, invitations, cancellation, timeout, retry, guest restrictions, masked fields and shortcuts. The locale check matched 828 English phrases to German translations.

The offline layout review covered 13 screens in each combination of two languages and two styles. It approximated text metrics using substitute fonts. The [live checklist](IN-GAME-TESTS.md) still covers actual WoW fonts, mouse interaction, passwords and cross-client behavior.

# 0.5.0 test results

On 2026-12-30 both Lua 5.1 suites passed locally with 1,989 checks each. The same flows ran in English and German. The Node-based tests and offline key generator also passed. The localization check found 731 English phrases, each with a German translation and matching format arguments.

The [language tests](../tests/locale.lua) cover deDE, enUS, enGB, frFR, esES, an unavailable locale API, missing translations, legacy recipe batches and game results. The [access simulation](../tests/access.lua) pairs an English organizer with a German member, sends a notice containing German characters and switches the member to English using the existing account settings.

These are offline results. Text fit in both styles, real client APIs and channel behavior on EU PvP still require [in-game testing](IN-GAME-TESTS.md).

# 0.4.0 test results

The local Lua 5.1 test runs several clients using GuildLoom's actual access, authentication, chat, roster and record modules. It simulates only the game client and network delivery. The full suite also exercises the addon's dialogs with simulated frames.

| Online members | Addon clients | Time to first complete rosters | Delay after one zone change |
| --- | ---: | ---: | ---: |
| 2 × 20 | 2 | 4 s | 2 s |
| 2 × 400 | 2 | 14 s | 2 s |
| 2 × 250 | 4 including one guildless player | 23 s | 2 s |

Each run of `lua5.1 scripts/closed-benchmark.lua` covered 300 simulated seconds. Once the rosters were complete, they stayed complete. At 75 seconds, the last player in the second guild changed zones. All timings start at the simulated game event. Network latency, throttling and the number of active addon clients can affect real-world results.

`scripts/benchmark.lua` still tests the older transport in isolation. All results for invite-only guild networks come from `scripts/closed-benchmark.lua`. [In-game testing](IN-GAME-TESTS.md) on build 71619 remains open.

# 0.3.0 offline tests

On December 30, 2026, the local checks ran under Lua 5.1 and Node.js/Fengari. Additional simulations used separate client environments to test roster updates. The comparison used the same setup with [v0.2.2](https://github.com/dennisclausen/guildloom/tree/v0.2.2). The corresponding pull request links to the checks for the final commit.

## Roster comparison

One client per guild reports all members it can see online. Each run lasts 300 simulated seconds, with a sample every second. Rosters count as complete when every client has a fresh list with the expected number of rows for every guild. Each transition from complete to incomplete counts as one gap.

| Guilds × members | First complete rosters in 0.2.2 | First complete rosters in 0.3.0 | Gaps 0.2.2 → 0.3.0 | Packets 0.2.2 → 0.3.0 |
| --- | ---: | ---: | ---: | ---: |
| 2 × 20 | 6 s | 4 s | 0 → 0 | 1458 → 106 |
| 2 × 100 | 16 s | 7 s | 0 → 0 | 4130 → 232 |
| 2 × 250 | 35 s | 12 s | 0 → 0 | 4770 → 486 |
| 2 × 400 | 54 s | 17 s | 1 → 0 | 4770 → 732 |
| 2 × 500 | 66 s | 20 s | 2 → 0 | 4770 → 894 |
| 3 × 100 | 29 s | 11 s | 0 → 0 | 7153 → 674 |
| 3 × 250 | 67 s | 21 s | 2 → 0 | 7153 → 1433 |

In four separate runs, the last player in the first guild changed zones after 75 seconds. With 20, 100, 250 and 400 players per guild, the other client displayed the change after 18, 29, 87 and 181 seconds respectively in 0.2.2. In 0.3.0, the delay was 2 seconds in all four runs.

Two additional 0.3.0 scenarios simulated three addon clients per guild and a zone change every 18 seconds. The rosters were complete after 31 seconds with 2 × 400 members and after 49 seconds with 3 × 250. They stayed current for the rest of both runs.

## Reproducing the results and interpreting the limits

- `lua5.1 tests/run.lua` covers recovery from packet loss, duplicate and out-of-order fragments, older clients, separate send and receive permissions, private records stored locally, late joiners and UI callbacks.
- `lua5.1 scripts/benchmark.lua` runs the simulated clients from `tests/transport.lua` at 125 ms intervals. The roster size tests require complete rosters within one minute and no gaps afterward. Each of the four individual updates must arrive within five seconds.
- The scenarios use synthetic names and identical starting zones. The simulation includes no extra server throttling, latency or gameplay. Timing starts at the simulated roster event. In game, WoW also takes time to report the change.
- Live results for Forever build 71619 are still pending. See the [in-game checklist](IN-GAME-TESTS.md).

# 0.2.0 offline tests

On December 30, 2026, **599 checks and assertions passed** on Windows using Node.js/Fengari, with a separate Lua 5.1 syntax check.

| Area | Passed |
| --- | --- |
| Core, packet format and roster model | 45 |
| Presence across clients and automatic startup | 200 |
| Existing UI including minimap docking | 25 |
| Startup, events and key bindings | 15 |
| Feature logic, permissions, persistence, rooms, map and game | 184 |
| Suite synchronization, paging and reconnection | 84 |
| Network hub and forms | 46 |

Regression tests and follow-up checks closed the findings in [the 0.2 review](REVIEW-0.2.md). New cases covered permissions after switching guilds, corrupt schema values, history retention when the guild list changes, full room identity, error reporting for unknown maps, confirmed peers and every legal sequence of human moves in the local game.

The pull request links to separate CI runs. Rendering, native key bindings, delivery, realm and instance behavior, and secret values still require [testing in the Forever client](IN-GAME-TESTS.md).

## 0.1.0 historical results

Tests ran on December 30, 2026, on Windows using Node.js/Fengari, with a separate Lua 5.1 syntax check.

| Area | Result |
| --- | --- |
| Configuration, packet format and roster model | 43 checks passed |
| Simulated data exchange across clients | 64 assertions passed |
| UI behavior with a limited frame mock | 23 checks passed |
| Login, events and slash commands | 13 checks passed |
| Lua 5.1 syntax, TOC files and target build | Passed |

Transport tests covered automatic discovery, mutual contacts, a contact endpoint that was not the elected reporter and forwarded messages via GUILD, incomplete and invalid packets, throttling, queue limits and the option to disable roster sharing. Transport and relay delays preserve the actual age of the data. The addon rejects reports that are 180 seconds old.

The UI checks covered Classic and Modern styles, border width, hover limits, scrolling, search, whispers, HUD locking and positioning, settings and invalid input. They did not evaluate screenshots or rendering.

To reproduce the checks, run `npm ci`, `npm run check` and `npm test`. GitHub CI also runs `lua5.1 tests/run.lua` and `luac5.1 -p`. Verify each CI run separately in the repository.

**Open checks** include live delivery, rendering, secret values, taint, and faction and realm boundaries on Forever build 71619. The [in-game checklist](IN-GAME-TESTS.md) must be completed before rollout to both guilds.

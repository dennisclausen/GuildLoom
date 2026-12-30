# Independent review of the 0.2 development build

The review took place on December 30, 2026, before the final version and release commit. It covered Core, Bootstrap, Features, Activities, UI, SuiteUI, the TOC and Bindings. The initial review left all runtime files unchanged. The table summarizes the follow-up checks. The original findings appear below for traceability.

## Follow-up checks

| Original finding | Status after fixes | Verification |
| --- | --- | --- |
| P1 Guild scope of privileged changes | Fixed | The same reproduction script now rejects the OFFICE update after a guild change. `Allowed` receives `old.guild`. Both `CanBook(targetGuild)` and deletion checks also verify the affected guild. |
| P2 Invalid schema data type | Fixed | `schema="corrupt"` no longer causes a Lua error. The addon backs up the invalid state and loads defaults. |
| P2 Topic channel collision | Fixed for the reproduced case | Two main channels with identical first 23 characters now get different topic rooms. The naming logic uses the full channel name and alliance ID. |
| P2 False success for an unknown zone map | Fixed | The reproduction now returns `nil` with a clear error message. The previous map no longer counts as a successful result. |
| P2 Bindings in the general TOC loader | Verified by static checks | `Bindings.xml` stays in the addon's root folder and no longer appears in the TOC file list. The version and package checks verify the bindings file separately. In-client XML testing remains open. |

Integration also revealed that transport peers may exist before a handshake completes. `Services` now allows incoming WHISPER messages, queries and outgoing messages only when `peer.confirmed==true`. New regression tests check that unconfirmed peers cannot submit data, get responses to cache queries or receive published records. They also verify that packets already in the queue stop flowing to unconfirmed peers. All 84 assertions in the Services suite passed, including integration with the actual Features module.

During the follow-up, the full suite flagged two pre-existing Features map tests that still expected the old success or fallback behavior. They needed to expect `nil,error` when the map ID was missing or ambiguous. The test author received the finding. The Lua 5.1 syntax and version checks passed. In-game verification remained open.

## Original findings

### P1 – Switching guilds bypasses the guild scope of a privileged update

The affected code was in `GuildLoom/Features.lua:160`, specifically the call to `Allowed(old.kind, fields)` on line 164.

A character creates an OFFICE record as guild master of `stories`, switches to `ZDF Fernsehgarten` and becomes guild master there. After `Features:Reconfigure()`, the character can edit the old OFFICE record even though its `guild` remains `stories`. `Allowed` checks the current native permission without checking it against `old.guild`. Both guilds belong to the same alliance and intentionally share their record history. Shared visibility must not grant write access to records from the previous guild. The same issue affects guild ledger entries.

The update succeeded with `nativeGuild=ZDF Fernsehgarten` and `recordGuild=stories`. Before any privileged change, check the character's current native permission for the guild that owns the existing record. Keep the shared history visible and define the corresponding rules for deletion and revocation.

### P2 – A nonnumeric saved schema version prevents startup

The affected code was in `GuildLoom/Core.lua:141`.

With `GuildLoomDB={schema="corrupt"}`, comparing the saved schema with the numeric default version raises `attempt to compare number with string`. Execution stops before the backup and repair logic runs. One damaged SavedVariables field can therefore disable the entire addon. Validate the type and require a valid integer version before comparing versions. Back up invalid data and handle it explicitly.

The reproduction returned `false` and the error above from `pcall(ns.Initialize)`.

### P2 – Distinct valid alliances can share the same topic channel

The affected lines were `GuildLoom/Activities.lua:13` and `:14`.

The group and trade channels use only the first 23 characters of the main channel name. The valid main channels `AAAAAAAAAAAAAAAAAAAAAAAOne` and `AAAAAAAAAAAAAAAAAAAAAAATwo` therefore both produce `AAAAAAAAAAAAAAAAAAAAAAAGruppe` and the same trade room. The main channels remain separate, but the topic rooms mix conversations. The public nature of custom channels does not resolve this routing error.

The reproduction confirmed that both derived group channel names were identical. Use the complete main channel identity to distinguish topic room names, or require explicit, unique topic channel names in the configuration.

### P2 – An unresolved zone is reported as a successful map selection

The affected code was in `GuildLoom/Activities.lua:108`.

When the selected zone has no unique entry in the native map catalog, `id` remains `nil`. Even so, `OpenMap` opens the existing world map and returns `true`. The UI reports success while the map may still show a different, previously selected zone. For missing or ambiguous zones, return a clear message or explain that the general map opened instead.

In the reproduction, `OpenMap("Unavailable Zone")` returned `true` while the active map remained `41`.

### P2 – The general TOC XML loader loads the bindings file a second time

The last file entry in `GuildLoom/GuildLoom.toc` was `Bindings.xml`.

WoW already finds the file through its dedicated bindings loader. The extra TOC entry sends its `Bindings` and `Binding` elements to the general XML loader, which can warn about unknown XML elements. Lua tests do not exercise this client-side XML path. Keep the file in the addon's root folder, remove it from the standard TOC file list and continue checking for it separately during packaging.

See [Warcraft Wiki's guide to creating key bindings](https://warcraft.wiki.gg/wiki/HOWTO%3A_Use_Bindings.xml_to_create_key_bindings_for_your_AddOn). The reference project also explicitly keeps `Bindings.xml` out of its TOC list.

## How the review was conducted

The reviewer reproduced the first four findings using the actual Core, Features and Activities modules with small, isolated API mocks. The reproduction script lived only in a temporary directory and left project data unchanged. The review did not include testing in the Forever client. The [Forever guild API documentation](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/GuildInfoDocumentation.lua) listed native invitations through `C_GuildInfo.Invite` at the time of review, so this raised no further finding.

## Coverage of the original request

The 0.2 build covered only part of the reference project's functionality. Missing features included multiplayer games, Farkle, arenas and tournaments, private cross-guild role channels, automatic handling of incoming `JOIN` whispers, native map pins, automatic payment tracking through trade and mail, and full moderation and scheduling workflows. The available game supported local play against the computer. The map feature listed zones and opened the native map. Recruitment used a manual application process.

The updated README accurately described those limits. The historical [feature matrix](FEATURE-MATRIX.md) still described more extensive planned workflows in several places and needed to show the actual 0.2 behavior alongside those plans. A release or final report must avoid claiming full feature parity or successful in-game verification. The remaining requests still required separate implementation.

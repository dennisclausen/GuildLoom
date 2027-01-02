# GuildLoom suite contract for 0.2 (archive)

This document records the 0.2 design for WoW Forever build 71619, Horde EU PvP. For current behavior, see the [implementation notes](IMPLEMENTATION.md) and [access guide](ACCESS.md).

- Since 0.3, applications, decisions and ledger entries stay local.
- Since 0.4, invite-only guild networks require credentials and use direct communication with confirmed peers.
- In 0.5.0, interface text defaults to English. German clients (`deDE`) select German automatically. Localizing the interface leaves record values, identifiers and player content intact.
- Since 1.19.0, [network ranks](FEATURE-MATRIX.md#version-1190) determine who can assign office titles, post ledger entries or record recruiting decisions. WoW still enforces actual guild invitations. The native rank checks described below belong to version 0.2.

## Module boundaries in 0.2

The load order was `Core`, `Protocol`, `Model`, `Transport`, `Features`, `Activities`, `Services`, `UI`, `SuiteUI`, then `Bootstrap`. The separate `GuildLoomData` SavedVariable used schema 1 with a store per network.

The integration work covered Core, Features, Activities, Bootstrap and the main UI. Services and SuiteUI each had a dedicated implementation and test file. Guild privileges came from the player's own WoW guild. Remote claims could never grant authority. The addon could not automatically invite players, transfer money or post timer messages to public chat.

## Features

Each record used the following structure.

```lua
{
    kind = kind, id = id, owner = owner, guild = guild,
    created = created, updated = updated, revision = revision,
    fields = { ... }, deleted = false
}
```

Record IDs used at most 64 ASCII characters. The owner was a `Name-Realm` character and the guild had to appear on the network's list of approved guilds. Each record held up to 12 string fields of at most 256 bytes each. The total record limit was 4,096 bytes. The store held up to 1,000 records per kind. Incoming records claiming the local player as owner were rejected.

### Record operations

- `Start()` and `Reconfigure()` initialize the store and switch networks.
- `Receive(record, source)` validates incoming data, merges the newest revision and triggers a change notification without republishing the record. The source values are `local`, `guild` and `reported`.
- `AllRecords()` and `OwnRecords()` return copies. `List(kind, search)` returns matching records, newest first. `Find(id)` looks up a record. `FormatRecord(record)` returns its title and details.
- `Self()` returns the character name and guild. `CanManage(guild)` checks for the local guild master. `CanInvite` checks native invite permissions. `CanBook` requires rank 0 or 1 in the player's own guild.
- `Create(kind, fields)`, `Update(id, fields)` and `Delete(id)` persist local changes and call `Services:Publish`. Deleting an owned record creates a tombstone. Validation failures return `nil, error`.

### Record kinds and helpers

| Kind | Stored fields in order | Operation and permission |
| --- | --- | --- |
| `OFFICE` | Name, title | `AssignOffice(name, title)` requires the guild master. |
| `APPLICATION` | Character name, target guild, note, role | `Apply(targetGuild, note, role)` records the player's own application. `AddCandidate(name, targetGuild, note, role)` requires permission to invite into the player's own guild. |
| `DECISION` | Application ID, status, note | `Decide(applicationID, status, note)` accepts `accepted`, `rejected` or `withdrawn`. Accepting or rejecting requires invite rights in the target guild. Only the applicant can withdraw. `Invite(name)` is a separate, explicit WoW action. |
| `LEDGER` | Signed amount as a string, reason, reference | `Book(signedCopper, reason, reference)` requires `CanBook`. |
| `NOTICE` | Text | `PostNotice(text)` publishes a member notice. |
| `EVENT` | Title, free-form time, place | `AddEvent(title, whenText, place)` publishes an event. |
| `CRAFT` | Profession, text | `OfferCraft(profession, text)` publishes a crafting offer or request. |
| `GAME` | Self-reported game result | The original draft left the exact game API to the Activities implementation. |

`ParseMoney(text)` accepts signed gold with up to four decimal places or explicit `g/s/c` denominations. `FormatMoney(copper)` formats an amount. `LedgerBalance(guild)` totals known reported entries only. `ExportCSV(kind)` returns text users can copy.

## Activities

- `Rooms()` returns entries with `id`, `label` and `description`. `OpenRoom(id, text)` opens native chat. The `all` room uses the existing base channel. The `group` and `trade` rooms join channels on demand. The `officer` room uses the local guild's `OFFICER` chat. The contract offered no cross-guild privacy guarantee.
- `OnEvent` captures chat messages. `History(room, query)` returns up to 100 matching entries, newest first, with `name`, `text` and `time`.
- `ZoneGroups(search)` groups fresh Model data into `zone`, `count` and `players`, sorted by count and zone. `OpenMap(zone)` opens the native world map where available, or returns `nil, error`. The current map may be the only known map. Never invent coordinates or layer data.
- The game must be playable locally and display its local scope and score history. No wagers are allowed.

## Services

The 0.2 transport contract covered `Services.lua` and `tests/services.lua`. It used the prefix `GLMS1` and a bounded flat record format with length-prefixed fields or an equivalent encoding. Incoming data must never be evaluated as Lua.

| Limit | Value |
| --- | ---: |
| Packet size | 240 bytes |
| Record size | 4,096 bytes |
| Fields per record | 12 |
| Chunk payload | 160 bytes |
| Chunks per record | 80 |
| Incomplete transfers | 16 |
| Incomplete transfer lifetime | 30 seconds |
| Records per sync page | 10 |
| Timer interval | 0.25 seconds |

Only confirmed Transport peers could send records over `GUILD` or `WHISPER`. Remote owner and guild claims used the `reported` source. The receiver passed records to `Features:Receive`. A whisper could be relayed once to the local guild. A local guild message could reach one endpoint per partner guild. Deduplication prevented loops.

The paged `OwnRecords` request and response sequence used a bounded queue. After interruptions it had to retry and resume pending work. An author could reach a partner through the author's own guild endpoint. A network change cleared buffers for the previous network.

The API comprised `Publish(record)`, `Start()`, `Reconfigure()`, `OnEvent(event, ...)`, `Tick()` and `Status()`. Services had to respect client restrictions and send result codes while leaving Transport and the record schema intact. Tests covered encoding, limits, pagination, reconnection, duplicates and network changes.

## SuiteUI

The original design for `SuiteUI.lua` and `tests/suite-ui.lua` called for a movable 900 × 650 window in Classic and Modern. Its nine tabs were Offices, Chat rooms, Applications, Ledger, Map, Games, Notice board, Events and Crafting. The main UI provided a button and the `/guildloom suite` command.

- `Create()` builds the window on first use after Features starts. `Toggle(tab)` opens or closes it. `Refresh()` updates its contents. `ns:Changed` refreshes an existing window without recursion.
- Forms call the domain APIs and show clear errors. Virtualized lists support scrolling. Details show the owner, guild and source. A multiline export dialog supports copying.
- Decisions and invitations require separate clicks. Office and ledger controls explain WoW permission requirements.
- Room controls use Activities. The map shows zones and players and opens the native world map. Game controls reflect the actual game state. Every control must perform its stated action without triggering unrelated automatic actions.

# GuildLoom 1.0.0 release review

Reviewed on December 30, 2026 against [v0.8.0](https://github.com/dennisclausen/guildloom/tree/v0.8.0). Target environment is Forever 1.60.1, build 71619, interface 16001, Horde on EU PvP.

**Offline checks passed. Live validation is pending.** There was no running WoW client in the test environment. Native chat delivery, password enforcement after all users log out, protected actions, performance in a raid, actual font metrics and the audio mix still need [two live accounts](IN-GAME-TESTS.md#start-here-for-100). The version marks the start of the [compatibility policy](GIT-WORKFLOW.md#versioning).

## Findings and fixes

| Area | Finding | Correction and evidence |
| --- | --- | --- |
| First login | The world could load after the login event. Closing the direct access form could leave a claim active. | Retry for up to 20 seconds. Cancel on close, handle a 60-second timeout even during lockdown and accept wrapped invitations. [Access](../tests/access.lua) and [welcome](../tests/welcome.lua) |
| Account changes | Switching environments could lose opt-outs. A block for one alt could remove the main's membership. | Keep contacts and sharing with the membership, preserve the main, check saved lists before use and validate a replacement before rotating. [Account checks](../tests/access.lua) |
| Credentials and roles | Clipboard failure could reveal a key. Officers lacked their block control. | Require an explicit reveal, clear the generator on page exit and enforce the role again on action. [Generator](../scripts/test-generator.mjs) and [membership controls](../tests/access-ui.lua) |
| Main window and HUD | Missing reports looked complete. Reset left a guild filter applied. Hidden windows and hover rebuilt lists unnecessarily. | Display **?**, explain missing data, expose contacts and diagnostics, fit windows to the viewport and calculate hover rows once. [UI](../tests/ui.lua) and [network options](../tests/network-ui.lua) |
| Chat, shortcuts and emoji | A late connection could displace a whisper. Channel numbers can change. Failed joins could not recover via the reconnect command. | Recover the draft with an empty `/bund`, check room identity, move joined rooms with the tab and retry a failed join on command. Keep Enter as the send action. [Transport](../tests/transport.lua), [chat](../tests/chatguard.lua), [picker](../tests/emoji-ui.lua) and [binding](../tests/bootstrap.lua) |
| Roster load | Repeated full transfers and repairs prevented complete coverage in the largest case. | Pace full transfers, shorten unambiguous same-realm names and retain live revision chains. Discard failed baselines. [Load test](../scripts/closed-benchmark.lua) |
| Guest access and officer alerts | A guest belonging to a participating guild could miss that guild. A protected zone could be evaluated before its availability check. | Receive approved reports without granting reporter privileges. Withhold officer flags and remote zones from guests. Preserve quiet baselines, opt-out and preview. [Officer, guest and zone checks](../tests/officer-sync.lua) |
| Record delivery | A muted first page stalled later notices. An offline recipient could stop the outbound queue indefinitely. | Count complete authorized receipts before discarding locally muted data. Release offline batches, bound other failures and preserve throttle backoff. [Closed delivery](../tests/access-services.lua) and [recovery](../tests/services.lua) |
| Hub responsiveness | Request and decision lists were rescanned for every row. Poll summaries ran for titles. | Build related results once per query, check permissions again on the next query and combine remote redraws. [Query budget](../scripts/hub-benchmark.lua), [features](../tests/features.lua) and [hub UI](../tests/suite-ui.lua) |
| Distribution | Archiving an entire working folder could include unrelated files. | Build from the manifest and six explicit runtime files. Validate version, client target, module order, binding and assets. Compare all 29 ZIP members with the sources before replacing a build. [Packaging](../scripts/package.ps1) |

## Performance and stability

Each invite-only network scenario ran for 300 simulated seconds with no injected transport throttling. The first complete time is when all participating clients have both fresh guild lists, including the individual row in the alt case. Peak queue is the largest sampled outbound roster queue across clients. Packet counts include discovery, authentication and service traffic.

| Players per guild | Clients | First complete, 0.8.0 → 1.0.0 | Peak queue, 0.8.0 → 1.0.0 | Packets, 0.8.0 → 1.0.0 |
| ---: | ---: | ---: | ---: | ---: |
| 20 | 2 | 4 → 4 s | 0 → 0 | 104 → 82 |
| 400 | 2 | 14 → 11 s | 78 → 53 | 575 → 193 |
| 250 | 4 including a guildless character | 23 → 17 s | 152 → 96 | 1,520 → 699 |
| 500 | 13 split 12 + 1 | Incomplete after 300 s → 127 s | 1,236 → 224 | 10,124 → 6,031 |

All four 1.0.0 cases stayed complete after initial convergence. A later zone change reached the first observed recipient in two simulated seconds. The 13-client run also checked eventual delivery to every recipient. It sent one repair request. These are scenario results. Login delays depend on the number of online reporters, actual names, network restrictions and roster size.

The 401-record hub test reduced request scans from 101 to one and decision scans from 100 to one. The local Lua 5.1 run measured 738 → 2 ms and 726 → 2 ms respectively. CI checks the scan count and immediate visibility of a block. Wall time varies by host.

The [one-hour simulation](../scripts/soak.lua) included four clients, two guilds of 100 players, recurring zone changes and six 30-second chat restrictions on one client. After a one-minute warmup there were no incomplete ten-second samples. Memory after forced collection at ten-minute intervals ranged from 7,080 to 7,082 KiB for the combined Lua simulation, including its fixtures and excluding the cleared packet log. This measurement cannot predict in-game FPS or per-client memory.

## Compatibility and remaining limits

- Both local Lua 5.1 runs passed 2,665 checks per language. Node/Fengari passed both language suites, the offline generator and the atlas check. There are 841 translated phrases with matching format arguments. The simulated frames exercise interactions in Classic and Modern.
- [Ten upgrade runs](../scripts/check-upgrade.lua) paired the current code with tagged 0.4.0, 0.5.0, 0.6.0, 0.7.0 and 0.8.0 code, alternating which client hosted the network. Each exercised a guildless alt first, then the original character. Roles, membership, saved notices, privacy and favorites survived. A chat draft and the binding opened on the updated client. [Reproduction steps](TEST-RESULTS.md)
- The review checked channel event fields against the [Forever chat API](https://wowaddons.gg/forever-api/C_ChatInfo) and distinguished offline recipients from throttling using [Forever chat result codes](https://wowaddons.gg/forever-api/ChatConstants). The client and server still control delivery.
- A roster needs an online reporter in each guild. Shared records need a direct connection to the author. An unblocked alt may need the main to reconnect with the issuer. A reusable member key can be copied. Native chat has no end-to-end encryption. For a permanent exclusion, rotate the network's master key. See [access and limits](ACCESS.md).
- If live testing uncovers a regression, preserve the original SavedVariables backup, record the version and redacted steps, and publish a new patch release. Keep published tags and assets intact.

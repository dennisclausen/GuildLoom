# Guild network access and privacy

## Chat reader

The [reader](../README.md#chat-reader) observes messages delivered to the active character during a GuildLoom membership. It does not subscribe to Blizzard Communities streams or update their read markers. The optional guild cache adapter checks the current guild, stream type and client restrictions. Unavailable data produces an empty archive. No officer archive is queried.

By default GuildLoom keeps up to 200 rows per destination in memory. Native chat, including whispers and officer messages, is never saved by this reader. A guild change clears guild and officer conversations, a native rank change clears the officer view, and a group change clears the relevant party and raid context. Only an explicit **Send** or Enter action submits a message. The recipient for whispers is the actual character, independent of display names.

**Save history** is an opt-in for the main GuildLoom channel for a non-guest member. It records new sender names, text and timestamps in that character's local `GuildLoomAccess` membership. SavedVariables are plain text. Anyone who can read the local files or their backups may see these messages. Turning the option off removes the stored copy from the active profile. It does not erase backups, other people's copies or history managed by WoW or another addon. **Clear** affects the reader's local history only.

Party invitations from the player menu and the reader call WoW's native invitation action for the clicked character. WoW still enforces group authority. There is no automatic retry and no guild or network invitation. Eligibility checks for group requests and scheduled events remain separate.

## Network ranks

Open [Ranks and permissions](../README.md#network-ranks) on the network owner's membership main. The owner defines the rank list. Delegates can request individual assignments while connected directly to the owner. The owner's addon rechecks both the old and new rank, the delegate's permissions and the policy revision before committing. A delegate cannot promote themselves or manage peers or superiors.

GuildLoom 1.19.0 adds optional `GLA4` messages of type `Z`. The owner sends rank definitions and explicit membership assignments to authenticated non-guest contacts while data sharing is active. These records include membership names. Treat them as shared data even when a client's roster view is restricted. A member can request a refresh but cannot publish the policy. Only a complete, validated update from the current owner session can replace a saved revision. Members keep the latest revision they received and use compatibility defaults until their first update. The owner stores the most recent 100 changes locally. Other clients retain their local update history.

Ranks govern cooperating GuildLoom clients. An offline member can retain earlier permissions until the next direct owner connection. Older or modified addons and the native WoW channel do not enforce this policy. GuildLoom can filter a confirmed currently connected sender, but cannot impose a server mute. Removing a right cannot erase received records or invalidate a copied key. Use the existing block and key rotation controls when removing access. Native guild actions still require WoW permission.

## Plugin availability

A [plugin setting](PLUGINS.md) controls local availability. Network membership, guild policies and sharing checks still apply. Disabling a plugin preserves saved data. It cannot revoke records already received by other members. WoW must load the corresponding child addon before the in-game setting can take effect.

## Bug reports

The [Bugs & suggestions plugin](../README.md#bug-reports) stores up to 30 local Lua error summaries in `GuildLoomReports`. It observes new errors after the plugin loads. It uses BugGrabber callbacks when available and otherwise chains the WoW error handler if supported. Existing BugSack history and errors that happened before plugin initialization are outside this viewer. It keeps recognized error categories, GuildLoom source locations, counts, times and selected diagnostics. It discards raw exception text and local variables. The plugin switch applies account-wide, including the setup screen.

Only an explicit **Send report** or **Send suggestion** queues a submission. Suggestions have no attachment. Their title carries the `[Suggestion]` marker for compatibility with 1.12.0. Both types use the same queue, expiry, cancellation and copying rules. A member can attach the system summary or the most recent sanitized error. The preview includes the entered text, addon version, time and the selected attachment. The recipient also sees the character that delivers the report. Review the free text yourself. The addon rejects WoW markup, obvious GL4 invitations and long hexadecimal keys but cannot identify every secret in a description.

The owner receives bug reports and, by default, suggestions on the administrator character. The owner can [assign one main to receive suggestions](../README.md#choose-who-receives-suggestions). Only a previously verified, unblocked member or officer main is eligible. A profile name or chosen display main cannot receive the appointment. The appointment grants no invitation, access management or loot permissions. Guests and alts cannot open the inbox. Each recipient sees only the messages delivered to that account.

An optional GLA4 `H` whisper from the verified owner records a new appointment or reset. Each member stores the last revision they learned for this network. Only a direct connection to the owner can deliver a new revision. Disconnected clients can both retain an older assignment until one of them reconnects. Blocking the recipient clears the assignment locally. The owner must appoint them again after unblocking. Revocation cannot erase previously delivered messages, SavedVariables or exported copies.

A delegated GLMR1 `I` offer includes the appointment revision. The sender checks the exact main, membership, revision and sharing rules before accepting permission or a receipt. The recipient checks the appointment and accepts only text suggestions. If either side has a different appointment, the transfer stops. A sender who learns about a change must review a new submission to send it to the new recipient. Older clients only support the original owner offer. The new outbox lives separately so reverting to an older addon cannot silently send delegated submissions to the owner.

Members and guildless alts with plugin access can submit. The GLMR1 addon whispers require a verified peer on the same network and permission in both directions for the two guilds. The receiver accepts an offer before any report text is sent. Transfers stop during chat restrictions. There is no external server, automatic public post or end-to-end encryption.

The plugin keeps up to 20 sent or pending entries and 80 received reports in local `GuildLoomPersonal` plugin storage for the network. The sender retries for seven days. Expired entries remain visible until removed or displaced. A full inbox needs a deletion before it can accept more reports. Canceling a queued entry stops future attempts. Deleting a copy cannot recall text another player has already received. A receipt means the receiving addon accepted the report into its local list. WoW writes SavedVariables on a normal logout or UI reload.

## Optional raid loot

The [loot plugins](LOOT.md) keep local lists, awards and received copies in GuildLoomPersonal by environment, faction and network. Disabling a plugin retains its local data. Guests have no plugin storage access. Only install third-party plugins you trust. They run in WoW's shared Lua environment.

Automatic history sync starts off. A membership main with loot publication permission can confirm a single snapshot or opt into automatic sharing of current and future loot history. That choice covers local awards and imports across the account in this network, including visiting raiders and alt records. Only the authorized main publishes. BiS always needs separate confirmation. Publication excludes attendance, main links, notes, votes and response text. The GLML1 addon whispers use the current peer session, rank and guild sharing checks. They do not provide end-to-end encryption or a central source of truth. Recipients can retain or copy anything they receive.

**Stop auto-sync** leaves the last snapshot available. Use **Withdraw** before disabling a route to stop updates and request removal. Recipients need to connect with the publisher to receive a withdrawal. Changing the filters, clearing local lists or editing the original RCLootCouncil award does not update a published copy. Review the manual CSV export separately before sharing it with the website.

## Getting access

New players can use the [welcome guide](../README.md#first-login) or open `/guildloom access` to create or join a guild network, issue invitations or manage members. GuildLoom uses English by default. German clients (`deDE`) automatically show the German interface. Both `/guildloom zugang` and `/guildloom access` open the same window.

**Existing access takes priority.** Updating to 1.17.0 preserves GL4 memberships, invitations, channel credentials and character links. A fresh installation starts without a preset network. Creation suggests only the current character's WoW guild. Each network has its own credentials. Knowing its name and guild list cannot grant access.

**Guild discovery** lets an unjoined character ask their WoW guild for offers. The guild addon query contains only a temporary request identifier. An eligible character in that guild replies by addon whisper with the network ID, name, owner and guild count. Check the offering character and owner with your guild before choosing **Join network**. Anyone can create a separate network with the same name. Even a single offer needs your approval. GuildLoom can retry with another helper for the same selected network.

**Member assistance** in 1.17.0 lets an active network member, including a guilded alt, respond to a guildmate's request when the owner allows it. The logged-in characters must belong to the same listed WoW guild. A stored home guild or a profile's display main cannot substitute for current guild membership. Guests and guildless characters cannot act as helpers. Manual invitations and markers require invitation rights. Blocking requires a separate permission.

**[Automatic guild access](../README.md#automatic-guild-access)** is opt-in per guild. Guild leadership can pin one issuer and network ID in WoW's **Guild Information**. The public marker contains no credentials. Anyone who can edit that text can change the designation. Only the named issuer can complete automatic sign-in. A malformed or duplicate marker prevents discovery until corrected. Removing the marker ends automatic sign-in. Existing members keep their credentials.

If the named character is offline or absent from the roster, GuildLoom looks for an offer for the pinned network. If the character appears online but the addon never responds, the search starts after about 20 seconds. This fallback requires **Guild discovery** and **All members can help**. The player must review and accept the matching offer.

Both routes check that the applicant and issuer appear online in each other's guild roster. The issuer sends a short-lived personal invitation by addon whisper and rechecks eligibility before confirming the claim. Switching guilds or changing the marker can cancel redemption. Closing the window cancels a pending local request. This cannot undo a redemption already recorded by the issuer. Voluntarily leaving a network opts out of guild sign-in across logins. Use **Join via guild** to try again.

WoW saves `GuildLoomAccess` for the local account. The character that first redeems a member key or personal invitation becomes the main. Guildless alts on the same account in the same game environment then log in automatically. On a different computer without those SavedVariables, set up access again.

The main chosen in [My profile](../README.md#my-profile) is a display preference. Changing it leaves the original membership, owner, delegation, blocks and local character links intact. A confirmed peer can supply its own display name and chosen main using an optional `N` message under the existing roster permissions. Treat these labels as self-reported. GuildLoom keeps other players' profiles in memory for their session. Previously displayed chat lines can remain in your chat history.

GuildLoom also stores the local display preferences in the network's account settings. The chess leaderboard caches the latest totals each confirmed member sent directly, including their membership main, sending character and guild. Score sharing uses the game results category. Disabling sharing stops future transfers. A score already received can remain visible offline.

On Forever, [realm names can be empty](https://wowforeveraddons.com/articles/realm-name-hotfix-addons-wow-forever). GuildLoom groups access by region, game mode and faction, in line with [AceDB's regional profile handling](https://github.com/WoWUIDev/Ace3/blob/master/AceDB-3.0/AceDB-3.0.lua#L251-L277). Use the [full character name](https://news.blizzard.com/en-us/article/24304161/create-a-name-of-your-own-in-wow-forever) including the space for invitations and contacts. Older named realms still use realm and faction. GuildLoom leaves profiles in their original environment and never imports access from another environment automatically.

## Guild settings

The owner can edit **Access → Guilds** without rotating credentials. Keep the owner's home and current guilds in the list.

- **New networks** enable **Guild discovery** and **All members can help** by default. Choose **Invite permission** to limit discovery offers to ranks with invitation rights. Turning off discovery also disables member assistance. Manual invitations and automatic sign-in through a valid marker remain available.
- **Existing networks** retain their discovery setting. Member assistance starts off. To enable it, turn on **Guild discovery**, switch **Invite permission** to **All members can help** and select **Save changes**. Update the owner and helpers to 1.17.0. A 1.16.0 client can still use the original officer discovery flow.
- **Partner guilds** need [one connected member each](../README.md#add-a-partner-guild). If they already belong to the network, connect directly to the owner with sharing enabled to receive the new settings. A new representative first needs an invitation. The representative can remain an ordinary member.

After a guild offer or an automatic marker join, the new member can help the next player in that same guild before meeting the owner. If the issuer knows of any blocks or the optional permission message is lost, membership still works but the new helper must first sync with the owner. With active blocks, the owner sends the rules before enabling assistance. A missing rule can delay permission until a later connection.

Offline members and officers can retain earlier permissions or guild lists until they reconnect with the owner. Clients older than 1.16.0 may be unable to read new invitations after a list edit or a change to the departure rule. Existing invitations carry the list from when they were issued. Removing a guild cannot recall a distributed key.

**Pause on departure** starts off. When enabled, GuildLoom checks the original membership main after that character has belonged to a listed guild. At least 30 seconds of continuous evidence that the main is guildless or in an unlisted guild pauses local access for the account, including alts. Unknown guild data and checks on alts do not trigger a pause. The owner and guests are exempt. To resume, log in on the membership main after rejoining a listed guild. Changing the display main has no effect.

This pause preserves credentials, so it cannot permanently exclude a member. For a leaked key or a permanent exclusion, [rotate the key](#rotating-the-key).

## Who can see what

| Area | How GuildLoom checks access | Limits |
| --- | --- | --- |
| Member key | The key contains the credentials. The first character to redeem it must belong to a guild listed in the profile. | Anyone with a copy can share the key. A local guild check cannot independently verify membership. |
| Guild offer | GuildLoom checks the current guild, online roster, known blocks and helper permissions before confirming a short-lived personal invitation. | A helper can still have an earlier copy of the owner's settings or block list. A guild offer grants access only after the applicant accepts it. |
| Personal invitation | GuildLoom checks the recipient, issuing character and prior use. The named character needs both the invitation and direct confirmation from the issuer. If delivery fails, the same request can be retried for up to 60 seconds. | The issuer's SavedVariables track redemptions. Restoring a backup can make a used invitation valid again. |
| Guest | A separate credential binds the character name, expiration time, roster access and event permissions. The clock starts when the invitation is issued. | Guests connect to regular members. Two guests cannot sync addon data directly with each other. Native chat uses its own password checks. |
| Connection | Each side answers a fresh challenge using HMAC-SHA-256. The proof covers both WoW character names, the session challenge, participant type and guild affiliation. Both sides must confirm the connection before exchanging data. | GuildLoom relies on the sender identity supplied by WoW. Someone with a valid member key and a modified client can misrepresent their guild, main or account relationship. |
| Online roster | GLM4 accepts `WHISPER` messages only from confirmed peers, for configured guilds and permitted categories. A guildless character reports only their own row. | A guild member may report other online members who do not run the addon. Multiple active clients and throttling can delay updates. |
| Client version | A confirmed character can announce its own GuildLoom version via an optional GLA4 capability message. Roster sharing rules apply on send and receipt. The version stays in memory for the current peer session. | The value is self-reported and grants no permissions. The badge requires direct confirmation. An older client or a lost message can leave the version unknown. |
| Shared records | GLMS4 checks that the author matches the confirmed direct sender. The category and destination are checked on both send and receipt. | The author must be online to deliver records to late arrivals. Guests without roster access may still see their group members in the group finder. |
| Roles and blocks | Only a direct message from the verified administrator character can delegate authority. Authorized issuers share their own rules with reachable peers. | Offline or disconnected players can retain earlier permissions. Rotate the key if it leaks or if a player must be permanently excluded. |
| Native chat | GuildLoom joins temporary rooms with separate passwords. When the character owns a room, the addon tries to set its password. The chat input requires a recognized channel connection. | WoW controls chat membership. GuildLoom cannot fully verify password enforcement on the server. Expiring or blocking addon access cannot erase a password someone already knows. |

## Keys and private data

The recommended [KeyGenerator.html](../GuildLoom/KeyGenerator.html) runs locally in a browser. It uses [Web Crypto](https://developer.mozilla.org/en-US/docs/Web/API/Crypto/getRandomValues) to generate 32 random bytes and loads no external resources. A password manager that can generate 64 random hex digits also works. The clipboard may retain copied values after you close the page.

**Create network** starts collecting [mouse movement](https://wowaddons.gg/forever-api/Input) and [timing](https://wowaddons.gg/forever-api/Os) inside the visible form. If more movement is needed when you submit, finish in the larger pad and select **Create network**. The [Forever 71619 API](https://wowaddons.gg/forever-api) has no documented cryptographic random generator. Movement can be predictable or observed. For stronger protection, select **Use my own key** to stop collection and paste a key from Web Crypto or a password manager. Avoid streaming or recording setup.

The collector incrementally hashes samples with SHA-256, tracks 256 distinct positions and requires changes of direction on both axes. The progress bar measures interaction. It cannot certify key strength. Missing input APIs stop collection. There is no timer-only or Lua random fallback. Cancellation, a 90-second collection timeout, switching modes, navigation, closing the window and logout discard the pending input. GuildLoom never sends or saves the samples or raw master key.

Manual entry and rotation still offer **Generate in WoW**. Select **Start mouse input** to begin in the pad and **Use this key** to fill the masked field. To make a private backup, select **Show key**, copy it, then **Hide**. Submit the form separately. Rotation requires confirmation.

**Keep the administrator's master key private.** It is never included in the addon or release. The WoW profile stores readable credentials. Anyone with access to that profile can copy them. Treat derived values, SavedVariables, backups and invitations as sensitive.

For a named invitation, the issuer sends the remaining part of the credential directly to the confirmed character through a WoW addon whisper. Native chat and addon messages lack end-to-end encryption. Keep sensitive personal information off both channels.

The HMAC and SHA-256 code uses a Lua 5.1 subset of [pure_lua_SHA, version 12](https://github.com/Egor-Skriptunoff/pure_lua_SHA/blob/6adac177c16c3496899f69d220dfb20bc31c03df/sha2.lua). [Crypto.lua](../GuildLoom/Crypto.lua) includes the license. Tests check a [test vector from RFC 4231](https://www.rfc-editor.org/rfc/rfc4231#section-4.2) and a known SHA-256 result.

## Rotating the key

1. As the administrator, open **Access → Rotate key** and enter a new random master key. This creates a new network ID and new chat rooms.
2. Connected, verified members receive a notification. Old invitations cannot grant access to the new network. Issue fresh invitations to the remaining members and deliver them privately.
3. Anyone who still sees the previous network must select **Leave** before joining the new one. Replace guild markers with ones for the new network and reauthorize the partner officers who should issue invitations.

Copies of earlier data can remain in the old network, and some participants may still be connected to it.

## Verification

The offline tests load production modules with simulated game APIs. [Access tests](../tests/access.lua) exercise membership, invitations, roles and rotation. [Welcome](../tests/welcome.lua), [discovery](../tests/discovery.lua) and [guild settings](../tests/guild-policy.lua) cover setup, guild offers, owner updates and suspension.

Live testing in Forever is still required. A [player report about rejoining custom channels](https://us.forums.blizzard.com/en/wow/t/wow-forever-custom-chat-channels-with-passwords-cant-be-rejoined-if-everyone-leaves/2403383) concerns a different ruleset. Behavior on EU PvP remains unverified. The [in-game checklist](IN-GAME-TESTS.md) includes a dedicated test for rejoining after everyone logs out.

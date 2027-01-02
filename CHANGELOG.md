# Changelog

## 1.22.2 – 2027-01-02

- Refresh Horizon, Obsidian and Ember with a subtle live indicator, more space between roster rows and a compact arrival card. Officers get a brief gold glow. Classic keeps its original layout.
- Give active loot rolls clearer actions and a highlighted countdown. Master loot and results take less space, with layout changes deferred while the pointer is over the HUD.

## 1.22.1 – 2027-01-02

- When Loot rolls is enabled, hide duplicate WoW group roll popups by default. The HUD still supports scrolling through simultaneous drops. Switch off **Hide WoW roll windows** under `/guildloom rolls` → **Settings** to see both.
- Restore the original popup and mouse controls if a roll fails or the HUD closes. Keep WoW's queue and confirmations intact. Leave gamepad and unsupported choices to WoW.

## 1.22.0 – 2027-01-02

- Add **Loot rolls** as an independent, experimental plugin. Enable it in `/guildloom plugins`, try `/guildloom rolltest` and open the journal with `/guildloom rolls`.
- Show live choices, expiry warnings, master loot, BiS alerts and conditional roll odds. Review observed results, statistics, manual rolls and run recaps.
- Keep other players' observed results local. Each character can opt in to sharing their own latest 64 results and separately to announcing master loot to eligible raid members.
- Include the previously unreleased 1.21.1 changes below.

- **GL-LOOT, GL-PLUGINS** – Loot (experimental) now starts off. Use `/guildloom plugins` to enable it per network. Existing explicit on and off choices, stored awards and sharing settings are preserved. Previously automatic activation alone no longer starts the integration.
- **GL-PRIVACY, GL-UI** – Before opt-in GuildLoom leaves RCLootCouncil untouched and skips raid tracking, loot tooltips and history transfers. That's My BiS remains independent.

## 1.21.0 – 2027-01-02

- **GL-LOOT, GL-PRIVACY** – Enable automatic loot history sync once on an authorized main. GuildLoom sends current and future awards, including imports and alts, to the confirmed guilds. New networks and upgrades start with automatic sharing off. BiS publication stays manual.
- **GL-LOOT, GL-UI** – Detect raid instances, match an unambiguous calendar entry, track attendance locally and open a copyable report with `/guildloom recap`. Compare the last four raids, including participants with no loot.
- **GL-LOOT, GL-BIS** – Group linked characters in your own view and see recent awards in item tooltips alongside enabled BiS priorities. History, reports and CSV keep actual recipients.
- **GL-PLUGINS** – Disabling Loot detaches its RCLootCouncil listener, cancels transfers and restores owned UI changes. Combat-sensitive cleanup waits until combat ends.

## 1.20.1 – 2027-01-02

- **GL-AUTO** – Stop sending background requests to saved contacts without evidence that they are online. Use **Connect** to try an unconfirmed contact manually. Restore connections automatically when channel lists recover after a temporary gap.
- **GL-AUTO** – Stop sending updates to departed players when WoW misses a logout. Back off when a channel entry does not respond.
- **GL-ACCESS** – Wait to redeem personal and guest invitations when your guild roster shows the issuer offline. The original one-minute deadline and confirmation requirement still apply. Existing memberships and reusable keys keep working without the owner online.

## 1.20.0 – 2027-01-02

- **GL-READER, GL-UI** – Open the new chat reader from the roster, network hub, a key binding, `/guildloom chat` or `/guildloom guild`. Search conversations, follow unread counts, copy filtered results and select a character to whisper.
- **GL-PRIVACY, GL-ACCESS** – Keep eight destinations separate. Read available guild history from WoW. Optionally store up to 200 new network messages locally per character. Never relay guild, officer, party, raid or private messages.
- **GL-SUITE, GL-UI** – Invite a character directly to your party with one click from the roster, HUD or chat. No additional Enter or chat draft.

## 1.19.0 – 2027-01-02

- **GL-RANKS, GL-ACCESS** – Define independent network ranks, assign them to members across guilds and review changes with `/guildloom ranks`. Keep existing GL4 access, invitation keys and shared titles.
- **GL-PLUGINS, GL-PRIVACY, GL-SUITE** – Choose 23 permissions per rank. Network owners can delegate lower-rank assignments and restrict network features without changing personal plugin settings.
- **GL-UI, GL-OFFI** – Customize rank badges, login animations and sounds. Show ranks in the roster and profiles, with an optional chat badge.

## 1.18.0 – 2027-01-01

- **GL-TOOLS, GL-UI, GL-SUITE** – Search shared recipes, professions, names and guilds with `/guildloom craft [words]`. Sort the crafter directory and select a character to browse matching recipes and offers.
- **GL-PLUGINS** – Filter rare and epic crafted items by WoW output quality. Existing lists remain searchable. Scan and share again to add quality information.
- **GL-PRIVACY, GL-AUTO** – Preview a complete list before sharing. Withdraw a profession independently of free-text offers. Recheck access after guild changes and reuse unchanged recipe batches while searching.

## 1.17.0 – 2027-01-01

- **GL-AUTO, GL-ACCESS, GL-PRIVACY** – An online member of your listed guild can help you join while officers are away. Choose the offer to join. Existing networks keep their permissions until the owner enables **Guild discovery** and **All members can help** under **Access → Guilds**. Manual invitation keys still require an officer or the owner.
- **GL-WELCOME** – Fresh installs start with your own guild and a neutral setup. Existing networks, credentials, chat labels and profiles stay in place.
- **GL-UI, GL-OFFI** – A fine gold line under the HUD count and a **waiting** label on hover identify missing reports. New arrivals slide in beside the HUD. Officers get a gold crown and a short burst of stars. Preview or disable animations independently of the officer sound in Settings.

## 1.16.0 – 2027-01-01

- **GL-WELCOME, GL-UI** – Create a network with a name and a list of guilds. GuildLoom suggests your current guild and prepares a private key locally as you move your mouse. You can still supply your own key.
- **GL-AUTO, GL-PRIVACY** – Find networks offered by online officers in your guild. Check the owner and issuer, then join with one click or defer. The existing guild information marker still takes priority. Discovery starts enabled for new networks. Owners of existing networks can enable it under **Access → Guilds**.
- **GL-ACCESS** – Add or remove guilds without changing existing credentials. Optionally pause access if the original membership character leaves every listed guild. Settings synchronize on direct connection to the owner with sharing enabled. Removing a guild does not invalidate previously issued keys.

## 1.15.0 – 2027-01-01

- **GL-UI, GL-WELCOME** – Choose Obsidian for a near-black interface with rose highlights or Ember for charcoal and copper. The existing blue Modern theme is now Horizon. Classic keeps its original layout. Hover over the HUD for an explanation of the question mark when a guild report is missing.
- **GL-UI, GL-ACCESS, GL-PRIVACY, GL-AUTO** – A small GuildLoom logo beside the level identifies your own character and confirmed clients with roster access. Hover over a player to see their reported version. Older clients can appear with an unknown version. An unmarked character may still have the addon.

## 1.14.2 – 2027-01-01

- **GL-TOOLS, GL-UI** – Set up **Privat** as a docked WoW chat tab. Existing layouts keep their positions and filters. To dock a previously detached window, drag its tab next to General.
- **GL-SUITE, GL-UI, GL-PLUGINS** – Find **Play chess**, **Chess leaderboard** and your rating at the top left of **Games**. The buttons under the tic-tac-toe board now control that game only.

## 1.14.1 – 2027-01-01

- **GL-TOOLS, GL-PLUGINS** – WowUp can identify the complete suite for WoW Forever by its versioned `-forever.zip` filename. In **Get Addons → Install from URL**, enter `https://github.com/dennisclausen/guildloom` once. You can then turn on **Auto Update** for GuildLoom. The in-game features, membership and saved data are unchanged.

## 1.14.0 – 2027-01-01

- **GL-REPORTS, GL-ACCESS** – The network owner can choose one member or officer main under **Access → Members → Assign feedback recipient**. That main receives new suggestions without gaining invitation or management rights. Bug reports and optional diagnostics still go to the owner.
- **GL-UI, GL-TOOLS** – The form, preview and sent list identify the recipient. Open `/guildloom reports` to read, copy or resolve suggestions. Choose **Review again** to approve a new destination for a stopped suggestion.
- **GL-PRIVACY, GL-PLUGINS** – The existing Bugs & suggestions plugin checks the assigned character and appointment before sending. No forwarding or extra copy. Install the full suite on all clients. Older senders still use the owner inbox. Changes reach members when they connect directly to the owner.

## 1.13.0 – 2027-01-01

- **GL-REPORTS, GL-UI** – Use `/guildloom suggest`, `/guildloom vorschlag` or `/guildloom idee` to send an improvement idea to the owner. The new form keeps its own draft and sends no diagnostic attachment.
- **GL-PLUGINS, GL-TOOLS** – The same plugin now appears as **Bugs & suggestions**. Filter the inbox and sent items by type. Review, copy, resolve, reopen and delete suggestions using the existing controls.
- **GL-PRIVACY, GL-ACCESS** – Keep the existing private delivery rules. Owners on 1.12.0 can read suggestions with a `[Suggestion]` title prefix. Updating restores the category and preserves existing reports and queued deliveries.

## 1.12.0 – 2027-01-01

- **GL-REPORTS, GL-UI** – Members can describe any problem with `/guildloom bug`. Review the exact text and choose whether to include a system snapshot or the latest local Lua error. The owner can read, copy, resolve, reopen and delete reports in `/guildloom reports`.
- **GL-ACCESS, GL-PRIVACY** – Send only to the authenticated network owner through addon whispers. Retain the queue across reloads for up to seven days. Confirm delivery after the receiver assembles a complete report. Omit the sender field from copied text.
- **GL-PLUGINS, GL-TOOLS** – Add the optional Bug reports plugin to the full suite. Use `/guildloom errors` for local diagnostics during setup. Upgrade all nine folders together.

## 1.11.0 – 2027-01-01

- **GL-TOOLS, GL-UI** – Set up an optional floating WoW window named **Privat** with `/guildloom privat` or **Chat & status**. Reuse an existing window and preserve its layout. Include party, raid, guild, whispers, instance chat and GuildLoom.
- **GL-AUTO, GL-PRIVACY** – Restore the selected tab by name after reconnecting or renumbering. Remember additional windows checked in WoW for the main GuildLoom channel. Restore custom labels and class colors when EllesmereUI reuses a display.

- **GL-UI, GL-TOOLS, GL-ACCESS** – Save valid edits to the local chat label as you type. Keep each network's label across reloads and alts. Clearing the field restores the automatic label. Invalid input leaves the last valid value in use.

## 1.10.1 – 2027-01-01

- **GL-UI, GL-TOOLS** – The display-name switch now saves on click for new GuildLoom messages in WoW and EllesmereUI. Closing settings without pressing Save keeps your choice on every character. Other drafts stay untouched.

## 1.10.0 – 2026-12-31

- **GL-PLUGINS, GL-TOOLS, GL-UI** – Install all eight folders from one ZIP. Expand GuildLoom in WoW AddOns or search seven plugins in the Classic or Modern plugin manager.
- **GL-SUITE, GL-COMMUNITY, GL-ACCESS, GL-PRIVACY** – Switch Games, Crafting, PvP assistance, Guild management and Polls independently. Keep network permissions, stored data, events and chat. Finish an active chess match before turning off Games.
- **GL-BIS, GL-LOOT, GL-AUTO** – Manage Loot and That's My BiS independently. Keep partial BiS transfers and open imports when toggling unrelated features.

## 1.9.0 – 2026-12-31

- **GL-PLUGINS, GL-UI, GL-SUITE** – Manage optional extensions per network in GuildLoom or compatible EllesmereUI settings. Open the new loot pages in Classic and Modern.
- **GL-LOOT, GL-TOOLS, GL-COMMUNITY** – Link a raid, review player awards and display priorities and previous loot in RCLootCouncil. Native voting and raid permissions stay with RCLootCouncil.
- **GL-BIS, GL-ACCESS, GL-PRIVACY, GL-AUTO** – Preview local That's My BiS CSV and Gargul Raw imports. Export local awards in batches of 150. Officers can publish snapshots to allowed guilds after confirmation. No external service is required.

## 1.8.0 – 2026-12-31

- **GL-ACCESS, GL-WELCOME, GL-PRIVACY** – Create and copy one reusable key for every listed guild. Wait for delayed WoW guild data. Set up optional automatic admission through a public guild marker and a designated online network officer or administrator.
- **GL-AUTO, GL-TOOLS, GL-UI** – Stop sending addon whispers to known offline characters after a character switch. Restore the saved display name and main when opening an alt's profile. Enter now saves the display name.
- **GL-SUITE, GL-TOOLS, GL-PRIVACY, GL-UI** – Open **Games → Chess leaderboard** to see Elo, wins, losses and draws once per membership. Scores sync directly when players are online together and game sharing is enabled.

## 1.7.0 – 2026-12-31

- **GL-COMMUNITY, GL-TOOLS, GL-UI** – Set invite and pull times in the UTC calendar. Start 15 minutes apart, adjust either time and choose Instance, OG, UC or a custom meeting point. Preserve older events and RSVPs.
- **GL-ACCESS, GL-PRIVACY, GL-SUITE, GL-UI, GL-WELCOME** – Play chess between network members from Games. Choose untimed or 3, 5 or 10 minutes per side. View personal Elo and results in My profile. Both players need a chess-capable version.

## 1.6.1 – 2026-12-31

- **GL-ACCESS, GL-AUTO, GL-PRIVACY** – Exercise the shipped GL4 membership checks in the transport, service, feature and network tests. Remove unreachable public chat, roster relay and profile setup paths. Keep the existing GL4 protocol, memberships and settings. [#27](https://github.com/dennisclausen/guildloom/issues/27)

## 1.6.0 – 2026-12-30

- **GL-TOOLS, GL-UI** – Enable **Show only display names in chat** to replace the visible character name when a player has a display name. Keep the active character's class color, level and clickable player link. This local option starts off.
- **GL-UI, GL-SUITE, GL-TOOLS** – Switch between full windows without mixing their titles, buttons and forms. Use **Back** to return with your search, hub form or sharing draft intact. Closing a window leaves it closed.
- **GL-UI, GL-ACCESS, GL-WELCOME** – Keep pop-ups above their owner, clear private invitation fields on exit and discard return paths when access ends. Hide the hub's form scrollbar when all fields fit.

## 1.5.0 – 2026-12-30

- **GL-TOOLS, GL-UI** – Show a known level below 60 in gray after the sender in network chat. Keep character names, player links and class colors in native WoW and EllesmereUI Chat.
- **GL-UI, GL-ACCESS, GL-PRIVACY** – Add **My profile** and `/guildloom profile` for an optional display name and main character. Share saved choices with authorized roster peers. Search for either name and inspect the profile in the roster or HUD. Membership and officer rights stay with the original character.

## 1.4.0 – 2026-12-30

- **GL-UI, GL-WELCOME** – Show a compact icon and online count by default in both styles. Hover for the full network name and roster. Turn off dimming or bring back the full bar independently in Settings.
- **GL-UI** – Drag the HUD in WoW Edit Mode or EllesmereUI Unlock Mode even when locked during play. GuildLoom saves its position on drop.

## 1.3.1 – 2026-12-30

- **GL-TOOLS, GL-UI** – Restore personal chat labels on new lines shortened to a number by EllesmereUI Chat 10.2.8. Keep WoW's channel targets and EllesmereUI's visible text aligned. Leave other chats and settings alone.
- **GL-UI, GL-EMOJI** – Follow the player's WoW guild color for network chat, typed text and the settings preview. Retain class colors, item links, emoji and the separate group and trade label colors.

## 1.3.0 – 2026-12-30

- **GL-UI, GL-TOOLS** – Show a short, color-coded name and a small GuildLoom crest in the native editor. Keep the clickable channel number on incoming lines. The default network uses **G‘schichten**.
- **GL-UI, GL-PRIVACY** – Preview a personal label of up to 16 characters in settings, or switch back to native names. Label changes stay local and require no reconnect.
- **GL-ACCESS, GL-EMOJI** – Hide the owner's immediate password confirmation during automatic setup. Keep failures, changes by other players, WoW links and emoji visible.

## 1.2.1 – 2026-12-30

- **GL-TOOLS, GL-EMOJI** – Fix `/bund`, `/loom` and the group and trade commands closing the chat field immediately. Open the draft after WoW clears the command. The player still presses Enter to send.
- **GL-ACCESS, GL-PRIVACY, GL-SUITE** – Reattach protected channels after a delayed join or chat tab refresh. Avoid duplicate subscriptions and keep a newly focused whisper intact.
- **GL-UI, GL-TOOLS** – Fix player tooltips on Forever build 71619 by passing just the sanitized name to WoW.

## 1.2.0 – 2026-12-30

- **GL-UI, GL-TOOLS, GL-SUITE** – Modern now has a shared sidebar, illustrated header, icons, clearer filters, switches and full guild names in the roster. Classic keeps its compact controls. No extra addon is required.
- **GL-WELCOME, GL-ACCESS, GL-PRIVACY** – Update the welcome guide, access forms and sharing controls. Correct the key generator's button positions in both styles.
- **GL-UI, GL-KEY** – The group of connected guilds is now called a **Guild Network** in English and a **Gildenverbund** in German. Names, memberships, invitations, saved settings, key bindings, `/loom` and `/bund` stay the same. Replace the old addon folder when updating because two internal Lua files have new names.

## 1.1.1 – 2026-12-30

- **GL-ACCESS, GL-WELCOME, GL-PRIVACY, GL-UI** – Fix **Show key** leaving the master key masked. The selected copy appears in a separate field that clears when hidden, closed or unfocused.
- **GL-ACCESS, GL-AUTO, GL-TOOLS** – Allow creation and joining when Forever returns empty realm names. Use region, game mode and faction for membership and keep surnames in invitations, whispers and rosters. Retry late login data on world entry or the next setup attempt and check for saved access first.

## 1.1.0 – 2026-12-30

- **GL-ACCESS, GL-WELCOME** – Add an optional local mouse-based generator to creation and rotation. The offline Web Crypto generator and password managers remain recommended for stronger security. Existing users keep their current keys.
- **GL-PRIVACY, GL-UI** – Collect only after an explicit start inside the input pad. Stop on completion, timeout, cancellation, close or logout. Reveal the key only on request, re-mask it on focus loss and preserve the masked input on recoverable errors.

## 1.0.1 – 2026-12-30

- **GL-WELCOME, GL-ACCESS, GL-UI, GL-SUITE** – Fix the empty first-login window on Forever build 71619. Pass explicit font flags when creating and restyling fields. Wait for the complete form before showing it. Closing an interrupted form is safe and the next open retries setup.
- **GL-UI, GL-TOOLS** – Show the GuildLoom shield in the addon list, welcome guide and README. Verify the icon path and texture in the release checks.
- **Updating from 1.0.0** – Close WoW, replace the addon folder and keep your SavedVariables. If setup did not finish, run `/guildloom welcome`. No new invitation is needed for existing members.

## 1.0.0 – 2026-12-30

GuildLoom 1.0 establishes the [compatibility policy](docs/GIT-WORKFLOW.md#versioning) for commands, access and saved profiles. Keep your existing invitation and SavedVariables when updating from 0.4–0.8. No key rotation is necessary. The [release review](docs/REVIEW-1.0.0.md) covers the evidence and outstanding live checks for Forever build 71619.

- **GL-WELCOME, GL-ACCESS** – Retry delayed login data, accept wrapped invitation codes, cancel pending requests on close and keep keys masked if copying fails. Officers can manage blocks. Blocking an alt preserves its main's membership.
- **GL-UI, GL-KEY, GL-TOOLS** – Fit windows to small displays, reset all roster filters together and mark incomplete counts with **?**. Find contacts and **Chat & status** directly in Settings. Use `/guildloom help` to replay the guide.
- **GL-AUTO, GL-OFFI** – Pace large updates, reuse valid lists and recover interrupted transfers. A guest with roster access can see both guilds even when already in one of them. Guests receive neither officer flags nor shared zones.
- **GL-EMOJI, GL-PRIVACY** – Move joined topic rooms with the selected tab, check channel identity and protect open whispers when a delayed chat connection returns. Keep fallback contacts and data-sharing preferences with each membership.
- **GL-COMMUNITY, GL-SUITE** – Avoid repeated scans of requests, decisions and poll totals. Skip muted records without blocking later pages. Limit retries for unavailable recipients and keep other transfers moving.
- **GL-TOOLS** – Check module order and versions, package only the 29 required files and verify each against its source.

## 0.8.0 – 2026-12-30

- **GL-OFFI, GL-UI** – Added a 0.94-second German “Achtung!” call for newly online guild leaders and officers, with an account-wide toggle and independent preview in Settings. Login, reload and promotions remain silent.
- **GL-AUTO, GL-ACCESS, GL-PRIVACY** – Carry an optional officer indicator in the existing authenticated roster exchange. Older clients receive ordinary rows. Guest access excludes the indicator. Native rank names, numbers and permissions stay local.

## 0.7.0 – 2026-12-30

- **GL-EMOJI, GL-UI** – Added 32 original pixel emoji, a picker next to the chat editor and on the roster, and a local setting. Hover over an icon to learn its shortcode. Both styles support English and German.
- **GL-ACCESS, GL-TOOLS** – GuildLoom renders icons only in confirmed alliance, group finder and trade rooms. The picker and supported Unicode in command drafts use readable shortcodes. WoW still handles sending. Other channels and local history keep their text.

## 0.6.0 – 2026-12-30

- **GL-WELCOME** – Added a first-login guide with separate paths for joining and creating an alliance. Members can defer setup and reopen it with `/guildloom welcome`, `/guildloom setup` or `/guildloom hilfe`. Existing members and eligible alts skip the automatic welcome.
- **GL-UI, GL-PRIVACY** – Preview Classic or Modern and choose HUD visibility and data sharing before connecting. The optional five-topic tour and quick start are available in English and German.
- **GL-ACCESS** – The guide reuses the masked access forms. Personal and guest invitations wait for issuer confirmation. Organizers can issue the first invitation during setup. Only fields relevant to the selected invitation type appear.

## 0.5.0 – 2026-12-30

- **GL-UI, GL-SUITE, GL-KEY** – English is the default language for the roster, hover HUD, settings, access wizard, alliance hub, chat messages and key binding. German clients (`deDE`) use German automatically in Classic and Modern. Missing translations fall back to English.
- **GL-TOOLS** – Added `/loom`, `/loomgroup` and `/loomtrade`. Use `/guildloom access` for membership. The original German aliases work on all clients. The offline helper is now `KeyGenerator.html`. Project documentation and developer guidance are in English.
- **GL-ACCESS, GL-PRIVACY** – The 0.4 membership, saved settings and messages remain valid across languages. Both languages use the same network identifiers. Shared recipe lists and built-in game results display in the reader's language and preserve player text.
- Added offline checks for translation coverage, format arguments, mixed-language invitations, access after a language change and both full client suites.

## 0.4.0 – 2026-12-30

- **GL-ACCESS** – Closed access by default, reusable member keys, personal one-time invitations and guest access with expiry and optional permissions. Administrators and officers can block members.
- **GL-AUTO** – One sign-in per WoW account, realm and faction. Guildless alts appear on the HUD with their main character, level and zone.
- **GL-PRIVACY** – Temporary password channels and mutual verification before data exchange. Roster and record updates go directly to confirmed characters. Authors must be online to resend records.
- **GL-UI** – Added setup, invitations and member management to both styles under `/guildloom zugang`.
- **Upgrading from 0.3** – The public profile was retired. Older codes, channels and clients cannot join the new alliance. The organizer sets up a new alliance. Existing local data stays under the old network.

## 0.3.0 – 2026-12-30

- **GL-AUTO** – Compact rosters and incremental updates between compatible clients. Diagnostics show the channel, peer connections and age of the last roster separately.
- **GL-PRIVACY** – Configure sending and receiving per guild and data category. Applications, decisions, ledger entries and personal notes stay local. Previous recipients may still have copies.
- **GL-UI** – The scrollable hover panel divides space among guilds. Added favorites, private notes, main and alt links, sortable columns and level, class and zone filters. Players can choose a chat window for `/bund`.
- **GL-COMMUNITY** – Group listings and requests, raids with sign-ups, polls, application status, activity overview and copyable alliance profiles.
- **GL-TOOLS** – Local recipe scanning with explicit sharing, optional short-lived location reports and PvP assistance with waypoints.

## 0.2.2 – 2026-12-30

- **GL-UI** – Corrected the preset name for stories and ZDF Fernsehgarten to “G‘schichten aus dem Fernsehgarten”. The migration inserts U+2018 after the G only for the previous default. Custom labels are preserved.

## 0.2.1 – 2026-12-30

- **GL-UI** – The default alliance for stories and ZDF Fernsehgarten became “Gschichten aus dem Fernsehgarten”. The update replaced the placeholder “Gildenbund” once for that preset. Other names and alliances were preserved.
- **GL-UI** – The HUD adjusts its width to the name in both styles. Editing the alliance name updates the local display without changing the connection, channel or shared records.
- The sharing notice included applications, decisions and ledger entries exchanged at the time.

## 0.2.0 – 2026-12-30

This early release targeted Forever 1.60.1, build 71619, interface 16001. Live multi-client acceptance was pending.

- **GL-AUTO** – Automatic channel join and bounded peer discovery for the initial Horde guilds on EU PvP. Added fallback contacts, reconnection and retained chat drafts.
- **GL-SUITE** – Alliance hub for offices, rooms, applications, a manual ledger with CSV export, zone lists, local tic-tac-toe, notices, events and crafting.
- **GL-SUITE** – Persistent versioned entries, source indicators, author-controlled editing, deletion records and bounded catch-up over GUILD/WHISPER. Reported offices and ledger entries did not prove authority or payment.
- **GL-UI** – HUD by the minimap or freely positioned. Classic and Modern styles for the alliance hub. Modern uses charcoal and cyan, thin black borders and class colors.
- **GL-KEY** – Configurable roster shortcut under AddOns → GuildLoom.
- Documented a single-branch review and release process using SemVer, Conventional Commits and requirement IDs.

Rooms used ordinary channels. Officer chat stayed in the player's own guild. The map had no live pins. Tic-tac-toe ran locally against the computer. Full feature parity with Olympus was outside the release scope. Test results and CI status were tracked per release commit.

## 0.1.0 – 2026-12-30

First standalone GuildLoom release for Forever 1.60.1, build 71619, interface 16001.

- Shared native alliance channel via `/bund`. Guild chat stayed separate.
- Configurable guild list and alliance ID, preset for stories and ZDF Fernsehgarten.
- Complete atomic rosters over GUILD/WHISPER with reporter election, discovery and optional contacts.
- Online roster with search, guild filters, scrolling and whispers.
- Movable hover HUD, Classic and Modern styles, settings in Blizzard's settings window.
- Offline tests and CI configuration. Live testing with two Forever clients remained open.

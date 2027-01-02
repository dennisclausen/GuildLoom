# Raid loot and plugins

Install all ten [suite folders](PLUGINS.md) together. RCLootCouncil remains an optional separate addon.

For group roll buttons, personal wishlists and live master-loot notices, enable [Loot rolls](ROLLS.md) separately. It works while the RCLootCouncil module is off. Its per-character result sharing has its own consent controls.

Open **Plugins** in the network hub or type `/guildloom plugins`. Enable **Loot (experimental)** to use the integration. It starts off. **That's My BiS** stays enabled independently. Alts share settings and records on the same account, game environment, faction and network. Guests have no plugin access.

**Upgrading from 1.21.0** preserves explicit on and off choices. If Loot ran by default without a saved choice, it now stays off until you enable it. Previously stored history and settings, including any automatic sharing consent, remain available and resume when enabled. Leaving the companion folder checked in WoW only loads the plugin for selection.

Both Classic and Modern work on their own. With a compatible [EllesmereUI plugin API](https://github.com/EllesmereGaming/EllesmereUI/blob/v10.2.9/PLUGINS_API.md), its GuildLoom page offers the same switches. GuildLoom uses WoW addon messages and manual copy and paste. It needs no companion server. Keep website credentials in your browser.

## Before the raid

1. On [That's My BiS → Guild → Exports](https://thatsmybis.com/wiki/exports), copy a combined loot CSV, an individual wishlist, priority, received items or guild item notes CSV, or **Gargul → Raw** JSON. Include the CSV header. The encoded Gargul string is unsupported.
2. Open `/guildloom bis` → **Import lists**. Paste the text and click **Preview**. Check the categories, sample rows and duplicates. The first matching entry wins. **Apply import** replaces the listed local categories. Gargul replaces wishes, priorities and notes together. Keep each paste within 2 MiB and the local lists within 10,000 rows total.
3. Search **That's My BiS** by character or item ID. Item tooltips show up to five outstanding priorities and wishes. Toggle them under **Import lists**. This works without RCLootCouncil.
4. For voting, install and enable [RCLootCouncil for Forever](https://www.curseforge.com/wow/addons/rclootcouncil/files/10446673) separately. Enable its loot history. Outside combat, open `/guildloom loot` → **RCLootCouncil**. Leave **Track attendance** and **Match calendar** on for automatic raid detection, or select a specific GuildLoom event.
5. To share live awards, the master looter needs Loot enabled, native history recording and an authorized membership main in a listed guild. On that character, [enable auto-sync](#optional-network-sharing) once. A regular raider can receive published awards without installing RCLootCouncil.

![Offline preview of the Modern loot history with sample awards](loot-history.png)

## During the raid

RCLootCouncil handles the council, votes, awards and raid permissions. Open its original windows from the **RCLootCouncil** tab. **Use GuildLoom colors** applies the current theme for this session on compatible versions. **Restore RCLC colors** switches back.

With compatible voting columns, **Wishlist** shows the candidate's outstanding priority or wish for that item. **Previous loot** shows time since their latest award and how often they received that item.

Item tooltips show the three most recent awards for that item, with recipient, UTC date and off-spec marker where applicable. Turn this part off with **Item tooltips** on the RCLootCouncil tab. The BiS tooltip setting is independent.

GuildLoom captures live history on the master looter's character in a listed guild. Check **Loot history** and **Loot statistics**. Live awards can include visiting raiders. Use **Import history** outside combat to copy up to 300 recent eligible awards for known network or guild characters. GuildLoom keeps the newest 1,000 local awards and skips existing RCLC IDs. Later edits or deletions in RCLC do not update those copies.

On entering a raid instance, GuildLoom looks for one visible calendar event whose title or meeting point matches the instance or a known abbreviation. The window opens an hour before pull and closes an hour after the scheduled end. If several events match, choose one manually. An explicit selection takes priority inside its window. An older selection still filters manual imports, while the live raid can match a newer event. **Unlink raid** clears the manual override. Disable **Match calendar** to prevent automatic linking.

Attendance records online characters observed in the instance, including swaps. Signups, offline players and people waiting outside do not count. The local log holds up to 32 sessions with 80 distinct characters per session. A short zone exit has a three-minute grace period while grouped. Reloading in the same instance within ten minutes can resume the session. Turn off **Track attendance** to stop local recording and automatic matching.

## After the raid

- The local summary points to `/guildloom recap` (German alias `/guildloom raidbericht`). In **Raid reports**, switch raids with the top arrows and page through awards below. **Copy report** selects the full report including other pages. Press **Ctrl+C** to copy. GuildLoom never posts it to chat automatically.
- **Loot statistics → Last 4 raids** shows total awards, off-spec count, latest award within those raids and locally observed participation. Players observed without any loot appear first. A shared event with no local attendance contributes awards only. The attendance denominator includes only raids with observations. Unlinked awards without a matching local session appear grouped by instance and UTC day, outside the four-raid comparison.
- **Group alts** uses local main links and known membership identities. It applies to statistics, recipient counts, history filters, previous loot and award tooltips. Two identical display names never create a link. The setting is personal and starts off. Original recipient names stay in history, raid reports and the website export.

![Offline preview of grouped four-raid statistics](loot-statistics.png)

With both plugins enabled, open **Export awards**. Check the selected raid or choose **All local awards**. Each CSV page includes a header and up to 150 local awards with their original IDs. Shared awards and imported BiS lists are excluded.

Click **Select all**, then press **Ctrl+C**. In [That's My BiS → Loot → Assign Loot](https://thatsmybis.com/wiki/loot-assignment), choose **Import Loot From CSV**, paste one page and click **Load Data**. Check recipients, dates, off-spec flags and duplicates before **Submit**. Repeat for each page. Only someone with website assignment permission can save a batch.

## Optional network sharing

1. On the publishing main, check the Loot plugin and rank permission to publish loot. Enable network data sharing and review the send and receive switches for **Loot history and BiS lists** under `/guildloom privacy`. Recipients need Loot enabled and permission to receive from the publisher's guild.
2. In **Loot history**, choose **Enable auto-sync**, review the guild names and confirm. This shares all eligible local awards and imports, including future records and records from alts in this network. Alts cannot publish directly. Their records sync when the authorized main returns. For a single snapshot, leave auto-sync off and confirm **Publish** instead.
3. Newly allowed guilds stay outside the original automatic audience. Stop auto-sync and confirm it again to include them. Disabling a route, losing rights or disabling the plugin pauses the corresponding transfer. Re-enabling the plugin restores the saved setting. **Stop auto-sync** freezes the last snapshot. **Withdraw** also stops automatic publication and requests removal.

- **Loot history** publishes all local awards, including character, item, time, raid and encounter details. Search and raid filters do not narrow the publication.
- **That's My BiS** publishes local wishes, priorities and received items. Notes, votes and response text stay out of both publications.
- Automatic sync batches new awards for two seconds. Clients with the previous version of a snapshot can request only the new rows. New arrivals, older clients and missed updates use full transfers. Receivers switch to a new version only after complete validation. No peer republishes another player's history.
- The wire limit is 144 KiB per snapshot. Automatic sync keeps the newest complete awards that fit and reports the count if needed. All 1,000 local slots remain available. Manual publication is all-or-nothing, with up to 4,000 BiS rows. Recipients can cache up to eight publishers per category. Stay online until members have synced. No external server holds the data.
- Use **Withdraw** separately for each category before disabling sharing. Clearing local lists leaves publications intact. Offline members and players with sharing disabled may retain copies. See [access and privacy](ACCESS.md).

## Turning Loot off

Disable **Loot** under `/guildloom plugins`. GuildLoom immediately stops capture, attendance, history tooltips and loot transfers. It unregisters its history listener and removes its own voting columns. Changes to live windows can wait for combat to end. RCLootCouncil retains control of voting, awards, its saved profile and history. That's My BiS remains independently selectable.

## Registering another plugin

Declare `## Dependencies: GuildLoom` in your addon's TOC and register once at file load.

```lua
GuildLoom_RegisterPlugin("raid_counter", {
    title = "Raid counter",
    description = "Count opens for the current network.",
    defaultEnabled = false,
    Enable = function(self)
        self.db.opens = self.db.opens or 0
    end,
    Open = function(self)
        self.db.opens = self.db.opens + 1
        print(self.title, self.db.opens)
    end,
})
```

Use a unique lowercase ID starting with a letter. Digits and underscores are allowed. Keep persistent values in `self.db`. Release timers and event handlers in `Disable` and avoid retaining the database after shutdown. Use `OnAddonLoaded(self, name)` for dependencies loaded later. If a callback fails, GuildLoom stops the affected module. Enable it again in **Plugins** to retry.

# Raid loot and plugins

Install all eight [suite folders](PLUGINS.md) together. RCLootCouncil remains an optional separate addon.

Open **Plugins** in the network hub or type `/guildloom plugins`. **Loot** and **That's My BiS** start enabled for members. You can switch either off without deleting its data. Alts share settings and records on the same account, game environment, faction and network. Guests have no plugin access.

Both Classic and Modern work on their own. With a compatible [EllesmereUI plugin API](https://github.com/EllesmereGaming/EllesmereUI/blob/v10.2.9/PLUGINS_API.md), its GuildLoom page offers the same switches. GuildLoom uses WoW addon messages and manual copy and paste. It needs no companion server. Keep website credentials in your browser.

## Before the raid

1. On [That's My BiS → Guild → Exports](https://thatsmybis.com/wiki/exports), copy a combined loot CSV, an individual wishlist, priority, received items or guild item notes CSV, or **Gargul → Raw** JSON. Include the CSV header. The encoded Gargul string is unsupported.
2. Open `/guildloom bis` → **Import lists**. Paste the text and click **Preview**. Check the categories, sample rows and duplicates. The first matching entry wins. **Apply import** replaces the listed local categories. Gargul replaces wishes, priorities and notes together. Keep each paste within 2 MiB and the local lists within 10,000 rows total.
3. Search **That's My BiS** by character or item ID. Item tooltips show up to five outstanding priorities and wishes. Toggle them under **Import lists**. This works without RCLootCouncil.
4. For voting, install and enable [RCLootCouncil for Forever](https://www.curseforge.com/wow/addons/rclootcouncil/files/10446673) separately. Enable its loot history. Outside combat, open `/guildloom loot` → **RCLootCouncil**. Use **Link a raid** to select a GuildLoom event before recording or importing awards.

![Offline preview of the Modern loot history with sample awards](loot-history.png)

## During the raid

RCLootCouncil handles the council, votes, awards and raid permissions. Open its original windows from the **RCLootCouncil** tab. **Use GuildLoom colors** applies the current theme for this session on compatible versions. **Restore RCLC colors** switches back.

With compatible voting columns, **Wishlist** shows the candidate's outstanding priority or wish for that item. **Previous loot** shows time since their latest award and how often they received that item.

GuildLoom captures live history on the master looter's character in a listed guild. Check **Loot history** and **Loot statistics**. Live awards can include visiting raiders. Use **Import history** outside combat to copy up to 300 recent eligible awards for known network or guild characters. GuildLoom keeps the newest 1,000 local awards and skips existing RCLC IDs. Later edits or deletions in RCLC do not update those copies.

For scheduled raids, only awards from one hour before pull through one hour after the scheduled end qualify for the link. Import skips awards outside that window. Live awards outside it remain unlinked. **Unlink raid** leaves existing links intact.

## After the raid

With both plugins enabled, open **Export awards**. Check the selected raid or choose **All local awards**. Each CSV page includes a header and up to 150 local awards with their original IDs. Shared awards and imported BiS lists are excluded.

Click **Select all**, then press **Ctrl+C**. In [That's My BiS → Loot → Assign Loot](https://thatsmybis.com/wiki/loot-assignment), choose **Import Loot From CSV**, paste one page and click **Load Data**. Check recipients, dates, off-spec flags and duplicates before **Submit**. Repeat for each page. Only someone with website assignment permission can save a batch.

## Optional network sharing

Imports and awards stay local until the network administrator or a delegated network officer confirms **Publish** on their authorized character. Check **Enable network data sharing** in settings and the per-guild send and receive switches for **Loot history and BiS lists** under `/guildloom privacy`.

- **Loot history** publishes all local awards, including character, item, time, raid and encounter details. Search and raid filters do not narrow the publication.
- **That's My BiS** publishes local wishes, priorities and received items. Notes, votes and response text stay out of both publications.
- Each publication is a snapshot of up to 4,000 rows and 144 KiB. Publish again after changing data or adding recipients. Members receive complete snapshots directly from the online publisher. Recipients can cache up to eight publishers per category. Transfers share a limited send budget. Publish large lists well before the raid and stay online until the recipients have synced.
- Use **Withdraw** separately for each category before disabling sharing. Clearing local lists leaves publications intact. Offline members and players with sharing disabled may retain copies. See [access and privacy](ACCESS.md).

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

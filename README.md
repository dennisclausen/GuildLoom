<p align="center"><img src="docs/guildloom.svg" width="96" height="96" alt="GuildLoom logo"></p>
<h1 align="center">GuildLoom</h1>

GuildLoom connects up to 32 guilds in the same region, game mode and faction through a shared WoW chat channel, a searchable online roster and a compact hover HUD. Start with one guild or invite several. Each network has its own name, members and credentials.

[Set up automatic updates](#install-or-update) · [Latest release](https://github.com/dennisclausen/GuildLoom/releases/latest) · [Access and security](docs/ACCESS.md) · [Changelog](CHANGELOG.md)

**Version 1.22.2** targets WoW Forever 1.60.1, build 71619, interface 16001. Try [Loot rolls](docs/ROLLS.md) for group loot, BiS alerts and a searchable roll journal. Both this plugin and the [RCLootCouncil integration](docs/LOOT.md) are experimental and opt-in. The [full suite](docs/PLUGINS.md) ships in one ZIP with nine optional plugins grouped under GuildLoom. Existing GL4 memberships and settings remain valid. [Live verification](docs/IN-GAME-TESTS.md) is pending.

GuildLoom uses English by default. German WoW clients (`deDE`) display German automatically. Both Classic and Modern follow the client language. Guild and network names stay as entered. See [chat emoji](#chat-emoji) for shortcode handling. A zone or recipe name supplied by another player's client may appear in that player's language.

## Install or update

### Automatic updates with WowUp

Close WoW. In [WowUp](https://wowup.io/), select **WoW Forever → Get Addons → Install from URL**. Paste this address and click **Install**.

```text
https://github.com/dennisclausen/GuildLoom
```

Under **My Addons**, right-click **GuildLoom** and enable [Auto Update](https://wowup.io/guide/my-addons/addons). Keep WowUp running for automatic checks. To get an update immediately, choose **Check Updates** and then **Update** next to GuildLoom if available.

Already installed by hand? Set up the repository once as above. [WowUp tracks GitHub repositories](https://wowup.io/guide/get-addons/overview). Pasting a ZIP link installs a single copy and leaves updates disabled.

### Manual download

Close WoW and download the **GuildLoom-…-forever.zip** asset from the [latest release](https://github.com/dennisclausen/GuildLoom/releases/latest). GitHub's automatic source archives have a different layout. Extract **all ten folders side by side** in `World of Warcraft/_forever_/Interface/AddOns/`, replacing the previous GuildLoom folders. Check for both `AddOns/GuildLoom/GuildLoom.toc` and `AddOns/GuildLoom_Reports/GuildLoom_Reports.toc`.

### After installation

Keep your `WTF` folder. Start WoW and enable GuildLoom. **Updating from 0.4 or newer** preserves existing data. GuildLoom restores membership automatically in the same game environment. A profile saved under a previous realm name stays separate from a regional profile. If the guide opens unexpectedly, check your region, mode and faction before joining again.

**Coming from 0.3 or earlier?** Update together and use the guide to set up a network. Old GL1 profiles cannot grant access. Previously saved data stays in its original storage area. Older public rooms may still exist outside GuildLoom.

Expand **GuildLoom** under **AddOns** to see all nine modules. Open `/guildloom plugins` for the [plugin manager](docs/PLUGINS.md). Existing members can skip setup.

![Modern roster with the navigation sidebar and two guilds](.previews/01-roster.png)

The roster and [welcome guide](docs/modern-guide.png) are offline previews with sample characters. WoW renders text and spacing on your own display.

## Start playing

| What you want to do | Where to start |
| --- | --- |
| Join your guild's existing network | Log in on your main. [Choose a network offered by your guild](#join-an-existing-network) or paste a private `GL4.` invitation. |
| Set up the network for everyone | [One organizer creates it](#create-a-network). [Invite one representative per partner guild](#add-a-partner-guild) to help other members join. |
| Chat with both guilds | Type `/bund Hello :wave:`, then press Enter in the opened chat editor. `/g` stays in your guild. |
| Read and reply in one window | Type `/guildloom chat` or select **Network chat** from the roster. Open `/guildloom guild` for your own guild. |
| See who is online | Hover over the count near the minimap or type `/guildloom`. Bind the main window under **Key Bindings → AddOns → GuildLoom**. |
| Change the look or mute the officer alert | Right-click the HUD or type `/guildloom settings`, make your changes and click **Save**. |
| Suggest an improvement | Type `/guildloom suggest` and check the [recipient](#choose-who-receives-suggestions) before sending. |
| Report a problem | Describe it with `/guildloom bug`. The network owner reads the [inbox](#bug-reports) with `/guildloom reports`. |
| Get help | Use `/guildloom help` for the guide or [check your connection](#connection-help). |

Use **Back** to return to the previous view with your search or draft intact. In the [Modern hub](docs/hub-navigation.png) it appears at the bottom of the sidebar. In Classic it appears in the header. **×** closes the current view. Saving or canceling [My profile](#my-profile) returns you to the view that opened it.

## First login

If you haven't set up GuildLoom yet, the welcome guide opens on your first login for this local WoW account, region, game mode and faction. It introduces network chat, the online roster and the hover HUD. Choose whether to join or create a network, preview a [theme](#roster-and-hud) and decide [what GuildLoom can share](#activities-and-sharing).

Select **Explore features** to browse the five optional topics covering chat, the HUD, groups and raids, crafting and tools, and access and privacy. You can return to setup at any time.

If you close the guide or select **Set up later**, it stops opening automatically for that account, region, game mode and faction. Reopen it with `/guildloom welcome`, `/guildloom setup` or `/guildloom hilfe`. You can also go straight to the access window with `/guildloom access`.

### Join an existing network

Log in on the character you want as your membership main. **Already a member?** Keep your current setup. Updating to 1.22.2 requires no new invitation.

- **Guild discovery** lets you join without typing a key. With **All members can help** enabled, one online network member in your own WoW guild is enough. Check the network name, owner and offering character in the guide, then select **Join network**. Use the arrows to compare offers. If nothing appears, try **Access → Join → Join via guild**.
- **[Automatic access](#automatic-guild-access)** works when guild leadership has placed a marker in **Guild Information**. The designated issuer can sign you in automatically. If that character is unavailable, you may see an offer for the same network that you can accept yourself.
- **[Private invitations](#invitation-types)** also work without guild discovery. If you see an offer, choose **Other setup options**. Paste the complete `GL4.` invitation into the masked **Join** field. For personal or guest invitations, use the named character and keep the window open for up to one minute while the issuer is online. Closing the window cancels the local request. Ask for a replacement if the issuer already recorded it as used.

After joining as a member, your alts on the same local WoW account, region, game mode and faction sign in automatically, including guildless characters. A different computer without those SavedVariables requires a new sign-in.

### Create a network

**Only one person creates the network.** A fresh installation has no preset network or partner guilds. Two organizers who enter identical names and guild lists will create separate networks.

1. Log in on the character who will administer the network. Choose **Create network** in the guide or under `/guildloom access`.
2. Enter a network name and one full WoW guild name per line. Your current guild is filled in for you. Keep it on the list. You can add partner guilds now or later.
3. Select **Create network**. GuildLoom uses mouse movement and timing inside the form to prepare a private key locally. If a box opens, move the mouse inside it in irregular loops, then confirm **Create network**. Never share the master key.
4. Stay online while your first guildmate joins. New networks start with **Guild discovery** and **All members can help** enabled. Once a member accepts a guild offer, they can usually help the next player in that guild even when you log out. If the helper has a block list, the newcomer must [sync with the owner](docs/ACCESS.md#guild-settings) before helping others.

**For a stronger key**, select **Use my own key** before creating the network. Paste 64 random hex digits from a password manager or the offline `KeyGenerator.html` in the addon folder. Keep a private backup. WoW has no documented secure random generator, and mouse movement can be predictable. See [key handling and privacy](docs/ACCESS.md#keys-and-private-data).

### Add a partner guild

1. As the owner, add the partner guild under **Access → Guilds**. Check [both discovery switches](#manage-participating-guilds) and save.
2. Choose one member of that guild as your first contact. If they already belong to your network, skip the invitation. Otherwise, open **Access → Invite**, issue a **personal invitation** for their full character name and send it privately outside WoW.
3. Have them log in on that character while you are online. Keep data sharing enabled until you connect directly and their addon receives the guild settings. They can now help their own guild without an officer role. Repeat once per partner guild.

Members who join through one of these offers can immediately help the next player in that same guild, even before connecting to the owner. A guild with no participating members online can still use a [reusable key](#one-key-for-all-participating-guilds).

### Manage participating guilds

Open `/guildloom access` → **Guilds** on the owner character. Keep the owner's home and current guilds listed.

![Guild settings and member assistance in Ember](.previews/03-guilds.png)

- **Upgrading an existing network?** Keep your membership and keys. To allow ordinary members to help, turn on **Guild discovery**, then switch **Invite permission** to **All members can help**. Save and connect to at least one member of each partner guild. Upgrading preserves your discovery setting and leaves member assistance off until you enable it.
- **All members can help** allows a network member on a character in the same listed guild to offer access, including a guilded alt. Guests and guildless characters cannot help. Issuing keys and blocking members require separate rank permissions. Choose **Invite permission** to restrict offers to members who can issue keys. Turning off discovery also turns off member assistance. Existing [guild markers](#automatic-guild-access) keep working.
- **Pause on departure** starts off. Enable this [membership check](docs/ACCESS.md#guild-settings) to pause access when a membership main leaves all participating guilds.

Select **Save changes**. Confirm a second time when removing a guild or enabling the pause. The network, chat channel and credentials stay intact. Update everyone to 1.17.0 for member assistance. Members receive settings changes when they connect directly to the owner with data sharing enabled. Issue fresh invitations for newly added guilds.

### One key for all participating guilds

1. On a membership main with invitation rights, open `/guildloom access` → **Invite** → **Reusable guild key**.
2. Select **Create reusable key** → **Show and copy** and press Ctrl+C. Send the entire `GL4.` invitation privately outside WoW. A chat message may truncate it. Never send the 64-digit master key.
3. Each recipient opens **Join** on a character in any listed guild and pastes the same key. The issuer can be offline. If WoW is still loading guild information, leave the panel open for 20 seconds. First-time players without a guild need personal invitations.

### Automatic guild access

Use a guild marker for a fully automatic first sign-in. Both the issuer and new member need 1.8.0 or later. A marker takes precedence over offers from other networks.

1. Choose a membership main with invitation rights in that guild. The owner can assign a suitable rank under **Ranks → Members**.
2. On that character open **Invite → Reusable guild key → Automatic guild access**. Use **Select marker** and Ctrl+C. Have guild leadership paste just that public marker into WoW's **Guild Information**. Keep the rest of the guild text intact. Only one marker per guild is supported.
3. While the named issuer is online, GuildLoom checks the guild roster on both clients and privately redeems a personal invitation. A new member's first guild character becomes their membership main. Normal sharing settings apply.
4. Removing the marker stops automatic sign-ins. Discovery can then offer networks for members to choose. Replace the marker after a key rotation or a change of issuer. **Leave** opts out of guild sign-in in that game environment. **Join via guild** allows a retry.

**If the named issuer is unavailable**, GuildLoom 1.17.0 can search for help from a guildmate with **All members can help** enabled. The search starts when the issuer is offline or missing from the roster, or after about 20 seconds without a response. Only the marked network can appear. Check the offer and select **Join network** to accept it. Only the named issuer can sign you in automatically.

### Invitation types

| Invitation | First use | Scope |
| --- | --- | --- |
| Reusable guild key | Redeem on a character in a listed guild | Reusable key. Includes the account's alts |
| Personal invitation | Bound to `First Last` on Forever. A guildless main can join. Both characters must be online to redeem | Single use. Includes the account's alts |
| Guest invitation | Bound to one character. The issuer must be online to redeem | 24 hours, seven days or unlimited. Chat and group finder, with optional roster and events. No alt access |

The creator owns the network. By default, the Officer rank can issue invitations and block members. The owner can change these permissions independently. Alts and guests have no administrative privileges. Network roles do not change WoW guild permissions.

### Network ranks

Open **Network hub → Ranks** or enter `/guildloom ranks`. Each member has one network rank, even across guilds. WoW guild promotions, custom titles and the display main in a profile have no effect on these permissions.

1. On the network owner's main, select **New rank** or edit a preset. There are seven initial ranks and room for up to 16. A new rank starts with a copy of the current default.
2. Select **Permissions**. For example, give a raid organizer **Create events** and **Create groups**, leave **Issue invitations** and **Block members** off, and choose which plugins they can use. Under **Appearance & alerts**, choose an icon, color, animation and sound. Select **Save changes**.
3. Open **Members**, find a known main, choose the rank and click **Assign rank**. Alts inherit the rank and ordinary feature rights. Administration and ledger entries require the actual membership main. Guests keep the limits in their invitation.
4. To delegate assignments, move the delegate's rank above the ranks it should manage and enable **Assign lower ranks**. The delegate must hold every permission of both the old and new rank. The owner's main must be online to validate the change automatically. Check **Change history** for the actor and time.

Changing the default preserves the ranks of known members. The default cannot have administrative powers. Choose a different default before deleting a rank. Members of a deleted rank fall back to the default. Owner, Officer, Member and Guest remain available for compatibility. Only Owner and Guest have fixed permissions.

Roster and profile badges identify members' ranks. Enable **Show network ranks in chat** under Settings for a local chat badge. Personal alert mutes take precedence. Update all participants and connect to the owner with data sharing enabled to receive policy changes. See [sync and enforcement limits](docs/ACCESS.md#network-ranks).

![Offline preview of rank permissions for a raid organizer](.previews/06-ranks.png)

### After setup

Use the shortcuts at the end of the guide to open the roster, start a chat draft, explore the network hub or adjust your settings. Your permissions still apply. You can replay the guide from the welcome button in Settings or with `/guildloom welcome` without re-entering your key or replacing your membership.

## Chat and commands

### Chat reader

Open **Network hub → Chat rooms** or type `/guildloom chat`. You can bind **Toggle GuildLoom chat** in WoW's AddOns key bindings. The original chat tabs and shortcuts still work.

![Offline preview of the chat reader with network, guild and personal channels](.previews/07-chat.png)

- **Choose a destination** on the left. Network chat, group finder and trade use three separate GuildLoom channels. Select **Join** to connect to an additional channel. Guild and officer chat belong to your current WoW guild. Party, raid and character whispers have their own destinations. The reader never forwards messages between them.
- **Read and reply** in the middle. Search by sender or text. The mouse wheel scrolls through messages. New arrivals leave your reading position intact until you jump to the latest messages. **Copy history** includes just the filtered results. Use **Clear** twice to remove this local history. Type a message and press Enter or select **Send**. If your client requires the WoW editor, check its destination and press Enter there.
- **Choose a character** on the right. Click a name to open a private conversation. Each whisper recipient has a separate draft. Click the person-plus icon once for a direct party invitation. Right-click a player for the roster menu. In the guild view, **Show offline** includes offline characters made available by WoW. The officer view lists your guild, without determining who can read officer chat.
- **Catch up** with up to 100 guild messages already available in WoW's local guild cache. Use **Refresh** in the guild view if the cache loaded late. GuildLoom keeps live messages in memory for the session. A separate **Save history** option in Network chat retains the next 200 network messages on this character, rolling off the oldest entries. It starts off. Disable it to erase the stored copy. No server supplies messages sent to the network while you were offline. See [retention and permissions](docs/ACCESS.md#chat-reader).

### Native chat

![Modern chat preview showing the network, group and trade labels and native input](docs/chat-preview.png)

This offline preview models EllesmereUI Chat 10.2.8 with **Shortened Channel Names** on. Keep that setting enabled to see **[G‘schichten]** or your own label on new messages. With shortening off or in the default WoW chat, the clickable label includes the channel number. Your WoW guild color applies to new network messages and drafts. Group and trade labels retain separate accents.

The integration leaves EllesmereUI settings and saved history alone. Replayed messages from a previous session may still show numbers. With **Short channel names** enabled in GuildLoom, send a fresh message to test. If a later EllesmereUI update changes the display engine, try disabling **Shortened Channel Names** in EllesmereUI Chat to see the numbered name.

Open `/guildloom settings` and enter your personal **Chat label** of up to 16 characters, for example `NL`. GuildLoom adds the brackets and saves valid edits as you type. Your alts share the label on this network. New messages and the open chat editor use it immediately. Clear the field to restore the automatic label. GuildLoom uses a short network name or **Loom** (**Bund** in German). Group and trade labels include a topic. Turn off **Short channel names** to restore WoW's original labels and notices.

These settings only change your local display. The technical channel name remains available under **Chat & status**. When GuildLoom sets the channel password as owner, it filters the immediate confirmation for your character. Errors and other players' changes remain visible.

### Privat chat tab

Type `/guildloom privat` (or `/guildloom private`) out of combat, or open **Chat & status → Set up Privat**. GuildLoom adds **Privat** to the main WoW chat tabs, then returns to your previous tab. Run setup once per WoW chat layout.

Already have **Privat**? Setup reuses it and adds missing groups. Its position and existing subscriptions stay intact. To dock a floating window from an earlier version, drag the **Privat** tab onto the tab bar next to **General**.

The window receives party, raid, raid warnings, guild, whispers, Battle.net whispers and instance chat where supported. GuildLoom uses it for the network channel and open group and trade rooms. Your other windows keep their regular WoW filters, so party and guild lines can still appear in General. WoW's whisper pop-out preference continues to apply.

Use `/guildloom diagnose` to change the destination, including returning to the default window. GuildLoom remembers the tab name even if WoW changes its number. If it is unavailable, the default window temporarily receives chat. Use setup again if another character has a different layout without **Privat**. For additional copies of the main GuildLoom channel, check that channel under **Channels** in the other tab's WoW settings. GuildLoom remembers additional selections made while connected. Give tabs distinct names. Test with a new message as earlier chat history keeps its original formatting.

Type `/loom Hello` or `/bund Hello` and press Enter to run the command. The native chat editor reopens with **Hello** in the network channel. Check the destination and press Enter again to send. Your guild chat stays separate. The original commands work on every client, including existing macros.

**Chat connected** means GuildLoom has joined the channel. The **Peers** counter tracks confirmed addon connections separately. You can open a draft with zero peers. If a whisper takes focus while the draft is opening, finish it and use `/bund` without text to recover the draft.

| Command | Alias | Action |
| --- | --- | --- |
| `/guildloom plugins` | | Manage the nine bundled plugins |
| `/guildloom rolls` | `/guildloom würfeln` | [Loot rolls](docs/ROLLS.md), statistics, wishlist and per-character sharing |
| `/guildloom rolltest` | | Preview a countdown and try the buttons without rolling or saving anything |
| `/guildloom suggest` | `/guildloom vorschlag`, `/guildloom idee` | Write, review and submit an improvement idea |
| `/guildloom bug` | | Write a report and preview it |
| `/guildloom reports` | `/guildloom fehler` | Review network reports as the owner or see your own submissions |
| `/guildloom errors` | `/guildloom lua` | View local GuildLoom Lua errors or copy a system report |
| `/guildloom loot` | `/guildloom beute` | Open raid history, statistics and RCLootCouncil |
| `/guildloom recap` | `/guildloom raidbericht` | Review a raid, recipients and the full copyable award report |
| `/guildloom bis` | `/guildloom tmb` | Inspect priorities, import lists and export awards |
| `/loom` | `/bund` | Network chat |
| `/guildloom chat` | `/guildloom rooms` | Open or close the chat reader |
| `/guildloom guild` | `/guildloom gilde` | Read your native guild chat |
| `/loomgroup` | `/bundgruppe` | Group finder chat |
| `/loomtrade` | `/bundhandel` | Trade and profession chat, subject to access |
| `/guildloom emoji` | `/guildloom emojis` | Show or hide the emoji picker |
| `/guildloom welcome` | `/guildloom help`, `/guildloom setup`, `/guildloom hilfe` | Open or replay the welcome guide |
| `/guildloom access` | `/guildloom zugang` | Join, create, invite, manage members, rotate keys or leave |
| `/guildloom profile` | `/guildloom profil` | Choose your display name and main, or open Access if you have yet to join |
| `/guildloom ranks` | `/guildloom raenge` | View ranks, edit permissions as owner or assign a rank to a member |

Use `/guildloom` alone to toggle the roster. Add one of these subcommands after it.

| Subcommand | Action |
| --- | --- |
| `settings` | Edit the local network name, chat label, contacts, sharing, HUD and style |
| `privacy` | Configure sending and receiving by guild and category, then click **Save** |
| `privat`, `private` | Add a docked chat tab or reuse an existing Privat window and route GuildLoom to it |
| `diagnose` | Pick a chat tab, check channel membership and roster age, or reconnect |
| `suite` | Open the network hub with enabled sections |
| `polls`, `management` | Open polls or guild management |
| `rooms`, `map`, `events` | Open chat rooms, the zone list or the event planner |
| `leaderboard` or `rangliste` | Open the network chess leaderboard |
| `games`, `chess` or `schach` | Open Games for local tic-tac-toe and chess, or jump straight to the chess board |
| `craft [words]` | Search recipes and crafters, filter rare and epic outputs, or manage your lists |
| `pvp` | Share a location or call for help, read coordinates and set waypoints |
| `stats` | Compare online counts, average levels, AFK/DND and activity by zone |
| `status`, `connect`, `refresh` | Print connection status, reconnect or request fresh data |
| `reset` | Restore HUD position and scale by the minimap |

### My profile

Open **My profile** in the roster or settings, or enter `/guildloom profile`. You can still open **Access** from this window or directly with `/guildloom access`.

1. Pick an optional display name of up to 20 characters. Leaving it blank shows your chosen main alongside your alts. With both fields blank you see only the actual character.
2. Select your main. The list includes the character that joined the network and your own logins since updating. Log in once with a missing character in this network. Guests can select only their invited character.
3. Check the preview and click **Save** or press Enter in the name field. Your choice follows your characters on this local account in the network. To clear both fields, click **Reset** and **Save**.

If an older version already lost your display name, save it once on any of your characters. GuildLoom keeps a second copy of your display preferences for this network on the same local account.

![Offline preview of My profile with a nickname, selected main and level 19 chat line](docs/player-profile.png)

For example, `[GF] [Hansi · Mira North]: (19) Hi!` shows Mira's current level in gray. At 60, or without recent level data, the message starts directly after the colon. This applies to new GuildLoom chat lines in WoW and EllesmereUI. Clicking the player link still targets Mira North. Normal guild chat stays unchanged.

Both players need 1.5.0 or later and permission to exchange roster data to see shared profiles. Chat-only guests can personalize their own view. Search the roster by display name, character or main. Hover over a row to see the full names. Other players choose their own labels. Use the actual character name for invitations and access decisions.

### Display names in chat

Open `/guildloom settings` and toggle **Show only display names in chat** under the chat label. This switch saves immediately for your account, including alts. The [preview](docs/chat-display-name.png) and new GuildLoom messages on your own client reflect the change. Earlier lines keep their original text. The option starts off. The chat label also saves automatically. Use **Save** for the remaining form edits.

| Speaker | Default | Option enabled |
| --- | --- | --- |
| Level 19 alt with the display name Hansi | `[Hansi · Mira North]: (19) Hi!` | `[Hansi]: (19) Hi!` |
| Level 60 character with the display name Hansi | `[Hansi · Costa Portalis]: Hi!` | `[Hansi]: Hi!` |
| Character without a display name or selected main | `[Ida North]: (5) Hi!` | `[Ida North]: (5) Hi!` |

The display name takes the active character's class color. If the class is unavailable, GuildLoom keeps the native player link color when possible and falls back to white. A chosen main alone keeps the existing main and alt format. The clickable link still identifies the real character, and the roster and HUD still show both names. This is a local display preference. Other players choose their own view.

### Chat emoji

Try `/loom Great run! :fire: :heart:` and press Enter in the native editor. Click the smiley next to a GuildLoom draft or the roster's **Network chat** button to see all 32 emoji. Hover for the shortcode. Click to insert it at the caret or start a draft in network chat if no chat is open. The picker also opens with `/guildloom emoji`.

| Faces | Reactions | More |
| --- | --- | --- |
| `:smile:` `:grin:` `:joy:` `:wink:` | `:heart:` `:broken_heart:` | `:fire:` `:star:` `:sparkles:` |
| `:tongue:` `:heart_eyes:` `:sunglasses:` | `:thumbs_up:` `:thumbs_down:` | `:tada:` `:beer:` `:cheers:` |
| `:thinking:` `:cry:` `:sob:` `:angry:` | `:clap:` `:pray:` `:muscle:` | `:skull:` `:eyes:` `:check:` |
| `:surprised:` `:sweat_smile:` `:rofl:` `:upside_down:` | `:wave:` | |

Network, group finder and trade channels display up to 16 icons per message. Familiar faces such as `☺`, `:)`, `;-)`, `:D`, `<3` and aliases like `:+1:` also work. Use shortcodes for reliable delivery. GuildLoom converts supported Unicode emoji supplied with a chat command to shortcodes when they fit. WoW handles text pasted directly into an open editor. Skin tone variants share one icon. Unsupported sequences stay as typed.

The artwork is local. Older versions, clients with emoji disabled and **Copy history** retain the text. Guild, officer, whisper and unrelated channels are unchanged. To turn this feature off, uncheck **Show emoji in GuildLoom chat** in `/guildloom settings` and save.

### Officer login sound

The following detection rules apply to automatic alerts. In 1.19.0 the owner can override the sound and animation separately for each network rank. These visual and audio preferences never grant permissions.

When a guild leader or officer comes online, GuildLoom plays the short German call **“Achtung!”** through WoW's sound effects. The sound is enabled by default. In `/guildloom settings`, clear **Play “Achtung!” on officer login** and click **Save** to mute it on this account. **Preview sound** works even with the alert switched off and respects the WoW sound settings.

GuildLoom recognizes the guild leader and first rank below the leader (indices 0 and 1), plus the exact titles `Offi`, `Offis`, `Offizier`, `Offiziere`, `Offizierin`, `Offizierinnen`, `Officer` and `Officers`, ignoring case and outer spaces. In-addon roles and custom offices are separate from these guild ranks.

The first full roster after login, reload or expired data is silent. The sound requires a newly online officer other than yourself. Promotions, changes of zone, AFK and repeated updates are silent. Logins within two seconds share one cue.

Local guild alerts work with roster sharing off. For another guild, you need an active member running 0.8.0 or later there who shares its roster with you. The officer can be an ordinary WoW player without the addon. Alerts arrive with the next complete update. Brief logouts and logins between updates can be missed. GuildLoom shares only a yes/no officer indicator with compatible members through authorized roster exchange. Guests do not receive it. Muting changes playback only.

## Roster and HUD

<img src="docs/modern-hud.png" width="974" alt="Obsidian HUD with the compact and full counters, arrival cards, roster and optional loot rolls">

*Offline preview with sample players and placeholder item icons. The top row compares different states of the same HUD.*

The HUD starts beside the minimap. A **gold line under the count** means the total is incomplete. Hover to see which guilds are **waiting** for an update. A reported zero means nobody was online. When all guilds have reported within three minutes, the line clears and modern themes show a **mint dot**. The button uses 60% opacity until you hover. Left-click for the roster or right-click for settings.

After the first fresh guild report, new arrivals slide in beside the HUD with their name in their class color. Officers and guild leaders get a gold crown and stars. Simultaneous logins share one notification. In `/guildloom settings`, use **Preview animation** to see the officer effect without playing a sound. Clear **Animate logins on the HUD** and save to turn it off independently of **Achtung!**

Under **Settings → Theme**, choose **Obsidian** for black and rose, **Ember** for warm charcoal and copper, **Horizon** for the original blue Modern layout or **Classic** for the traditional WoW frame. Click **Save**. You can change the theme without reloading or reconnecting. Upgrades keep your previous appearance.

![Offline HUD previews of Obsidian, Ember, Horizon and Classic with a missing guild report](.previews/04-hud.png)

- **Move it.** Open **Esc → Edit Mode** and drag the highlighted button with the left mouse button. This also works in **EllesmereUI Unlock Mode** when its listener is available. GuildLoom saves each drop immediately, independently of the editor's Save or Discard buttons. Moving the HUD undocks it. Use `/guildloom reset` to return it to the minimap.
- **Change its appearance.** In `/guildloom settings`, turn off **Compact HUD** to show the full name or **Dim HUD until hovered** to keep it fully visible. Clear **Only move HUD in Edit Mode** to allow dragging during play. Click **Save**.

You can assign a roster shortcut under **Key Bindings → AddOns → GuildLoom**. Search and sort the roster or filter by guild, level range, class, zone and favorites.

Hover over the HUD for a scrollable preview. It divides 14 rows among active guilds. For example, two guilds with 20 players each get seven rows each. With two and 20 players they get two and twelve rows. Favorites and nearby players take priority within each guild. The Modern themes use short guild tags. Classic shows the full guild names when space permits.

In the full roster, the small GuildLoom logo beside the level marks your character and directly confirmed clients with roster access. Hover over the row to see the version that character reported. Older releases can show **Version unknown**. A missing logo means GuildLoom cannot confirm the client. A guild report alone cannot reveal who installed the addon.

![Offline Obsidian roster with sample players and a version tooltip](.previews/02-obsidian.png)

Left-click a player to whisper. Right-click for a group invitation draft, favorites, personal notes and main character links. Press Enter to send an invitation draft. **Group alts** groups characters by their assigned main. Manual links stay local and grant no permissions. Hovered rows and open menus keep their target when the list refreshes.

One authorized character per guild must be online and sharing for a complete roster. Guild members without GuildLoom can appear through their guild's report. Reports expire after 180 seconds. **Chat & status** distinguishes channel access, connected peers and fresh roster data. If a guild is missing, check the chat tab, sharing settings and channel. Players can also add each other as fallback contacts using `First Last` on Forever or `Name-Realm` on older named realms.

## Connection help

| Symptom | What to check |
| --- | --- |
| No guide or HUD | Check **AddOns** on character selection and the install path above. Try `/guildloom help`. For an active member, `/guildloom reset` restores the HUD. A chat-only guest has no roster HUD. |
| The invitation is waiting | Personal and guest invitations need both the issuer and the named character online. Wait up to 60 seconds. Closing the form cancels the local request. |
| My guild has no offers | Ask the owner to check both discovery switches and connect to a member of your guild. Keep that member online in your guild and try **Access → Join → Join via guild**. Check **Guild Information** for an outdated or duplicate marker. You can also use a private invitation. |
| A gold line appears under the count | Open **Settings → Chat & status** or `/guildloom diagnose`. Check the last update for each guild. Allow time for large lists. Check **Enable network data sharing** and `/guildloom privacy` on both sides. |
| I am the only one online | Your saved membership and network chat work without the owner. Zero peers is normal. Only guilds with an online reporter have a current roster. |
| The other guild never appears | Verify both players are in the same network, region, game mode and faction. Save an online reporter under **Settings → Contacts**, one full character name per line. Use `/guildloom connect` while both of you are online. Only this manual check tries saved contacts whose presence WoW cannot confirm. |
| Chat is missing | Check the selected chat tab, free channel slots and any WoW restrictions. After a rejected join, use `/guildloom connect` to try again. Open group and trade rooms separately. Use `/bund` without text to recover a waiting draft. |
| A newly unblocked alt cannot sign in | Sign in on the main while the issuer is online so the updated rule can arrive, then try the alt again. |

When reporting a problem, include your GuildLoom version, WoW build, language, style, steps and the exact error with private details removed. Keep invitations, chat history and SavedVariables out of public reports.

## Bug reports

### Improvement suggestions

Use `/guildloom suggest` or select **Share an idea** under **Bugs & suggestions**. Describe the change and who it would help. Click **Review suggestion** and check the recipient and text before sending. Suggestions include your text, the time and the addon version. Diagnostic attachments are available only on bug reports. The recipient sees the character that delivers the message.

Both forms keep separate drafts while the window is open. The inbox and sent items have **All**, **Bugs** and **Suggestions** filters.

#### Choose who receives suggestions

By default, the network owner receives suggestions and bug reports. To put someone else in charge of suggestions, update all players to 1.14.0 or later.

1. The owner and the intended recipient sign in with their original network mains. Once GuildLoom has verified the member, the owner opens `/guildloom access` → **Members**, selects that character and clicks **Assign feedback recipient**. **Reset to owner** clears the assignment.
2. Each member needs to connect directly to the owner to learn the change. Check the name shown in `/guildloom suggest` before sending. If it still names the owner, wait for the update. Earlier versions always send to the owner.
3. The selected main opens `/guildloom reports` to read, copy, resolve or reopen suggestions. Only that character receives the new suggestions. The owner keeps bug reports and optional diagnostics. No officer or administrator privileges are required for the recipient.

The choice is saved per network. Once both players have the same assignment, the owner can log off. If the assignment changes, an updated sender stops affected deliveries. Select **Sent reports → Review again** to check the new recipient and submit a fresh copy. Existing inbox items stay on the original recipient's account.

Owners using 1.12.0 see `[Suggestion]` in the title. Updating restores the filter category. To fit the marker on older clients, suggestion titles allow 83 UTF-8 bytes and descriptions allow 1,200. Use the form without adding the marker yourself.

### Reporting a bug

**Members** can type `/guildloom bug` to report anything that went wrong. Enter a short title, what you did, what you expected and what actually happened. You can send text alone. If useful, select a system report or the latest local GuildLoom Lua error. Review the complete report, verify the recipient and click **Send report**. Keep passwords, invitations, keys, private messages and personal details out of the text.

**Network owners and feedback recipients** can type `/guildloom reports` on the designated character to read their own inbox. Select a report, click **Select report**, then press **Ctrl+C** or **Cmd+C** on a Mac. The copied text omits the automatic sender field. Read through the member's own words before sharing. Mark reports resolved, reopen them or delete your copy. Owners can also save a report locally.

**Delivery** uses direct addon whispers. Senders need 1.13.0 or later for suggestions and 1.14.0 or later for a designated recipient. Owners can receive both types on 1.12.0 or later. Both sides need the plugin enabled and **Offices, games and feedback** allowed in both directions. The sender and the listed recipient must be online together at some point within seven days. The sender can check **Sent reports** or cancel pending delivery. **Delivered** means the receiver acknowledged the report. It may still be unread.

**Local diagnostics** are available even during setup via `/guildloom errors`. The local viewer keeps up to 30 distinct GuildLoom errors on this WoW account. See [storage and delivery](docs/ACCESS.md#bug-reports) for limits and privacy.

## Raid loot and plugins

Open `/guildloom plugins` to search or enable **Loot**, **That's My BiS**, **Polls**, **Guild management**, **Crafting**, **PvP assistance**, **Games** and **Bugs & suggestions**. A compatible EllesmereUI installation also exposes these switches in its settings.

- Before the raid, use `/guildloom bis` → **Import lists** to preview a website CSV or Gargul Raw JSON. Apply it locally and check item tooltips.
- Enable **Loot (experimental)** in `/guildloom plugins` to use raid history and reports. The integration starts off unless you explicitly enabled it. Then use `/guildloom loot` → **RCLootCouncil** to link an event, open native voting or import history. Install RCLootCouncil for Forever separately for voting and live awards. Keep its loot history enabled.
- To share automatically, use **Loot history → Enable auto-sync** on the authorized main and confirm the guilds. The master looter needs Loot enabled for live capture. You can also import eligible RCLootCouncil awards later. BiS lists still require manual publication.
- Use **Loot statistics → Last 4 raids** to see observed attendees and awards. Choose **Group alts** to aggregate linked characters locally. Open **Raid reports** to copy individual awards and their original recipients.
- After the raid, use **Export awards** and paste the CSV into That's My BiS. Review before submitting on the site. No companion service or website token is required.

[Full walkthrough, screenshot and plugin API](docs/LOOT.md) · [Who can publish](docs/ACCESS.md#optional-raid-loot)

## Activities and sharing

- **Group finder** lists activities, roles, spots, duration and a public note. Manage responses under requests. Sending an invitation requires a separate click.
- **Events** → **Calendar** opens a month view with two 24-hour clocks in **UTC**. Pick the pull date and time. The invite defaults to 15 minutes earlier, even on the previous day. Use a preset or adjust the invite separately, up to 24 hours ahead of the pull. Scroll the minutes for single-minute steps. Select **Use schedule**, then **Instance**, **OG** (Orgrimmar) or **UC** (Undercity), or type your own meeting point. Confirm with **Create event**. The organizer invites confirmed players manually. Times do not send invitations or create Blizzard calendar reminders.
- Select your event and **Save changes** to keep its sign-ups. Use **New event** for a blank form. GuildLoom sorts scheduled events by pull time. Existing single-time and free-text entries remain readable. Each character has one current RSVP, role and note.
- **Polls** support two to eight options and a time limit. Results reflect votes received. Votes are visible to other participants.
- **Crafting** opens the shared directory. Try `/guildloom craft mana` or see [Find a crafter](#find-a-crafter).
- **Map** groups players by zone and opens a native map only for an unambiguous match. **PvP & map** shares individual pins and calls for help for two minutes. Click a report to replace your current waypoint. Coordinates remain readable on clients without waypoint support. There is no continuous tracking or layer detection.
- **Applications and ledger** stay local. An application is a personal record. It is never sent to another guild. The ledger supports manual entries and CSV export without accessing a bank balance or moving gold.

### Chess between pulls

1. Both players need GuildLoom 1.7.0 or later, active membership in the same network and sharing enabled in both directions for **Offices, games and feedback**. Guests cannot play.
2. Open **Games** and select **Play chess** at the top left, or type `/guildloom chess`. Choose an available member, select **Untimed** or **3**, **5** or **10 minutes per player**, and click **Challenge**. The other player has one minute to accept. Invitations also appear in chat when the board is closed.
3. The challenger plays white. Select a piece and a highlighted square. For castling, move your king two squares. For promotion, pick the new piece. Close and reopen the board during the same session. A running clock keeps counting. No increment is added.
4. Open `/guildloom profile` to see your personal Elo, wins, losses and draws. All time controls share one rating per membership across your characters. New players start at 1,200. The rating uses a K-factor of 32. Checkmate, resignation and timeouts decide games. Stalemate, insufficient material, threefold repetition and the 50-move rule produce automatic draws.

Your opponent receives your rating, time control and moves directly. Chess history is not published to the hub. Ratings and clocks are trust-based, with no central referee. Reloads and lost connections end play without resuming. Unconfirmed games are unrated. A connection lost during final confirmation can leave the two local records out of sync.

### Network chess leaderboard

Open **Games → Chess leaderboard** or use `/guildloom leaderboard`. After your first rated game, you get a single entry under the character that joined the network. Choosing another display name or main and playing on alts keeps the same Elo, wins, losses and draws. Equal Elo shares a rank.

Players on 1.8.0 or later share their own cumulative totals directly while online together. The board keeps the latest received result for offline players. Members who have never connected to you may be missing. There is no central scoreboard or forwarding of another player's results. Only the opponent receives moves. **Network options → Offices, games and feedback** controls score exchange by guild. Turning off sharing cannot erase results already saved by others.

### Sharing

Use **Network options** to select a guild and set send and receive permissions for each category. Click **Save** to apply your choices. The main sharing switch controls addon data independently of native chat. Another guild member can still report the guild roster.

Personal notes, favorites, manual main links, applications, decisions and ledger entries stay local. Authorized contacts can see automatic alt links. The roster, zones, offices, notices, events, group listings, polls, published offers, chess totals and tic-tac-toe results are shared by default. Requests, roles, votes and sign-up notes may also be visible. Publishing scanned recipes or a map pin requires confirmation. Disabling zone sharing also disables coordinates. The officer room uses only your own guild's officer chat.

## Find a crafter

Open **Network hub → Crafting** or type `/guildloom craft`. The directory combines your private scans with recipes and offers shared by connected members of permitted guilds. It cannot inspect someone else's profession window. Players without shared entries and contacts whose verification has expired are absent.

- **Recipes** matches every search word in any order across a single recipe or offer, profession, guild, character, display name and main. For example, `/guildloom craft mana north` finds a mana recipe from a member of North Watch. Click another player's recipe to whisper that character. Names use the language of the contributing client.
- **Crafters** lists one row per character. Click **Sort** to cycle between name, profession, matching recipe count and guild. Click a crafter for their matching entries. Use **Reset** to clear all filters.
- **Rare & epic** starts with epic items in purple followed by rare items in blue. Filter either quality separately. Only the crafted item's WoW quality counts. Difficulty, recipe scroll color, offers and unknown items never qualify.

![Offline preview of rare and epic results in Obsidian with sample crafters](.previews/05-crafting.png)

To share, open your own profession, clear filters and expand categories. Select **Scan**, then **Share list**. Review the complete preview and recipients before clicking **Confirm**. This replaces only your selected profession. Repeat for each profession. Previously shared lists remain searchable. **Scan and share again after updating** to supply item qualities. Earlier clients can display short quality markers such as `[Q3]` in recipe names.

Select your profession at the bottom and choose **Withdraw → Confirm** to remove a shared list, even after unlearning the profession. Private scans and manual offers stay intact. Other clients can retain copies until synchronization is possible. Use **Manage offers** for free-text listings.

## Security and key rotation

GuildLoom works without an external service. Peers confirm access before exchanging addon data directly. Authors must be online to resend their entries. WoW manages chat channel passwords and native guild and group actions. Chat and addon messages have no end-to-end encryption. The server's password checks and channel rejoin behavior still need live testing on EU PvP.

Treat local SavedVariables, backups and invitations as sensitive. Anyone who obtains a reusable member key can copy it. Prefer personal invitations for individual access. Blocks propagate between connected clients and may reach offline users later. **If credentials leak or you permanently exclude someone**, use **Access → Rotate key** and issue new invitations. This creates a separate network and rooms. Offline members may need to leave the old network before joining again. Older rooms and copies on other computers cannot be erased remotely.

## Development

The release ZIP contains the full suite. See the [1.0.0 review](docs/REVIEW-1.0.0.md) for the initial release checks. For local checks, run `npm ci`, `npm run check` and `npm test`. The latter runs English and German suites and tests the offline key generator. For native Lua 5.1 use `lua5.1 tests/run.lua` and `lua5.1 tests/run-de.lua`. Both roster benchmarks use GL4 membership. Run `lua5.1 scripts/benchmark.lua` for changes in roster size and `lua5.1 scripts/closed-benchmark.lua` for multi-client and alt sessions. The [upgrade checks](docs/TEST-RESULTS.md#reproducing-the-gl4-upgrade-checks) exercise both host directions with earlier releases. Build the installable ZIP with PowerShell using `./scripts/package.ps1`.

See the [requirements](docs/REQUIREMENTS.md), [implementation notes](docs/IMPLEMENTATION.md), [release workflow](docs/GIT-WORKFLOW.md), [test results](docs/TEST-RESULTS.md), [in-game checklist](docs/IN-GAME-TESTS.md) and [feature matrix](docs/FEATURE-MATRIX.md).

## Modern artwork and credits

The sidebar uses the GuildLoom mark. The mountain pass and watchtowers are drawn by [the media script](scripts/modern-media.mjs). The addon bundles [Outfit Regular and SemiBold](https://github.com/Outfitio/Outfit-Fonts/tree/902773808eb372f70fb34e8946dd1ffe604efc79) under the [SIL Open Font License](GuildLoom/Media/OFL-Outfit.txt) and a rasterized subset of [Lucide](https://lucide.dev/license) with its [license notices](GuildLoom/Media/LICENSE-Lucide.txt). No extra UI addon is required.

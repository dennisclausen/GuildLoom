# In-game verification

## Modern HUD on 1.22.2

- [ ] On Forever 71619, compare Horizon, Obsidian, Ember and Classic. Switch between the full and compact HUD, check hover and idle opacity, move in Edit Mode and change UI scale.
- [ ] Check the mint dot with all guilds reporting, then let one report expire. Confirm the amber underline, guild name and explanation. Hover a favorite, scroll and verify the row and whisper target stay together.
- [ ] Preview a login, then observe a normal login and an officer arrival. Check that the officer glow plays once and the card clears. Switch themes during an arrival.
- [ ] Enable Loot rolls and run `/guildloom rolltest`. Hover a lower action while the first result comes in. Move away and verify the result compacts. Repeat with real loot, checking item art, timer, confirmations and fallback to the native windows.

## Single roll display on 1.22.1

- [ ] On Forever 71619, test one drop and a batch of five. Scroll the GuildLoom HUD, click through the native window's previous position and confirm a queued item can take over a released slot.
- [ ] Cancel a bind confirmation, then retry. Toggle **Hide WoW roll windows** off and on during a roll. Disable the plugin mid-roll and check native controls, including mouseover tooltips.
- [ ] Confirm gamepad, transmog, bonus rolls and master loot remain available. Try with and without a separate loot addon.

## Loot rolls on 1.22.0

- [ ] Update all ten folders on Forever 71619. Verify both experimental modules start off on a fresh install and a saved explicit Loot choice survives. Enable only Loot rolls. Check `/guildloom rolltest` in Classic and Modern, drag, scroll, lock, scale and use bindings. Verify the journal stays empty.
- [ ] With two English and German clients, roll on two identical group drops, cancel a bind confirmation, retry, pass and disenchant. Check the last ten seconds, the result, native frames and a disable mid-roll. Try free rolls with different ranges. Confirm no automatic vote, blocked action or Lua error.
- [ ] Add a personal wish and import a priority list. Verify previous winners, departed members and players outside the raid. Check the different odds for Need and Greed and the absence of percentages for master loot.
- [ ] With three clients, keep one non-participant outside the group. Verify locally observed group results stay private. Have one character confirm sharing and inspect the third client's journal. Repeat after changing receive routes, switching to an alt, disabling the plugin and returning.
- [ ] Let the actual master looter opt in to announcements and open a boss. Verify matching items appear only for eligible raid members, even with repeated opens. Deliver an award after the HUD expires and check group changes clear the watch. Play one encounter with RCLootCouncil running independently.

**Live testing is still pending.** Each unchecked item describes a test to run. Offline tests cannot establish which APIs are available on the live client, whether chat is delivered, how secret values and taint behave, which faction boundaries apply or how the interface renders.

The initial guilds play Horde on EU PvP. The target is WoW Forever 1.60.1, build 71619, interface 16001. Record the actual output of `GetBuildInfo()` before each run.

## Experimental Loot on 1.21.1

- [ ] On a fresh install and an upgrade from 1.21.0 without a saved Loot choice, keep the companion folder checked. Confirm **Loot (experimental)** is off in GuildLoom. Verify normal RCLootCouncil voting, columns, colors and history without GuildLoom tracking or history sync.
- [ ] Enable Loot via `/guildloom plugins`, switch to a guildless alt, reload and verify previous awards and settings. Repeat after explicitly disabling Loot. Confirm That's My BiS remains available separately.

## Raid loot on 1.21.0

- [ ] Upgrade a 1.20.1 main and an alt with saved awards. Check grouping and automatic publication are initially off. Verify existing access, history, BiS lists and publications.
- [ ] Match a raid event on English and German clients. Try two simultaneous entries, a manual choice, a wipe, a reload and sparse raid slots. Check attendee counts against actual online participants inside the instance.
- [ ] Confirm automatic sharing on the master looter's authorized main with two home guilds and leave a third excluded. Award items during a large transfer. Compare recipients after login, disconnect, late join, re-import, rank changes, route changes and withdrawal. Test an older recipient.
- [ ] Disable Loot before login and during voting, both in and out of combat. Use native voting, awards, history, another addon's columns and a custom skin. Check for taint, errors, leftover columns, outbound loot messages and duplicate callbacks after reactivation.
- [ ] Check the last four raids, actual alt recipients, item tooltips with BiS toggled, multi-page report copy and CSV on both languages and styles. Check that the summary stays local.

## Solo membership

- [ ] Save an owner from another guild as a contact. Log out the owner, reload on a member, wait six minutes and repeat on a guildless alt. Check that the chat draft opens, access is retained and no automatic whisper error appears.
- [ ] Reconnect the owner. Verify automatic roster updates. Disconnect without logging out and watch for stale routes or repeated errors. Repeat while chat is restricted.
- [ ] Check that both players reconnect when their channel lists recover, even if neither client receives another join event.
- [ ] Join a second member without the owner online. Exchange messages and verify that the two members can synchronize directly. Test manual Connect with both contacts online.
- [ ] Redeem a personal invitation while the issuer is marked offline in the same guild. Verify that joining waits for confirmation and succeeds if the issuer returns within the minute.

## Chat and direct invitations on 1.20.0

- [ ] Upgrade from 1.18.0. Open the reader from a binding, the network roster, **Chat rooms** and `/guildloom guild`. Switch themes and locales, check scaling and return with Back. Verify the Privat tab and EllesmereUI settings remain unchanged.
- [ ] Send one message to each destination with two guilds online. Confirm the guild, officer, group and whisper recipients using a second account. Verify a native message never reaches the network. Test leader messages and raid warnings. Reorder channels and repeat.
- [ ] Search player and message text, scroll up, receive another line and jump back to the latest message. Try an item link and emoji. Check a restricted client hands off a draft only when appropriate. Check the original text survives an unsuccessful submission.
- [ ] Compare the guild reader with the native Communities view before and after the cache becomes available. Check duplicate lines, a guild change, loss of officer access and leaving a group. Verify a new audience cannot inherit a sensitive draft.
- [ ] Enable **Save history** on one character and reload. Check another character remains separate. Disable saving and reload. Verify native channels are absent from GuildLoom storage and old local history is removed.
- [ ] Click the invitation icon for a character with a two-part name without the addon. Confirm exactly one group invitation, no native draft, no guild invitation and no chat output suggesting Enter. Test combat, a full group, unavailable privileges and rejection.

## Network ranks on 1.19.0

- [ ] Upgrade an existing GL4 network and an officer from 1.18.0. Confirm the old channel, contacts, officer privileges, titles, profile and keys remain usable. Check an existing officer has no new delegation rights by default.
- [ ] Open `/guildloom ranks` on an owner main with a low WoW guild rank. Create a rank, move it above Member and set custom permissions, icon and alerts. Assign a main in the other guild. Change that player's native guild rank and verify GuildLoom permissions stay the same.
- [ ] Verify the roster, tooltip, profile and optional chat badge after a reload and on a guildless alt. Check that the alt cannot issue keys, block, delegate, assign titles, publish loot or post to the ledger. Test the local sound and animation switches independently.
- [ ] Grant a delegate lower-rank assignments. Try assigning a peer, a higher rank and a permission the delegate lacks. Check the owner history for a valid assignment. Disconnect the owner, try again and verify the clear offline message. Reconnect and verify convergence.
- [ ] Revoke zone, roster, chat, event and plugin permissions during use. Try slash commands, numbered sends, the hub and an existing draft. Re-enable the plugin and check saved local options. Verify guest invitation limits survive. Repeat in English and German with both UI styles.
- [ ] Change the default and invite a new main. Confirm established members keep their ranks. Retire a custom rank, verify affected members return to the default and compare all clients after reconnecting directly with the owner.

## Crafting on 1.18.0

- [ ] Use two accounts in one guild and a third in a partner guild. Scan a personal profession with all groups expanded. Verify the preview against the client and confirm nothing arrives remotely until **Share list → Confirm**. Test linked windows, uncached items and recipes with no crafted item.
- [ ] Mix an older client with 1.18.0. Search existing lists, update the crafter and rescan. Compare **Rare & epic** with actual crafted items and test the blue and purple filters independently. Include a green item made with a rare recipe scroll.
- [ ] Search by recipe, guild, profession and nickname across both guilds. Combine terms, sort Crafters by count, open a provider and click a recipe to whisper. Check long tooltips, navigation and paging in Classic, Horizon, Obsidian and Ember on English and German clients.
- [ ] Change receiving rules, wait for a peer to expire while hovering and switch to an alt with a different home guild. Verify access on each change. Withdraw one profession after a reload and verify that the other list and manual offers remain.

## Guild assistance and arrivals on 1.17.0

- [ ] Update a 1.16.0 network. Check that the chat, keys, settings and roles survive. Member assistance starts off. Enable both discovery and member assistance on the owner and connect one regular member per guild with sharing enabled. Log off all officers and the owner.
- [ ] In that guild, check the suggested network from a new account. Decline once, then accept and check the new member cannot issue manual invitations. Repeat with a pinned officer offline, a guest, a guildless alt, a guild transfer and a blocked player. Confirm other networks are never substituted for a pin.
- [ ] With a missing guild report, check the gold line and the guild marked **waiting**. On a fresh report, compare a real zero with a missing report. Check all themes and both HUD sizes on both sides of the screen.
- [ ] Connect two members and an officer after a baseline. Check the short notification, crown, grouping and independent sound and animation preferences. Try the preview with the sound off. Verify no login burst after reload, stale data, a reporter change or a new connection. Check HUD dragging and frame rate during a busy raid.

## Network setup on 1.16.0

- [ ] Update 1.15.0 with SavedVariables intact. Check the owner, an officer, a guest and a guildless alt. Confirm the network, profile, roles, HUD, chat tab and local sharing exceptions survive. Test an outstanding GL4 invitation. Discovery and departure suspension should both remain off unless enabled.
- [ ] In a separate test environment, create a network with a new name. Check that the only suggested guild is the player's own. Try local mouse generation and a manually supplied key. Test cancellation, resuming after reload and both languages in each theme.
- [ ] Invite one partner guild main, connect to the owner, then promote them. On another account in that guild without a marker, check the private join offer, issuer, network name, privacy choices, Later and retry. Repeat with two networks and with one of two officers logging out. Inspect guild chat for stray messages. Test a valid existing marker separately.
- [ ] Verify owner-only guild changes with an offline member returning. Check retained roles, private display names and opt-outs. Confirm guild chat and regular invitations still work with an older client. With data sharing off, verify that policy changes wait for a direct connection.
- [ ] Enable the departure rule on the test network. Zone and switch alts without losing access. Leave all listed guilds on the membership main, wait over 30 seconds, then rejoin on the same main. Confirm automatic recovery, persistence across reloads and no need for a new key.

## Themes and roster on 1.15.0

- [ ] Upgrade 1.14.2 on Forever build 71619 with both existing layouts. Check that Modern opens as Horizon and Classic is unchanged. Preview all choices in the welcome guide, cancel and confirm the saved appearance is intact.
- [ ] Save each theme via `/guildloom settings` in English and German. Check the selection mark, swatches, banner, sidebar, filters, hub, access, plugin dialogs and both HUD sizes at different UI scales. Confirm the choice survives a reload and an alt login without losing the chat tab or profile.
- [ ] Start with only one guild reporting. Hover over the counter to see the missing guild and the explanation. Connect a sharing player from the other guild. Confirm the incomplete status disappears and returns if reports expire.
- [ ] Compare two 1.15.0 clients with one 1.14.2 client and one player running no addon. Verify badges and versions for the exact online characters, including a guildless alt. Check permission changes, reconnects, search and scrolling. Hovering must leave whispers and right-click actions intact.

## Privat and Games on 1.14.2

- [ ] On Forever build 71619 with default chat, then EllesmereUI, run `/guildloom privat` out of combat. Confirm a single tab appears next to the standard tabs. The previous chat selection and an open draft should survive setup via **Chat & status**.
- [ ] Send a message to the inactive tab, select it, reply using `/bund` and check for duplicate lines. Reload and verify the tab remains docked. Repeat setup on a layout with an existing detached Privat window. Verify it stays in place and can be docked by dragging its tab.
- [ ] Check Classic and Modern in English and German. Open **Games** alone and with a second member online. Confirm the top-left Chess panel shows the profile rating, opens the lobby and standings, and stays visible while filtering and scrolling tic-tac-toe results.
- [ ] Switch back from the board, start a local game, then disable and re-enable Games after the match. Confirm that other hub lists regain their full height.

## WowUp on 1.14.1

- [ ] In WowUp, select the live Forever installation. Use **Get Addons → Install from URL** with `https://github.com/dennisclausen/guildloom`. Confirm that GitHub is the provider and all nine addon folders install side by side.
- [ ] Repeat over an existing 1.14.0 manual install. Confirm that GuildLoom loads on build 71619, the membership and chat settings survive and the eight plugins appear under the parent.
- [ ] Enable **Auto Update** on GuildLoom. On the next release, confirm the new version is installed for the entire suite. Repeat with **Check Updates** and **Update**.

## Feedback recipient on 1.14.0

- [ ] Use three accounts in Horde EU PvP on build 71619. From the owner main, choose **Access → Members → Assign feedback recipient**. Check the full name on both guilds after connecting to the owner. Confirm that the recipient cannot invite or change access.
- [ ] Log out the owner. Send a suggestion to the assigned main and confirm receipt, copy, resolution and reopening. Send a separate bug with sample diagnostics and check that only the returning owner receives it. Test all three inbox filters in Classic and Modern, in English and German.
- [ ] Switch the recipient to an alt, queue a suggestion and reload the sender. Confirm delivery only on the assigned main. Disable the plugin or sharing on either side and test the seven-day limit.
- [ ] Replace or revoke the recipient while a preview is open and again with a message queued. Reconnect both players with the owner. Check that the old inbox is hidden, the new main gets no automatic copy and **Review again** requires approval.
- [ ] Test an older sender using 1.13.0, upgrade all nine folders together and verify that the old recipient and the assignment learned from the owner are shown correctly.

## Suggestions on 1.13.0

- [ ] In both styles on English and German clients, open **Bugs & suggestions** and try `/guildloom suggest`, `/guildloom vorschlag` and `/guildloom idee`. Check the intended recipient before sending.
- [ ] Write a bug and select a diagnostic attachment. Switch to an idea and back. Check the drafts stay separate. Review an idea, edit it and send it. Confirm the preview and copy exclude diagnostic attachments.
- [ ] Check the three filters in both inbox and sent items. Select a suggestion and copy it while a new report arrives. Resolve, reopen and delete a suggestion. Cancel a pending one.
- [ ] Send to a 1.12.0 owner. Check the prefix and receipt, then upgrade and verify the suggestion filter, older bug reports and offline queue.

## Bug reports on 1.12.0

- [ ] Install all nine folders. Check the new child under GuildLoom on build 71619. Open `/guildloom errors` before joining and after login, with BugGrabber and without. Check the original error viewer still works, including when Bug reports is disabled.
- [ ] From a member in a different guild, open `/guildloom bug`. Submit text only, then try each optional attachment. Verify preview, edit, copy, cancel and send in Classic and Modern, English and German.
- [ ] Confirm delivery to the owner character only. Check an officer cannot see the inbox. Disable sharing in each direction and check the queue. Try a blocked character and an older or disabled receiver.
- [ ] Log out the owner, queue a report, reload the sender, switch to a guildless alt and log the owner back in. Verify a single delivery, the displayed sender and status. Repeat with a canceled report.
- [ ] Use `/guildloom reports` on the owner. Mark resolved, reopen, confirm delete, and paste a selected report into a text editor. Verify multiline text, no automatic sender field, no chat history, keys or locals. Recheck after a normal logout.
- [ ] Test chat restrictions, reload during a transfer and a change of active network. Verify no input crosses networks and no message is posted in public chat.

## Chat windows and labels on 1.11.0

- [ ] When upgrading from 1.11.0, use **Chat & status → Set up Privat** and verify that the existing floating window retains its position.
- [ ] Check party, raid, guild and whispers plus `/bund` with two accounts. Check current class color, link targets and channel label in WoW and EllesmereUI. Confirm that WoW filters in other windows stay unchanged.
- [ ] Enable the main GuildLoom channel in an additional tab through WoW. Relog, check new lines in both tabs and uncheck the extra copy. Rebuild the window or change its slot. Verify that only the correct channel and named destinations return.
- [ ] Test a missing tab, a full window list and combat. Keep a working fallback. Use `/guildloom diagnose` to switch back.

- [ ] Enter `GF` in the chat label field and edit the network name. Close without Save. Verify that only the chat label persists. Repeat with Enter and a pasted label, in Classic and Modern.
- [ ] With short channel names enabled, check the header and the next message in native chat and EllesmereUI. Confirm that the chat channel, current draft and another player's label stay unchanged.
- [ ] Run `/reload`, log into a guildless alt and switch to another faction's network and back. Check the original label on return. Paste an invalid value, check the warning and reopen to verify the last valid value. Clear the field and verify automatic mode after another login.

## Chat display names on 1.10.1

- [ ] Open `/guildloom settings`, edit the network name and enable **Show only display names in chat**. Close with Escape without pressing Save. Reopen and verify that only the switch persisted.
- [ ] Receive a new message from an alt with a nickname. Check the nickname, class color, level and whisper link in WoW and EllesmereUI. Check that old lines are unchanged.
- [ ] Run `/reload`, switch to a guildless alt, disable the switch and close without Save. Verify that new messages show both names on the main again.

## Bundled plugins on 1.10.0

- [ ] Extract the release with WoW closed. In AddOns, check the GuildLoom parent, seven children, shared icons and localized labels on build 71619.
- [ ] Disable Games in WoW, reload and use `/guildloom chess`. Check the manager's instructions. Restore the addon and reload. Open both styles and filter for Elo, TMB and RCLC.
- [ ] Disable each module from the manager. Verify tab reflow, shortcuts, inactive sync and restored settings on an alt. Check optional EllesmereUI toggles.
- [ ] Confirm an active chess match blocks the in-game toggle. Finish it, disable Games and check the other player's lobby. Re-enable and verify Elo.
- [ ] Check chat, roster, events, group finder and a trade room with all modules disabled. Test BiS independently of Loot and repeat with only Loot loaded.

## Raid loot on 1.9.0

- [ ] Open `/guildloom plugins` on a member, an alt and a guest. Toggle each module independently with and without EllesmereUI. Confirm controls and window navigation on both locales and themes at UI scale 0.64.
- [ ] With RCLootCouncil for Forever and its history enabled, link a scheduled raid before awarding an item. Check the original council and voting permissions on the master looter, voter and ordinary client. Change colors and restore. Verify one live record, import again, then inspect history and the character profile.
- [ ] Paste a test guild's own CSV and Gargul Raw exports. Check priority, off-spec, received items and tooltip text. Disable BiS and verify the corresponding voting column disappears. Export one linked raid, load it in the website preview and verify item IDs, UTC times, recipients, off-spec and duplicates without submitting production changes.
- [ ] Use two listed guilds. Verify local-only imports, confirmed publication, reconnect, withdrawal and disabled routes. Check that a guest and a blocked player cannot retrieve either snapshot. Watch for taint, throttling or whisper errors under actual raid load.

## Guild access and standings on 1.8.0

- [ ] Use test accounts, a disposable network and guild leadership approval. Check **Invite → Reusable guild key** in both languages and styles. Copy the complete invitation privately, log the issuer out, redeem on one character in each guild, and reject first use on a guildless alt. Keep actual credentials out of evidence.
- [ ] Promote a representative of the second guild. Each issuer copies their own marker. Have each guild add its marker to guild information. Verify automatic sign-in after the roster loads, and manual retry with **Join via guild**. Check no sign-in with an absent issuer, outsider, invalid marker, pending manual invitation or previous voluntary network departure. Restore guild information after the test.
- [ ] Remove a marker before confirmation. Both join buttons should be available again. Check the welcome guide, deferral, cancel and retry, including when chat is temporarily restricted.
- [ ] With two updated clients, send a chat message on the main, switch to a guildless alt and send several more. Verify that nobody sees an offline error for the previous character. Whisper an actual offline character manually and confirm WoW still displays the error. Check display name and selected main immediately in the alt profile, then reset, save and switch back.
- [ ] Complete rated games with two players and a third observer. Check shared Elo, wins, losses, draws, ties, scrolling, own rank, relog on an alt, offline totals and blocked or disabled peers. Verify new observers receive a score only from the player who owns it.

## Event planning and chess on 1.7.0

- [ ] On Forever 71619, pair two Horde members on EU PvP, one per guild. Use enUS Modern and deDE Classic, then swap. Check that the calendar fits at low UI scale and closing it restores the draft.
- [ ] Schedule UBRS with a 00:05 UTC pull. Confirm the default invite at 23:50 on the previous day and test Instance, OG, UC and a custom place. Edit after a sign-up and verify both clients keep it. Check the manual invitation and a 1.6.1 viewer.
- [ ] Open Games → Chess. Check correct board orientation, selection, promotion, resignation and rematch. Try untimed and 3, 5 and 10 minutes. Verify an invitation during combat leaves the game view undisturbed. Reopen after several turns and check the active clock.
- [ ] Compare both results, then log in on a guildless alt to verify profile Elo. Disable game sharing for one guild, check that access ends and reconnect. Verify guests and pre-1.7.0 clients do not appear in the lobby.

## Access and upgrades on 1.6.1

- [ ] Pair 1.6.1 with a 1.6.0 member in another guild. Confirm the roster, a zone change, a shared notice and a chat line in both directions. Repeat with the other client hosting.
- [ ] Update an existing account. Log in first on a guildless alt, then on the main. Check the saved role, personal settings and chat access without a new invitation.
- [ ] Verify a chat-only guest can open permitted rooms while the roster and restricted hub data stay hidden. Check an account without a membership stops at setup.

## Window navigation on 1.6.0

- [ ] Enable **Show only display names in chat**. Use an alt below 60 with a different class from its main. In native and EllesmereUI chat, check the alias color, gray level, clickable whisper target and item links. Check the same nickname on a level 60 character, then clear the nickname and verify the character is visible. Check persistence after a reload and the original format on a second client with the option off.
- [ ] On Forever 71619, move the roster off-center and enter a search. Click **Network hub → Sharing → Access**. Expect one logo, one heading and one close button in Modern. Return through **Back** and verify the original position, filters and drafts. Repeat in Classic and at a different UI scale.
- [ ] Open **My profile** from WoW settings and cancel with an unsaved network name. Verify the draft. Test the guide, HUD, keyboard binding, slash commands, Escape, UI visibility toggle and a relog with and without EllesmereUI.
- [ ] Right-click a hover row and open the note editor. Check the emoji picker, invitation copy window and key generator after moving the parent. Close the parent and verify no orphan controls or private content remain. Revoke access and check that Back cannot restore a protected view.

## Player profiles on 1.5.0

- [ ] Update both guilds from 1.4.0. Open **My profile** in English and **Mein Profil** in German. Save a display name with an umlaut, log in with a guildless alt, choose a main, reload and verify that the choice follows the account. Check **Reset**, **Cancel** and **Save** separately.
- [ ] Exchange messages in WoW chat and EllesmereUI with channel shortening on and off. Check one gray level after the colon at 19 and 59, no level at 60, and no placeholder before a report arrives. Check the player link, item links, emoji and class colors. Compare normal guild chat.
- [ ] In Classic and Modern, search for both names and the main. Check a long name in the roster and hover panel. Whisper and invite the real speaker. Clear the display name and verify the main appears only on alts.
- [ ] Test a chat-only guest, disabled sharing, a blocked alt, an interrupted save and a 1.4.0 peer. Confirm access roles are unchanged and authorized 1.5.0 peers receive updates and clears after reconnecting.

## Compact HUD on 1.4.0

- [ ] Update from 1.3.1 with a saved position and custom scale. Check the icon, count and incomplete-report warning in both styles. Hover, scroll over the rows and move away. Check the network name, levels, zones and opacity against bright and dark scenery.
- [ ] In **Esc → Edit Mode**, drag the locked button away from the minimap. Verify that only a move hint appears, each drop sticks and leaving during a drag restores the previous position. Exit, try to drag again and use both clicks. Check the same position after `/reload`.
- [ ] Repeat in EllesmereUI Unlock Mode, including a combat pause and resume. Check that closing the editor without saving leaves the last completed GuildLoom drop in place. Test without EllesmereUI as well.
- [ ] Turn off compact layout and dimming independently. Save, relog and try `/guildloom reset`. Check the HUD remains hidden during editing if disabled or signed in as a chat-only guest.

## EllesmereUI Chat on 1.3.1

- [ ] With EllesmereUI 10.2.8 and **Shortened Channel Names** enabled, save a personal GuildLoom label such as **GF**. On a new message confirm **[GF]** is visible with and without **Use Letters**. Test both a single-digit and a double-digit channel number.
- [ ] Change the WoW guild chat color and open a fresh draft. Check new lines, the input and settings preview. Verify normal guild and world channels keep their own labels and colors.
- [ ] Click the channel, sender and item links in the visible line, including after scrolling and changing tabs. Check the message appears once. Compare to the numbered label with shortening off and with EllesmereUI disabled.
- [ ] Check chat restrictions and a reload. Distinguish new messages from restored session history, which may still contain the original numeric labels.

## Compact chat on 1.3.0

- [ ] With two players on EU PvP Horde, log into the default network. Check that the owner sees no automatic password confirmation. Verify a change made by another player and a rejected password remain visible in a test room.
- [ ] Try `/bund`, `/loomgroup`, `/loomtrade` and a numeric channel command. Check the crest and label in the editor. Verify the caret clears the prefix on narrow chat tabs and after switching to a whisper. Test with the default UI and the guild's usual chat addons.
- [ ] Send a message containing emoji and an item link. On both clients, verify the channel link, player link, item link, timestamp and selected tab. Check guild and officer chat remain unchanged.
- [ ] Try a one-letter label, a longer accented label and automatic mode in Classic and Modern. Save, reload and switch characters. Confirm another member still sees their own label. Disable **Short channel names** and check the original header and messages.

## Native chat and tooltips on 1.2.1

- [ ] With **Chat connected** and zero peers, type `/bund Test` and press Enter. Check the native editor stays open with the network channel and **Test**. Escape cancels. Repeat with `/loom` and both WoW chat styles.
- [ ] With a second member online, press Enter again to send. Check both players receive one message in their chosen chat tabs, and the message does not appear in guild chat. Repeat after reloading the UI and changing tabs. Check the roster chat button, group and trade commands.
- [ ] While a draft is waiting for a channel, start a whisper. Confirm it remains intact and recover the original draft with `/bund` once the whisper is closed.
- [ ] Hover over characters with a surname in the roster, hover list, member list and activity view in Classic and Modern. Check names, guilds, notes and alt details render without a Lua error. Check the tooltip hides on mouse leave.

## Modern and Classic on 1.2.0

- [ ] With WoW closed, replace the old folder. On an existing profile check the name, access, chat command, shortcut, previously issued invitations and guildless alt after relogging.
- [ ] In both languages check the roster, hover list, hub, network options, guide, generator and access forms. Confirm the full character name, guild name, level and zone align, including German umlauts. Keep all key values out of screenshots.
- [ ] Toggle Modern and Classic while windows are open. Check the preview can be cancelled, indicators reset, the selected page stays usable and the sidebar disappears in Classic. Check UI scaling and a small display.
- [ ] Try the sharing switches with a disposable profile. Check the active state, cancel, save and reconnect. Verify the controls reflect saved values.

## Forever setup on 1.1.1

Use disposable test accounts and a test guild network. Keep all keys out of chat, screenshots and reports.

- [ ] On EU PvP Horde open `/guildloom access` and choose **Create network**. Test both a pasted key and **Generate in WoW**. Repeat in the guide.
- [ ] With 64/64 characters, choose **Show key**. Check the selected text is readable and Ctrl+C copies all 64 characters. Check **Hide**, Escape, changing focus and closing the window clear the preview. Repeat for **Rotate key** without confirming a rotation. Test both styles.
- [ ] Create the test network with a character in a listed guild. Check setup also works after waiting 25 seconds at login. If there is a delay, retry the same action once the character has entered the world. Record only the status text if blocked.
- [ ] Invite a second player by full name. Check two characters with the same first name appear separately. Confirm whispers, the HUD and chat work, then reconnect on a guildless alt. Check the guide stays closed and no new key is required.
- [ ] Verify a different game mode or faction cannot reuse this membership. Check an existing membership on a named realm still loads in its original environment.

## Master key setup on 1.1.0

- [ ] With a test network in each style, open **Create network** and **Generate in WoW**. Confirm that nothing moves before Start, with a stationary pointer or outside the pad. Cancel and check the previous entry.
- [ ] Move in irregular loops. Apply the result and confirm it is masked. Check Show key, Ctrl+C, focus loss and Escape without recording secrets. Check that the ordinary external-key paste still works.
- [ ] Create the network, join with a second account and test key rotation. Verify that generation alone never changes access and replacing an input resets any previous confirmation.

## First login on 1.0.1

- [ ] Restart Forever after replacing the 1.0.0 addon folder. Confirm the gold and blue shield in the addon list and guide. Check the version on the guide header.
- [ ] Open `/guildloom welcome` on a fresh profile. Try both styles. Open Join and Create, focus each input and close with × and Escape. Reopen with `/guildloom access`. Check BugSack for new errors.
- [ ] On an existing membership, switch styles and try the roster search, level filters, settings fields, member search and hub search. Confirm the original membership is intact.

## Start here for 1.0.0

Use two accounts in different guilds and a temporary network. Record timings and any errors without including keys or player lists.

- [ ] Install the release ZIP on a fresh client. Upgrade a second client with a saved membership. Check delayed login, `/guildloom help`, dismissal, a canceled invitation, one successful redemption and the first alt login.
- [ ] Assign the main binding. Check the gold line before the other guild reports, then verify both counts, filters, level, class, zone, hover scrolling and the saved HUD position on both screen sizes. Repeat with the usual UI addons.
- [ ] Send `/bund` with an item link and an emoji. Verify the chosen tab, group and trade rooms, no duplicate lines and no guild mirroring. Reconnect during a whisper and recover the saved draft manually. Test an empty room, wrong password and manual reconnect.
- [ ] Mute an incoming category and verify later notices still arrive. Test a guest in a listed guild with roster access, an alt-only block, an offline recipient, a guild change, a lockdown and a full logout. Check the first login cue after a fresh baseline.
- [ ] Compare CPU and memory at idle, during a raid and with the roster open. Record addon profiling settings, group size, number of reporters, time to the first complete view and changes over at least 30 minutes. Include a transfer interrupted by combat or instance entry.

Use the detailed checks below for follow-up. Unchecked items are pending, including native channel enforcement, protected actions and sound volume.

## Officer login sound for 0.8.0 (GL-OFFI)

- [ ] Restart WoW with the complete ZIP installed. In each style and language, preview the German call from Settings. Check WoW's sound effects volume and mute controls. Switch the alert off and save. Check the preview and setting after a reload and on an alt.
- [ ] Keep one 0.8.0 member in each guild online with a shared roster. Start with one officer already online. Confirm the initial lists are silent. Have another officer sign in and check for one short call on each enabled client, including a login without the addon. Repeat in the other direction.
- [ ] Check the guild master, rank 1 and custom rank titles. Test a promotion, AFK, a zone change, self-login and a reload. Check two simultaneous logins, then a confirmed logout and later return. One muted listener should leave all other players' alerts intact.
- [ ] Repeat with zone sharing disabled, a roster-enabled guest, an older reporter and a temporary interruption. Guests and older clients should receive ordinary rows. A new baseline after expiry must be silent. Verify that chat emoji and the welcome guide remain usable.

## Chat emoji checks for 0.7.0 (GL-EMOJI)

- [ ] Restart both clients after installing the full ZIP. Test all four rows of the picker in Modern and Classic, in English and German. Check the texture orientation, borders and readability at several chat font sizes. Verify the smiley position on left and right chat tabs.
- [ ] Send `/bund GG :fire: :joy: <3` from one guild. Check one message per tab on each client, then reply with the picker. Try multiple clicks at the caret, a nearly full draft, Esc, a delayed join and a chat lockdown. Only Enter should send.
- [ ] On the other client test `/loomgroup`, `/loomtrade`, `/guildloom emoji` and the roster smiley. Switch to a whisper while the picker is open. Verify no insertion into unrelated drafts. Check guest permissions and a channel number change after reconnecting.
- [ ] Verify clickable item and player links, URLs, unsupported Unicode and shortcode history. Disable emoji, save, reload and verify that new lines show plain shortcodes. Confirm there is no effect on guild, officer, whisper or general chat. Repeat with other chat addons enabled.

## Welcome guide checks for 0.6.0 (GL-WELCOME)

Use an isolated test network, disposable keys and at least two accounts. Keep real credentials and production SavedVariables out of these tests. The [first-login guide](../README.md#first-login) describes the expected player experience.

- [ ] Log in on a fresh account with no network configured. Confirm the guide opens once and introduces chat, the online roster and hover HUD. Before granting access, check that no network chat, roster sync or peer discovery starts. Changing style and sharing preferences alone must leave the account disconnected.
- [ ] Defer setup, run `/reload`, switch characters on the same realm and faction, then restart WoW. The guide should stay dismissed. Check a different unconfigured realm or faction and a separate local account. Each should have its own first login.
- [ ] Reopen the guide with each of `/guildloom welcome`, `/guildloom setup` and `/guildloom hilfe` while signed out of the network. Verify that repeating the commands does not stack windows. Confirm that `/guildloom access` still opens access management directly.
- [ ] Choose to join, select a style and turn off sharing before entering a member key. Submit a malformed key and then a valid one on an eligible character. Check that the error is recoverable and only the valid submission grants access. Verify the chosen style and sharing state during the first connection and after `/reload`. Test with the other guild's client to distinguish your own outgoing reports from reports by other players.
- [ ] Choose to create a network on a character in a listed guild. Check the name and guild list. Try an invalid master key, then create the network using a fresh key from `KeyGenerator.html`. Check the optional invitation step both ways in separate test setups. Skipping it should preserve the new network. Issuing an invitation should require a deliberate action.
- [ ] Redeem personal and guest invitations with the issuer initially unavailable. Verify that waiting for confirmation never shows success or unlocks features. After a failed attempt, retry with the issuer online. A delayed valid reply should complete setup once. Check an expired invitation and the wrong character. Neither may activate access.
- [ ] On a guest without roster or event permissions, open the final shortcuts and replay the guide. Confirm that no restricted roster, events, invitation tools or admin actions become available. Repeat with the optional guest permissions enabled. Switching to another character must not inherit guest access.
- [ ] Test the final shortcuts with an authorized member. Verify the roster, native chat draft, network hub and configuration. Chat should only send after the player confirms. Replay the guide from Settings and from the three commands. Check that the same network, role, main character and credentials remain active, without a new key prompt.
- [ ] Upgrade a configured account from 0.5.0. Test the main and a guildless alt, including an alt as the first character after the update. Verify that neither is asked to set up an existing membership. Repeat after changing client language and after a full restart.
- [ ] On English and `deDE` clients, inspect the introduction, path selection, sharing controls, access forms, pending and error states, invitation step and final shortcuts. Repeat in Classic and Modern at the usual UI scale and on a small viewport. Check label wrapping, input focus, navigation and access to every button without clipping or overlap.
- [ ] With disposable keys, inspect the masked inputs, validation errors and transitions between the guide and access forms. Cancel or close, reopen and run `/reload`. Verify that keys stay out of guide summaries, chat, errors and guide preferences. Newly issued invitation text should appear only after explicit reveal. The [access guide](ACCESS.md) explains credential storage in SavedVariables. Do not attach raw settings files or unredacted screenshots to reports.

## Language checks for 0.5.0

- [ ] Run one English and one German client on separate accounts. Record `GetLocale()` on each. Check that the addon description, access wizard, key binding, HUD, roster, settings, network options and hub use English on the English client and German on `deDE`. Check the English fallback on a third client locale when available.
- [ ] Use **Access → Create network** on the English client and issue a test member key. Redeem it under **Zugang → Beitreten** on the German client. Verify that both see the same guild, network and player names. Check translated validation errors, roles, expiration dates, status messages and invitation controls in both styles.
- [ ] Send a message using `/loom` on one client and `/bund` on the other. Check the pairs `/loomgroup` and `/bundgruppe`, `/loomtrade` and `/bundhandel`, and `/guildloom access` and `/guildloom zugang` on both clients. Each alias should open the same room or window as its counterpart.
- [ ] Use a guildless alt and verify that the English roster shows **Alt** and the German roster shows **Twink**, both linked to the correct main. Send a group request and an event sign-up across languages. Verify that each client shows its own labels and keeps player-entered text intact.
- [ ] Change the client language and restart using the same account, realm, faction and SavedVariables. Confirm that existing membership, custom labels, sharing settings and saved records survive. Repeat with an installation upgraded from 0.4.0.
- [ ] Inspect long labels, hover text, numbers, dates and errors in Classic and Modern. Check for clipping, missing translations and unexpanded format placeholders.

## Access checks introduced in 0.4.0

- [ ] Test a fresh account and an upgrade from 0.3 with a public channel subscription. Without a key, only setup should open. Each character should leave its old subscriptions on login.
- [ ] On the first account, open `KeyGenerator.html` locally and generate a new key. Use **Access → Create network**. Verify the spelling and spacing of both guild names. Use test keys only.
- [ ] On a second account, enter a member key once. Check the connection, hover panel and full roster. Switch to a guildless alt on the same account. The other player should see the alt, main, level and shared zone. The alt must not report a guild roster.
- [ ] Use an unauthorized test account to check roster isolation and the native password prompt for all three test rooms. Repeat after all participants have logged out. An open room or a passwordless join is a failure. Keep test chat free of private information.
- [ ] Redeem a personal invitation on the named character with the issuer online. Try a different character, a second redemption and expired guest access. Each must fail. Check guest roster and event permissions independently.
- [ ] As the administrator, appoint an officer and later revoke the role. As the officer, test invitations and blocks. Verify that members, alts and guests lack management permissions. Check that native guild permissions remain independent.
- [ ] Pause sharing and resume it. Verify the selected peers and chat windows after instance restrictions, zone changes, chat window changes, a UI reload and another login.
- [ ] Rotate the key only in the test network. Old credentials must not grant access to the new network. Both guilds should reconnect after entering new keys.
- [ ] Test both Classic and Modern on the target display. Check masking, copying, canceling, closing and reopening. Keys should stay hidden unless explicitly revealed.

## Earlier verification plans

The following archive documents earlier behavior. Where a step conflicts with invite-only guild networks, follow the [access rules introduced in 0.4.0](ACCESS.md). In particular, public joins, GL1 imports and relaying records through a third party belong to the older versions.

### Additional checks for 0.3.0

- [ ] Check the channel list on two accounts using the same profile. Under **Chat & status**, select the guild tab on the right. Network messages should reach it after `/reload`, a lost connection and a successful rejoin. Other channels should remain unchanged. Test item links and press Enter to send a draft.
- [ ] Set up a third guild with a code. Invalid input and an edited preview should never apply automatically. Chat tab preferences and notes stay local.
- [ ] Disable zone and roster sharing independently for each guild and direction. The blocked fields should stay absent on the tested route after a reporter change. Use fictional applications, notes and ledger entries only. Older versions could redistribute previously received content, and other guild clients can report independently.
- [ ] Check the other client before and after a relog. Applications, decisions, ledger entries, private notes, main associations and favorites must stay local. Keep group requests and polls within the permitted audience.
- [ ] With 20 + 20 and 2 + 20 players online, inspect the first 14 hover rows in both Classic and Modern. Expect 7 + 7 and 2 + 12 respectively. Up to 14 active guilds should each receive one slot. With more guilds, reach every guild using the mouse wheel. Check favorites, the current zone, Forever surnames, other realms and combined filters. A refresh must preserve the player under the cursor and the target of an open context menu. Click **Invite to group** once. Expect one native party invitation to the captured character and no chat draft. Test a player without GuildLoom, a rejected invitation and an unavailable API.
- [ ] In **Looking for group** and **Looking for more**, send, accept, decline and withdraw requests. Acceptance should leave the actual invitation to the authorized player. Check expiry and available slots. Create a raid in UTC with a duration. Sign up on two clients with different roles, change a response and check the summary. Test changing a vote and closing a poll. Votes and notes can identify the author.
- [ ] Open your own profession window. Compare learned, unlearned and hidden recipes with the local preview. Depending on the API, hidden learned recipes may also appear. Verify that an unpublished list stays off the second client until you choose **Share list → Confirm**. Reject linked profession windows belonging to other players. If the API is unavailable, manual crafting search should still work.
- [ ] Confirm a map ping and a PvP help request. Verify that only clicking the relevant row sets a waypoint. Receiving or canceling a ping should leave the waypoint unchanged. The message should disappear after 120 seconds. Check zone-sharing restrictions and chat lockdown.
- [ ] For large rosters, simulate interrupted transfers, late updates and a reporter change. Incomplete data must leave the last valid roster in place. Compare data age and peer status with **Chat & status**.

### Basic setup

- Use two actual clients on different accounts. Start with one character in `stories` and one in `ZDF Fernsehgarten`, on the same realm and faction.
- Use the same GuildLoom build, network ID, guild list and channel on both clients.
- Keep at least one additional player without GuildLoom online in each guild to test local roster reporting.
- Enable Lua errors in the client's script error settings. Record exact errors and stack traces.
- First disable other addons, then repeat with the UI configuration the players normally use.

### Loading and configuration

- [ ] Check for Lua errors on login, logout and `/reload`.
- [ ] With addon data exchange disabled, the normal `/bund` channel should remain usable. Sharing controls must make clear that its messages were public in this version.
- [ ] Check that SavedVariables and the HUD position survive both a UI reload and a full restart.
- [ ] On a fresh install and after upgrading the unchanged default network, check the full name “G‘schichten aus dem Fernsehgarten” on the HUD, hover panel, main window and network hub. The online count must remain separately readable at different HUD scales in Modern and Classic.
- [ ] Under `/guildloom settings`, change only **Network name** and save. This client should update immediately and retain the new name after `/reload`. The second client should keep its own display name. Check that shared chat, presence and existing records are still available.
- [ ] Verify that a custom name survives an update. Test changes to the channel, network ID, guild list, contacts and roster sharing.
- [ ] Invalid input should show a clear message and leave the last valid configuration in place.
- [ ] Switching guilds or network profiles should remove old remote data and pending transfers.

### Native network chat

- [ ] `/guildloom connect` joins the expected channel.
- [ ] `/bund` opens native chat input for the current channel.
- [ ] `/bund Test` fills in the text, and pressing Enter sends it.
- [ ] Both clients receive each message exactly once in both directions.
- [ ] Item, quest and player links work as they do in regular WoW chat. Whispers and replies still work.
- [ ] `/g` stays in guild chat. GuildLoom never mirrors messages automatically.
- [ ] In the former public setup, a player without the addon could join the shared channel.
- [ ] Leave the channel and reconnect. If its number changes, `/bund` should still open the right channel.
- [ ] Background updates and timers must not create visible protocol lines or automatic chat messages.

### Shared roster

- [ ] Compare both guilds' online players, names, levels, classes and zones with the actual game state.
- [ ] Check that each guild's reporter includes online members without the addon.
- [ ] Distinguish an unknown guild state from a fresh report of zero online players.
- [ ] Change zones, level up, and toggle AFK and DND. Verify that updates arrive.
- [ ] After a player logs out, a new full report should remove the player. Interrupted transfers must never display a partial roster.
- [ ] Log out a reporter. Another addon user in the same guild should take over after the expected election or refresh interval.
- [ ] Log out every addon user in a guild. Within 180 seconds the guild's data should become stale and stop contributing to the current count.
- [ ] Repeat reload or reconnect ten times. Check for duplicate characters, repeated messages or uncontrolled packet loops.
- [ ] Test automatic discovery in the shared channel. Then test a connection without discovery, using reciprocal `Name-Realm` contacts.
- [ ] An offline or unreachable contact should produce an understandable status. Normal whispers and their error messages should still work.
- [ ] Messages from clients with a different network ID or an unlisted guild should leave the roster unchanged.
- [ ] Check that characters with Forever surnames, spaces and realm suffixes remain distinct and can receive whispers.

### HUD and styles

- [ ] Check the online count and connection status on the HUD.
- [ ] Hover to view names, levels and zones. Long lists should remain readable and close cleanly when the pointer leaves.
- [ ] Left-click to open the roster window, right-click for settings and press Escape to close the window.
- [ ] Dragging should work only while unlocked. Test locking, scale, visibility and position reset.
- [ ] Check for consistent Classic and Modern styles across the HUD, windows and settings.
- [ ] Test at 100%, 80% and the player's usual UI scale. Look for clipped text and blurred Modern borders.
- [ ] Test searches by name, guild and zone, guild filtering and scrolling beyond the visible rows.
- [ ] Select a player and verify the whisper recipient. Long names and unknown zones should not cause errors.

### Forever restrictions and load

- [ ] Start with both clients in the open world. Move one client into an instance, then both. Restrictions should be visible. Check for inaccurate delivery reports.
- [ ] Enter and leave combat while using the HUD, windows and chat. Check for taint and blocked-action errors.
- [ ] Where available, test chat lockdown and secret values. Check for comparison and string errors. GuildLoom must respect restrictions.
- [ ] Use a realistic number of members. Verify bounded background traffic, responsive controls and limited queue sizes.
- [ ] Test other realms or factions separately and record the results. A successful same-realm, same-faction run only covers that setup.
- [ ] Repeat with the actual Modern and Classic UI addons, especially chat overrides, UI scale and settings.

### Tools and release

- [ ] Verify automatic login without configured contacts on Horde EU PvP with two guilds and a third client joining later.
- [ ] Assign a key under **AddOns → GuildLoom**, toggle the main window and check that the binding survives a restart.
- [ ] Compare Modern with existing charcoal windows. Check minimap docking, free positioning after dragging, scale and reset.
- [ ] Use all 12 network hub sections in Classic and Modern. Check Offices, Chat rooms, Applications, Ledger, Map, Games, Notice board, Events, Crafting, Group finder, Requests and Polls. Also test the six network options for this version, Sharing, Chat & status, Invitation, Recipes, PvP & map and Activity. Keep draft input intact during background updates.
- [ ] After losing rank or changing guilds, try editing or deleting roles and ledger entries for the former guild. These actions must fail.
- [ ] Test an application, a deliberate decision and a separate native invitation. A status change must never trigger an invitation automatically.
- [ ] Record known ledger amounts down to the last copper. Copy the CSV and check the displayed source. No gold should change hands.
- [ ] Check topic rooms and native officer chat. After a network ID change, check that GuildLoom leaves the previous topic rooms.
- [ ] Open a map for an unambiguous zone. Unknown or ambiguous zones should produce an error without opening a different zone's map.
- [ ] Finish and restart a local game. Check the self-reported history. The game requires neither multiplayer nor stakes.
- [ ] For this historical relay test, edit or delete a record explicitly shared with the public, take its author offline and have a late client catch up through a remaining gateway. Applications, decisions, ledger entries and personal data must stay local.
- [ ] Verify the public repository, release tag, ZIP version and corresponding CI run. While 0.3.0 is marked “Unreleased”, an older download cannot serve as verification of that development build. Published ZIPs and reports must exclude private rosters, notes, contacts and credentials.

## Recording results

For each run, record the date, addon commit and version, client build, client locales, both clients' realms and factions, other enabled addons, observed delays, passed checks and exact errors. Leave failures open until you have repeated the test with both live clients. Keep credentials out of public issues and obtain permission before sharing private character lists.

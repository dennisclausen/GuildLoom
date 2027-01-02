# Loot rolls

Open `/guildloom plugins`, choose **Raid loot** and enable **Loot rolls (experimental)**. Choose **Open plugin** or enter `/guildloom rolls`. The plugin runs inside a GuildLoom membership with the **Loot** plugin permission. You can leave both **Loot (experimental)** and **That's My BiS** switched off.

Use `/guildloom rolltest` to try the movable display before the raid. Preview buttons simulate decisions locally. Live drops replace the preview.

In [modern themes](../README.md#roster-and-hud), the light on the countdown tracks the remaining time. It turns red when an unanswered roll reaches your warning threshold. Numbers on actions show observed votes. Master loot and results take less space. If you are hovering over a button, the row above waits until you move away before shrinking.

![German roll journal with simulated results](rolls.png)

## During a run

- **Vote** with Need, Greed, Disenchant or Pass. WoW determines available choices and owns binding confirmations. Always check the item first. Bind Need, Greed or Pass in WoW's key bindings to act on the first visible unanswered roll. Nothing rolls or awards automatically.
- **One display by default.** GuildLoom hides the matching standard mouse and keyboard roll popup while the HUD can handle it. Turn off **Settings → Hide WoW roll windows** to show both. A rejected vote, an unavailable HUD or an unsupported choice leaves WoW available. Gamepad, confirmation, bonus roll and master loot windows keep their normal behavior. Other replacement addons control their own displays.
- **Watch** up to three drops at once and scroll for more. Hover for names, choices and numbers. Drag the header and lock it in place. Settings offer 80–120% scaling, a 5, 10 or 15 second warning or no warning, an optional sound and a separate BiS alert.
- **Compare** the votes seen so far. If one other player has chosen Need, choosing Need gives an estimated 1 in 2 among equal rolls. Need takes priority over Greed. Other players may still respond. Loot rules can differ.
- **Track wishes** by item ID or link in Wishlist. Add or remove a local wish from a result. The enabled That's My BiS plugin adds the current character's outstanding priorities and wishes. Removing a local wish leaves imports untouched. Only known lists, current group members and available previous awards contribute. A Disenchant win gives materials.
- **Master loot** is read-only. You can see qualifying slots the client exposes when you open the corpse. For remote notices the actual master must run the plugin and confirm **Announce master loot**. Both players need an active connection, matching loot routes and membership in the same raid. No item list can be inferred from a closed corpse or an unconnected master. Inspect open wishes, known higher or tied priorities and previous recipients. The master decides who wins.

## Journal and limits

Roll history groups observed choices by drop. Click a result to inspect the group, or search for a particular player, item or zone. Unknown information stays unknown. Only a confirmed winner or an all-pass result settles a group roll. Disappearing master-loot slots alone never prove an award. Matching receipts can arrive up to 15 minutes later in the same group and instance. Ambiguous awards may be absent.

Statistics count wins, losses, passes, choice types and master awards separately. Averages use only recorded numbers. Group alts uses known main links. **/roll** is a local log of free rolls, with same-range results within 45 seconds for comparison. Free rolls never decide an item winner. **Run recap** groups local results by instance within a login session, starting a fresh summary after 30 minutes without a drop. Copy only if you intend to share the listed names yourself.

## Share your own results

In **Settings** select **Share my results**, check the character and guilds, then confirm. All current guilds with outgoing loot enabled appear in this confirmation. Change them under **Sharing** before confirming. To include a new guild, switch off and confirm again. Each character opts in separately. Master-loot announcements have a second switch. Both are off by default.

Your client keeps up to 2,000 observed participant results per network, 500 local free rolls and 200 local wishes. The journal includes up to 2,048 shared rows across peers. Each sending character can publish their latest 64 observed personal results, including previous results, the item, choice, number, outcome, zone and time. Your client never republishes another member's observations. A recipient can see results from other players who opt in even outside the raid. Matching local and remote observations are combined in the view. Remote results are self-reported, so use them as a guide. No external service participates.

Turning off sharing stops new sends. It cannot recall copies already received. Turning off the entire plugin also stops its event handlers, HUD and transfers. Saved choices and history remain available when re-enabled.

# Forever API sources

The player's `GetBuildInfo()` output identifies the target as **WoW Forever 1.60.1, build 71619, December 21, 2026, interface 16001**. The [addon manifest](../GuildLoom/GuildLoom.toc) records the build and interface numbers. The API references informed the implementation. Live testing on this build is still required.

## UI source snapshot

GuildLoom uses the [Forever level cap of 60](https://worldofwarcraft.blizzard.com/en-us/news/24315821/wow-forever-was-ist-neu-was-ist-vertraut) and respects a lower cap reported by [GetMaxLevelForPlayerExpansion](https://github.com/Gethe/wow-ui-source/blob/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac/Interface/AddOns/Blizzard_APIDocumentationGenerated/ExpansionDocumentation.lua#L124-L140). Chat reads the current player's level locally and uses recent roster reports for others.

The implementation draws on these files from the [December 22, 2026 snapshot of the Forever UI](https://github.com/Gethe/wow-ui-source/tree/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac).

| Source | Relevant behavior |
| --- | --- |
| [EditModeManager.lua](https://github.com/Gethe/wow-ui-source/blob/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac/Interface/AddOns/Blizzard_EditMode/Shared/EditModeManager.lua#L90-L138) | The manager announces Edit Mode through EventRegistry. It also exposes the current state when GuildLoom loads during a session. |
| [EllesmereUI 10.2.8 Unlock Mode](https://github.com/EllesmereGaming/EllesmereUI/blob/v10.2.8/EUI_UnlockMode.lua#L54-L95) | Optional session and combat pause callbacks. GuildLoom owns its HUD position and saves on drop. |
| [ChatInfoDocumentation.lua](https://github.com/Gethe/wow-ui-source/blob/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac/Interface/AddOns/Blizzard_APIDocumentationGenerated/ChatInfoDocumentation.lua) | Addon messages, chat lockdown, channel rosters and chat event fields |
| [ChatConstantsDocumentation.lua](https://github.com/Gethe/wow-ui-source/blob/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac/Interface/AddOns/Blizzard_APIDocumentationGenerated/ChatConstantsDocumentation.lua) | Message send return values |
| [GuildInfoDocumentation.lua](https://github.com/Gethe/wow-ui-source/blob/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac/Interface/AddOns/Blizzard_APIDocumentationGenerated/GuildInfoDocumentation.lua) | Guild roster refresh |
| [ChatFrameUtil.lua](https://github.com/Gethe/wow-ui-source/blob/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac/Interface/AddOns/Blizzard_ChatFrameBase/Shared/ChatFrameUtil.lua) | Opening the native chat input |
| [ChatFrameFilters.lua](https://github.com/Gethe/wow-ui-source/blob/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac/Interface/AddOns/Blizzard_ChatFrameBase/Shared/ChatFrameFilters.lua) and [ChatFrameEditBox.lua](https://github.com/Gethe/wow-ui-source/blob/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac/Interface/AddOns/Blizzard_ChatFrameBase/Shared/ChatFrameEditBox.lua) | Message filters, deferred draft parsing and channel selection |
| [Inline texture arguments](https://warcraft.wiki.gg/wiki/UI_Escape_Sequences#Textures) | Chat icon size and pixel coordinates |
| [WoW message metadata](https://github.com/Gethe/wow-ui-source/blob/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac/Interface/AddOns/Blizzard_ChatFrameBase/Mainline/ChatFrameOverrides.lua#L666-L688) and [scrolling message entries](https://github.com/Gethe/wow-ui-source/blob/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac/Interface/AddOns/Blizzard_SharedXML/ScrollingMessageFrame.lua#L737-L752) | Native channel links, event arguments and the order of per-line metadata |
| [EllesmereUI 10.2.8 abbreviations](https://github.com/EllesmereGaming/EllesmereUI/blob/v10.2.8/EllesmereUIChat/EllesmereUIChat_Engine.lua#L715-L757) and [display bridge](https://github.com/EllesmereGaming/EllesmereUI/blob/v10.2.8/EllesmereUIChat/EllesmereUIChat_Engine.lua#L1040-L1114) | Optional integration with the mirrored chat frame. These internal fields can change between versions. |
| [GetGuildRosterInfo](https://warcraft.wiki.gg/wiki/API:GetGuildRosterInfo) and [PlaySoundFile](https://warcraft.wiki.gg/wiki/API:PlaySoundFile) | Native guild rank fields, addon sound paths and playback through the sound effects channel |
| [ChannelList.lua](https://github.com/Gethe/wow-ui-source/blob/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac/Interface/AddOns/Blizzard_Channels/Mainline/ChannelList.lua) and [ChannelRoster.lua](https://github.com/Gethe/wow-ui-source/blob/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac/Interface/AddOns/Blizzard_Channels/Mainline/ChannelRoster.lua) | Channel display indices and member lists |
| [Blizzard_Settings.lua](https://github.com/Gethe/wow-ui-source/blob/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac/Interface/AddOns/Blizzard_Settings_Shared/Blizzard_Settings.lua) | Registering an addon category in the native settings panel |

The [reference review](REFERENCE-REVIEW.md) documents observed limits on `CHANNEL` transport separately from these API definitions. The presence of an API or a successful synchronous return value cannot establish that the recipient actually received a message.

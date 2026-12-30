# Forever-API-Quellenstand

Zielclient aus der vom Nutzer gelieferten Ausgabe: **1.60.1, Build 71619, 21.12.2026, Interface 16001**. GuildLoom speichert diesen Stand in der TOC. Die verfügbaren Quelltexte helfen bei der API-Auswahl; sie ersetzen keine Ausführung dieses Builds.

Für die Implementierung wurden insbesondere folgende Dateien aus dem [Forever-UI-Quellstand vom 22.12.2026](https://github.com/Gethe/wow-ui-source/tree/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac) geprüft:

- [ChatInfoDocumentation.lua](https://github.com/Gethe/wow-ui-source/blob/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac/Interface/AddOns/Blizzard_APIDocumentationGenerated/ChatInfoDocumentation.lua): Addon-Nachrichten, Lockdown, Channelroster und Chat-Eventfelder.
- [ChatConstantsDocumentation.lua](https://github.com/Gethe/wow-ui-source/blob/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac/Interface/AddOns/Blizzard_APIDocumentationGenerated/ChatConstantsDocumentation.lua): Versand-Rückgabewerte.
- [GuildInfoDocumentation.lua](https://github.com/Gethe/wow-ui-source/blob/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac/Interface/AddOns/Blizzard_APIDocumentationGenerated/GuildInfoDocumentation.lua): Gildenroster-Aktualisierung.
- [ChatFrameUtil.lua](https://github.com/Gethe/wow-ui-source/blob/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac/Interface/AddOns/Blizzard_ChatFrameBase/Shared/ChatFrameUtil.lua): Öffnen der nativen Chateingabe.
- [ChannelList.lua](https://github.com/Gethe/wow-ui-source/blob/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac/Interface/AddOns/Blizzard_Channels/Mainline/ChannelList.lua) und [ChannelRoster.lua](https://github.com/Gethe/wow-ui-source/blob/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac/Interface/AddOns/Blizzard_Channels/Mainline/ChannelRoster.lua): Channel-Displayindex und Mitgliederliste.
- [Blizzard_Settings.lua](https://github.com/Gethe/wow-ui-source/blob/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac/Interface/AddOns/Blizzard_Settings_Shared/Blizzard_Settings.lua): native Addon-Kategorie.

Praktische CHANNEL-Transportbeschränkungen werden in der [Referenzanalyse](REFERENZANALYSE.md) getrennt von diesen API-Definitionen belegt. Eine vorhandene Funktion oder ein erfolgreicher synchroner Rückgabewert beweist keine tatsächliche Zustellung.

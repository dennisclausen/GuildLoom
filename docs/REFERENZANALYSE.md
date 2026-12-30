# Referenzanalyse: Olympus

Die Anforderungen in [ANFORDERUNGEN.md](ANFORDERUNGEN.md) wurden zuerst festgehalten. Danach wurde das Referenzprojekt gezielt auf gemeinsame Gildenübersicht, Chat und Forever-Transport untersucht. Untersucht wurde Commit `d1b404ebe9b3af76591da80aa5f12e35426916f5`, Version 1.6.8. GuildLoom übernimmt daraus keinen Quellcode, keine Assets, Protokolle oder Bibliotheken.

## Was die Referenz bereits leistet

| Anforderung | Befund im Referenzprojekt | Entscheidung für GuildLoom |
| --- | --- | --- |
| Mehrere Gilden zusammen anzeigen | Census mit gemeinsamer Online-Zahl, Gildenstatistiken, Klassen/Stufen/Gebieten und Interaktionen. Lokale Daten stammen aus dem nativen Gildenroster. | Gemeinsame, auf konkrete Online-Charaktere ausgerichtete Liste. |
| Gemeinsamer Chat | Eigene Chatkanäle und eigenes Chatfenster, Rollenräume, Verlauf, Such- und Spielerinteraktionen. | Ein normaler gemeinsamer WoW-Channel, dessen Eingabefeld und Chatlinks WoW selbst verwaltet. |
| Fremde Gildendaten | Reporterwahl innerhalb einer Gilde; der gewählte Client veröffentlicht Gildenberichte. | Ebenfalls Gildenroster statt ausschließlich Selbstmeldungen, aber eigenes kleines Snapshot-Protokoll. |
| Forever-Verbindung | GUILD- und WHISPER-Relays, begrenzte Warteschlangen, Deduplizierung, Wiederverbindung und Ablauf unvollständiger Transfers. | GUILD/WHISPER mit dynamischen Teilnehmern und optional konfigurierten Kontakten. |
| Nahtlose UI | Andocken an unterschiedliche Gildenfenster, mehrere Blizzard-Layoutvarianten und Spieler-Tooltips. | Eigenes kompaktes HUD, Hover-Liste, Verbundfenster und native Settings-Kategorie. |
| Beliebige Gildennamen | Im Standardprodukt an Olympus-Namensregeln und dessen Freigabesystem gebunden. | Frei konfigurierbare Gildenliste und Verbundkennung, ohne privilegierte Produktrollen. |
| Zwei gewünschte Stile | Blizzard-nahe und HD-Layoutvarianten sind vorhanden. Diese sind nicht gleichbedeutend mit den gewünschten unabhängigen Classic-/Modern-Skins. | Beide Stile eigenständig entwerfen; Classic mit Blizzard-Rahmen, Modern mit flachen Flächen und physischen Pixelrändern. |

Olympus umfasst außerdem zahlreiche Funktionen für seine eigene Gemeinschaft, unter anderem Ämter, Rekrutierung, Finanzen, Karte und Spiele. Sie sind für das Ziel dieses Addons nicht erforderlich und werden nicht nachgebaut. Siehe die [Projektbeschreibung und Census-Funktionen](https://github.com/dnl-gentile/olympus-addon/blob/d1b404ebe9b3af76591da80aa5f12e35426916f5/README.md).

## Die entscheidende Forever-Einschränkung

Die Referenz berichtet von einem wichtigen Unterschied zwischen Beta und Livebetrieb: `C_ChatInfo.SendAddonMessage` über `CHANNEL` wurde beim Live-Start zwar angenommen, lieferte aber keine Pakete aus. Spätere Beobachtungen einzelner Paketempfänge wurden dort ausdrücklich noch nicht als verlässlicher Transport bestätigt. Deshalb verweigert `Comm.SendNow` direkten CHANNEL-Addon-Versand auf Forever und verwendet GUILD-/WHISPER-Relays. Das sind Beobachtungen des Referenzprojekts, keine hier selbst durchgeführten Clientmessungen. Quellen: [Relay.lua, Transportbeschreibung](https://github.com/dnl-gentile/olympus-addon/blob/d1b404ebe9b3af76591da80aa5f12e35426916f5/Olympus/Relay.lua#L6-L36), [Comm.lua, SendNow](https://github.com/dnl-gentile/olympus-addon/blob/d1b404ebe9b3af76591da80aa5f12e35426916f5/Olympus/Comm.lua#L955-L966).

Ein gewöhnlicher, vom Spieler geschriebener Channel-Chat ist ein anderer Transport. Die Referenz verwendet ihn aus einem Tastendruck heraus. Sie dokumentiert zugleich, dass ein timergetriebener `SendChatMessage`-Aufruf blockiert werden kann und `pcall` trotzdem keinen verlässlichen Zustellnachweis liefert. GuildLoom öffnet daher mit `/bund` das native Chat-Eingabefeld; der Spieler bestätigt die Nachricht selbst. Präsenz wird niemals als versteckter, automatisch getippter Klartext in den Channel geschrieben. Quelle: [ChatHall.lua](https://github.com/dnl-gentile/olympus-addon/blob/d1b404ebe9b3af76591da80aa5f12e35426916f5/Olympus/ChatHall.lua#L4-L15), [Blockierung im Hintergrund](https://github.com/dnl-gentile/olympus-addon/blob/d1b404ebe9b3af76591da80aa5f12e35426916f5/Olympus/ChatHall.lua#L66-L73).

Aus diesen Befunden folgt für GuildLoom:

- Ein gemeinsamer normaler Chat-Channel trägt nur die vom Spieler eingegebenen Nachrichten.
- GUILD dient der Reporterwahl und der Verteilung innerhalb einer echten Gilde; WHISPER verbindet teilnehmende Clients unterschiedlicher Gilden.
- Die Herkunft einer fremden Gildenmeldung bleibt eine Behauptung des beteiligten Clients. Eine Verbundkennung oder Gilden-Whitelist ist kein Beweis der Mitgliedschaft.
- Discovery muss begrenzt bleiben. Optional hinterlegte Ansprechpartner ermöglichen die Verbindung, wenn sich die beteiligten Clients nicht automatisch finden.
- Eine fehlende oder veraltete Gildenmeldung muss als solche sichtbar sein. Ein fehlender Reporter darf niemals als „0 online, vollständig“ dargestellt werden.
- Channel-Nummern können wechseln. Immer den aktuellen Namen auflösen; Queues bei Verbund-/Gildenwechsel zurücksetzen und Transfers vollständig zusammensetzen, bevor Daten sichtbar werden.

## Roster und Identitäten

`Roster.Scan` liest unter anderem Namen, Stufe, Gebiet, Online-Status und Klassentoken aus `GetGuildRosterInfo`. Damit kann bereits ein teilnehmender Client auch seine Gildenmitglieder ohne installiertes Addon erfassen. Der fremde Client kann deren Daten nur aus einer entsprechenden Meldung erhalten. Quelle: [Roster.lua](https://github.com/dnl-gentile/olympus-addon/blob/d1b404ebe9b3af76591da80aa5f12e35426916f5/Olympus/Roster.lua#L221-L323).

Die Referenz beschreibt zusätzliche Forever-Besonderheiten bei Nachnamen und angehängten Realm-Angaben. GuildLoom muss Leerzeichen im Charakternamen erhalten; Namen nicht wie auf älteren Classic-Clients auf ein einziges Wort reduzieren. Der tatsächliche Umgang mit Realm und Serverstempeln bleibt ein Punkt für die echte Zwei-Client-Abnahme. Die Zielvorgabe für die Implementierung ist Forever 1.60.1, Build 71619, Interface 16001; genaue Nutzerumgebung und gleiche Fraktion/Realm sind noch unbestätigt. Der Implementierungsvertrag steht in [IMPLEMENTATION.md](IMPLEMENTATION.md).

## Lizenz und eigenständige Identität

Das Referenzprojekt steht unter MIT. Bei Übernahme wesentlicher Quellcodeteile müssten der ursprüngliche Copyright- und Lizenzhinweis erhalten bleiben. Ein bloßes Umbenennen würde die Pflicht nicht beseitigen. Quelle: [LICENSE](https://github.com/dnl-gentile/olympus-addon/blob/d1b404ebe9b3af76591da80aa5f12e35426916f5/LICENSE).

Die gewählte Umsetzung ist eine eigenständige Implementierung. Eigener Addon-Name, SavedVariables, Präfix, Konfiguration, UI, Dokumentation und Git-Historie schaffen eine unabhängige Produktidentität. Es werden keine Olympus-Bilder, Namen, Autoritätslisten oder Laufzeitabhängigkeiten eingebunden. Die Referenz bleibt für die technische Entwurfsentscheidung in diesem Analysedokument nachvollziehbar. Diese Analyse untersucht keine kryptografischen Implementierungen.

## Grenzen der Prüfung

Die Analyse beschreibt den gelesenen Quellstand. Sie ist kein Beleg dafür, dass jede Referenzfunktion im aktuellen Forever-Client funktioniert. GuildLoom muss selbst mit mindestens zwei realen Clients aus verschiedenen Gilden getestet werden; die Checkliste dafür liegt in [IN-GAME-TESTS.md](IN-GAME-TESTS.md).

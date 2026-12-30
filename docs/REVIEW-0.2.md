# Unabhängiges Review des 0.2-Arbeitsstands

Stand: 30.12.2026, vor dem abschließenden Versions-/Release-Commit. Gelesen: Core, Bootstrap, Features, Activities, UI, SuiteUI, TOC und Bindings. Im ursprünglichen Review wurden keine Laufzeitdateien geändert. Die ursprünglichen Befunde bleiben unten zur Nachvollziehbarkeit dokumentiert; die Nachprüfung der inzwischen erfolgten Korrekturen steht in der folgenden Tabelle.

## Nachprüfung

| Ursprünglicher Befund | Status nach Korrektur | Überprüfung |
| --- | --- | --- |
| P1 Gildenbezug privilegierter Änderungen | Behoben | Dasselbe Reproduktionsskript verweigert jetzt die OFFICE-Änderung nach dem Gildenwechsel. `Allowed` erhält `old.guild`; `CanBook(targetGuild)` und Löschungen prüfen die betroffene Gilde ebenfalls. |
| P2 ungültiger Schema-Datentyp | Behoben | `schema="corrupt"` verursacht keinen Lua-Fehler mehr. Der Code sichert den ungültigen Stand und lädt kontrolliert Standardwerte. |
| P2 Themenchannel-Kollision | Behoben für den reproduzierten Fall | Die zwei Hauptchannels mit identischen ersten 23 Zeichen erhalten unterschiedliche Themenräume. Die Ableitung berücksichtigt nun vollständigen Channelnamen und Verbundkennung. |
| P2 falscher Erfolg bei unbekannter Gebietskarte | Behoben | Der Reproduktionsfall liefert `nil` mit verständlicher Fehlermeldung; die alte Karte wird nicht mehr als Erfolg ausgegeben. |
| P2 Bindings im allgemeinen TOC-Lader | Statisch behoben | `Bindings.xml` bleibt im Addon-Hauptordner und steht nicht mehr in der TOC-Dateiliste; die Versions-/Paketprüfung bestätigt die Bindings-Datei gesondert. Die tatsächliche Client-XML-Abnahme bleibt offen. |

Zusätzlich wurde bei der Integration festgestellt, dass Transport-Peers bereits während eines unbestätigten Handshakes existieren können. `Services` akzeptiert WHISPER-Empfang, Abfragen und Versand nun ausschließlich bei `peer.confirmed==true`. Neue Regressionen prüfen den Empfangsschutz, fehlende Antworten auf Cache-Anfragen, gesperrte Publikation und das Stoppen bereits eingereihter Pakete bei unbestätigten Gegenstellen. Die Services-Suite besteht jetzt aus 84 bestandenen Assertions einschließlich echter Features-Integration.

Die Gesamtsuite meldete bei der Nachprüfung zwei bestehende Features-Maptests mit inzwischen überholter Erfolgs-/Fallback-Erwartung. Sie müssen die korrigierte Rückgabe `nil,error` bei fehlender oder nicht eindeutiger Karten-ID erwarten. Dieser Testabgleich wurde an den zuständigen Testautor gemeldet. Die Lua-5.1-Syntax- und Versionsprüfung ist bestanden; daraus folgt weiterhin keine reale Clientabnahme.

## Ursprüngliche konkrete Befunde

### P1 – Gildenwechsel umgeht den Gildenbezug einer privilegierten Änderung

**Pfad:** `GuildLoom/Features.lua:160`, insbesondere der Aufruf von `Allowed(old.kind, fields)` in Zeile 164.

Ein Charakter erstellt als Gildenmeister von `stories` einen OFFICE-Datensatz, wechselt anschließend zu `ZDF Fernsehgarten` und ist dort Gildenmeister. Nach `Features:Reconfigure()` lässt sich der alte OFFICE-Datensatz erfolgreich ändern; sein `guild` bleibt `stories`. `Allowed` prüft die jetzige native Berechtigung, ohne sie gegen `old.guild` zu binden. Dass beide Gilden zum selben Verbund gehören und die Datensätze absichtlich gemeinsam sichtbar bleiben, darf keine Schreibberechtigung auf die frühere Gilde erzeugen. Das gleiche Muster betrifft den gildenbezogenen Buchungstyp.

**Reproduziert:** Update erfolgreich bei `nativeGuild=ZDF Fernsehgarten`, `recordGuild=stories`. Vor einer privilegierten Änderung die aktuelle native Berechtigung ausdrücklich für die Gilde des bestehenden Datensatzes prüfen. Die gemeinsam sichtbare Historie kann dabei erhalten bleiben. Entsprechende Lösch-/Widerrufsregeln ebenfalls bewusst festlegen.

### P2 – Nichtnumerische gespeicherte Schema-Version verhindert den gesamten Start

**Pfad:** `GuildLoom/Core.lua:141`.

`GuildLoomDB={schema="corrupt"}` führt beim Vergleich mit der numerischen Default-Version zu `attempt to compare number with string`. Die vorhandene Sicherungs-/Reparaturlogik wird nicht erreicht. Ein beschädigtes einzelnes SavedVariables-Feld legt somit das komplette Addon lahm. Vor dem Versionsvergleich den Datentyp und eine gültige ganzzahlige Version prüfen; ungültige Daten sichern und kontrolliert behandeln.

**Reproduziert:** `pcall(ns.Initialize)` liefert `false` mit dem genannten Fehler.

### P2 – Unterschiedliche gültige Verbünde können denselben Themenchannel erhalten

**Pfad:** `GuildLoom/Activities.lua:13` und `:14`.

Gruppen- und Handelschannel werden allein aus den ersten 23 Zeichen des Hauptchannels abgeleitet. Die gültigen Hauptchannels `AAAAAAAAAAAAAAAAAAAAAAAOne` und `AAAAAAAAAAAAAAAAAAAAAAATwo` erzeugen daher beide `AAAAAAAAAAAAAAAAAAAAAAAGruppe` und denselben Handelsraum. Die eigentlichen Hauptchannels bleiben verschieden, Themenchat wird jedoch unbeabsichtigt vermischt. Die normale Öffentlichkeit eines Custom-Channels beseitigt diesen Routingfehler nicht.

**Reproduziert:** Gleichheit beider abgeleiteten Gruppenchannels. Die vollständige Hauptchannel-Identität muss die Themenraumnamen unterscheidbar beeinflussen, oder Themenchannel müssen ausdrücklich und eindeutig konfiguriert werden.

### P2 – Nicht auflösbares Gebiet wird als erfolgreich geöffnete Gebietskarte gemeldet

**Pfad:** `GuildLoom/Activities.lua:108`.

Wenn kein eindeutiger nativer Kartenkatalog-Eintrag für das ausgewählte Gebiet existiert, bleibt `id=nil`. Dennoch öffnet `OpenMap` die vorhandene Weltkarte und liefert `true`; die Oberfläche meldet Erfolg. Die Karte kann weiterhin ein völlig anderes zuvor ausgewähltes Gebiet zeigen. Für nicht auflösbare oder mehrdeutige Gebiete sollte eine verständliche Rückmeldung erscheinen oder der Rückfall auf die allgemeine Karte ausdrücklich benannt werden.

**Reproduziert:** `OpenMap("Unavailable Zone")` liefert `true`, während die aktive Karte unverändert `41` bleibt.

### P2 – Bindings-Datei wird zusätzlich durch den allgemeinen TOC-XML-Lader geladen

**Pfad:** `GuildLoom/GuildLoom.toc`, letzter Dateieintrag `Bindings.xml`.

Die Bindings-Datei wird vom WoW-Client bereits über seinen eigenen Bindings-Lader gefunden. Der zusätzliche TOC-Eintrag gibt ihre `Bindings`-/`Binding`-Elemente an den allgemeinen XML-Lader und kann dessen Warnungen über nicht erkannte XML-Elemente auslösen. Die Lua-Tests prüfen diesen clientseitigen XML-Pfad nicht. Die Datei im Addon-Hauptordner behalten und aus der normalen TOC-Dateiliste entfernen; ihre Existenz weiterhin separat beim Paketbau prüfen.

Quelle: [Warcraft Wiki – Creating key bindings](https://warcraft.wiki.gg/wiki/HOWTO%3A_Use_Bindings.xml_to_create_key_bindings_for_your_AddOn). Auch die untersuchte Referenz hält `Bindings.xml` ausdrücklich außerhalb ihrer TOC-Liste.

## Nachvollziehbarkeit der Prüfung

Die ersten vier Befunde wurden mit den tatsächlichen Core-/Features-/Activities-Modulen und kleinen isolierten API-Mocks reproduziert. Das Reproduktionsskript liegt nur im temporären Verzeichnis und verändert keine Projektdaten. Dies ist keine echte Forever-Client-Abnahme. Native Einladung über `C_GuildInfo.Invite` ist im aktuellen Forever-API-Verzeichnis vorhanden; daraus ergab sich kein zusätzlicher Befund. Quelle: [Forever GuildInfoDocumentation](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/GuildInfoDocumentation.lua).

## Lieferumfang gegenüber dem Nutzerauftrag

Der derzeitige Stand ist keine vollständige funktionale Entsprechung der gesamten Referenz. Insbesondere fehlen ein Mehrspielerspiel, Farkle/Arena/Turniere, private gildenübergreifende Rollenräume, die automatische Verarbeitung eingehender `JOIN`-Whispers, native Kartenpins, automatische Trade-/Mail-Zahlungsbeobachtung und die vollständigen Moderations-/Planungsabläufe. Das vorhandene Spiel ist eine echte lokale Partie gegen den Computer; die Karte ist eine Zonenliste mit nativer Kartenöffnung; Rekrutierung erfolgt über das manuelle Bewerbungsmodell.

Die inzwischen aktualisierte README kennzeichnet diese Grenzen zutreffend. Die historische FEATURE-MATRIX beschreibt an mehreren Stellen noch einen geplanten weitergehenden Ablauf; sie sollte zusätzlich den tatsächlichen 0.2-Stand ausweisen. Ein Release oder Abschlussbericht darf weder vollständige Referenzparität noch eine reale Clientabnahme behaupten. Diese offen benannten Unterschiede erfüllen den weitergehenden Nutzerwunsch nicht automatisch; sie bleiben Produktumfang, der gesondert weiter umzusetzen ist.

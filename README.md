# GuildLoom

Ein gemeinsamer Treffpunkt für mehrere Gilden in **World of Warcraft: Forever**: nativer Verbundchat, gemeinsame Online-Übersicht, Hover-HUD und eine Verbundzentrale für gemeinsame Aktivitäten. Die Startkonfiguration verbindet **stories** und **ZDF Fernsehgarten** auf **Horde, EU PvP**. Gilden, Verbundkennung und Channel bleiben frei konfigurierbar.

**Version 0.2.0**, Zielclient Forever **1.60.1, Build 71619, Interface 16001**. Die manuelle Abnahme mit realen Forever-Clients ist offen. Implementierte Abläufe und Offline-Prüfungen sind keine Bestätigung der Live-Zustellung oder Darstellung.

Das Repository ist zur gemeinsamen Abstimmung der Gilden öffentlich. Das installierbare Addon-ZIP liegt unter [Releases](https://github.com/dennisclausen/guildloom/releases); der Quellcode-Download enthält zusätzlich Entwicklungsdateien.

## Installation und Start

1. Das Release-ZIP entpacken und den enthaltenen Ordner `GuildLoom` nach `World of Warcraft/_forever_/Interface/AddOns/` kopieren. Danach muss `Interface/AddOns/GuildLoom/GuildLoom.toc` existieren.
2. Addon aktivieren und einloggen. Nach einer Installation während des laufenden Spiels WoW vollständig neu starten.
3. Beide Startgilden verwenden bereits dieselbe Verbundkennung, Gildenliste und denselben Channel. Mindestens ein erreichbarer Addon-Nutzer jeder Gilde muss online sein. Channelbeitritt und Partnersuche starten automatisch; Kontakte sind im normalen Ablauf nicht erforderlich.
4. Maus über das HUD neben der Minimap bewegen oder das HUD anklicken. `/guildloom suite` öffnet die Verbundzentrale.
5. `/bund Hallo zusammen!` öffnet die native Chateingabe mit dem Text. **Enter sendet die Nachricht**. `/bund` öffnet die Eingabe leer.

Bei ausbleibender Partnersuche zuerst den Verbindungsstatus und den gemeinsamen Channel prüfen. Unter `/guildloom settings` können beide Seiten als Rückfallebene gegenseitig einen erreichbaren Partnercharakter als `Name-Realm` hinterlegen. Vollständige Forever-Nachnamen mit Leerzeichen erhalten. Das Addon hebt keine Server-, Fraktions-, Realm- oder Instanzgrenzen auf.

## Funktionen und Grenzen

| Bereich | In 0.2 implementierter Ablauf |
| --- | --- |
| Chat und Online-Liste | Nativer `/bund`-Channel; Charakter, Gilde, Stufe, Klasse, Gebiet und Status; Suche, Gildenfilter und Flüstern per Klick. `/g` wird nicht gespiegelt. |
| HUD und Stile | Hover-Liste; standardmäßig neben der Minimap, alternativ frei verschiebbar, sperrbar und skalierbar. Classic mit Blizzard-Tooltiprahmen und warmen Akzenten. Modern mit Anthrazitflächen, dünnen schwarzen Pixelrändern, kompakter Sans-Schrift und cyanfarbenen Überschriften gemäß der gewünschten Screenshot-Anmutung. Spielernamen behalten ihre Klassenfarbe. |
| Ämter | Benennbare Ämter mit Urheber und Gilde. Vergabe durch den nativen Gildenmeister der eigenen Gilde. Fremde Amtsmeldungen verleihen keine Rechte. |
| Räume | Verbund, Gruppensuche und Handel als normale WoW-Channels; Offiziersraum als **nativer Offizierschat ausschließlich der eigenen Gilde**. Lokaler Chatverlauf zum Kopieren. |
| Bewerbungen | Selbst bewerben oder mit nativen Rechten Kandidaten für die eigene Gilde erfassen; annehmen, ablehnen oder zurückziehen. Gildeneinladung bleibt ein eigener bewusster Klick. |
| Kasse | Manuelles kupfergenaues Verbundbuch, bekannte Buchungen, Saldo und CSV-Export. Buchen für native Ränge 0/1 der eigenen Gilde; fremde Meldungen werden mit Quelle angezeigt und bleiben schreibgeschützt. Kein Bankkontostand, keine Zahlungserkennung und kein Goldtransfer. |
| Karte | Frische Online-Meldungen nach Gebiet gruppieren, Spieler anzeigen und native Weltkarte öffnen. Zonen werden nur anhand des nativen Kartenkatalogs aufgelöst. **Keine Live-Pins, exakten Spielerkoordinaten oder Layer-Erkennung.** |
| Spiele | Spielbares **Drei gewinnt gegen den Computer, lokal**, mit gültigen Zügen, Neustart und Ergebnisverlauf. Gemeldete Ergebnisse sind Selbstangaben. Kein Mehrspielermodus und keine Einsätze. |
| Pinnwand, Termine, Handwerk | Eigene Mitteilungen, Termine mit Zeitpunkt als Freitext sowie Angebote/Gesuche erstellen, bearbeiten und löschen; Urheber, Gilde und Quelle bleiben sichtbar. Keine automatische Kalender- oder Auftragsabwicklung. |
| Datenaustausch | Begrenzter GUILD-/WHISPER-Austausch, vollständige Roster, persistierte Suite-Datensätze mit Revisionen und Löschmeldungen sowie Aufholen nach späterem Beitritt. Quelle und Zustand werden angezeigt. |

Die Verbundzentrale besitzt neun Bereiche und kopierbare Exporte. Sie ist eine eigenständige GuildLoom-Implementierung; der beschriebene Umfang beansprucht keine vollständige Funktionsgleichheit mit Olympus. Das ausführliche Inventar und offene Erweiterungen stehen in [FEATURE-MATRIX.md](docs/FEATURE-MATRIX.md).

## Bedienung

| Aktion | Bedienung |
| --- | --- |
| Verbundchat öffnen | `/bund` oder `/bund Text` |
| Online-Hauptfenster | HUD-Linksklick oder `/guildloom show` |
| Tastenkürzel dafür belegen | WoW **Tastenbelegung → AddOns → GuildLoom → GuildLoom-Hauptfenster öffnen / schließen**; keine Taste wird ungefragt belegt |
| Hover-Liste | Maus über das HUD |
| Verbundzentrale | Button im Online-Fenster oder `/guildloom suite` |
| Räume, Spiele oder Karte | `/guildloom rooms`, `/guildloom games`, `/guildloom map` |
| Gruppen-/Handelschat | `/bundgruppe Text`, `/bundhandel Text`; anschließend selbst Enter drücken |
| Einstellungen | HUD-Rechtsklick oder `/guildloom settings` |
| Verbinden / Status | `/guildloom connect`, `/guildloom status` |
| Aktualisieren | `/guildloom refresh` |
| HUD neben die Minimap zurücksetzen | `/guildloom reset` |

Die Einstellungen enthalten unter anderem die Minimap-Anbindung, freie Position, Sperre, Stil, Größe, Gildenliste und Roster-Freigabe. Bereits gespeicherte Einstellungen bleiben beim Update erhalten.

## Datenqualität und Berechtigungen

WoW liefert den Roster der eigenen Gilde. Ein teilnehmender Client kann ihn weitergeben, sodass auch Gildenmitglieder ohne Addon in der gemeinsamen Liste erscheinen. Für jede Partnergilde braucht es eine frische Meldung eines erreichbaren Clients. Online-Daten laufen nach 180 Sekunden ab; **`?` bedeutet unbekannt oder veraltet**, nicht null Spieler. Die HUD-Farbe und das Fenster kennzeichnen unvollständige Abdeckung.

Roster-Freigabe übermittelt Online-Namen, Stufe, Klasse, Gebiet und Status. Suite-Einträge nennen ihre Quelle: lokal, eigene Gilde oder gemeldet. Eine fremde Meldung beweist weder Mitgliedschaft noch Amt oder Zahlung. Sie verleiht keine nativen Einladungs-, Amts- oder Buchungsrechte. Das Kassenbuch zeigt bekannte manuelle Meldungen und keinen verifizierten globalen Bankbestand. Eigene Daten können nur durch den lokalen Urheber bearbeitet werden; fremde Bücher bleiben lesbar.

Normale Themenchannels sind öffentlich erreichbar. Der eigene native Offizierschat ist kein verbundweiter privater Raum. In Instanzen oder bei Chat-Sperren kann der Austausch pausieren. GuildLoom verwendet keine automatischen sichtbaren Protokollnachrichten und keine CHANNEL-Addon-Nachrichten als Präsenztransport. Ohne Verbindung dürfen gespeicherte Daten nicht als nachgewiesen live synchronisiert verstanden werden.

## Entwicklung und Release

Die Laufzeitdateien liegen in `GuildLoom/`; zum Spielen sind weder Node-Pakete noch externe Dienste erforderlich. Offline prüfen mit Lua 5.1:

```sh
lua5.1 tests/run.lua
```

Alternativ: `npm ci`, `npm run check`, `npm test`. Dabei prüft luaparse Lua-5.1-Syntax; Fengari führt die Logik- und UI-Mocktests aus. Der Workflow in `.github/workflows/check.yml` ist für native Lua-5.1-Prüfung, Offline-Tests und Paketbau konfiguriert. Ob ein bestimmter CI-Lauf erfolgreich war, ist am zugehörigen GitHub-Check zu prüfen.

Unter Windows erstellt `./scripts/package.ps1` ein ZIP mit dem Addon-Hauptordner. Der einfache Releaseweg lautet: **ein Featurebranch → ein geprüfter PR → main → ein Versions-Tag `v0.2.0` und ein Release-ZIP**. SemVer, Conventional Commits und die Zuordnung von Anforderungen zu Tests und Commits stehen in [GIT-WORKFLOW.md](docs/GIT-WORKFLOW.md). Alte Commits und Tags werden nicht umgeschrieben.

Die reale [Client-Abnahme](docs/IN-GAME-TESTS.md) bleibt gesondert offen. Historische Testergebnisse sind nach ihrer angegebenen Version zu lesen; sie bestätigen keine ungeprüfte 0.2-Fassung. Architektur: [IMPLEMENTATION.md](docs/IMPLEMENTATION.md), [SUITE-CONTRACT.md](docs/SUITE-CONTRACT.md). Anforderungen und aktueller Umfang: [ANFORDERUNGEN.md](docs/ANFORDERUNGEN.md), [FEATURE-MATRIX.md](docs/FEATURE-MATRIX.md).

GuildLoom ist ein eigenständiges Community-Addon und wird nicht von Blizzard Entertainment erstellt oder unterstützt.

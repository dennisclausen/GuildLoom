# GuildLoom

Ein gemeinsamer Treffpunkt für mehrere Gilden in **World of Warcraft: Forever**: normaler WoW-Chat, gemeinsame Online-Übersicht und ein kleines HUD mit Hover-Liste. Die Startkonfiguration verbindet **stories** und **ZDF Fernsehgarten**. Gilden, Verbundname und Channel sind frei konfigurierbar.

**Entwicklungsstand:** erste implementierte Fassung für Forever 1.60.1, Build 71619, Interface 16001. Die echte Zwei-Client-Abnahme steht aus. Ein erfolgreicher Offline-Test bestätigt keine Zustellung auf einem Live-Realm.

## Funktionen

- Gemeinsamer normaler WoW-Channel mit `/bund`, nativen Chatlinks und vertrauter Chatbedienung.
- Online-Liste mit Charakter, Gilde, Stufe, Klasse, Gebiet und Status; Suche und Gildenfilter.
- Verschiebbares, sperrbares und skalierbares HUD; die Hover-Liste zeigt, wer gerade online ist.
- Zwei auswählbare Stile: **Classic** mit Blizzard-Rahmen und warmen Akzenten, **Modern** mit flachen dunklen Flächen und dünnen Pixelrändern.
- Roster-Austausch über GUILD und WHISPER, mit Ablauf veralteter Daten und optionalen Kontakt-Clients als Verbindungshilfe.
- Keine externen Dienste oder zusätzlichen Laufzeitbibliotheken erforderlich.

## Installation und gemeinsamer Start

1. Das Release-ZIP entpacken und den enthaltenen Ordner `GuildLoom` in den Addon-Ordner des Forever-Clients kopieren, beispielsweise `World of Warcraft/_forever_/Interface/AddOns/`.
2. Es muss anschließend `Interface/AddOns/GuildLoom/GuildLoom.toc` existieren. Einen zusätzlich verschachtelten ZIP-/Projektordner vermeiden.
3. Addon im Charakterbildschirm aktivieren und einloggen. Nach einer Installation während des laufenden Spiels WoW vollständig neu starten.
4. Mit `/guildloom settings` die Konfiguration öffnen. Für beide Gilden dieselbe **Verbundkennung**, denselben **Channel** und dieselbe **Gildenliste** verwenden. Die Voreinstellung enthält bereits `stories` und `ZDF Fernsehgarten`.
5. In jeder Gilde mindestens einen erreichbaren Addon-Nutzer online haben. Über `/guildloom connect` verbinden. Falls die automatische Erkennung keine Partner findet, **auf beiden Seiten** unter Kontakte einen erreichbaren Addon-Charakter der Partnergilde als `Name-Realm` hinterlegen. Die Kontaktspieler müssen sich gegenseitig eingetragen haben. Forever-Nachnamen mit Leerzeichen vollständig erhalten.
6. `/bund Hallo zusammen!` öffnet das native Chat-Eingabefeld mit dem Text. Die Nachricht anschließend mit **Enter** selbst absenden. `/bund` öffnet es leer.

Für die erste Abnahme werden dieselbe Fraktion und derselbe Realm angenommen; beides ist für die beiden Startgilden noch nicht bestätigt. Das Addon hebt Server-, Fraktions-, Realm- oder Instanzbeschränkungen nicht auf.

## Bedienung

| Aktion | Bedienung |
| --- | --- |
| Verbundchat öffnen | `/bund` oder `/bund Text` |
| Online-Fenster öffnen | HUD-Linksklick oder `/guildloom show` |
| Schnelle Online-Liste | Maus über das HUD bewegen |
| Einstellungen öffnen | HUD-Rechtsklick oder `/guildloom settings` |
| Verbindung aufbauen | `/guildloom connect` |
| Aktualisierung anfragen | `/guildloom refresh` |
| HUD-Position zurücksetzen | `/guildloom reset` |
| Hilfe anzeigen | `/guildloom help` |

Das HUD lässt sich bewegen, wenn seine Sperre in den Einstellungen aufgehoben ist. Dort lassen sich außerdem Stil, Skalierung, Sichtbarkeit, Gilden, Kontakte und die Freigabe des lokalen Rosters ändern. Der Gildenchat `/g` wird nicht automatisch weitergeleitet.

## Was die Online-Zahl bedeutet

WoW liefert einem Addon den Roster der eigenen Gilde. Ein teilnehmender Client kann diesen an den Verbund melden; dadurch können auch lokale Gildenmitglieder ohne Addon in der gemeinsamen Übersicht erscheinen. Für jede fremde Gilde braucht es eine frische Meldung eines erreichbaren teilnehmenden Clients. Fehlt diese, ist die Übersicht unvollständig. Alte Meldungen laufen nach 180 Sekunden ab. Eine fehlende Meldung bedeutet nicht, dass die Gilde leer ist.

Die Roster-Freigabe übermittelt Online-Namen, Stufe, Klasse, Gebiet und Status an die anderen beteiligten Clients. Vor der gemeinsamen Einführung sollten die Gilden diese Sichtbarkeit kennen. Ein normaler Custom-Channel ist kein geschützter Gildenchat; auch Nutzer ohne Addon können ihn bei bekanntem Namen betreten. Die konfigurierte Gildenliste und Verbundkennung prüfen keine serverseitige Mitgliedschaft fremder Meldender. GuildLoom nimmt daraus keine Offiziersrechte oder anderen Berechtigungen ab.

Die Verbindung kann in Instanzen oder bei einer Chat-Sperre eingeschränkt sein. GuildLoom verwendet keine automatischen Klartext-Chatnachrichten als Ersatztransport und keine CHANNEL-Addon-Nachrichten für Präsenz. Kontakte helfen bei der Verbindung, können aber durch Offline-Status oder Serverregeln ebenfalls unerreichbar sein.

## Entwicklung und Überprüfung

Die Laufzeitdateien liegen vollständig in `GuildLoom/`. Für die Offline-Prüfung benötigt man Lua 5.1:

```sh
lua5.1 tests/run.lua
```

Alternativ für die lokale Entwicklung mit Node.js: `npm ci`, danach `npm run check` und `npm test`. Dabei prüft luaparse die Lua-5.1-Syntax; Fengari führt die Logiktests aus. Die CI verwendet zusätzlich den nativen Lua-5.1-Interpreter. Die Node-Pakete gehören nur zur Entwicklungsumgebung und werden nicht ins Addon-ZIP gepackt.

Unter Windows erstellt dieses Skript ein ZIP mit dem korrekten Addon-Hauptordner:

```powershell
./scripts/package.ps1
```

Die CI prüft die Lua-Syntax, führt die Offline-Tests aus und baut ein Addon-ZIP. Die verbindliche Client-Checkliste steht in [docs/IN-GAME-TESTS.md](docs/IN-GAME-TESTS.md). Architektur und Anforderungen: [docs/IMPLEMENTATION.md](docs/IMPLEMENTATION.md), [docs/ANFORDERUNGEN.md](docs/ANFORDERUNGEN.md).

GuildLoom ist ein eigenständiges Community-Addon und wird nicht von Blizzard Entertainment erstellt oder unterstützt.

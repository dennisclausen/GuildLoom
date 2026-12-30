# Prüfergebnisse 0.4.0

Der lokale Mehr-Client-Test mit Lua 5.1 verwendet die tatsächlichen Module für Zugang, Authentifizierung, Chat, Online-Listen und Einträge. Nur der Spielclient und seine Netzwerkzustellung werden simuliert. Der vollständige Testlauf enthält auch die Bedienung der echten Dialoge mit simulierten Frames.

| Online-Mitglieder | Addon-Clients | Erste vollständige Listen | Einzelner Gebietswechsel |
| --- | ---: | ---: | ---: |
| 2 × 20 | 2 | 4 s | 2 s |
| 2 × 400 | 2 | 14 s | 2 s |
| 2 × 250 | 4 einschließlich eines gildenlosen Teilnehmers | 23 s | 2 s |

Die Messung erfolgte mit `lua5.1 scripts/closed-benchmark.lua` über jeweils 300 simulierte Sekunden. Nach dem ersten vollständigen Stand gab es keine Unterbrechung. Die Änderung erfolgt nach 75 Sekunden und betrifft den letzten Spieler der zweiten Gilde. Alle Werte beginnen ab dem simulierten Spielereignis. Reale Latenz, Drosselung und eine größere Zahl gleichzeitig aktiver Addon-Installationen können die Ergebnisse verändern.

`scripts/benchmark.lua` ist weiterhin der isolierte Vergleich des älteren Übertragungswegs. Die Werte für den geschlossenen Verbund stammen ausschließlich aus `scripts/closed-benchmark.lua`. Die [Live-Abnahme](IN-GAME-TESTS.md) auf Build 71619 steht aus.

# Offline-Prüfstand 0.3.0

Am 30.12.2026 liefen die lokalen Prüfungen in Lua 5.1 und mit Node.js/Fengari. Die Online-Listen wurden zusätzlich in getrennten Client-Umgebungen simuliert. Für die Vergleichsmessung wurde der gleiche Versuchsaufbau mit dem Stand [v0.2.2](https://github.com/dennisclausen/guildloom/tree/v0.2.2) ausgeführt. Die Prüfläufe für den finalen Commit sind im zugehörigen Pull Request verlinkt.

## Online-Listen im Vergleich

Ein Client je Gilde meldet alle online sichtbaren Mitglieder. Die Messung dauert 300 simulierte Sekunden, die Auswertung erfolgt einmal pro Sekunde. „Vollständig“ bedeutet, dass jeder Client für jede Gilde eine frische Liste mit der erwarteten Zeilenzahl hat. Ein Ausfall zählt jeden Wechsel von vollständig zu unvollständig.

| Gilden × Mitglieder | Erstmals vollständig 0.2.2 | Erstmals vollständig 0.3.0 | Ausfälle 0.2.2 → 0.3.0 | Pakete 0.2.2 → 0.3.0 |
| --- | ---: | ---: | ---: | ---: |
| 2 × 20 | 6 s | 4 s | 0 → 0 | 1458 → 106 |
| 2 × 100 | 16 s | 7 s | 0 → 0 | 4130 → 232 |
| 2 × 250 | 35 s | 12 s | 0 → 0 | 4770 → 486 |
| 2 × 400 | 54 s | 17 s | 1 → 0 | 4770 → 732 |
| 2 × 500 | 66 s | 20 s | 2 → 0 | 4770 → 894 |
| 3 × 100 | 29 s | 11 s | 0 → 0 | 7153 → 674 |
| 3 × 250 | 67 s | 21 s | 2 → 0 | 7153 → 1433 |

Vier separate Versuche melden nach 75 Sekunden den Gebietswechsel des letzten Spielers der ersten Gilde. Bei 20, 100, 250 und 400 Spielern je Gilde betrug die Verzögerung bis zur Anzeige beim Partner in 0.2.2 jeweils 18, 29, 87 und 181 Sekunden. In 0.3.0 waren es in allen vier Fällen 2 Sekunden.

Zwei weitere 0.3.0-Szenarien simulierten drei Addon-Clients je Gilde und einen Gebietswechsel alle 18 Sekunden. Bei 2 × 400 war die Liste nach 31 Sekunden, bei 3 × 250 nach 49 Sekunden vollständig. In beiden Läufen blieb sie anschließend aktuell.

## Reproduktion und Grenzen

- `lua5.1 tests/run.lua` prüft unter anderem die Wiederherstellung nach Paketverlust, doppelte und vertauschte Teile, ältere Partner, Richtungsfreigaben, lokal gehaltene vertrauliche Einträge, später beitretende Clients und die UI-Callbacks.
- `lua5.1 scripts/benchmark.lua` nutzt die simulierten Clients aus tests/transport.lua mit einem Takt von 125 ms. Die Größenprüfungen erwarten den ersten vollständigen Stand innerhalb einer Minute und danach keinen Ausfall. Die vier Einzeländerungen sollen innerhalb von fünf Sekunden eintreffen.
- Die Szenarien nutzen synthetische Namen und identische Startgebiete. Die Simulation enthält keine zusätzliche Serverdrosselung, Latenz oder Spielaktivität. Gemessen wird ab dem simulierten Roster-Ereignis. Die Zeit bis WoW die Änderung meldet kommt im Spiel hinzu.
- Es liegt noch kein Live-Ergebnis für Forever-Build 71619 vor. Die offenen Prüfungen stehen in der [Client-Prüfliste](IN-GAME-TESTS.md).

# Offline-Prüfstand 0.2.0

Geprüft am 30.12.2026 unter Windows mit Node.js/Fengari und separater Lua-5.1-Syntaxprüfung: **599 Prüfungen/Assertions bestanden**.

| Bereich | Ergebnis |
| --- | --- |
| Core, Paketformat, Online-Modell | 45 |
| Mehr-Client-Präsenz/automatischer Start | 200 |
| Bestehende UI einschließlich Minimap-Dock | 25 |
| Start, Events und Tastenbelegung | 15 |
| Domänenfunktionen, Rechte, Persistenz, Räume, Karte, Spiel | 184 |
| Suite-Synchronisation, Paging, Wiederverbindung | 84 |
| Verbundzentrale und Formulare | 46 |

Zusätzlich wurden die Befunde aus [REVIEW-0.2.md](REVIEW-0.2.md) durch Regressionen und Nachprüfung geschlossen. Neue Tests prüfen Berechtigungen nach Gildenwechsel, beschädigte Schemawerte, dauerhafte Historie bei geänderter Gildenliste, vollständige Raumidentität, unbekannte Karten ohne falsche Erfolgsmeldung, bestätigte Verbindungspartner und alle legalen menschlichen Zugfolgen im lokalen Spiel.

CI-Läufe sind separat im Pull Request verlinkt; dieses Dokument behauptet keine reale Forever-Abnahme. Offen bleiben Darstellung, native Tastenbelegung, tatsächliche Zustellung und Realm-/Instanz-/Secret-Value-Verhalten. Siehe [IN-GAME-TESTS.md](IN-GAME-TESTS.md).

## Historischer Prüfstand 0.1.0

Geprüft am 30.12.2026 unter Windows mit Node.js/Fengari und separater Lua-5.1-Syntaxprüfung.

| Bereich | Ergebnis |
| --- | --- |
| Konfiguration, Paketformat, Online-Modell | 43 Prüfungen bestanden |
| Simulierter Datenaustausch mehrerer Clients | 64 Assertions bestanden |
| UI-Verhalten in einem begrenzten Frame-Mock | 23 Prüfungen bestanden |
| Login, Events und Slash-Befehle | 13 Prüfungen bestanden |
| Lua-5.1-Syntax, TOC-Dateien und Buildziel | bestanden |

Transportfälle umfassen automatische Erkennung, gegenseitige Kontakte, einen nicht gewählten Kontakt-Endpunkt mit GUILD-Weitergabe, unvollständige und ungültige Pakete, Drosselung, Warteschlangengrenzen und abschaltbaren Rosteraustausch. Übertragungs- und Relay-Verzögerungen erhalten das tatsächliche Datenalter; 180 Sekunden alte Meldungen werden abgewiesen.

Die UI-Prüfung umfasst Classic/Modern, Randstärke, Hover-Grenzen, Scrollen/Suche, Flüsteraktion, HUD-Sperre/-Position, Settings und ungültige Eingaben. Sie ist kein Screenshot- oder Darstellungstest.

Reproduktion: `npm ci`, `npm run check`, `npm test`. Die GitHub-CI führt zusätzlich `lua5.1 tests/run.lua` und `luac5.1 -p` aus. Ein CI-Lauf muss im Repository gesondert als erfolgreich beobachtet werden.

**Nicht geprüft:** Live-Zustellung, Darstellung, Secret-Value-/Taint-Verhalten und Fraktions-/Realmgrenzen in Forever Build 71619. Die offene [Client-Abnahme](IN-GAME-TESTS.md) ist für eine Freigabe an beide Gilden erforderlich.

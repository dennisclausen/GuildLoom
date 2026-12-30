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

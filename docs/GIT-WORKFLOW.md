# Git- und Releaseablauf

GuildLoom verwendet SemVer und Conventional Commits. Für 0.4 genügt ein gemeinsamer Featurebranch, ein PR mit Review und anschließend ein Release von `main` mit **einem Tag `v0.4.0` und einem Addon-ZIP**. Zusätzliche Releasebranches, Vorab-Tags oder eine Release-Automationsplattform sind dafür nicht erforderlich. Bestehende History, veröffentlichte Tags und alte Release-Artefakte bleiben erhalten.

## Versionsregeln

- `0.4.0`: die zusammengehörige neue Funktionsfassung.
- `0.4.1`: anschließende kompatible Fehlerkorrektur.
- `0.5.0`: nächste Erweiterung oder bewusst angekündigte inkompatible Änderung vor 1.0. Inkompatible Änderungen erhalten zusätzlich `!` und einen `BREAKING CHANGE:`-Hinweis.
- Ab 1.0 gilt das übliche MAJOR.MINOR.PATCH-Schema für die öffentlich zugesagten Schnittstellen.

Addon-Version in TOC und Core, Entwicklungspaket-Version sowie Changelog müssen beim Release denselben Stand nennen. Protokoll- und SavedVariable-Schema-Versionen werden separat geändert, wenn deren Format dies tatsächlich benötigt. Eine neue Produktversion allein rechtfertigt keinen Schemawechsel.

## Ein Featurebranch und ein PR

1. Einen Featurebranch aus dem aktuellen `main` verwenden, etwa `feat/guildloom-0.4`. Zusammengehörige Arbeiten dürfen in wenigen sachlichen Commits auf diesem Branch liegen.
2. Änderungen mit ihrem Grund committen. Beispiele: `feat(suite): add shared activity workspace`, `fix(transport): resume automatic discovery`, `test(ui): cover native permission gates`, `docs: describe the 0.4 release scope`.
3. Betroffene Anforderungs-IDs im Committext unter `Refs:` nennen. Code, passende Tests und Dokumentation sollen in derselben überprüfbaren Änderung zusammenfinden. Ein Commit darf mehrere IDs abdecken.
4. Einen PR gegen `main` mit dem Repository-Template öffnen. Der PR beschreibt das endgültige Verhalten, verlinkt die Commits und tatsächlich beobachteten Prüfergebnisse und nennt offene Clientprüfungen ausdrücklich.
5. Den PR prüfen: Fehler und Berechtigungsgrenzen, Abgleich mit den Anforderungen, begrenzte Warteschlangen, Persistenz und Bedienung. Review-Ergebnisse im PR festhalten. Ein vorhandener Testworkflow ist noch kein erfolgreicher Check; den Lauf für den endgültigen Head prüfen.
6. Nach dem Review und den erforderlichen Checks nach `main` mergen. Vorhandene Commits nicht per Force-Push neu schreiben. Ein normaler Merge erhält die nachvollziehbare Entwicklungsgeschichte.

Beispiel für einen Committext:

```text
feat(suite): add the GuildLoom activity workspace

Add native-gated office, application and ledger actions and show
reported records with their source. Keep the computer game local.

Refs: GL-SUITE, GL-UI
Tests: tests/suite-ui.lua, tests/services.lua
```

## Anforderungen, Tests und Commits zuordnen

Die folgenden IDs bezeichnen den vereinbarten 0.4-Umfang. Die Testdateien enthalten prüfbare Fälle; sie werden erst durch einen beobachteten Lauf zum Ergebnisnachweis. Ein manueller Clienttest bleibt zusätzlich nötig.

| ID | Anforderung und Implementierung | Zugeordnete Offline-Prüfung | Commit-Zuordnung |
| --- | --- | --- | --- |
| **GL-ACCESS** | Schlüssel, Konten, Twinks, Chat, Rollen und Gastrechte | `tests/access.lua`, `tests/access-services.lua`, `tests/chatguard.lua`, `tests/access-ui.lua`, `scripts/closed-benchmark.lua`, `scripts/test-generator.mjs` | `Refs: GL-ACCESS` |
| **GL-PRIVACY** | Empfang und Versand nach Datenart und Zielgilde, lokale Verwaltung vertraulicher Einträge | `tests/services.lua`, `tests/features.lua`, `tests/alliance.lua` | `Refs: GL-PRIVACY` |
| **GL-COMMUNITY** | Gruppensuche, Raidtermine, Anmeldungen, Umfragen und Verwaltung | `tests/features.lua`, `tests/services.lua`, `tests/suite-ui.lua` | `Refs: GL-COMMUNITY` |
| **GL-TOOLS** | Einladungscode, Chatfenster, Diagnose, Aktivität, Rezeptscan, Kartenpunkte | `tests/alliance.lua`, `tests/alliance-ui.lua` | `Refs: GL-TOOLS` |
| **GL-AUTO** | Automatischer Channelbeitritt nach Freischaltung und Partnersuche, Kontakte nur als Rückfallebene, Wiederaufnahme und Chatentwurf; `Transport.lua`, `RosterSync.lua` | `scripts/benchmark.lua`, `tests/transport.lua`: Erkennung ohne Kontakte, Wahl/Übernahme, gegenseitiger Handshake, Begrenzungen, Unterbrechung und Entwurf | Änderungscommit nennt `Refs: GL-AUTO`; tatsächliche SHA im PR verlinken |
| **GL-SUITE** | Zwölf bedienbare Bereiche, persistierte Einträge, Herkunft und native Rechte; `Features.lua`, `Activities.lua`, `Services.lua`, `SuiteUI.lua` | `tests/suite-ui.lua`: Formulare mit echten Domänen-APIs, Einladung separat, fremde Einträge schreibgeschützt, Karte/Spiel; `tests/services.lua`: Seiten, Revisionen, Löschung, späterer Beitritt, Begrenzung | Änderungscommit nennt `Refs: GL-SUITE`; tatsächliche SHA im PR verlinken |
| **GL-UI** | Classic/Modern, Anthrazit/Cyan, Minimap- und freie HUD-Position, Hover und skalierbare Übersicht; `UI.lua`, `SuiteUI.lua`, `Core.lua` | `tests/ui.lua`, `tests/suite-ui.lua`: Stil, Randstärke, HUD, Suche/Scrollen und Formularzustand | Änderungscommit nennt `Refs: GL-UI`; tatsächliche SHA im PR verlinken |
| **GL-KEY** | Belegbares Tastenkürzel unter AddOns → GuildLoom für das Online-Hauptfenster; `Bindings.xml`, `Bootstrap.lua` | `tests/bootstrap.lua`: Registrierung und Umschaltfunktion; Tastenbelegungs-Menü zusätzlich im Client prüfen | Änderungscommit nennt `Refs: GL-KEY`; tatsächliche SHA im PR verlinken |

Die reale Zuordnung lässt sich ohne fest im Dokument erfundene Commit-SHAs aus der History lesen, zum Beispiel mit `git log --all --oneline --grep='Refs:.*GL-SUITE'`. Im PR steht ergänzend je ID die tatsächliche Commit-SHA und der Prüflauf-Link. Eine reine Dokumentationsänderung darf keine noch nicht vorhandenen Implementierungs-Commits oder bestandenen Clienttests behaupten.

## Überprüfen und ein Release erstellen

Vor dem Merge `npm ci`, `npm run check` und `npm test` ausführen. Die konfigurierte GitHub-Prüfung führt zusätzlich native Lua-5.1-Syntax-/Offlineprüfungen und den Paketbau aus. Ergebnisse einschließlich Datum und Commit im PR festhalten; einen noch laufenden oder unbekannten Check nicht als bestanden markieren.

Für den Release-Commit und den anschließenden Merge nach `main` gelten folgende Schritte.

1. Versionen abgleichen und den Changelog-Eintrag **0.4.0 – Unreleased** erst im Release-Commit mit dem tatsächlichen Freigabedatum versehen. Abweichungen zur Implementierung vor dem Tag korrigieren.
2. Die erforderlichen Prüfungen für diesen Stand abschließen. Offene Live-Abnahme darf nicht als bestanden gelten. Bei Veröffentlichung eines noch nicht live abgenommenen Builds diese Einschränkung im Releasetext sichtbar nennen.
3. `./scripts/package.ps1` ausführen und den ZIP-Inhalt prüfen: genau der installierbare `GuildLoom/`-Ordner, die TOC-Dateien vorhanden, keine Entwicklungspakete, Geheimnisse oder privaten Testdaten.
4. Einen annotierten Tag **`v0.4.0`** auf genau diesen `main`-Commit setzen. Unter diesem Tag ein Release mit dem einzelnen Asset **`GuildLoom-0.4.0.zip`** erstellen. Repository und Release sind auf Nutzerwunsch öffentlich, damit die Gilden die Fassung gemeinsam prüfen können.
5. Tag, Release-Commit, ZIP-Version und tatsächlich abgeschlossene Checks im Release verlinken. Keine zusätzlichen Testversionen oder ZIP-Varianten veröffentlichen, wenn sie nicht benötigt werden.

Die offene manuelle Abnahme umfasst mindestens zwei Gildenclients sowie einen später beitretenden Client, Login/Reload, Rollen-/Einladungs-/Buchungsrechte, Datenalter, Instanzen und Chat-Sperren, beide Stile, Minimap-Anbindung, Tastenkürzel und vollständige Bedienabläufe. Ein Offline-Mock ersetzt diese Abnahme nicht. Siehe [IN-GAME-TESTS.md](IN-GAME-TESTS.md) und die Grenzen in [FEATURE-MATRIX.md](FEATURE-MATRIX.md).

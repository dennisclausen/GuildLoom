# GuildLoom

**G‘schichten aus dem Fernsehgarten** verbindet **stories** und **ZDF Fernsehgarten** auf **Horde, EU PvP**. Dieses README beschreibt GuildLoom **0.4.0** für WoW Forever 1.60.1, Build 71619, Interface 16001. Den Veröffentlichungsstand nennt der [Changelog](CHANGELOG.md). Die Abnahme mit echten Spielclients steht noch aus.

Das [GitHub-Repository](https://github.com/dennisclausen/guildloom) ist öffentlich. Beispielinhalte und Fehlerberichte dürfen keine privaten Spielerlisten, Notizen oder Zugangsdaten enthalten.

## Installation

1. Im [aktuellen Release](https://github.com/dennisclausen/guildloom/releases/latest) das **GuildLoom-ZIP** herunterladen. Den enthaltenen Ordner in `World of Warcraft/_forever_/Interface/AddOns/` entpacken. Die Datei `Interface/AddOns/GuildLoom/GuildLoom.toc` muss direkt dort liegen.
2. WoW komplett neu starten. Beim ersten Login öffnet sich die Zugangsverwaltung. Ohne Freischaltung bleibt der Verbund getrennt. Das frühere öffentliche Profil GL1 gewährt keinen Zugang.
3. **Nur die Leitung erstellt die Allianz.** Im Addon-Ordner die Datei `Schluessel.html` lokal im Browser öffnen, den privaten Masterschlüssel erzeugen und im Passwortmanager sichern. Im Spiel unter `/guildloom zugang` auf **Allianz erstellen** gehen, Namen und Gildenliste prüfen, den Masterschlüssel einfügen und bestätigen. Die beiden Startgilden sind vorausgefüllt. Für andere Verbünde vor dem Erstellen die gewünschte Gildenliste eintragen.
4. Unter **Einladen** den Typ wählen und **Schlüssel ausstellen → Vertraulich anzeigen** anklicken. Den vollständigen Einladungsschlüssel kopieren und über einen privaten Weg weitergeben. Den Masterschlüssel behält die Leitung. Keine Schlüssel in WoW-Chat, Fehlerberichte oder Screenshots einfügen.
5. **Mitglieder** fügen ihren Einladungsschlüssel unter **Beitreten** ein. Danach kann man sich auf demselben WoW-Account, Realm und derselben Fraktion mit gildenlosen Twinks einloggen. Diese erscheinen automatisch mit Main, Level und freigegebenem Gebiet. Die Freischaltung liegt in den lokalen WoW-SavedVariables. Auf einem neuen Rechner oder nach dem Löschen der Einstellungen wird ein neuer Zugang benötigt.
6. Das HUD zeigt die gemeinsame Online-Zahl. Ein **?** weist auf unvollständige Angaben hin. Linksklick öffnet das Hauptfenster, Rechtsklick die Einstellungen. Unter **Tastenbelegung → AddOns → GuildLoom** ist eine Taste für das Hauptfenster wählbar. `/bund Hallo!` öffnet die native Eingabe. Enter sendet. Der Gildenchat bleibt getrennt.

### Wer erhält welchen Zugang?

| Typ | Erste Freischaltung | Gültigkeit |
| --- | --- | --- |
| Mitgliederschlüssel | Mit einem Charakter aus einer eingetragenen Gilde einlösen | Wiederverwendbar. Gilt anschließend auch für eigene Twinks |
| Persönliche Einladung | An `Name-Realm` gebunden, auch ohne Gilde. Aussteller und Empfänger müssen zur ersten Bestätigung gleichzeitig online sein | Einmalig einlösbar. Schaltet den Account einschließlich Twinks frei |
| Gast | An einen einzelnen Charakter gebunden. Aussteller muss beim Einlösen online sein | 24 Stunden, 7 Tage oder unbefristet. Chat und Gruppensuche, optional Liste und Termine. Keine automatische Twink-Freigabe |

Der erstellende Charakter ist Administrator. Er kann bestätigte Mitglieder zu Offizieren ernennen, die Einladungen ausstellen und Mitglieder sperren dürfen. Die Allianzrolle verleiht keine nativen WoW-Gildenrechte. Twinks und Gäste erhalten keine Verwaltungsrechte.

### Grenzen und Wechsel von älteren Versionen

Alle Beteiligten sollten gemeinsam auf 0.4.0 aktualisieren. Der neue Verbund hat eigene Räume und einen neuen Datenbereich. Bestehende 0.3-Einträge werden nicht automatisch übernommen. Frühere öffentliche Kanäle können außerhalb von GuildLoom weiterhin existieren.

GuildLoom arbeitet **ohne externen Dienst**. Es verwendet temporäre Passwortkanäle und prüft verbundene Addon-Teilnehmer gegenseitig. Die Mitgliedschaftsdaten auf dem Rechner sind vertraulich. Ein weitergegebener Mitgliederschlüssel kann erneut benutzt werden. Für Einzelpersonen sind persönliche Einladungen vorzuziehen.

**Bei Schlüsselverlust oder dauerhaftem Ausschluss** als Administrator unter **Zugang → Schlüsselwechsel** einen neuen Masterschlüssel einsetzen und neue Einladungen ausgeben. Ein Schlüsselwechsel eröffnet einen neuen geschlossenen Verbund mit eigenem Datenbereich. Offline gebliebene Teilnehmer verlassen den alten Zugang vor dem erneuten Beitritt. Sperren erreichen verbundene Teilnehmer und werden vom jeweiligen Aussteller bei erneuter Verbindung nachgereicht. Es gibt keine zentrale Sperrliste. Alte Zugangsdaten, fremde Kopien oder ein früherer Chatraum lassen sich auf anderen Rechnern nicht löschen.

Die [technischen Grenzen und Tests](docs/ZUGANG.md) erklären, was das Addon und der WoW-Server jeweils prüfen. Eine Live-Abnahme des Chatpassworts auf EU PvP steht aus.

## Schnelleinstieg

| Befehl | Was du dort tun kannst |
| --- | --- |
| `/guildloom` | Online-Liste durchsuchen, nach Spalten sortieren, Stufenbereich, Klasse, Gebiet und Favoriten filtern |
| `/guildloom settings` | Lokalen Anzeigenamen, Kontakte, Austausch, HUD und Stil ändern |
| `/guildloom privacy` | Pro Gilde und Datenart Senden und Empfangen getrennt einstellen und **Speichern** |
| `/guildloom diagnose` | Chat-Tab auswählen, Kanalbeitritt, Partner und Alter der Listen prüfen, Verbindung neu anstoßen |
| `/guildloom zugang` | Beitreten, Mitglieder, Einladungen, Sperren, Schlüsselwechsel und Verlassen |
| `/guildloom suite` | Die zwölf Bereiche der Verbundzentrale öffnen: Ämter, Räume, Bewerbungen, Kasse, Karte, Spiele, Pinnwand, Termine, Handwerk, Gruppensuche, Anfragen und Umfragen |
| `/guildloom craft` | Eigene gelernte Rezepte einlesen, Vorschau durchsuchen und bei Bedarf teilen |
| `/guildloom pvp` | Einmalig Position oder Hilferuf senden, gemeldete Koordinaten ansehen oder als Wegpunkt verwenden |
| `/guildloom stats` | Aktuelle Online-Zahl, mittlere Stufe, AFK/DND und häufigstes Gebiet je Gilde vergleichen |
| `/guildloom rooms` · `/guildloom map` · `/guildloom games` | Räume, Gebietsliste oder lokales Drei gewinnt öffnen |
| `/bundgruppe` · `/bundhandel` | Geschützte Themenräume je nach Rolle nutzen |
| `/guildloom status` · `/guildloom connect` · `/guildloom refresh` | Status ausgeben, Verbindung erneuern, Daten aktualisieren |
| `/guildloom reset` | HUD neben die Minimap zurücksetzen |

## Online-Liste und HUD

Die Hover-Liste am HUD verteilt ihre 14 sichtbaren Plätze auf die aktiven Gilden. Bei 20 + 20 Spielern erscheinen 7 + 7, bei 2 + 20 entsprechend 2 + 12. Pro Gilde stehen Favoriten vor Spielern im eigenen Gebiet. Das Mausrad zeigt weitere Mitglieder und Gilden. Die Modern-Ansicht kürzt Gildennamen und blendet den eigenen Realm aus. Die vollständige Identität bleibt für Aktionen erhalten. Classic verwendet die Blizzard-Rahmen und warme Akzente, Modern dunkle Flächen mit dünnen Rändern und cyanfarbenen Überschriften.

**Linksklick auf einen Namen** öffnet die Flüstereingabe. Das **Rechtsklickmenü** bietet eine manuell mit Enter zu sendende Gruppeneinladung, Favoriten, persönliche Notizen und die Zuordnung zu einem Main. Mit „Twinks bündeln“ gruppierst du zugeordnete Charaktere. Diese Zuordnungen sind persönliche Angaben; sie bestätigen keine gemeinsame Spieleridentität und verleihen keine Rechte. Favoriten, Notizen und Zuordnungen bleiben lokal nach Realm, Fraktion und Verbundkennung getrennt. Zeilen unter dem Mauszeiger und offene Menüs behalten bei Aktualisierungen ihren ursprünglichen Empfänger.

Die Liste berücksichtigt auch Mitglieder ohne Addon, sofern ein teilnehmender Client ihren Gildenroster melden kann. Nach 180 Sekunden ohne gültige Meldung gilt eine Liste als veraltet. Unter **Chat & Status** sind Chatbeitritt, Partnerkontakt und aktuelle Mitgliederdaten separat zu sehen. Bei Problemen zunächst den Chat-Tab, die Freigaben und den Channel prüfen. Gegenseitig eingetragene Kontakte im Format `Name-Realm` sind eine Rückfallebene. Forever-Nachnamen mit Leerzeichen beibehalten.

## Freigaben und weitere Gilden

Der Austauschschalter in den Grundeinstellungen steuert den Datenaustausch über Addon-Nachrichten; der normale `/bund`-Chat bleibt unabhängig davon nutzbar. In den **Verbundoptionen** mit den Pfeilen eine Gilde auswählen. Bei jeder Kategorie lässt sich die Richtung getrennt ausschalten. **Speichern** übernimmt alle vorgemerkten Änderungen. Die Regeln gelten für diesen Account. Ein anderer Gildenclient kann den Gildenroster unabhängig davon melden.

- **Nur lokal** bleiben persönliche Notizen, Favoriten, manuelle Main-Zuordnungen, Bewerbungen, Entscheidungen und Kassenbuchungen. Wer sich selbst als Bewerber erfasst, erstellt eine lokale Notiz. Es wird keine Bewerbung an eine andere Gilde verschickt.
- **Standardmäßig geteilt** werden die Online-Liste mit Gebiet, Ämter, Pinnwand, Termine, Gruppen, Umfragen, veröffentlichte Handwerksangebote und Spielergebnisse. Auch Anfragen, Rollen, Stimmen und Anmeldenotizen können andere Mitglieder lesen. Umfragen sind nicht anonym.
- **Nur auf ausdrückliche Bestätigung** werden eingelesene Rezepte oder ein Kartenpunkt veröffentlicht. Standort und PvP-Hilferufe laufen nach zwei Minuten ab. Ohne Gebietsfreigabe sind auch Koordinaten gesperrt.
- Der Offiziersraum verwendet ausschließlich den nativen Offizierschat der eigenen Gilde. Eine gemeldete Rolle verleiht keine Berechtigung. Native Gildeneinladungen, Gruppenbeitritte und Kartenfunktionen bleiben von WoW abhängig.
- Bereits verteilte Kopien, insbesondere aus älteren Versionen, lassen sich auf fremden Rechnern nicht zurückrufen. Einladungsprofile und Meldungen sind keine Mitgliedschaftsnachweise.

Die automatische Twink-Anzeige übermittelt die Main-Zuordnung an berechtigte Kontakte. Für vollständige Gildenlisten muss je Gilde mindestens ein berechtigter Gildencharakter mit freigegebenem Austausch erreichbar sein. Nachlieferungen von Einträgen erfolgen direkt durch den jeweiligen Autor, wenn er online ist.

## Gruppen, Termine und Handwerk

- Unter **Gruppensuche** Aktivität, Rolle, freie Plätze, Laufzeit und eine öffentliche Notiz eintragen. Anfragen werden im eigenen Tab bestätigt oder abgelehnt. Eine Einladung braucht einen eigenen Klick.
- **Termine** zeigt geplante Raids chronologisch. Verwende für strukturierte Termine **UTC** im Format `JJJJ-MM-TT HH:MM` und gib die Dauer an. Jeder Charakter hat eine aktuelle Zusage, Absage oder Vielleicht-Antwort mit Rolle und Notiz. Der Terminverfasser kann zugesagte Spieler bewusst einladen. Ältere Freitexttermine bleiben lesbar. Es gibt keine automatische Kalenderübernahme oder Erinnerung.
- **Umfragen** erlauben zwei bis acht Optionen und eine Laufzeit. Ergebnisse beruhen auf den eingegangenen Stimmen.
- **Rezepte** liest die gelernten Rezepte aus dem geöffneten eigenen Berufsfenster ein. Je nach Clientschnittstelle werden nur sichtbare Einträge oder auch ausgeblendete gelernte Rezepte erfasst. Deshalb vor **Liste teilen → Bestätigen** die lokale Vorschau prüfen; bei älteren Berufsfenstern gewünschte Kategorien aufklappen und Filter zurücksetzen. Die neue Liste ersetzt die vorherige Veröffentlichung dieses Berufs. Angebote können weiterhin manuell unter **Handwerk** erfasst werden.
- **Karte** zeigt Spieler nach Gebiet und öffnet nur eine eindeutig im nativen Kartenkatalog aufgelöste Gebietskarte. **PvP & Karte** übernimmt einzelne freiwillige Meldungen für zwei Minuten. Erst ein Klick auf eine Meldung setzt den Wegpunkt und ersetzt dabei den bisherigen. Bei fehlender Unterstützung bleiben die Koordinaten ablesbar. Es gibt keine dauerhafte Positionsverfolgung oder automatische Gruppierung nach Layer.
- **Bewerbungen** und **Kasse** dienen der lokalen Verwaltung. Das Kassenbuch enthält manuelle Einträge mit CSV-Export. Es greift weder auf Bankbestände zu noch bewegt es Gold.

## Entwicklung

Für den Spielbetrieb genügt der Addon-Ordner. Offline prüfen mit `npm ci`, `npm run check` und `npm test` oder nativ mit `lua5.1 tests/run.lua`. Der Lasttest des geschlossenen Verbunds läuft mit `lua5.1 scripts/closed-benchmark.lua`, der isolierte Vergleich des älteren Transports mit `lua5.1 scripts/benchmark.lua`. Den lokalen Generator prüft `node scripts/test-generator.mjs`. Unter Windows baut `./scripts/package.ps1` das installierbare ZIP.

Der [Versionsverlauf](CHANGELOG.md), der [Git-Ablauf](docs/GIT-WORKFLOW.md), die [technische Übersicht](docs/IMPLEMENTATION.md) und die [Client-Prüfliste](docs/IN-GAME-TESTS.md) dokumentieren Änderungen und Grenzen. Die [Funktionsmatrix für 0.2](docs/FEATURE-MATRIX.md) beschreibt den historischen Stand.

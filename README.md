# GuildLoom

**G‘schichten aus dem Fernsehgarten** verbindet **stories** und **ZDF Fernsehgarten** auf **Horde, EU PvP**. Dieses README beschreibt GuildLoom **0.3.0** für WoW Forever 1.60.1, Build 71619, Interface 16001. Den Veröffentlichungsstand nennt der [Changelog](CHANGELOG.md). Die Abnahme mit echten Spielclients steht noch aus.

Das [GitHub-Repository](https://github.com/dennisclausen/guildloom) ist öffentlich. Beispielinhalte und Fehlerberichte dürfen keine privaten Spielerlisten, Notizen oder Zugangsdaten enthalten.

## Installation

1. Im [aktuellen Release](https://github.com/dennisclausen/guildloom/releases/latest) das **GuildLoom-ZIP** herunterladen. Den enthaltenen Ordner in `World of Warcraft/_forever_/Interface/AddOns/` entpacken. Die Datei `Interface/AddOns/GuildLoom/GuildLoom.toc` muss direkt dort liegen.
2. WoW nach der Installation vollständig neu starten. Wer zu den beiden Startgilden gehört, kann sich mit den Voreinstellungen einloggen. Die Partner werden automatisch gesucht. Für aktuelle Daten muss in jeder Gilde mindestens ein erreichbarer Nutzer des Addons online sein.
3. Das HUD neben der Minimap zeigt die gemeinsame Online-Zahl. Bei unvollständigen Daten wird der Zähler gedämpft dargestellt; **?** in Hover und Details kennzeichnet fehlende oder veraltete Angaben. Linksklick öffnet das Hauptfenster, Rechtsklick die Einstellungen. Unter **Tastenbelegung → AddOns → GuildLoom** kannst du das Hauptfenster auf eine freie Taste legen.
4. Mit `/bund Hallo zusammen!` öffnest du die normale WoW-Eingabe. **Enter sendet**. Der Channel ist öffentlich erreichbar. Der reguläre Gildenchat bleibt in der Gilde.

Die Partner sollten möglichst gemeinsam aktualisieren. Frühere Versionen kennen die neuen Freigaben und Eintragstypen nicht. GuildLoom hebt keine Realm-, Fraktions- oder Instanzgrenzen auf.

## Schnelleinstieg

| Befehl | Was du dort tun kannst |
| --- | --- |
| `/guildloom` | Online-Liste durchsuchen, nach Spalten sortieren, Stufenbereich, Klasse, Gebiet und Favoriten filtern |
| `/guildloom settings` | Allianzname, Gilden, Kennung, Channel, Kontakte, Austausch, HUD und Stil ändern |
| `/guildloom privacy` | Pro Gilde und Datenart Senden und Empfangen getrennt einstellen und **Speichern** |
| `/guildloom diagnose` | Chat-Tab auswählen, Kanalbeitritt, Partner und Alter der Listen prüfen, Verbindung neu anstoßen |
| `/guildloom profile` | Eigenen Einladungscode kopieren oder einen fremden Code prüfen und übernehmen |
| `/guildloom suite` | Die zwölf Bereiche der Verbundzentrale öffnen: Ämter, Räume, Bewerbungen, Kasse, Karte, Spiele, Pinnwand, Termine, Handwerk, Gruppensuche, Anfragen und Umfragen |
| `/guildloom craft` | Eigene gelernte Rezepte einlesen, Vorschau durchsuchen und bei Bedarf teilen |
| `/guildloom pvp` | Einmalig Position oder Hilferuf senden, gemeldete Koordinaten ansehen oder als Wegpunkt verwenden |
| `/guildloom stats` | Aktuelle Online-Zahl, mittlere Stufe, AFK/DND und häufigstes Gebiet je Gilde vergleichen |
| `/guildloom rooms` · `/guildloom map` · `/guildloom games` | Räume, Gebietsliste oder lokales Drei gewinnt öffnen |
| `/bundgruppe` · `/bundhandel` | Öffentliche Themenchannels nutzen |
| `/guildloom status` · `/guildloom connect` · `/guildloom refresh` | Status ausgeben, Verbindung erneuern, Daten aktualisieren |
| `/guildloom reset` | HUD neben die Minimap zurücksetzen |

## Online-Liste und HUD

Die Hover-Liste am HUD verteilt ihre 14 sichtbaren Plätze auf die aktiven Gilden. Bei 20 + 20 Spielern erscheinen 7 + 7, bei 2 + 20 entsprechend 2 + 12. Pro Gilde stehen Favoriten vor Spielern im eigenen Gebiet. Das Mausrad zeigt weitere Mitglieder und Gilden. Die Modern-Ansicht kürzt Gildennamen und blendet den eigenen Realm aus. Die vollständige Identität bleibt für Aktionen erhalten. Classic verwendet die Blizzard-Rahmen und warme Akzente, Modern dunkle Flächen mit dünnen Rändern und cyanfarbenen Überschriften.

**Linksklick auf einen Namen** öffnet die Flüstereingabe. Das **Rechtsklickmenü** bietet eine manuell mit Enter zu sendende Gruppeneinladung, Favoriten, persönliche Notizen und die Zuordnung zu einem Main. Mit „Twinks bündeln“ gruppierst du zugeordnete Charaktere. Diese Zuordnungen sind persönliche Angaben; sie bestätigen keine gemeinsame Spieleridentität und verleihen keine Rechte. Favoriten, Notizen und Zuordnungen bleiben lokal nach Realm, Fraktion und Verbundkennung getrennt. Zeilen unter dem Mauszeiger und offene Menüs behalten bei Aktualisierungen ihren ursprünglichen Empfänger.

Die Liste berücksichtigt auch Mitglieder ohne Addon, sofern ein teilnehmender Client ihren Gildenroster melden kann. Nach 180 Sekunden ohne gültige Meldung gilt eine Liste als veraltet. Unter **Chat & Status** sind Chatbeitritt, Partnerkontakt und aktuelle Mitgliederdaten separat zu sehen. Bei Problemen zunächst den Chat-Tab, die Freigaben und den Channel prüfen. Gegenseitig eingetragene Kontakte im Format `Name-Realm` sind eine Rückfallebene. Forever-Nachnamen mit Leerzeichen beibehalten.

## Freigaben und weitere Gilden

Der Austauschschalter in den Grundeinstellungen steuert den Datenaustausch über Addon-Nachrichten; der normale `/bund`-Chat bleibt unabhängig davon nutzbar. In den **Verbundoptionen** mit den Pfeilen eine Gilde auswählen. Bei jeder Kategorie lässt sich die Richtung getrennt ausschalten. **Speichern** übernimmt alle vorgemerkten Änderungen. Die Regeln gelten für diesen Account. Ein anderer Gildenclient kann den Gildenroster unabhängig davon melden.

- **Nur lokal** bleiben persönliche Notizen, Favoriten, Main-Zuordnungen, Bewerbungen, Entscheidungen und Kassenbuchungen. Wer sich selbst als Bewerber erfasst, erstellt eine lokale Notiz. Es wird keine Bewerbung an eine andere Gilde verschickt.
- **Standardmäßig geteilt** werden die Online-Liste mit Gebiet, Ämter, Pinnwand, Termine, Gruppen, Umfragen, veröffentlichte Handwerksangebote und Spielergebnisse. Auch Anfragen, Rollen, Stimmen und Anmeldenotizen können andere Mitglieder lesen. Umfragen sind nicht anonym.
- **Nur auf ausdrückliche Bestätigung** werden eingelesene Rezepte oder ein Kartenpunkt veröffentlicht. Standort und PvP-Hilferufe laufen nach zwei Minuten ab. Ohne Gebietsfreigabe sind auch Koordinaten gesperrt.
- Der Offiziersraum verwendet ausschließlich den nativen Offizierschat der eigenen Gilde. Eine gemeldete Rolle verleiht keine Berechtigung. Native Gildeneinladungen, Gruppenbeitritte und Kartenfunktionen bleiben von WoW abhängig.
- Bereits verteilte Kopien, insbesondere aus älteren Versionen, lassen sich auf fremden Rechnern nicht zurückrufen. Einladungsprofile und Meldungen sind keine Mitgliedschaftsnachweise.

Für weitere Gilden unter **Einstellungen** die vollständige Liste anlegen. Unter **Einladung → Eigener Code** mit Strg+C kopieren. Alle Beteiligten fügen den Code unter **Einladung** ein und wählen **Vorschau → Übernehmen**. Der Code enthält nur den Allianz-Anzeigenamen, die Verbundkennung, den Channel und die Gildenliste. Kontakte, persönliche Daten und Freigabeeinstellungen werden nicht exportiert. Neue Gilden verwenden zunächst die Standardfreigaben; diese nach dem Import prüfen. Beim Wechsel von Netz oder Channel werden die lokalen Kontaktspieler geleert. Der Code erlaubt keine automatische Gildenaufnahme.

## Gruppen, Termine und Handwerk

- Unter **Gruppensuche** Aktivität, Rolle, freie Plätze, Laufzeit und eine öffentliche Notiz eintragen. Anfragen werden im eigenen Tab bestätigt oder abgelehnt. Eine Einladung braucht einen eigenen Klick.
- **Termine** zeigt geplante Raids chronologisch. Verwende für strukturierte Termine **UTC** im Format `JJJJ-MM-TT HH:MM` und gib die Dauer an. Jeder Charakter hat eine aktuelle Zusage, Absage oder Vielleicht-Antwort mit Rolle und Notiz. Der Terminverfasser kann zugesagte Spieler bewusst einladen. Ältere Freitexttermine bleiben lesbar. Es gibt keine automatische Kalenderübernahme oder Erinnerung.
- **Umfragen** erlauben zwei bis acht Optionen und eine Laufzeit. Ergebnisse beruhen auf den eingegangenen Stimmen.
- **Rezepte** liest die gelernten Rezepte aus dem geöffneten eigenen Berufsfenster ein. Je nach Clientschnittstelle werden nur sichtbare Einträge oder auch ausgeblendete gelernte Rezepte erfasst. Deshalb vor **Liste teilen → Bestätigen** die lokale Vorschau prüfen; bei älteren Berufsfenstern gewünschte Kategorien aufklappen und Filter zurücksetzen. Die neue Liste ersetzt die vorherige Veröffentlichung dieses Berufs. Angebote können weiterhin manuell unter **Handwerk** erfasst werden.
- **Karte** zeigt Spieler nach Gebiet und öffnet nur eine eindeutig im nativen Kartenkatalog aufgelöste Gebietskarte. **PvP & Karte** übernimmt einzelne freiwillige Meldungen für zwei Minuten. Erst ein Klick auf eine Meldung setzt den Wegpunkt und ersetzt dabei den bisherigen. Bei fehlender Unterstützung bleiben die Koordinaten ablesbar. Es gibt keine dauerhafte Positionsverfolgung oder automatische Gruppierung nach Layer.
- **Bewerbungen** und **Kasse** dienen der lokalen Verwaltung. Das Kassenbuch enthält manuelle Einträge mit CSV-Export. Es greift weder auf Bankbestände zu noch bewegt es Gold.

## Entwicklung

Für den Spielbetrieb genügt der Addon-Ordner. Offline prüfen mit `npm ci`, `npm run check` und `npm test` oder nativ mit `lua5.1 tests/run.lua`. Der Lastvergleich läuft mit `lua5.1 scripts/benchmark.lua`. Unter Windows baut `./scripts/package.ps1` das installierbare ZIP.

Der [Versionsverlauf](CHANGELOG.md), der [Git-Ablauf](docs/GIT-WORKFLOW.md), die [technische Übersicht](docs/IMPLEMENTATION.md) und die [Client-Prüfliste](docs/IN-GAME-TESTS.md) dokumentieren Änderungen und Grenzen. Die [Funktionsmatrix für 0.2](docs/FEATURE-MATRIX.md) beschreibt den historischen Stand.

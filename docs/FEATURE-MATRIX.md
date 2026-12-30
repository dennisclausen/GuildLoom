# Funktionen und Abnahme ab Version 0.4.0

Die [Zugangsregeln](ZUGANG.md) und die [Bedienung](../README.md) beschreiben den geschlossenen Verbund. GL-ACCESS ersetzt die frühere automatische Teilnahme, die öffentlichen Chatkanäle, den GL1-Profilimport sowie die Weiterleitung über GUILD und fremde Verfasser. Die [neue Abnahme](IN-GAME-TESTS.md) prüft Mitglieder, Twinks und Gastzugänge.

## Archiv bis Version 0.3

### Funktionsumfang und Abnahme

## Änderungen ab 0.3.0

Die aktuelle [Anleitung](../README.md) und die [Client-Prüfliste](IN-GAME-TESTS.md) beschreiben den heutigen Stand. Die Angaben zum früheren Austausch von Bewerbungen, Entscheidungsnotizen und Kassenbuchungen im Abschnitt 0.2 sind historisch. Diese Daten bleiben lokal.

| Anforderung | In 0.3.0 hinzugekommen | Prüfnachweis |
| --- | --- | --- |
| GL-AUTO | Kompakte Listen, Änderungen und gezielter Neuabgleich | tests/transport.lua, scripts/benchmark.lua |
| GL-PRIVACY | Freigaben pro Gilde und Richtung, lokale Verwaltung und private Notizen | tests/services.lua, tests/features.lua, tests/alliance.lua |
| GL-UI | Gewichtete Hover-Liste, Rechtsklickaktionen, Favoriten, Main und Twinks, Filter und Sortierung | tests/ui.lua |
| GL-COMMUNITY | Gruppengesuche, Anfragen, Raidtermine, Anmeldungen, Umfragen und Bewerbungsfilter | tests/features.lua, tests/suite-ui.lua |
| GL-TOOLS | Profile, Chat-Tab, Diagnose, Aktivität, Rezeptscan, freiwillige Positionsmeldungen | tests/alliance.lua, tests/alliance-ui.lua |

## Archiv 0.2

Stand: 30.12.2026. **Prüfbarer Implementierungsstand 0.2.0; echte Mehr-Client-Abnahme offen.** Zielclient: Forever 1.60.1, Build 71619, Interface 16001. Startverbund: stories und ZDF Fernsehgarten, Horde EU PvP.

Die nachfolgenden Abläufe sind implementierter Umfang, keine Erklärung einer bereits erfolgreichen Live-Abnahme. Offline-Prüfungen decken Logik und simulierte Bedienung ab. Serverzustellung, Darstellung, Secret Values, geschützte Aktionen und Mehr-Client-Betrieb müssen im tatsächlichen Client geprüft werden. Die [dokumentierten Testergebnisse](TESTERGEBNISSE.md) bestätigen ausschließlich die dort ausdrücklich bezeichnete Version und den tatsächlich geprüften Commit.

GuildLoom ist eine eigenständige Implementierung. Die Referenzbewertung zu Olympus 1.6.8, Commit `d1b404ebe9b3af76591da80aa5f12e35426916f5`, bleibt in [REFERENZANALYSE.md](REFERENZANALYSE.md) nachvollziehbar. Eine vergleichbare Bereichsüberschrift ist **keine vollständige Funktionsgleichheit** mit der gesamten Referenz-Suite.

## Gemeinsames Fundament

| Anforderung | Implementiert | Grenze / noch manuell abzunehmen | Nachweis |
| --- | --- | --- | --- |
| **GL-AUTO**: Start ohne Kontaktpflege | Gleiche Standardkonfiguration, automatischer Channelbeitritt, begrenzte Discovery und gegenseitige Handshakes; Wahl/Übernahme von Reportern und Verbindungspartnern. Kontakte sind Rückfallebene. | Je Gilde mindestens ein erreichbarer Addon-Client; Servergrenzen bleiben bestehen. Erkennung ohne Kontakte, Übergabe nach Logout und Wiederverbindung real prüfen. | `Transport.lua`; `tests/transport.lua` |
| Gemeinsamer Chat | `/bund` öffnet native Eingabe; Enter sendet. Chatentwurf bleibt bei noch nicht verbundenem Channel erhalten. | Native Chatlinks, Eingabefokus und Zustellung in beiden Richtungen real prüfen. Kein automatisches `/g`-Relay, keine sichtbaren Timer-Protokollnachrichten. | `Transport.lua`, `Bootstrap.lua`; `tests/transport.lua`, `tests/bootstrap.lua` |
| Gemeinsame Online-Liste | Vollständige lokale Gildenroster mit Online-Mitgliedern, Stufe, Klasse, Gebiet und Status; fremde Meldungen werden zusammengeführt. Suche, Gildenfilter und Flüstern. | Keine fremde Roster-API. Fehlende/180 Sekunden alte Meldungen zählen nicht als frische Online-Daten; `?` ist kein leerer Roster. | `Model.lua`, `Transport.lua`, `UI.lua`; `tests/run.lua`, `tests/transport.lua`, `tests/ui.lua` |
| **GL-SUITE**: gemeinsame persistierte Einträge | Versionierte Datensätze mit Urheber, Gilde, Quelle, Revision und Löschmeldung; begrenzte Übertragung und Aufholsynchronisation über GUILD/WHISPER. | Gemeldete Fremddaten sind nicht authentifizierte native Autorität. Gespeichert bedeutet nicht nachweislich global zugestellt. Späteren dritten Client und Reload real prüfen. | `Features.lua`, `Services.lua`; `tests/services.lua`, `tests/suite-ui.lua` |
| **GL-UI**: HUD und zwei Stile | Minimap-Anbindung oder freie Position; Sperre, Größe, Hover, Classic und Modern. Modern verwendet Anthrazitflächen, dünne schwarze Ränder, kompakte Sans-Schrift und Cyan; Klassennamenfarben bleiben erhalten. | Schrift-/Randdarstellung, lange Namen, Bildschirmränder und UI-Skalierung im echten Client prüfen. Hover zeigt bis zu 14 Spieler; die vollständige Liste ist im Fenster scrollbar. | `Core.lua`, `UI.lua`, `SuiteUI.lua`; `tests/ui.lua`, `tests/suite-ui.lua` |
| **GL-KEY**: Tastenkürzel | Unter AddOns → GuildLoom belegbare Aktion für das Online-Hauptfenster; keine vorgegebene Taste überschreibt die Nutzerbelegung. | Menüeintrag, Kollisionen und Umschalten im tatsächlichen Client prüfen. | `Bindings.xml`, `Bootstrap.lua`; `tests/bootstrap.lua` |

## Die sechs angefragten Bereiche

| Bereich | Nutzbarer Ablauf in 0.2 | Bewusste Grenze gegenüber der Referenz | Offline-Zuordnung |
| --- | --- | --- | --- |
| Rollen und Ämter | Native eigene Gildenleitung vergibt frei benannte Ämter. Einträge nennen Spieler, Titel, Urheber, Gilde und Quelle; eigene Einträge sind bearbeitbar/löschbar. | Ein Amtsverzeichnis ersetzt keine nativen WoW-Ränge. Fremde behauptete Ämter berechtigen zu keiner Mutation anderer Gilden. Keine König-/Kronen-/Kirchenordnung oder Autoren-Sonderrollen. | `tests/suite-ui.lua`: Amtsformular, Änderungen, native Berechtigung und fremder Schreibschutz; `tests/services.lua`: Herkunft und fremde Ansprüche |
| Chaträume | Verbund, Gruppensuche und Handel über normale Channels; native Eingabe und lokaler kopierbarer Verlauf. Offiziersraum über den nativen Offizierschat der eigenen Gilde. | Keine verbundweiten privilegierten Whisperräume und keine Vertraulichkeitsgarantie für öffentliche Themenchannels. Fremde Offiziersbehauptungen öffnen keine eigene Offizierskommunikation. | `tests/suite-ui.lua`: Raumöffnung; native Kanal-/Verlaufsbedienung zusätzlich im Client |
| Rekrutierung | Selbst bewerben oder mit nativen Rechten einen Kandidaten für die eigene Gilde erfassen; Bewerbung sehen, annehmen, ablehnen oder zurückziehen. Einladen ist ein separater Klick mit erneuter nativer Berechtigungsprüfung. | Keine automatische JOIN-Whisperqueue, Massenansprache, Übernahme durch andere Recruiter oder garantiert erfolgreicher Gildenbeitritt. Annahme ist keine automatische Einladung. | `tests/suite-ui.lua`: vollständige Formulare, getrennte Entscheidung/Einladung und Rechte |
| Finanzen | Manuelle Einnahme/Ausgabe kupfergenau erfassen, bekannte Buchungen und Saldo ansehen, über Gegenbuchung korrigieren, CSV kopieren. Native eigene Ränge 0/1 buchen. | Gemeldete fremde Bücher bleiben schreibgeschützt und mit Quelle sichtbar. Kein verifizierter Bankbestand, keine Trade-/Mail-Erkennung, Beiträgeinziehung oder Goldübertragung. | `tests/suite-ui.lua`: Betrag, ungültige Eingabe und CSV; `tests/services.lua`: persistente Revisionen und Herkunft |
| Karte | Frische Aufenthaltsgebiete gruppieren, Namen/Gilden/Stufen ansehen und kopieren; native Weltkarte öffnen, bekannte Zone anhand des Client-Kartenkatalogs auflösen. | **Keine Live-Pins**, Spielerkoordinaten, Layer, Führungspositionsmarker oder erfundene Zonenmittelpunkte. Eine nicht aufgelöste Zone bleibt eine Textinformation; die native Karte kann beim aktuellen Kartenausschnitt bleiben. | `tests/suite-ui.lua`: echte frische Rostergruppe und native Map-ID; Datenalter über Modell-/Transporttests |
| Spiele | Lokales **Drei gewinnt gegen einen deterministischen Computer**: Start, gültige Züge, Computerantwort, Ende, Neustart und Ergebnisverlauf. Ergebnisse werden als Selbstangaben behandelt. | Kein Mehrspielermodus, Einladungs-/Turniersystem, Farkle, Lottery, Zuschauer oder Goldwetten. „Lokal“ ist ausdrücklich sichtbar; das Spiel beansprucht keine Arena-Parität. | `tests/suite-ui.lua`: spielbares Brett und tatsächliche Spielmutation; Regeln/Endzustände zusätzlich auf Domänenebene prüfen |

## Weitere implementierte Bereiche

| Bereich | Implementierter Ablauf | Grenze |
| --- | --- | --- |
| Pinnwand | Mitteilung veröffentlichen; eigenen Eintrag ändern/löschen; Quelle und Urheber anzeigen; Detailtext kopieren. | Keine privilegierten globalen Ansagen, Sanktionen oder automatische Raidwarnings. |
| Termine | Titel, Zeitpunkt als Freitext und Treffpunkt veröffentlichen; eigene Termine ändern/löschen. | Keine native Kalenderintegration, RSVP, Zeitzonenumrechnung oder automatischen Erinnerungen. |
| Handwerk | Beruf sowie Angebot/Gesuch veröffentlichen und eigene Einträge verwalten. | Keine automatisch ausgelesenen Rezepte/Skills, Auftragsannahme, Verwahrung, Gebühren oder Zahlungsabwicklung. |
| Verbundzentrale | Neun erreichbare Tabs, Suche, virtualisierte Listen, Detailansicht, Formulare, Fehlerhinweise und kopierbarer Export. Beide Stile; Verkleinerung bei kleinem Bildschirm. | UI-Mocks bestätigen keine native Darstellung. Controller-/Chataddon-Kompatibilität ist nicht zugesagt. |

Diese Abläufe werden in `tests/suite-ui.lua` gegen die tatsächlichen Features-/Activities-APIs angesteuert. Die Tests sind eine prüfbare Zuordnung und kein pauschales „alles bestanden“-Protokoll für einen noch nicht festgelegten Release-Commit.

## Referenzbereiche außerhalb von 0.2

Das frühere Funktionsinventar der Referenz umfasst zusätzliche Produkte und Integrationen. Folgende Bereiche werden durch die 0.2-Überschriften nicht stillschweigend mitgeliefert:

| Referenzbereich | GuildLoom-Status |
| --- | --- |
| Census-Statistiken über Rasse, Berufe, Inaktivität und dauerhafte Personenprofile | Online-Roster vorhanden; weitergehende Statistik-/Profilmodelle nicht implementiert. |
| Alt-Verknüpfungen und bestätigte Personenidentität | Nicht implementiert. |
| Rollen-Whisperräume, individuelle Raum-Mutes und Chataddon-Integration | Normale Themenchannels/native eigene Offiziere vorhanden; die weitergehenden Systeme nicht implementiert. |
| Recruiter-Handoff, Einladungsrankings, beobachtete Beitrittsstatistik und Werbeprofile | Bewerbungsliste und native Einzelaktion vorhanden; diese zusätzlichen Abläufe nicht implementiert. |
| Beiträge, Treasury-Rankings, Bank-/Trade-/Mail-Snapshots und Gebührenmodelle | Manuelles Verbundbuch vorhanden; diese Finanzsysteme nicht implementiert. |
| LFG-Board, RSVP, feste Teams, Einsatzplanung und Kriegsraum | Termine/Pinnwand vorhanden; diese eigenen Arbeitsabläufe nicht implementiert. |
| Umfragen, Moderationsakten, Warnungen und Gerichte | Nicht implementiert. |
| Sichtungen, Wanted/Slayer, kontinuierliche Suche und Layerwechsel-Hilfe | Nicht implementiert; Roster-Gebiet ist keine gemessene Spielerposition. |
| Portraitrahmen, Nameplate-Abzeichen, Ehrungen und Profil-Effekte | Eigene Classic/Modern-Oberfläche vorhanden; keine solchen Zusatzsysteme oder Originalassets. |
| Mehrspieler-Arena, Duellturniere, Farkle/Bones, Lottery und Zuschauer | Lokales Drei gewinnt vorhanden; diese Spielprodukte nicht implementiert. |
| Discord-Nachweis, externer Website-Aggregator, privater Editor | Nicht Bestandteil von GuildLoom; keine versteckte externe Abhängigkeit. |

Referenzquellen: [Olympus-README am betrachteten Commit](https://github.com/dnl-gentile/olympus-addon/blob/d1b404ebe9b3af76591da80aa5f12e35426916f5/README.md), [ChatRooms](https://github.com/dnl-gentile/olympus-addon/blob/d1b404ebe9b3af76591da80aa5f12e35426916f5/Olympus/ChatRooms.lua), [Treasury](https://github.com/dnl-gentile/olympus-addon/blob/d1b404ebe9b3af76591da80aa5f12e35426916f5/Olympus/Treasury.lua), [Arena-Oberfläche](https://github.com/dnl-gentile/olympus-addon/blob/d1b404ebe9b3af76591da80aa5f12e35426916f5/Olympus_Arena/PagesPlayer.lua). Referenzgrafiken, benannte Originalpersonen und deren privilegierte Gemeinschaftsordnung werden nicht übernommen.

## Abnahme und Nachvollziehbarkeit

Vor einer Live-Fertigmeldung sind mindestens zwei reale Accounts aus den beiden Gilden und ein später beitretender dritter Client nötig. Zu prüfen sind automatische Erkennung ohne Kontakte, native Chatnachrichten, Reporterwechsel, Wiederverbindung/Instanzen, Datenalter, Reload/Persistenz, eigene/fremde Schreibrechte, alle Formulare, native Einladungen, Kassenexport, Kartenauflösung, Spielende, beide Stile, Minimap-Anbindung und Tastenkürzel. Unerledigte Punkte bleiben ausdrücklich offen.

Die ID-Zuordnung **GL-AUTO, GL-SUITE, GL-UI, GL-KEY** verbindet Anforderungen mit Implementierungsdateien und Tests. Die tatsächlichen Commit-SHAs und beobachteten Prüfläufe stehen im PR; Committexte nennen die IDs unter `Refs:`. Regeln und einfacher Ablauf **Featurebranch → PR/Review → main → `v0.2.0` + ein ZIP**: [GIT-WORKFLOW.md](GIT-WORKFLOW.md). Offene Live-Prüfung: [IN-GAME-TESTS.md](IN-GAME-TESTS.md).

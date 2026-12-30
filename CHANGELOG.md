# Changelog

## 0.4.0 – 2026-12-30

- **GL-ACCESS** – Geschlossener Start, privater Mitgliederschlüssel, persönliche Einmalcodes und Gastzugänge mit Ablauf und optionalen Freigaben. Administratoren und Offiziere können Mitglieder sperren.
- **GL-AUTO** – Eine Freischaltung pro WoW-Account, Realm und Fraktion. Gildenlose Twinks erscheinen mit Main-Zuordnung, Stufe und Gebiet im HUD.
- **GL-PRIVACY** – Passwortgeschützte temporäre Räume und gegenseitige Schlüsselprüfung vor dem Datenaustausch. Online-Listen und Einträge gehen ausschließlich direkt an bestätigte Charaktere. Nachlieferungen geteilter Einträge benötigen den jeweiligen Autor online.
- **GL-UI** – Einrichtungsdialog, Einladungen und Mitgliederverwaltung in Classic und Modern über `/guildloom zugang`.
- **Wechsel von 0.3** – Der öffentliche Zugang entfällt. Alte Profilcodes, Kanäle und Teilnehmer ohne 0.4 erhalten keinen Zugang zum neuen Verbund. Die Leitung erstellt einmalig eine neue Allianz. Bisherige Daten verbleiben im alten lokalen Speicherbereich.

## 0.3.0 – 2026-12-30

- **GL-AUTO** – Die Online-Listen nutzen mit aktuellen Partnern kompakte Meldungen und Änderungen. Die Diagnose zeigt Kanal, Verbindungspartner und Alter der letzten Liste getrennt.
- **GL-PRIVACY** – Senden und Empfangen sind je Gilde und Datenart einstellbar. Bewerbungen, Entscheidungen, Kassenbuchungen und persönliche Notizen bleiben lokal. Frühere Empfänger können alte Kopien besitzen.
- **GL-UI** – Der scrollbare Hover verteilt Plätze auf alle Gilden. Favoriten, persönliche Notizen, Main-/Twink-Zuordnungen, sortierbare Spalten, Klassen-, Gebiets- und Stufenfilter ergänzen die Online-Liste. Für `/bund` ist ein vorhandenes Chatfenster wählbar.
- **GL-COMMUNITY** – Gruppengesuche und Anfragen, Raidtermine mit Anmeldungen, Umfragen, Bewerbungsstatus, Aktivitätsübersicht und kopierbare Verbundprofile.
- **GL-TOOLS** – Lokaler Rezeptscan mit bestätigter Freigabe und zeitlich begrenzte, freiwillige Standortmeldungen und PvP-Hilferufe mit Wegpunkt.

## 0.2.2 – 2026-12-30

- **GL-UI** – Die voreingestellte Allianz von stories und ZDF Fernsehgarten heißt „G‘schichten aus dem Fernsehgarten“. Beim Update von 0.2.1 erhält der bisherige Standardname das Zeichen „‘“ nach dem G. Abweichende Namen bleiben erhalten.

## 0.2.1 – 2026-12-30

- **GL-UI** – Die voreingestellte Gildenallianz von stories und ZDF Fernsehgarten heißt „Gschichten aus dem Fernsehgarten“. Das Update ersetzt den bisherigen Platzhalter „Gildenbund“ einmalig für diesen Verbund. Abweichende Namen und fremde Verbundkonfigurationen bleiben erhalten.
- **GL-UI** – Das HUD passt seine Breite in Modern und Classic an den Namen an. Eine Änderung unter „Name der Gildenallianz“ aktualisiert die lokale Anzeige bei bestehender Verbindung. Der Chatkanal und die gespeicherten Einträge bleiben unverändert.
- Der Hinweis zur Roster-Freigabe nennt auch den bestehenden Austausch von Bewerbungen, Entscheidungen und Buchungen.

## 0.2.0 – 2026-12-30

Zielclient: Forever 1.60.1, Build 71619, Interface 16001. Die manuelle Mehr-Client-Abnahme ist offen; dies ist eine frühe 0.x-Fassung.

- **GL-AUTO:** automatischer Channelbeitritt und begrenzte Partnersuche für die Startgilden auf Horde EU PvP; Kontakte als Rückfallebene, Wiederaufnahme nach Unterbrechungen und aufbewahrte Chatentwürfe.
- **GL-SUITE:** Verbundzentrale mit Ämtern, Räumen, Bewerbungen, manuellem Kassenbuch und CSV, Gebietsübersicht, lokalem Drei gewinnt, Pinnwand, Terminen und Handwerksbrett.
- **GL-SUITE:** persistierte versionierte Einträge, Herkunftsanzeige, eigener Schreibzugriff, Löschmeldungen und begrenzte Aufholsynchronisation über GUILD/WHISPER. Fremde Amts-/Finanzmeldungen sind keine Berechtigungen oder verifizierten Zahlungen.
- **GL-UI:** HUD neben der Minimap oder frei positioniert; Classic und Modern auch für die Verbundzentrale. Modern folgt der gewünschten Anthrazit-/Cyan-Anmutung mit schmalen schwarzen Rändern und Klassenfarben.
- **GL-KEY:** frei belegbares Tastenkürzel für das Online-Hauptfenster unter AddOns → GuildLoom.
- Dokumentierter einfacher Branch-/PR-/Releaseweg mit SemVer, Conventional Commits und prüfbarer Anforderungszuordnung.

Räume bleiben normale Channels; der Offiziersraum ist auf die eigene native Gilde begrenzt. Die Karte hat keine Live-Pins; Drei gewinnt ist lokal gegen den Computer. Diese Fassung beansprucht keine vollständige Olympus-Funktionsgleichheit. Testergebnisse und CI-Status sind für den endgültigen Commit gesondert festzuhalten.

## 0.1.0 – 2026-12-30

Erste eigenständige GuildLoom-Fassung für Forever 1.60.1, Build 71619, Interface 16001.

- Gemeinsamer nativer Verbundchannel über `/bund`, ohne automatisches Gildenchat-Relay.
- Konfigurierbare Gildenliste und Verbundkennung, voreingestellt für stories und ZDF Fernsehgarten.
- Vollständige atomare Online-Roster über GUILD/WHISPER mit Reporterwahl, Discovery und optionalen Kontaktspielern.
- Online-Fenster mit Suche, Gildenfilter, Scrollen und Spieler-Flüstern.
- Verschiebbares Hover-HUD und Classic-/Modern-Stil; Einstellungen im Blizzard-Settings-Fenster.
- Offline-Prüfungen und CI-Konfiguration. Die Live-Abnahme mit zwei Forever-Clients war noch offen.

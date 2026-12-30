# Implementierung ab Version 0.4.0

Die [Zugangsregeln](ZUGANG.md) und die [Bedienung](../README.md) beschreiben den geschlossenen Verbund. GL-ACCESS ersetzt die frühere automatische Teilnahme, die öffentlichen Chatkanäle, den GL1-Profilimport sowie die Weiterleitung über GUILD und fremde Verfasser. Die [neue Abnahme](IN-GAME-TESTS.md) prüft Mitglieder, Twinks und Gastzugänge.

## Archiv bis Version 0.3

### GuildLoom 0.3.0

Ziel ist Forever 1.60.1 mit Build 71619 und Interface 16001. Die [TOC](../GuildLoom/GuildLoom.toc) legt die Ladereihenfolge und SavedVariables fest. Das eigene Bindings.xml nutzt den separaten WoW-Lader. Der Einstieg in Bootstrap.lua initialisiert die Daten beim Laden und startet die Module einmalig beim Login. Optional verfügbare Berufsevents sind einzeln abgesichert.

## Grundeinstellungen und Daten

Core.lua prüft Namen einschließlich Forever-Nachnamen und setzt den Realm ein, falls er fehlt. Die Startkonfiguration für Horde auf EU PvP verbindet stories und ZDF Fernsehgarten als „G‘schichten aus dem Fernsehgarten“. Andere Verbünde können bis zu 32 Gilden angeben. Der Einladungscode überträgt Anzeigename, Netzwerkkennung, Channel und Gildenliste. Die Vorschau lässt lokale Freigaben, Kontaktnamen, Notizen und Anzeigeoptionen außerhalb des Codes.

- GuildLoomDB enthält die geprüften Einstellungen. Beschädigte Einstellungen werden in GuildLoomRecovery gesichert. Änderungen von Verbund, Kontakten oder Freigaben setzen die zugehörigen Verbindungen und Warteschlangen zurück.
- GuildLoomPersonal enthält private Favoriten, Notizen und Main-Zuordnungen. Die Trennung erfolgt nach Realm, Fraktion und Netzwerk.
- GuildLoomData hält Einträge der Verbundzentrale im jeweiligen Netzwerk. Ältere fremde Bewerbungen, Entscheidungen und Kassendaten werden separat abgelegt. Neue Einträge dieser Arten bleiben lokal. Eine Kopie in einer früheren Installation kann weiter existieren.
- Online-Daten und freiwillige Kartenpunkte bleiben flüchtig. Koordinaten und Hilferufe laufen nach 120 Sekunden ab. Eine gesperrte Gebietsfreigabe sperrt auch den Standort.

## Chat und Partnersuche

Der Befehl `/bund` öffnet die native Eingabe für den öffentlichen Channel im ausgewählten Chatfenster. Der Nutzer sendet mit Enter. GuildLoom spiegelt keine Gildennachrichten. Für den Offiziersraum gelten die Rechte des nativen Chats der eigenen Gilde.

Die automatische Suche prüft Teilnehmer des gemeinsamen Channels in rotierenden Gruppen. Pro Gilde suchen zwei aktive Clients nach Partnern. Gildeninterne Begrüßungen melden erreichbare Kontakte. Bei fehlender Channel-Liste können gegenseitig eingetragene Ansprechpartner die Verbindung herstellen. Ein direkter Partner muss die Begrüßung bestätigen. Ein erreichbarer Partner pro Gilde reicht aus, um online sichtbare Mitglieder ohne Addon in der Liste zu zeigen. Ein Handshake bestätigt die Verbindung. Er beweist keine Gildenmitgliedschaft.

## Präsenzprotokoll GLM1

Protocol.lua begrenzt Pakete auf 240 Bytes und zwölf Felder. Für Addon-Daten sind GUILD und WHISPER zugelassen. Die Netzwerkkennung und die Gildenliste begrenzen die Annahme. Transport.lua wählt einen meldenden Client und sendet pro Zielgilde an einen Partner. Warteschlangen sind auf 24 Übertragungen und 4096 Pakete begrenzt. Instanzsperren verwerfen laufende Übertragungen. Nach der Sperre wird neu verbunden.

- **H** meldet Gilde, Version, Erreichbarkeit und Anfrage oder Antwort. Innerhalb der eigenen Gilde kommen bis zu vier Routen hinzu.
- **B/R/E** überträgt vollständige Listen für ältere Partner. Kopf und Abschluss müssen bei Kennung, Zahl, Quelle und Zeit übereinstimmen.
- **D** überträgt ab 0.3 eine vollständige Liste oder eine Änderung. Die Felder enthalten Gilde, Revision, Basisrevision, Beobachtungszeit nach Serveruhr, Teilnummer, Teilanzahl und Daten. Basis 0 kennzeichnet eine vollständige Liste. Das Gebietsverzeichnis gilt für genau eine Übertragung. Ein Plus fügt einen Eintrag ein oder ersetzt ihn, ein Minus entfernt ihn. Nur eine vollständige, geprüfte Folge mit passender Basis ersetzt den sichtbaren Stand. Ein unveränderter Stand kann mit einer leeren Änderung bestätigt werden.
- **Q** fordert bei fehlender Basis den adressierten Sender zum Vollabgleich auf. Anfragen und Antworten sind begrenzt. Separate Revisionen pro Übertragungsweg verhindern, dass sich direkte und weitergeleitete Listen gegenseitig ungültig machen. Pro Gilde bleiben höchstens vier Empfangsstände verfügbar. Spätestens 120 Sekunden nach dem letzten Vollabgleich beginnt der nächste Versand mit einer Vollversion.

RosterSync.lua verwirft nach 150 Sekunden unvollständige Übertragungen. Maximal zwölf sind gleichzeitig offen, zwei je Absender. Pro Folge sind höchstens 1500 Fragmente zulässig. Das Modell übernimmt bis zu 1000 geprüfte Online-Zeilen. Die ursprüngliche Beobachtungszeit bleibt auch bei Weiterleitung erhalten. Nach 180 Sekunden gilt ein Stand als unbekannt. Das HUD unterscheidet fehlende Daten von einer leeren Liste. Drosselung, lange Namen, häufige Änderungen und viele Zielgilden können die Aktualität beeinflussen.

## Verbundzentrale und Freigaben

Core.lua ordnet Eintragstypen Kategorien zu. Nur ausdrücklich zugeordnete Kategorien können übertragen werden. Jede Gilde hat getrennte Sende- und Empfangsregeln. Das Gebiet wird vor Versand und Weiterleitung bei fehlender Freigabe entfernt. Einstellungen gelten lokal. Andere Clients können den eigenen Gildenroster unabhängig melden.

Services.lua nutzt für Einträge das Präfix GLMS1 und begrenzte, längencodierte Meldungen. Der Datensatz im Format 2 enthält den bei der Veröffentlichung zulässigen Empfängerkreis. Weitere Verteiler dürfen ihn nur verkleinern. Die Prüfung umfasst auch Nachlieferungen bei späterem Beitritt. Ältere Einträge laufen durch die aktuellen Empfangsregeln. Meldungen verleihen keine Rechte. Für Gildeneinladungen, Ämter und Buchungen sind die lokalen Rollen- und Rechteprüfungen maßgeblich.

Community.lua behandelt Gruppengesuche, Anfragen, UTC-Termine, Anmeldungen, Umfragen und Bewerbungsfilter. Alliance.lua verwaltet Profile, Chatfenster, Verbindungsdiagnose, aktuelle Statistiken, freiwillige Kartenpunkte und Rezeptlisten. Der Berufsscan verwendet sichtbare Rezepte und veröffentlicht nur nach Bestätigung. Siehe [Bedienung](../README.md) und [Client-Prüfliste](IN-GAME-TESTS.md).

## Oberfläche und Prüfung

UI.lua zeigt das schwebende HUD, die Online-Liste und die Einstellungen. SuiteUI.lua und AllianceUI.lua bieten die Verbundzentrale und Verbundoptionen. Beide Stile verwenden dieselben Aktionen. Modern richtet die Randstärke an der effektiven UI-Skalierung aus. Classic verwendet Blizzard-Rahmen. Die Tests prüfen die Lua-Logik und simulierte Bedienung. Darstellung, Chat, Serverdrosselung und native Aktionen bleiben im Client zu prüfen.

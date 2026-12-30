# Anforderungen ab Version 0.4.0

Die [Zugangsregeln](ZUGANG.md) und die [Bedienung](../README.md) beschreiben den geschlossenen Verbund. GL-ACCESS ersetzt die frühere automatische Teilnahme, die öffentlichen Chatkanäle, den GL1-Profilimport sowie die Weiterleitung über GUILD und fremde Verfasser. Die [neue Abnahme](IN-GAME-TESTS.md) prüft Mitglieder, Twinks und Gastzugänge.

## Archiv bis Version 0.3

### GuildLoom – Anforderungsentwurf

Stand: 30.12.2026. Der ursprüngliche Entwurf wurde vor der Sichtung des Referenz-Addons erstellt. Die folgenden Entscheidungen wurden anschließend anhand der Referenz und der Nutzerangaben ergänzt.

## Bestätigte Entscheidungen für die Umsetzung

- Forever 1.60.1, Build **71619**, Interface **16001** (vom Nutzer aus `GetBuildInfo()` gemeldet).
- Eigenständiger Verbundchat über `/bund`, ausdrücklich **kein** automatisches Spiegeln von `/g`.
- Produktname **GuildLoom**, Repository `dennisclausen/guildloom`. Zunächst privat angelegt; am 30.12.2026 auf ausdrücklichen Nutzerwunsch zur Abstimmung mit der Gilde öffentlich.
- Präsenz wird über GUILD/WHISPER übertragen, da der öffentliche CHANNEL-Addon-Transport auf Forever laut Referenz keine verlässliche Grundlage ist. Öffentlicher Textchat bleibt nativ.
- Der gewünschte gemeinsame Gildenroster wird standardmäßig vollständig für online sichtbare Mitglieder geteilt. Pro Gilde genügt ein erreichbarer Reporter; die Freigabe lässt sich deaktivieren. Kontaktspieler sind eine einstellbare Rückfallebene für die begrenzte automatische Erkennung über den Channelroster.
- Die Startgilden spielen auf **EU PvP, Horde**. Die Erreichbarkeit beider Gilden auf diesem Realm bleibt Teil der gemeinsamen Live-Abnahme.

## Ziel und Abgrenzung

Mehrere eigenständige Gilden bilden einen gemeinsamen sozialen Verbund, ohne ihre echten WoW-Gilden zu verändern. Die erste Konfiguration verbindet `stories` und `ZDF Fernsehgarten`. Gildennamen, Anzahl und Verbundname bleiben vollständig konfigurierbar. Arbeitstitel des eigenständigen Produkts: **GuildLoom**.

Ein Addon kann keine Gilden serverseitig verschmelzen, fremde Gildenroster beliebig abrufen oder Chat-/Fraktions-/Realm-Beschränkungen des Servers aufheben. Fremde Online-Spieler müssen ihre Daten selbst über das Addon melden oder von einem vertrauenswürdigen Mitglied ihrer Gilde gemeldet werden. Ein sichtbarer Verbindungsstatus muss diese Grenzen verständlich machen.

## Unverzichtbare Funktionen

Erweiterung 0.2: Zusätzlich beauftragt wurden die weiteren Funktionsbereiche der Referenz, eine automatische Startkonfiguration für Horde EU PvP, die Anpassung von Modern an das bereitgestellte Anthrazit-UI, eine frei belegbare Hauptfenster-Taste sowie Conventional Commits/SemVer/Traceability mit einfachem Releaseweg. Der tatsächliche Lieferstand und noch fehlende Spezialfunktionen werden ausdrücklich in [FEATURE-MATRIX.md](FEATURE-MATRIX.md) geführt; die 0.2-Umsetzung ist keine vollständige Referenzparität. Anforderungs-IDs und Testzuordnung stehen in [GIT-WORKFLOW.md](GIT-WORKFLOW.md).

1. **Einrichtung eines Verbunds:** Name, gemeinsamer Channel und beliebig viele Gildennamen. Voreinstellung für die beiden gewünschten Gilden; keine fest verdrahteten Sonderfälle im Protokoll. Derselbe Verbund muss auf allen beteiligten Clients gleich eingerichtet sein. Realm und Fraktion dürfen nicht stillschweigend ignoriert werden.
2. **Gemeinsamer Chat:** eigener normaler WoW-Channel, Schreiben per `/bund` und im Blizzard-Chat-Eingabefeld, Chatlinks und vertraute Spielerinteraktionen. Kein verstecktes automatisches Weiterleiten von `/g` als Voreinstellung. Falls später gewünscht, muss eine Relay-Funktion ausdrücklich aktivierbar sein, Endlosschleifen verhindern und Empfänger über die Weitergabe informieren.
3. **Gemeinsame Online-Übersicht:** eindeutige Charakteridentität einschließlich Realm, Gilde, Stufe, Klasse, Gebiet und Status (online/AFK/DND). Lokaler Gildenroster und gemeldete fremde Mitglieder werden zusammengeführt. Veraltete Präsenz läuft ab; Offline-/Logout-Meldungen entfernen Einträge. Keine erfundene Vollständigkeit: Alter und Datenquelle werden kenntlich gemacht.
4. **Kleines HUD:** verschiebbar, sperrbar, skalierbar und ausblendbar; Anzeige von Online-Zahl und Verbindung. Hover öffnet eine lesbare Online-Liste mit Stufe, Klasse, Gilde und Gebiet. Linksklick öffnet das Verbundfenster, Rechtsklick Einstellungen. Position und Einstellungen über `/reload` hinweg speichern.
5. **Verbundfenster:** sortierbare bzw. sinnvoll sortierte Online-Liste, Suche nach Name/Gilde/Gebiet und Gildenfilter. Klick auf Spieler ermöglicht Flüstern, Einladen über erlaubte WoW-Interaktionen. Große Verbünde benötigen begrenzte sichtbare Zeilen und Scrollen.
6. **Zwei eigenständige Stile:** Classic mit Blizzard-Schriften, Tooltip-/Dialograhmen und warmen Akzenten; Modern mit flachen dunklen Flächen, klarer Typografie, dünnen physischen Pixelrändern und präziser UI-Skalierung. Anlehnung an die gewünschte ruhige moderne UI-Ästhetik, ohne fremde UI-Assets zu übernehmen. Stilwechsel muss HUD, Fenster und Einstellungen konsistent betreffen.
7. **Nahtlose Bedienung:** Chat-Einbindung, Slashbefehle mit Hilfe, Blizzard-Settings-Kategorie, sinnvolle Standardposition, keine zusätzliche Anwendung oder externer Dienst zum Spielen.

## Transport und Datenqualität

- Ein gemeinsamer öffentlicher Custom-Channel trägt den normalen Chat. Ein Addon-Präfix auf einem geeigneten Kanal transportiert Präsenz, sofern die Forever-API dies erlaubt. Transport und UI sind getrennt, sodass Clientabweichungen austauschbar bleiben.
- Präsenz benötigt ein versioniertes, begrenztes und defensiv geparstes Protokoll, eindeutige IDs, Heartbeats mit zufälliger Startverzögerung, Ablaufzeiten, Rate-Limits und begrenzte Warteschlangen. Keine ausführbaren Lua-Nachrichten, kein `loadstring`.
- Ursprünglich war reine Selbstpräsenz als kleiner Start vorgesehen. Die anschließende Entscheidung für einen vollständigen Online-Gildenroster setzt die Reporterwahl, abschaltbare Freigabe, begrenzte atomare Übertragung und sichtbare Datenfrische bereits in Version 0.1 um. Ohne frische Meldung ist „fremde Gilde vollständig online“ keine belastbare Aussage.
- Empfangene Gildenzugehörigkeit ist eine Behauptung des sendenden Clients. Gilden-Whitelist und Verbundkennung vermeiden versehentliche Vermischung, sind aber keine kryptografische Mitgliedschaftsprüfung. Channel-Passwörter sind keine verlässliche Autorisierung; keine Sicherheitsversprechen.
- Nicht-Addon-Nutzer können am normalen Channel-Chat teilnehmen, melden jedoch keine eigene Präsenz. Die lokale Gilde kann über den nativen Gildenroster sichtbar sein. Diese Unterscheidung muss dokumentiert sein.
- Erneutes Verbinden nach Login, Reload, Channel-Verlust und Konfigurationswechsel. Tritt WoW einer Channel-Übertragung in Instanzen entgegen, muss der Status dies anzeigen und Präsenz regulär veralten lassen.
- Keine automatischen Gildeneinladungen, keine Nachrichten an beliebige Spieler, keine globale Chatunterdrückung und keine automatische Weitergabe von Offizierschat.

## Konfiguration und Wartbarkeit

- Accountweite SavedVariables mit Schema-Version und vorsichtiger Default-Ergänzung; Charakter-/Realm-Präsenz niemals dauerhaft als online speichern.
- Gildenliste bearbeiten, Channel ändern, Verbundname und UI-Stil wählen; HUD-Sperre/-Skalierung/-Reset. Eingaben validieren und fehlerhafte Konfiguration nicht halb anwenden.
- Gute deutsche Texte, verständliche Statusmeldungen und eine englisch anschlussfähige Codebasis. Keine externen Laufzeitbibliotheken nötig.
- Modular: Konfiguration, Client-Kompatibilität, Protokoll, Präsenzmodell, Transport, Chat, Darstellung. Version und Protokollversion getrennt halten.
- Unabhängige Bezeichnungen, Assets, Dokumentation und Projektgeschichte. Referenzcode nur übernehmen, wenn eine Lizenz dies erlaubt; erforderliche Copyright-/Lizenzhinweise bleiben erhalten. Bei unklarer Lizenz eigenständige Implementierung.
- Privates Repository im verbundenen GitHub-Konto, lokale Git-Historie, reproduzierbares Release-ZIP mit korrektem Addon-Ordner, CI für Lua-Prüfung und Protokoll-/Präsenztests.

## Überprüfung und Abnahmekriterien

- Offline: Lua-Syntax, fehlerhafte und übergroße Pakete, Sonderzeichen/Realm-Namen, Ablauf von Präsenz, doppelte Identitäten, Whitelist, Konfigurationsvalidierung und Paketgrenzen testen.
- UI: beide Stile bei unterschiedlichen UI-Skalierungen, Hover-Wechsel, Suche, Scrollen, Drag/Lock, Settings und `/reload` im Client prüfen. Offline-Mocks sind kein Ersatz für den echten Client.
- Zwei reale Clients in verschiedenen Gilden: derselbe Channel, Chat in beide Richtungen, Stufen-/Gebietswechsel, AFK/DND, Logout, Reload, Paketverlust und Join/Leave testen.
- Lokale Gildenmitglieder ohne Addon und fremde Mitglieder mit Addon getrennt prüfen; keine falsche „alle Mitglieder online“-Garantie.
- Instanzen, Kampf, UI-Reload im Kampf, Realm-/Fraktionsgrenzen und Server-Channelregeln ausdrücklich als Client-Abnahme prüfen.
- Installations- und Kurzstartanleitung müssen beiden Gilden ermöglichen, mit identischer Konfiguration beizutreten. Releases dürfen keine Zugangsdaten oder privaten Kontodaten enthalten.

## Ergebnis der Quellenprüfung und offene Client-Abnahme

Die Quellenprüfung und der Funktionsvergleich stehen in [REFERENZANALYSE.md](REFERENZANALYSE.md), die konkrete Architektur in [IMPLEMENTATION.md](IMPLEMENTATION.md). Zielbuild und Chatmodus sind bestätigt. Gemeinsame Fraktion/Realm bleiben eine zu bestätigende Annahme. Der echte Build 71619 wurde hier nicht ausgeführt; die Checkliste in [IN-GAME-TESTS.md](IN-GAME-TESTS.md) hält die verbleibende Abnahme fest.

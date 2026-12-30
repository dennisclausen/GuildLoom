# Client-Abnahme

**Status: nicht durchgeführt.** Diese Liste ist ein Prüfauftrag, kein Testprotokoll mit bestandenen Ergebnissen. Offline-Tests können die tatsächlich verfügbaren APIs, Chat-Zustellung, Secret Values, Taint, Fraktionsgrenzen und die Darstellung im Forever-Client nicht bestätigen.

Die Startgilden spielen auf Horde EU PvP. Der Zielclient ist Forever 1.60.1, Build 71619, Interface 16001. Vor dem Test die tatsächliche Ausgabe von `GetBuildInfo()` notieren.

## Abnahme 0.4.0

- [ ] Frischen Account und Update von 0.3 mit öffentlichem Kanal testen. Ohne Schlüssel bleibt nur die Einrichtung sichtbar. Alte Abos werden beim Einloggen der betreffenden Charaktere verlassen.
- [ ] Auf dem ersten Account `Schluessel.html` lokal öffnen, einen neuen Schlüssel erzeugen und unter **Zugang → Allianz erstellen** verwenden. Bei beiden Gilden die Schreibweise einschließlich Leerzeichen kontrollieren. Für den Test keine Produktivschlüssel verwenden.
- [ ] Mit dem zweiten Account einen Mitgliederschlüssel einmal einfügen. Verbindungsaufbau, Hover und vollständige Liste prüfen. Danach auf diesem Account zu einem gildenlosen Charakter wechseln. Er erscheint bei der Gegenseite als Twink mit Main, Stufe und Gebiet. Er meldet keine eigene Gildenliste.
- [ ] Mit einem nicht freigeschalteten Testaccount die Isolation der Listen und die native Passwortabfrage für alle drei Testräume prüfen. Nach dem vollständigen Logout aller Teilnehmer erneut prüfen. Ein offener Raum oder ein Beitritt ohne Passwort wäre ein Fehler. Keine vertraulichen Chatnachrichten zum Test verwenden.
- [ ] Persönliche Einladung an den angegebenen Charakter mit Aussteller online einlösen. Einen anderen Namen, eine zweite Einlösung und ein ausgelaufenes Gastrecht negativ testen. Optionale Gastrechte auf Liste und Termine einzeln kontrollieren.
- [ ] Administrator ernennt und entfernt einen Offizier. Als Offizier Einladungen und Sperren prüfen. Mit einem Mitglied, Twink und Gast die fehlenden Verwaltungsrechte kontrollieren. Native Gildenrechte müssen getrennt bleiben.
- [ ] Den Austausch pausieren und erneut aktivieren. Auch nach Instanzsperren, Zonenwechsel, Chatfensterwechsel, Reload und erneuter Anmeldung müssen die richtigen Partner und Chatfenster gewählt werden.
- [ ] Schlüsselwechsel ausschließlich im Testverbund ausführen. Alte Zugangsdaten erreichen den neuen Verbund nicht. Nach dem Einfügen neuer Schlüssel verbinden sich beide Gilden wieder.
- [ ] Classic und Modern auf dem Zielbildschirm testen. Maskierung, Kopieren, Abbrechen, Schließen und erneutes Öffnen ohne sichtbare Schlüssel prüfen.

## Archiv der früheren Abnahme

Die folgenden Aufgaben sind der frühere Stand. Bei Widersprüchen gelten die Zugangsregeln der Version 0.4.0.

### Zusätzliche Abnahme für 0.3.0

- [ ] Auf zwei Accounts mit demselben Profil die Kanalliste prüfen. Unter **Chat & Status** den rechten Gilden-Tab wählen. Nach `/reload`, Kanalverlust und Wiederbeitritt kommt der Verbundchat dort an. Andere Channels bleiben unverändert. Itemlinks und Entwurf mit Enter testen.
- [ ] Eine dritte Gilde per Code einrichten. Ungültige Eingaben und eine bearbeitete Vorschau dürfen nichts automatisch übernehmen. Chat-Tab und Notizen bleiben lokal.
- [ ] Pro Richtung und Gilde getrennt Gebiet und Online-Liste deaktivieren. Auch nach Reporterwechsel bleiben die gesperrten Angaben auf dem getesteten Übertragungsweg aus. Für Bewerbungen, Notizen und Kasse ausschließlich fiktive Testinhalte verwenden. Eine alte Version kann früher empfangene Inhalte erneut verteilen; die Einstellung eines Clients verhindert keine unabhängige Meldung durch andere Gildenclients.
- [ ] Bewerbungen, Entscheidungen, Kassenbuchungen, private Notizen, Main-Zuordnung und Favoriten beim Partner vor und nach einem Relog ausschließen. Gruppenanfragen und Umfragen nur im freigegebenen Kreis prüfen.
- [ ] Bei 20 + 20 und 2 + 20 Online-Spielern die ersten 14 Hover-Zeilen in Classic und Modern prüfen. Es sollen 7 + 7 und 2 + 12 erscheinen. Bis zu 14 aktive Gilden erhalten jeweils einen Platz; bei mehr Gilden alle per Mausrad erreichen. Favoriten, eigenes Gebiet, Forever-Nachnamen und fremde Realms sowie kombinierte Filter prüfen. Zeile unter dem Mauszeiger und geöffnetes Rechtsklickmenü dürfen bei Aktualisierung keinen anderen Spieler ansprechen. Die Gruppeneinladung aus dem Roster-Menü ist ein `/invite`-Entwurf, den erst Enter sendet.
- [ ] Bei „Ich suche“ und „Wir brauchen“ Anfragen senden, bestätigen, ablehnen und zurückziehen. Eine Bestätigung lädt niemanden automatisch ein; die berechtigte Seite muss zusätzlich die Einladung auslösen. Ablauf und freie Plätze prüfen. Raid in UTC mit Dauer anlegen, zwei Clients mit unterschiedlichen Rollen anmelden, Zusage ändern und Übersicht prüfen. Umfrage mit Stimmenänderung und Ablauf testen; Stimmen und Notizen sind keine anonymen Daten.
- [ ] Eigenes Berufsfenster öffnen, gelernte, ungelernte und ausgeblendete Rezepte mit der lokalen Vorschau vergleichen. Je nach Schnittstelle können auch ausgeblendete gelernte Rezepte erfasst werden. Eine bisher nicht veröffentlichte Liste darf vor Bestätigung beim zweiten Client nicht erscheinen. Erst **Liste teilen → Bestätigen** veröffentlicht sie. Fremde verknüpfte Berufsfenster ablehnen; bei fehlender API bleibt die manuelle Handwerkssuche nutzbar.
- [ ] Einen Kartenpunkt und einen PvP-Hilferuf bestätigen. Weder Empfang noch Abbruch darf einen Wegpunkt setzen. Nur Klick setzt ihn. Nach 120 Sekunden verschwindet die Meldung. Gebietssperre und Chat-Lockdown beachten.
- [ ] Bei großen Listen Übertragungsabbruch, verspätete Updates und Wechsel des Reporters simulieren. Unvollständige Daten dürfen den letzten gültigen Stand nicht ersetzen. Alter und Partnerstatus mit **Chat & Status** vergleichen.

### Grundaufbau

- Zwei reale Clients mit verschiedenen Accounts, einer in `stories`, einer in `ZDF Fernsehgarten`; zuerst gleiche Fraktion und gleicher Realm.
- Auf beiden Clients denselben GuildLoom-Build und identische Verbundkennung, Gildenliste und Channel konfigurieren.
- Je Gilde mindestens ein weiteres Mitglied ohne GuildLoom online haben, damit die Weitergabe des lokalen Rosters überprüft wird.
- Lua-Fehler sichtbar machen, etwa über die clientseitige Script-Fehler-Einstellung; genaue Fehlermeldungen samt Stacktrace notieren.
- Erst mit deaktivierten übrigen Addons prüfen. Anschließend die tatsächlich verwendete UI-Konfiguration zusätzlich prüfen.

## Laden und Konfiguration

- [ ] Keine Lua-Fehler bei Login, Logout und `/reload`.
- [ ] Bei ausgeschaltetem Addon-Datenaustausch bleibt der normale `/bund`-Channel bedienbar; Freigaben dürfen seine öffentlichen Nachrichten nicht als privat ausgeben.
- [ ] SavedVariables und HUD-Position bleiben nach Reload und vollständigem Neustart erhalten.
- [ ] Bei einer Neuinstallation sowie nach einem Update des unveränderten Startverbunds erscheint „G‘schichten aus dem Fernsehgarten“ vollständig in HUD, Hover, Hauptfenster und Verbundzentrale. In Modern und Classic mit unterschiedlich skaliertem HUD bleibt die Online-Zahl separat lesbar.
- [ ] Unter `/guildloom settings` nur „Name der Gildenallianz“ ändern und speichern. Der Name aktualisiert sich sofort auf diesem Client und bleibt nach `/reload` erhalten. Der zweite Client behält seinen Anzeigenamen. Der gemeinsame Chat, Online-Daten und bestehende Einträge bleiben verfügbar.
- [ ] Eine Installation mit eigenem Namen behält diesen beim Update. Änderungen von Channel, Kennung, Gildenliste, Kontakten und Roster-Freigabe funktionieren.
- [ ] Ungültige Eingaben zeigen eine verständliche Meldung; die vorherige gültige Konfiguration bleibt aktiv.
- [ ] Wechsel zu einer anderen Gilde oder zu einer anderen Verbundkonfiguration entfernt alte fremde Daten und ausstehende Transfers.

## Nativer gemeinsamer Chat

- [ ] `/guildloom connect` tritt dem erwarteten Channel bei.
- [ ] `/bund` öffnet das native Eingabefeld für den aktuellen Channel.
- [ ] `/bund Test` füllt es vor; die Nachricht wird erst nach Enter gesendet.
- [ ] Beide Clients empfangen die Nachricht genau einmal, in beiden Richtungen.
- [ ] Item-/Quest-/Spielerlinks funktionieren wie im normalen WoW-Chat; Flüstern und Antworten funktionieren weiter.
- [ ] `/g` bleibt beim normalen Gildenchat; nichts wird unaufgefordert gespiegelt.
- [ ] Ein Nicht-Addon-Nutzer kann am gemeinsamen normalen Channel teilnehmen.
- [ ] Channel verlassen und erneut verbinden; nach wechselnder Channel-Nummer trifft `/bund` weiterhin den richtigen Channel.
- [ ] Hintergrundaktualisierung und Timer erzeugen keine sichtbaren Protokollzeilen oder automatisch getippten Nachrichten im Channel.

## Gemeinsamer Roster

- [ ] Beide Gilden erscheinen mit den tatsächlich online befindlichen Namen, Stufen, Klassen und Gebieten.
- [ ] Die zusätzlichen Mitglieder ohne Addon erscheinen durch den Reporter ihrer Gilde.
- [ ] Gilden mit unbekanntem Zustand werden von einer frischen Meldung mit tatsächlich null Online-Mitgliedern unterschieden.
- [ ] Gebiet wechseln, Stufe erhöhen sowie AFK/DND setzen und löschen; Änderungen kommen an.
- [ ] Logout eines Mitglieds entfernt es nach einer neuen vollständigen Meldung; abgebrochene Transfers erzeugen keine halbe Liste.
- [ ] Ein Reporter loggt aus, ein anderer Addon-Nutzer derselben Gilde übernimmt nach der vorgesehenen Wahl-/Aktualisierungszeit.
- [ ] Alle Addon-Nutzer einer Gilde loggen aus: deren Daten werden nach spätestens 180 Sekunden als nicht frisch behandelt und nicht als aktuelle Online-Namen gezählt.
- [ ] Zehn Reloads/erneute Verbindungen erzeugen keine doppelten Charaktere, Nachrichten oder ungebremsten Paketschleifen.
- [ ] Automatische Erkennung im gemeinsamen Channel testen. Danach ohne erfolgreiche Erkennung mit gegenseitig auf beiden Seiten konfigurierten Kontakten `Name-Realm` verbinden.
- [ ] Unerreichbarer/offline Kontakt führt zu nachvollziehbarem Status; normale private Nachrichten und deren Fehlermeldungen bleiben bedienbar.
- [ ] Empfang von Clients mit anderer Verbundkennung oder nicht konfigurierter Gilde verändert die Liste nicht.
- [ ] Charaktere mit Forever-Nachnamen/Leerzeichen und Realm-Anhang bleiben eindeutig und lassen sich korrekt anflüstern.

## HUD und beide Stile

- [ ] HUD zeigt Online-Zahl und plausiblen Verbindungszustand.
- [ ] Hover zeigt Namen, Stufe und Gebiet; längere Listen bleiben lesbar und verschwinden sauber beim Verlassen.
- [ ] Linksklick öffnet das Verbundfenster, Rechtsklick Einstellungen; Escape schließt das Fenster.
- [ ] Drag funktioniert nur entsperrt; Sperre, Skalierung, Sichtbarkeit und Positionsreset funktionieren.
- [ ] Classic und Modern wirken konsistent in HUD, Fenster und Einstellungen.
- [ ] Bei 100 %, 80 % und der tatsächlich genutzten UI-Skalierung prüfen: keine abgeschnittenen Texte, Modern-Ränder bleiben scharf.
- [ ] Suche nach Name/Gilde/Gebiet, Gildenfilter und Scrollen bei mehr Einträgen als sichtbaren Zeilen prüfen.
- [ ] Spieleraktion öffnet den richtigen Flüsterempfänger. Lange Namen und unbekannte Gebietswerte verursachen keinen Fehler.

## Forever-Beschränkungen und Belastung

- [ ] Beide Clients zunächst in der offenen Welt, danach einer und beide in Instanzen testen. Einschränkungen müssen erkennbar sein; nichts darf fälschlich als zugestellt gelten.
- [ ] Kampf betreten/verlassen und währenddessen HUD/Fenster/Chat benutzen; keine Taint-/Blocked-Action-Fehler.
- [ ] Bei verfügbarer Chat-Sperre/Secret-Value-Situation prüfen: keine Vergleichs-/Stringfehler und keine Umgehungsversuche.
- [ ] Mit realistischer Mitgliederzahl prüfen: begrenzter Hintergrundverkehr, UI bleibt flüssig, keine unbeschränkte Warteschlange.
- [ ] Abweichende Realms/Fraktionen nur in einem zusätzlichen Test bewerten und Ergebnis dokumentieren; keine Unterstützung aus dem Test auf gleicher Fraktion/Realm ableiten.
- [ ] Mit der tatsächlich genutzten modernen UI und Classic-UI-Addons nachprüfen, insbesondere Chat-Overrides, UI-Skalierung und Settings.

## Werkzeuge und Veröffentlichung

- [ ] Automatischer Login ohne Kontaktkonfiguration auf Horde EU PvP mit zwei Gilden und später beitretendem dritten Client.
- [ ] Tastenbelegung unter AddOns → GuildLoom setzen, Hauptfenster umschalten und Belegung nach Neustart prüfen.
- [ ] Modern neben vorhandenen anthrazitfarbenen Fenstern prüfen; Minimap-Dock, freie Position nach Drag, Skalierung und Reset.
- [ ] Alle zwölf Bereiche der Verbundzentrale in Classic und Modern bedienen: Ämter, Räume, Bewerbungen, Kasse, Karte, Spiele, Pinnwand, Termine, Handwerk, Gruppensuche, Anfragen und Umfragen. Zusätzlich die sechs Verbundoptionen Freigaben, Chat & Status, Einladung, Rezepte, PvP & Karte und Aktivität prüfen. Eingaben bleiben bei Hintergrundaktualisierung erhalten.
- [ ] Rollen und Buchungen nach Rangverlust oder Gildenwechsel nicht für die frühere Gilde ändern/löschen können.
- [ ] Bewerbung, bewusste Entscheidung und separate native Einladung prüfen; keine automatische Einladung durch Statusänderung.
- [ ] Bekannte Buchungen kupfergenau erfassen, CSV kopieren und Quellenanzeige prüfen; kein echter Goldtransfer.
- [ ] Themenräume und nativen Offizierschat prüfen. Bei Änderung der Verbundkennung alte Themenräume verlassen.
- [ ] Eindeutig auflösbare Gebietskarte öffnen; unbekannte/mehrdeutige Gebiete zeigen eine Fehlermeldung statt einer falschen Karte.
- [ ] Lokale Partie beenden/neustarten und selbst gemeldeten Verlauf prüfen; kein Mehrspielerspiel oder Einsatz vorausgesetzt.
- [ ] Einen ausdrücklich freigegebenen öffentlichen Eintrag ändern/löschen, Ersteller offline nehmen und späteren Client über einen verbleibenden Gateway aufholen lassen. Lokale Bewerbungen, Entscheidungen, Kassenbuchungen und persönliche Daten dürfen dabei nicht beim Partner erscheinen.
- [ ] Öffentliches Repository, Release-Tag, ZIP-Version und tatsächlich zugehörigen CI-Lauf prüfen. Solange 0.3.0 „Unreleased“ ist, einen älteren Download nicht als diesen Entwicklungsstand abnehmen. Veröffentlichte ZIPs und Prüfberichte enthalten keine privaten Spielerlisten, Notizen, Kontaktkonfigurationen oder Zugangsdaten.

## Ergebnisprotokoll

Pro Lauf festhalten: Datum, Addon-Commit/Version, Client-Build, Realm/Fraktion beider Clients, aktivierte andere Addons, beobachtete Verzögerungen, bestandene Punkte und genaue Fehlermeldungen. Fehlerfälle bleiben offen, bis sie erneut mit beiden realen Clients geprüft wurden. Keine privaten Charakterlisten oder Zugangsdaten ohne Zustimmung in öffentliche Issues übernehmen.

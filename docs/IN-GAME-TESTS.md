# Client-Abnahme

**Status: nicht durchgeführt.** Diese Liste ist ein Prüfauftrag, kein Testprotokoll mit bestandenen Ergebnissen. Offline-Tests können die tatsächlich verfügbaren APIs, Chat-Zustellung, Secret Values, Taint, Fraktionsgrenzen und die Darstellung im Forever-Client nicht bestätigen.

Die Startgilden spielen auf Horde EU PvP. Der Zielclient ist Forever 1.60.1, Build 71619, Interface 16001. Vor dem Test die tatsächliche Ausgabe von `GetBuildInfo()` notieren.

## Vorbereitung

- Zwei reale Clients mit verschiedenen Accounts, einer in `stories`, einer in `ZDF Fernsehgarten`; zuerst gleiche Fraktion und gleicher Realm.
- Auf beiden Clients denselben GuildLoom-Build und identische Verbundkennung, Gildenliste und Channel konfigurieren.
- Je Gilde mindestens ein weiteres Mitglied ohne GuildLoom online haben, damit die Weitergabe des lokalen Rosters überprüft wird.
- Lua-Fehler sichtbar machen, etwa über die clientseitige Script-Fehler-Einstellung; genaue Fehlermeldungen samt Stacktrace notieren.
- Erst mit deaktivierten übrigen Addons prüfen. Anschließend die tatsächlich verwendete UI-Konfiguration zusätzlich prüfen.

## Laden und Konfiguration

- [ ] Keine Lua-Fehler bei Login, Logout und `/reload`.
- [ ] SavedVariables und HUD-Position bleiben nach Reload und vollständigem Neustart erhalten.
- [ ] Bei einer Neuinstallation sowie nach einem Update des unveränderten Startverbunds erscheint „G‘schichten aus dem Fernsehgarten“ vollständig in HUD, Hover, Hauptfenster und Verbundzentrale. In Modern und Classic mit unterschiedlich skaliertem HUD bleibt die Online-Zahl separat lesbar.
- [ ] Unter `/guildloom settings` nur „Name der Gildenallianz“ ändern und speichern. Der Name aktualisiert sich sofort auf diesem Client und bleibt nach `/reload` erhalten. Der zweite Client behält seinen Anzeigenamen. Der gemeinsame Chat, Online-Daten und bestehende Einträge bleiben verfügbar.
- [ ] Eine Installation mit eigenem Namen behält diesen beim Update. Änderungen von Channel, Kennung, Gildenliste, Kontakten und Roster-Freigabe funktionieren.
- [ ] Ungültige Eingaben zeigen eine verständliche Meldung; die vorherige gültige Konfiguration bleibt aktiv.
- [ ] Wechsel zu einer anderen Gilde oder zu einer anderen Verbundkonfiguration entfernt alte fremde Daten und ausstehende Transfers.

## GL-OFFI – „Achtung!“

- [ ] Auf Build 71619 in Classic und Modern unter `/guildloom settings` **Anhören** testen. Der Ruf ist einmal vollständig hörbar. WoWs Effektlautstärke und Stummschaltung gelten auch für diesen Ton.
- [ ] Mit bereits anwesenden Offizieren einloggen und `/reload` ausführen. Die ersten vollständigen Listen beider Gilden und der eigene Charakter bleiben still.
- [ ] Ein Mitglied, dann einen Offizier ohne Addon in jeder Gilde online kommen lassen. Nur der Offizier löst einen Ruf aus. Auch die Weiterleitung über einen dritten Client prüfen. Zeiten von Login, Listeneingang und Ton festhalten.
- [ ] Wiederholte Updates, AFK, Gebietswechsel und Beförderung bleiben still. Bei zwei gleichzeitigen Offizieren ertönt ein Ruf. Nach sichtbarem Logout und erneuter Anmeldung mit mehr als zwei Sekunden Abstand ertönt ein neuer Ruf.
- [ ] Haken entfernen, speichern, neu laden. Nur der stummgeschaltete Account bleibt bei neuen Logins still. **Anhören** funktioniert weiterhin. Nach dem Einschalten werden keine Logins nachgeholt.
- [ ] Partner über 180 Sekunden trennen. Die erste Liste nach Wiederverbindung bleibt still. Bei einem älteren Übermittler bleibt die Liste ohne Sprachhinweis lesbar. Keine fremde Markierung verändert Rechte.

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

## Ergebnisprotokoll

### Zusätzliche Abnahme 0.2

- [ ] Automatischer Login ohne Kontaktkonfiguration auf Horde EU PvP mit zwei Gilden und später beitretendem dritten Client.
- [ ] Tastenbelegung unter AddOns → GuildLoom setzen, Hauptfenster umschalten und Belegung nach Neustart prüfen.
- [ ] Modern neben vorhandenen anthrazitfarbenen Fenstern prüfen; Minimap-Dock, freie Position nach Drag, Skalierung und Reset.
- [ ] Alle neun Bereiche der Verbundzentrale in Classic und Modern bedienen; Eingaben bleiben bei Hintergrundaktualisierung erhalten.
- [ ] Rollen und Buchungen nach Rangverlust oder Gildenwechsel nicht für die frühere Gilde ändern/löschen können.
- [ ] Bewerbung, bewusste Entscheidung und separate native Einladung prüfen; keine automatische Einladung durch Statusänderung.
- [ ] Bekannte Buchungen kupfergenau erfassen, CSV kopieren und Quellenanzeige prüfen; kein echter Goldtransfer.
- [ ] Themenräume und nativen Offizierschat prüfen. Bei Änderung der Verbundkennung alte Themenräume verlassen.
- [ ] Eindeutig auflösbare Gebietskarte öffnen; unbekannte/mehrdeutige Gebiete zeigen eine Fehlermeldung statt einer falschen Karte.
- [ ] Lokale Partie beenden/neustarten und selbst gemeldeten Verlauf prüfen; kein Mehrspielerspiel oder Einsatz vorausgesetzt.
- [ ] Eintrag ändern/löschen, Ersteller offline nehmen und späteren Client über einen verbleibenden Gateway vollständig aufholen lassen.
- [ ] Private Repository-Sichtbarkeit, Release-Tag, ZIP-Version und tatsächlich zugehörigen CI-Lauf prüfen.

Pro Lauf festhalten: Datum, Addon-Commit/Version, Client-Build, Realm/Fraktion beider Clients, aktivierte andere Addons, beobachtete Verzögerungen, bestandene Punkte und genaue Fehlermeldungen. Fehlerfälle bleiben offen, bis sie erneut mit beiden realen Clients geprüft wurden. Keine privaten Charakterlisten oder Zugangsdaten ohne Zustimmung in öffentliche Issues übernehmen.

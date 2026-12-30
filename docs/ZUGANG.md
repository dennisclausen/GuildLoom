# Geschlossene Allianz ab Version 0.4.0

## Was geschützt wird

Ohne gültigen lokalen Zugang öffnet Bootstrap nur die Einrichtung. Es startet keine Suche, keinen Verbundchat und keinen Abruf von Spielerlisten. Zur ersten Einlösung einer persönlichen Einladung kann der gesperrte Client ausschließlich die dafür vorgesehene Bestätigungsanfrage an den Aussteller senden. Frühere öffentliche Kanalabonnements werden beim Einloggen der betreffenden Charaktere entfernt.

WoW speichert GuildLoomAccess für den lokalen Account. Die Auswahl erfolgt nach normalisiertem Realm und Fraktion. Der bei der Ersteinlösung verwendete Charakter wird Main. Während der Freischaltung braucht ein gildenloser Twink bei einem Charakterwechsel keinen neuen Code. Auf einem anderen Rechner ohne diese SavedVariables muss der Zugang neu eingerichtet werden.

## Vertrauensgrenzen

| Bereich | Prüfung | Grenze |
| --- | --- | --- |
| Einladung | Der Mitgliederschlüssel enthält die Zugangsdaten und erfordert beim ersten Einlösen eine im Profil angegebene Gilde. | Ein weitergegebener Schlüssel ist kopierbar. Der lokale Gildencheck allein ist kein unabhängiger Nachweis. |
| Persönliche Einladung | Empfängername, ausstellender Charakter und Einlösung werden geprüft. Die benannte Einladung und eine direkte Bestätigung des Ausstellers sind gemeinsam erforderlich. Wiederholungen derselben Anfrage sind bis zu 60 Sekunden zur Zustellkorrektur möglich. | Die Einlösung liegt in den SavedVariables des Ausstellers. Das Zurückspielen einer Sicherung kann eine verbrauchte Einladung wiederherstellen. |
| Gast | Ein eigener Berechtigungsnachweis bindet Name, Ablauf und die Freigaben für Liste und Termine. Die Frist beginnt bei Ausstellung. | Gäste melden sich bei regulären Teilnehmern an. Zwischen zwei Gästen findet kein direkter Addon-Abgleich statt. Der native Chat hat eine separate Passwortgrenze. |
| Verbindung | Beide Seiten beantworten frische Herausforderungen mit HMAC-SHA-256. Die Antwort enthält die beiden WoW-Charakternamen, die Sitzungsanfrage, den Typ und die Gildenzuordnung. Erst die wechselseitige Bestätigung öffnet die Datenroute. | Das Verfahren setzt die von WoW zugestellte Absenderidentität voraus. Gildenangabe, Main und Accountzuordnung eines Teilnehmers lassen sich durch einen veränderten Client mit gültigem Mitgliederschlüssel falsch angeben. |
| Online-Daten | GLM4 akzeptiert per WHISPER nur bestätigte Partner, vorgesehene Gilden und freigegebene Kategorien. Ein gildenloser Charakter sendet nur die eigene Zeile. | Ein Gildencharakter kann auch Mitglieder ohne Addon in der freigegebenen Liste melden. Mehrere aktive Clients und Drosselung können die Übertragung verzögern. |
| Einträge | GLMS4 prüft den Autor gegen den bestätigten direkten Absender. Vor Versand und Empfang werden Kategorie und Ziel geprüft. | Der Autor muss für Nachlieferungen selbst erreichbar sein. Gäste ohne Listenrecht können über die Gruppensuche weiterhin Teilnehmer ihrer Gruppe sehen. |
| Rollen und Sperren | Die Leitung delegiert nur durch eine direkte Nachricht ihres bestätigten Charakters. Berechtigte Aussteller teilen eigene Regeln mit erreichbaren Partnern. | Regeln werden dezentral weitergegeben. Getrennte oder offline gebliebene Teilnehmer können ältere Berechtigungen haben. Ein Schlüsselwechsel ist bei Verlust oder Ausschluss notwendig. |
| Nativer Chat | Geschützte temporäre Räume mit getrennten Passwörtern. GuildLoom versucht als Eigentümer den Passwortschutz zu setzen. Die normale Eingabe erfordert einen erkannten Kanalzugang. | WoW verwaltet den Chat und seine Teilnehmer. Der aktuelle serverseitige Passwortstatus ist für GuildLoom nicht vollständig prüfbar. Ablauf und Sperre im Addon können ein bekannt gewordenes Passwort nicht zurückholen. |

## Schlüssel und private Daten

Der optionale lokale Browserhelfer [Schluessel.html](../GuildLoom/Schluessel.html) verwendet [Web Crypto](https://developer.mozilla.org/en-US/docs/Web/API/Crypto/getRandomValues) für 32 Zufallsbytes. Ein Passwortmanager, der 64 zufällige Hex-Zeichen erzeugt, ist ebenfalls geeignet. Die Seite enthält keine externen Ressourcen. Einträge in der Zwischenablage können über das Schließen hinaus erhalten bleiben.

Die Zugangsdaten bleiben im WoW-Profil lesbar. Behandle auch abgeleitete Werte, SavedVariables, Sicherungen und Einladungen vertraulich. Ein Mitglied mit Zugriff auf das lokale Profil kann die Gruppenzugangsdaten kopieren. Der Admin-Masterschlüssel wird nicht ins Addon oder den Release geschrieben. Bei benannten Einladungen geht die ergänzende Zugangskomponente direkt über den WoW-Addon-Flüsterweg an den bestätigten Zielcharakter. Weder der native Chat noch der Addon-Verkehr bietet hier Ende-zu-Ende-Verschlüsselung. Für vertrauliche Personaldaten sind diese Wege ungeeignet.

HMAC und SHA-256 verwenden einen Lua-5.1-Auszug aus [pure_lua_SHA, Version 12](https://github.com/Egor-Skriptunoff/pure_lua_SHA/blob/6adac177c16c3496899f69d220dfb20bc31c03df/sha2.lua). Die Lizenz steht in Crypto.lua. Die Implementierung wird mit einem [Prüfvektor aus RFC 4231](https://www.rfc-editor.org/rfc/rfc4231#section-4.2) und einem bekannten SHA-256-Ergebnis geprüft.

## Schlüsselwechsel

Die Leitung nutzt **Zugang → Schlüsselwechsel**. Ein neuer zufälliger Masterschlüssel ergibt eine andere Netzwerkkennung und neue Räume. Anwesende bestätigte Teilnehmer erhalten einen Wechselhinweis. Vorherige Einladungen erreichen die neue Allianz nicht. Die Leitung gibt neue Einladungen privat an die verbliebenen Mitglieder aus. Wer den alten Zugang noch sieht, muss ihn zuvor unter **Verlassen** beenden. Im alten Netzwerk bleiben bisherige Kopien, Daten und ggf. Teilnehmer erhalten.

## Prüfung und Grenzen

Die lokale Prüfung startet echte Addon-Module mit simulierten Spiel-APIs. [tests/access.lua](../tests/access.lua) enthält komplette Logins, die erste Einrichtung, einen Accountwechsel zwischen Main und Twink, abgelaufene und verbrauchte Einladungen, Gastrechte, die Rollenverwaltung, einen erneuten Login nach verlorenem Logout-Signal und die Rotation. Die getrennten Tests für UI, Chat und Verbundzentrale ergänzen diese Szenarien.

Die Prüfung innerhalb von Forever bleibt erforderlich. Es gibt [Spielerberichte über Wiederbeitrittsprobleme bei eigenen Channels](https://us.forums.blizzard.com/en/wow/t/wow-forever-custom-chat-channels-with-passwords-cant-be-rejoined-if-everyone-leaves/2403383). Der Bericht stammt von einem anderen Ruleset. Er lässt keinen sicheren Rückschluss auf EU PvP zu. Die [Abnahmeliste](IN-GAME-TESTS.md) enthält dafür einen eigenen Test.

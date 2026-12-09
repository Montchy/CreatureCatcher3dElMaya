# Docker-Testserver

Der Server läuft ohne Spielfenster und bietet drei Gastplätze. Clients sehen im Startmenü die voreingestellte Adresse und klicken auf **Beitreten**. Das Feld bleibt für lokale Tests editierbar. Der Spielport ist **UDP 7000**. Host und Clients sollten denselben Projektstand verwenden.

## Lokal testen

```sh
docker build -t godot-playtest:local .
docker compose up -d
docker compose logs -f server
```

Auf demselben Rechner verwende `127.0.0.1` oder leere das Adressfeld. Mit `docker compose down` stoppst du den Container.

## Feste Serveradresse im Spiel

Trage die öffentliche IPv4-Adresse oder den DNS-Namen des Spielservers in "project.godot" unter [network] bei playtest/server_address ein. Beispiel: playtest/server_address="playtest.example.com". Verwende nur den Hostnamen oder die IP, ohne URL-Schema und ohne Port. Der Client benutzt UDP 7000. Gib deinen Testern danach einen Client-Build mit dieser Einstellung. Mit einem DNS-Namen kannst du später die IP auf dem Server wechseln, ohne den Client neu zu exportieren.

## Automatisch einen neuen Teststand bereitstellen

1. Lege das Projekt in ein GitHub-Repository und pushe die Dateien auf den Standardbranch. Der Workflow baut und startet das Linux-x86-64-Image testweise. Nach erfolgreichem Start veröffentlicht er es als `ghcr.io/<owner>/<repo>:playtest`. Jeder Build erhält zusätzlich den Commit-SHA als Tag.
2. Kopiere `compose.yaml` auf einen dauerhaft laufenden Linux-Rechner mit Docker Compose, zum Beispiel nach `/opt/godot-playtest`. Öffne dort **UDP 7000** in der Firewall beziehungsweise im Hosting-Panel. Gib deinen Testern die erreichbare IP oder den Hostnamen.
3. Lege neben `compose.yaml` eine `.env` an. Ersetze den Platzhalter durch den kleingeschriebenen Namen deines Repositories.

   ```dotenv
   PLAYTEST_IMAGE=ghcr.io/<owner>/<repo>:playtest
   ```

4. Falls das GHCR-Paket privat ist, melde den Docker-Benutzer auf dem Host einmalig mit `docker login ghcr.io` an. Verwende dafür ein GitHub-Token mit Lesezugriff auf das Paket. Führe die ersten Befehle mit demselben Benutzer aus, der später den Cronjob betreibt.

   ```sh
   cd /opt/godot-playtest
   docker compose pull
   docker compose up -d
   ```

5. Ergänze mit `crontab -e` beim Docker-Benutzer diese Zeile. Sie prüft alle fünf Minuten auf ein aktualisiertes Image. Passe den Projektordner bei Bedarf an.

   ```cron
   */5 * * * * cd /opt/godot-playtest && flock -n .update.lock sh -c 'docker compose pull && docker compose up -d'
   ```

Wenn GHCR kein neues Image hat, bleibt der Container laufen. Bei einem neuen Image startet Compose den Server neu. Dabei werden aktive Verbindungen getrennt und der Spielstand im Arbeitsspeicher wird zurückgesetzt. Die Spieler starten bei inkompatiblen Änderungen ihren Client mit dem neuen Projektstand neu.

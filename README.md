# Chat · Code · Container · Cloud – Startprojekt

Von der Idee zur Cloud-App an einem Nachmittag. Dieses Repository ist die Vorlage für alle Gruppen.

```text
infte-cloud-starter/
├─ app/main.py                    ← wird durch euren LLM-Code ersetzt
├─ app/__init__.py                ← leer lassen
├─ tests/test_app.py              ← wird durch eure LLM-Tests ersetzt
├─ requirements.txt               ← flask, gunicorn (+ was eure App braucht)
├─ pytest.ini                     ← nicht ändern
├─ Dockerfile                     ← nicht ändern
├─ .github/workflows/deploy.yml   ← nicht ändern
├─ setup.sh                       ← Azure-Setup (Cloud Shell, Cloud-Pilot/in)
├─ oidc-fix.sh                    ← Notfallhilfe bei Fehler AADSTS700213
├─ cleanup.sh                     ← alles wieder löschen
├─ fallback/                      ← nur bei gesperrter App-Registrierung
├─ PROMPT.md                      ← Prompt-Vorlage für Gemini oder Claude
└─ README.md                      ← diese Anleitung
```

## Der Weg einer Änderung

```text
Wunsch im Chat → LLM liefert Code → Tester/in prüft → Commit
→ GitHub Actions: Tests → Image bauen → Push in ACR → neue Revision in Container Apps
```

Schlägt ein Test fehl, stoppt die Pipeline – die alte Version läuft weiter.

---

## Schritt 1 – Repo und Azure-Setup (GA 1)

**Reihenfolge wichtig:** zuerst das Repo, dann `setup.sh`. Das Skript braucht das fertige Repo, weil GitHub seit dem 15.07.2026 die festen IDs von Besitzer und Repo in die Anmeldung an Azure schreibt.

1. **Repo-Pilot/in, gleich zu Beginn:** im Template-Repo <https://github.com/mbaenteli-hfict/infte-cloud-starter> **Use this template → Create a new repository**, Name z. B. `dt-app-g07`, Sichtbarkeit **Public**. Die URL des neuen Repos ins Arbeitsdokument eurer Gruppe im Gruppenordner (Google Drive) eintragen.
2. **Cloud-Pilot/in:** [portal.azure.com](https://portal.azure.com) → oben rechts in der blauen Leiste das Symbol **>_** → **Bash**. Beim ersten Start **Kein Speicherkonto erforderlich** wählen, Abonnement **Azure for Students**.
3. In der Cloud Shell das Gruppen-Repo holen und das Skript starten (URL aus Schritt 1; Einfügen mit Strg+Umschalt+V oder Umschalt+Einfg, auf dem Mac Cmd+V):

   ```bash
   git clone https://github.com/<benutzer>/<repo>.git
   cd <repo>
   bash setup.sh
   ```

4. Gruppennummer, Repo-URL und Region eingeben. Nur eine Region wählen, die das Skript als «erlaubt» anzeigt.
5. Die Ausgabe am Schluss (Secrets und Variables) **sofort** ins Arbeitsdokument im Gruppenordner kopieren (die Werte sind keine Passwörter). Die Cloud Shell ohne Speicherkonto löscht `setup-ausgabe.txt` beim Schliessen. Werte verloren? `bash setup.sh` nochmals starten – es legt nichts doppelt an.

## Schritt 2 – Pipeline (GA 2)

1. Im Gruppen-Repo: **Settings → Secrets and variables → Actions**
   - Tab **Secrets**: `AZURE_CLIENT_ID`, `AZURE_TENANT_ID`, `AZURE_SUBSCRIPTION_ID`
   - Tab **Variables**: `ACR_NAME`, `APP_NAME`, `RESOURCE_GROUP`, `ACA_ENV`
2. Code aus dem Chat einfügen – **alle Dateien in einem Commit**:
   - Empfohlen: Im Repo die Taste **.** drücken → github.dev öffnet sich → `app/main.py`, `tests/test_app.py`, `requirements.txt` ersetzen → links **Source Control** → Nachricht → **Commit & Push**.
   - Alternative: jede Datei einzeln mit dem Stift-Symbol bearbeiten. Das ergibt mehrere Läufe; sie laufen nacheinander, der letzte zählt.
3. Tab **Actions** öffnen: Job `test` → Job `deploy`. Grün = getestet, gebaut, gepusht, ausgerollt.
4. Rot? Fehlermeldung kopieren und dem LLM geben (siehe PROMPT.md).

> Der erste Lauf direkt nach «Use this template» testet nur. Deployt wird erst, wenn die Variables gesetzt sind. Danach über **Actions → test-build-deploy → Run workflow** neu starten oder einfach committen.

### `azure/login` meldet AADSTS700213

Die Meldung nennt das Subject, das GitHub geschickt hat (`repo:…:ref:refs/heads/main`). Dieses kopieren und in der Cloud Shell im Repo-Ordner ausführen:

```bash
GRUPPE=07 bash oidc-fix.sh 'repo:benutzer@123/dt-app-g07@456:ref:refs/heads/main'
```

Danach in GitHub den Lauf mit **Re-run all jobs** wiederholen.

## Schritt 3 – App live (GA 3)

1. Azure-Portal → Ressourcengruppe `rg-infte-gXX` → Container App → **Application Url**.
2. Der erste Aufruf dauert 10–20 Sekunden: Bei «Scale to zero» startet der Container erst bei Bedarf.
3. Fehler? Container App → **Revisionen und Replikate** und **Protokolle** ansehen.
4. URL in die Tabelle «URL-Galerie» im Gruppenordner eintragen. Die URL steht auch in der Zusammenfassung des Pipeline-Laufs.

## Schritt 4 – Version 2 (GA 4)

1. Neuen Wunsch an das LLM, z. B. «Füge einen Dark Mode hinzu».
2. Tester/in liest den geänderten Code, dann ein Commit.
3. Footer zeigt die neue Version (kurze Commit-ID).
4. Container App → **Revisionen**: die vorherige Revision ist inaktiv, die neueste hat 100 % Traffic.

## Schritt 5 – Aufräumen (gleicher Tag)

In der Cloud Shell im Repo-Ordner (nach einem Neustart der Cloud Shell zuerst wieder `git clone …` und `cd <repo>`):

```bash
GRUPPE=07 bash cleanup.sh
```

Danach: GitHub-Secrets entfernen, Repo archivieren oder auf privat stellen, am Folgetag prüfen, ob die Ressourcengruppe weg ist.

---

## Lokal testen (optional)

```bash
python -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt pytest
pytest -v
python app/main.py          # → http://localhost:8080
```

## Fallback ohne App-Registrierung

Wenn `setup.sh` meldet, dass App-Registrierungen gesperrt sind:

1. Im Gruppen-Repo `fallback/deploy-acr-only.yml` nach `.github/workflows/deploy.yml` kopieren (Inhalt ersetzen).
2. In GitHub: Secrets `ACR_USERNAME`, `ACR_PASSWORD` (Ausgabe von `az acr credential show -n <ACR_NAME>`), Variable `ACR_NAME`. Das Passwort direkt aus der Cloud Shell in GitHub einfügen – **nie** in den Gruppenordner, den alle Teilnehmenden lesen können.
3. Nach jeder grünen Pipeline in der Cloud Shell im Repo-Ordner: `GRUPPE=07 bash fallback/deploy-cloudshell.sh`

## Regeln

- Keine echten Personendaten, keine Passwörter im Code oder im Chat.
- Keine Datenbank, keine externen API-Schlüssel.
- Kleinste Grösse, minimal 0 Replikate, Budget-Alarm 5 USD.
- In der Cloud kostet nicht das Erstellen, sondern das Vergessen: am selben Tag löschen.

# Prompt-Vorlage

Kopiert den Block unten in Gemini oder Claude. Ersetzt nur den Teil in eckigen Klammern durch eure Idee (3–5 Sätze).

> **Datenschutz:** keine Namen, keine Personendaten, keine Passwörter in den Chat.

```text
Rolle:
Du bist eine erfahrene Python-Entwicklerin und erklärst für Einsteiger.

Aufgabe:
Baue eine kleine Web-App mit Flask: [eure Idee in 3–5 Sätzen].

Rahmen:
- Alles in app/main.py, das Flask-Objekt heisst app.
- Port 8080.
- Die Route /health liefert den Text "ok".
- Keine Datenbank, keine externen API-Schlüssel, Daten nur im Speicher.
- HTML direkt im Code (keine separaten Template-Dateien).
- Zeige die Umgebungsvariable APP_VERSION im Footer an (Standardwert "lokal").
- Nur Python-Standardbibliothek und Flask, keine weiteren Pakete.

Lieferumfang:
1) app/main.py
2) tests/test_app.py mit pytest – mindestens ein Test für / und einer für /health
   (Import: from app.main import app; Testclient: app.test_client())
3) requirements.txt (mindestens flask und gunicorn, ohne feste Versionsnummern)

Ändere das Dockerfile und den Workflow nicht.
Gib jede Datei vollständig in einem eigenen Codeblock aus.
Erkläre danach in 3 Sätzen, was der Code macht.
```

## Warum diese Leitplanken?

| Leitplanke | Grund |
| --- | --- |
| Port 8080 | passt zum Dockerfile und zum Ziel-Port in Azure |
| `/health` liefert "ok" | wird von den Tests geprüft |
| `app/main.py` · `app` | so findet der Startbefehl (`gunicorn app.main:app`) die App |
| `APP_VERSION` | zeigt im Footer, welche Version gerade läuft |
| Daten nur im Speicher | keine Datenbank und keine Schlüssel nötig – aber: Was passiert bei einer neuen Revision? |

Je klarer der Rahmen, desto eher läuft der Code beim ersten Versuch.

## Wenn etwas nicht klappt

Fehlermeldung aus GitHub Actions kopieren und in denselben Chat schreiben:

```text
Dieser Test schlägt fehl:
[Fehlermeldung einfügen]
Korrigiere nur das Nötige und gib die geänderten Dateien vollständig aus.
```

Nach zwei erfolglosen Versuchen: Lehrperson fragen (Fallback-Branch mit fertiger Beispiel-App).

"""Startversion: eine lauffähige «Hallo Welt»-App.

Diese Datei wird in Gruppenarbeit 2 durch den Code aus dem Chat ersetzt.
Fixe Leitplanken (nicht ändern, sonst scheitern Test oder Deployment):
  - Das Flask-Objekt heisst ``app``.
  - Die Route ``/health`` liefert "ok".
  - Die App läuft auf Port 8080 (gunicorn im Dockerfile).
  - Die Umgebungsvariable APP_VERSION wird im Footer angezeigt.
"""

import os

from flask import Flask

app = Flask(__name__)

PAGE = """<!doctype html>
<html lang="de">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>Hallo Welt aus dem Container</title>
  <style>
    body {{ font-family: Verdana, sans-serif; margin: 0; background: #f2f2f2; color: #262626; }}
    main {{ max-width: 640px; margin: 4rem auto; background: #fff; padding: 2rem; }}
    h1 {{ color: #00386f; }}
    footer {{ text-align: center; color: #5f5f5f; font-size: 0.8rem; margin-top: 2rem; }}
  </style>
</head>
<body>
  <main>
    <h1>Hallo Welt aus dem Container</h1>
    <p>Diese App läuft in Azure Container Apps. Ersetzt sie durch eure eigene Idee.</p>
  </main>
  <footer>Version {version}</footer>
</body>
</html>"""


@app.get("/")
def index():
    return PAGE.format(version=os.environ.get("APP_VERSION", "lokal"))


@app.get("/health")
def health():
    return "ok"


if __name__ == "__main__":
    # Nur für lokale Tests; im Container startet gunicorn die App.
    app.run(host="0.0.0.0", port=8080)

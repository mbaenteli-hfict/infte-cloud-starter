"""Fallback-Beispiel-App: Fachbegriff-Quiz zu Cloud-Begriffen.

Für den Branch «fallback»: Gruppen, deren LLM-Code nach zwei Versuchen nicht läuft,
übernehmen diese Datei und die passenden Tests. Erfüllt alle Leitplanken der Prompt-Vorlage:
Flask-Objekt ``app``, Port 8080, ``/health`` liefert "ok", APP_VERSION im Footer,
keine Datenbank, keine externen Schlüssel, Daten nur im Speicher.
"""

import os
from html import escape

from flask import Flask, request

app = Flask(__name__)

QUESTIONS = [
    {
        "frage": "Was ist ein Container-Image?",
        "optionen": [
            "Ein Screenshot der laufenden App",
            "Ein fertig gepacktes Paket aus App und allem, was sie braucht",
            "Eine virtuelle Festplatte für Windows",
        ],
        "richtig": 1,
        "erklaerung": "Das Image ist das tiefgekühlte Fertiggericht; der Container ist das aufgewärmte Gericht.",
    },
    {
        "frage": "Wofür steht CI/CD?",
        "optionen": [
            "Continuous Integration / Continuous Delivery",
            "Cloud Infrastructure / Cloud Deployment",
            "Container Image / Container Daemon",
        ],
        "richtig": 0,
        "erklaerung": "Code wird laufend zusammengeführt, getestet und automatisch ausgeliefert.",
    },
    {
        "frage": "Was passiert, wenn in der Pipeline ein Test fehlschlägt?",
        "optionen": [
            "Die neue Version wird trotzdem ausgerollt",
            "Die App wird gelöscht",
            "Die Pipeline stoppt und die alte Version läuft weiter",
        ],
        "richtig": 2,
        "erklaerung": "needs: test sorgt dafür, dass ohne grüne Tests nichts ausgeliefert wird.",
    },
    {
        "frage": "Was ist eine Registry wie die Azure Container Registry?",
        "optionen": [
            "Ein Lager für Images",
            "Ein Verzeichnis aller Azure-Kunden",
            "Ein Tool zum Schreiben von Code",
        ],
        "richtig": 0,
        "erklaerung": "In der Küchen-Merkhilfe ist die Registry der Tiefkühlschrank.",
    },
    {
        "frage": "Was bedeutet «Scale to zero»?",
        "optionen": [
            "Die App wird nach dem Event automatisch gelöscht",
            "Ohne Besucher läuft kein Container – und es fallen keine Rechenkosten an",
            "Die App hat keine Fehler",
        ],
        "richtig": 1,
        "erklaerung": "Der erste Aufruf dauert dafür etwas länger (Kaltstart).",
    },
]

# Zähler nur im Speicher – geht bei einer neuen Revision verloren (12-Factor, Faktor VI).
STATS = {"runden": 0}

STYLE = """
body { font-family: Verdana, sans-serif; margin: 0; background: #f2f2f2; color: #262626; }
main { max-width: 720px; margin: 2rem auto; background: #fff; padding: 2rem; }
h1 { color: #00386f; margin-top: 0; }
fieldset { border: 0; border-left: 4px solid #ea912e; margin: 0 0 1.25rem; padding: 0 0 0 1rem; }
legend { font-weight: bold; color: #00386f; margin-bottom: .5rem; }
label { display: block; margin: .25rem 0; }
button, a.btn { background: #00386f; color: #fff; border: 0; padding: .6rem 1.2rem;
                font: inherit; cursor: pointer; text-decoration: none; display: inline-block; }
.ok { color: #2e7d32; } .falsch { color: #c62828; }
.erkl { color: #5f5f5f; font-size: .9rem; }
footer { text-align: center; color: #5f5f5f; font-size: .8rem; margin: 1rem 0 2rem; }
"""


def page(body: str) -> str:
    version = escape(os.environ.get("APP_VERSION", "lokal"))
    return f"""<!doctype html>
<html lang="de">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>Cloud-Fachbegriff-Quiz</title>
  <style>{STYLE}</style>
</head>
<body>
  <main>{body}</main>
  <footer>Version {version} · Gespielte Runden seit dem letzten Start: {STATS["runden"]}</footer>
</body>
</html>"""


def score(answers: dict) -> int:
    """Zählt die richtigen Antworten. answers: {"q0": "1", ...}"""
    points = 0
    for i, q in enumerate(QUESTIONS):
        if answers.get(f"q{i}") == str(q["richtig"]):
            points += 1
    return points


@app.get("/")
def index():
    parts = ["<h1>Cloud-Fachbegriff-Quiz</h1>", "<p>Fünf Fragen zu den Begriffen von heute.</p>",
             '<form method="post" action="/auswerten">']
    for i, q in enumerate(QUESTIONS):
        parts.append(f"<fieldset><legend>{i + 1}. {escape(q['frage'])}</legend>")
        for j, opt in enumerate(q["optionen"]):
            parts.append(f'<label><input type="radio" name="q{i}" value="{j}" required> {escape(opt)}</label>')
        parts.append("</fieldset>")
    parts.append("<button type=\"submit\">Auswerten</button></form>")
    return page("".join(parts))


@app.post("/auswerten")
def auswerten():
    answers = request.form.to_dict()
    points = score(answers)
    STATS["runden"] += 1
    parts = [f"<h1>{points} von {len(QUESTIONS)} richtig</h1>"]
    for i, q in enumerate(QUESTIONS):
        richtig = answers.get(f"q{i}") == str(q["richtig"])
        css, mark = ("ok", "✓") if richtig else ("falsch", "✗")
        parts.append(f"<p class=\"{css}\"><strong>{mark} {escape(q['frage'])}</strong><br>"
                     f"Richtig: {escape(q['optionen'][q['richtig']])}<br>"
                     f"<span class=\"erkl\">{escape(q['erklaerung'])}</span></p>")
    parts.append('<a class="btn" href="/">Nochmals spielen</a>')
    return page("".join(parts))


@app.get("/health")
def health():
    return "ok"


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=8080)

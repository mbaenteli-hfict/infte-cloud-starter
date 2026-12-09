"""Minimale Tests: Sie prüfen, was Azure Container Apps zum Betrieb braucht.

Die Gruppen ersetzen diese Datei durch die Tests aus dem Chat.
Die beiden Tests unten müssen dabei erhalten bleiben (oder gleichwertig ersetzt werden).
"""

from app.main import app


def test_health():
    r = app.test_client().get("/health")
    assert r.status_code == 200
    assert r.get_data(as_text=True).strip() == "ok"


def test_start_page():
    r = app.test_client().get("/")
    assert r.status_code == 200

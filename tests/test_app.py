from app.main import QUESTIONS, app, score


def test_health():
    r = app.test_client().get("/health")
    assert r.status_code == 200
    assert r.get_data(as_text=True).strip() == "ok"


def test_start_page():
    r = app.test_client().get("/")
    assert r.status_code == 200
    assert "Cloud-Fachbegriff-Quiz" in r.get_data(as_text=True)


def test_alle_richtig():
    answers = {f"q{i}": str(q["richtig"]) for i, q in enumerate(QUESTIONS)}
    assert score(answers) == len(QUESTIONS)


def test_auswertung_zeigt_punkte():
    answers = {f"q{i}": "0" for i in range(len(QUESTIONS))}
    r = app.test_client().post("/auswerten", data=answers)
    assert r.status_code == 200
    assert f"von {len(QUESTIONS)} richtig" in r.get_data(as_text=True)


def test_version_im_footer(monkeypatch):
    monkeypatch.setenv("APP_VERSION", "abc1234")
    r = app.test_client().get("/")
    assert "Version abc1234" in r.get_data(as_text=True)

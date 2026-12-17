from fastapi.testclient import TestClient
import pytest

from src import main
from src.config import Settings, load_settings
from src.db import _build_conn_kwargs

client = TestClient(main.app)


def test_root_returns_metadata(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setenv("APP_ENV", "staging")
    monkeypatch.setenv("GIT_SHA", "abc1234")

    resp = client.get("/")
    assert resp.status_code == 200
    assert resp.json() == {
        "service": "ecs-devops-api",
        "environment": "staging",
        "version": "abc1234",
    }


def test_health_ok(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setenv("APP_ENV", "staging")
    monkeypatch.setenv("GIT_SHA", "abc1234")
    monkeypatch.setattr(main, "check_database", lambda _settings: {"status": "ok"})

    resp = client.get("/health")
    assert resp.status_code == 200
    assert resp.json() == {
        "status": "ok",
        "database": "ok",
        "environment": "staging",
        "version": "abc1234",
    }


def test_health_returns_503_when_db_fails(monkeypatch: pytest.MonkeyPatch) -> None:
    def fail(_settings: Settings) -> dict[str, str]:
        raise RuntimeError("connection refused")

    monkeypatch.setattr(main, "check_database", fail)

    resp = client.get("/health")
    assert resp.status_code == 503
    body = resp.json()
    assert body["status"] == "degraded"
    assert body["database"] == "unavailable"


def test_conn_kwargs_defaults_to_tls(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.delenv("DATABASE_URL", raising=False)
    monkeypatch.setenv("DB_HOST", "rds.internal")
    monkeypatch.setenv("DB_USER", "appuser")
    monkeypatch.setenv("DB_PASSWORD", "secret")
    monkeypatch.setenv("DB_SSLROOTCERT", "/etc/ssl/certs/rds-global-bundle.pem")

    settings = load_settings()
    kwargs = _build_conn_kwargs(settings)

    assert kwargs["host"] == "rds.internal"
    assert kwargs["sslmode"] == "require"
    assert kwargs["sslrootcert"] == "/etc/ssl/certs/rds-global-bundle.pem"


def test_conn_kwargs_requires_host_or_url(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.delenv("DATABASE_URL", raising=False)
    monkeypatch.delenv("DB_HOST", raising=False)

    settings = load_settings()
    with pytest.raises(ValueError):
        _build_conn_kwargs(settings)

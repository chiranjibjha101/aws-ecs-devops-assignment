import os
from fastapi.testclient import TestClient
import pytest

from src.config import load_settings
from src.db import check_database
from src.main import app


def _has_db_config() -> bool:
    return bool(os.getenv("DATABASE_URL") or os.getenv("DB_HOST"))


@pytest.mark.skipif(
    not _has_db_config() and os.getenv("REQUIRE_INTEGRATION") != "1",
    reason="Set DATABASE_URL or DB_HOST to run database integration tests",
)
def test_health_against_real_postgres() -> None:
    settings = load_settings()
    assert check_database(settings) == {"status": "ok"}

    client = TestClient(app)
    resp = client.get("/health")
    assert resp.status_code == 200
    assert resp.json()["database"] == "ok"

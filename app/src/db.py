from typing import Any
import psycopg

from src.config import Settings


def _build_conn_kwargs(settings: Settings) -> dict[str, Any]:
    kwargs: dict[str, Any] = {
        "connect_timeout": settings.db_connect_timeout,
    }
    if settings.db_sslmode:
        kwargs["sslmode"] = settings.db_sslmode
    if settings.db_sslrootcert:
        kwargs["sslrootcert"] = settings.db_sslrootcert

    if settings.database_url:
        kwargs["conninfo"] = settings.database_url
        return kwargs

    if not settings.db_host:
        raise ValueError("Database host is not configured (set DATABASE_URL or DB_HOST)")

    kwargs.update(
        {
            "host": settings.db_host,
            "port": settings.db_port,
            "dbname": settings.db_name,
            "user": settings.db_user,
            "password": settings.db_password,
        }
    )
    return kwargs


def check_database(settings: Settings) -> dict[str, Any]:
    conn_kwargs = _build_conn_kwargs(settings)
    with psycopg.connect(**conn_kwargs) as conn:
        with conn.cursor() as cur:
            cur.execute("SELECT 1")
            cur.fetchone()
    return {"status": "ok"}

from dataclasses import dataclass
import os

## Test deploy
@dataclass(frozen=True)
class Settings:
    app_env: str
    git_sha: str
    database_url: str | None
    db_host: str | None
    db_port: int
    db_name: str
    db_user: str
    db_password: str
    db_sslmode: str
    db_sslrootcert: str | None
    db_connect_timeout: int


def load_settings() -> Settings:
    return Settings(
        app_env=os.getenv("APP_ENV", "local"),
        git_sha=os.getenv("GIT_SHA", "dev"),
        database_url=os.getenv("DATABASE_URL") or None,
        db_host=os.getenv("DB_HOST") or None,
        db_port=int(os.getenv("DB_PORT", "5432")),
        db_name=os.getenv("DB_NAME", "appdb"),
        db_user=os.getenv("DB_USER", "postgres"),
        db_password=os.getenv("DB_PASSWORD", ""),
        db_sslmode=os.getenv("DB_SSLMODE", "require"),
        db_sslrootcert=os.getenv("DB_SSLROOTCERT") or None,
        db_connect_timeout=int(os.getenv("DB_CONNECT_TIMEOUT", "3")),
    )

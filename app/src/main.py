import json
import logging
import time
from fastapi import FastAPI, Request, Response, status
from fastapi.responses import JSONResponse

from src.config import load_settings
from src.db import check_database

logging.basicConfig(level=logging.INFO, format="%(message)s")
logger = logging.getLogger("api")

app = FastAPI(title="ecs-devops-api", version="0.1.0")


@app.middleware("http")
async def log_requests(request: Request, call_next) -> Response:
    start = time.perf_counter()
    response = await call_next(request)
    elapsed_ms = round((time.perf_counter() - start) * 1000, 2)
    logger.info(
        json.dumps(
            {
                "method": request.method,
                "path": request.url.path,
                "status": response.status_code,
                "duration_ms": elapsed_ms,
            }
        )
    )
    return response


@app.get("/")
def root() -> dict[str, str]:
    settings = load_settings()
    return {
        "service": "ecs-devops-api",
        "environment": settings.app_env,
        "version": settings.git_sha,
    }


@app.get("/health")
def health() -> JSONResponse:
    settings = load_settings()
    try:
        check_database(settings)
        return JSONResponse(
            status_code=status.HTTP_200_OK,
            content={
                "status": "ok",
                "database": "ok",
                "environment": settings.app_env,
                "version": settings.git_sha,
            },
        )
    except Exception as exc:
        logger.warning(json.dumps({"event": "healthcheck_failed", "error": str(exc)}))
        return JSONResponse(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            content={
                "status": "degraded",
                "database": "unavailable",
                "environment": settings.app_env,
                "version": settings.git_sha,
            },
        )

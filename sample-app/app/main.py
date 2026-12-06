"""Foundational FastAPI sample application for CI/CD pipeline verification."""

import json
import logging
import os
from datetime import UTC, datetime

from fastapi import FastAPI

APP_NAME = os.getenv("APP_NAME", "fastapi-demo")
APP_VERSION = os.getenv("APP_VERSION", "1.0.0")
APP_ENV = os.getenv("APP_ENV", "development")


class JsonFormatter(logging.Formatter):
    """Formats log records as single-line JSON for container stdout."""

    def format(self, record: logging.LogRecord) -> str:
        payload = {
            "timestamp": datetime.now(UTC).isoformat(),
            "level": record.levelname,
            "service": APP_NAME,
            "environment": APP_ENV,
            "message": record.getMessage(),
        }
        return json.dumps(payload, ensure_ascii=False)


def configure_logging() -> logging.Logger:
    logger = logging.getLogger(APP_NAME)
    if not logger.handlers:
        handler = logging.StreamHandler()
        handler.setFormatter(JsonFormatter())
        logger.addHandler(handler)
    logger.setLevel(logging.INFO)
    logger.propagate = False
    return logger


logger = configure_logging()
app = FastAPI(title=APP_NAME, version=APP_VERSION)


@app.get("/")
def read_root() -> dict[str, str]:
    logger.info("Root endpoint requested")
    return {
        "service": APP_NAME,
        "version": APP_VERSION,
        "environment": APP_ENV,
        "status": "running",
    }


@app.get("/health")
def health() -> dict[str, str]:
    return {
        "status": "ok",
        "service": APP_NAME,
        "version": APP_VERSION,
    }


@app.get("/health/live")
def health_live() -> dict[str, str]:
    return {"status": "alive"}


@app.get("/health/ready")
def health_ready() -> dict[str, str]:
    return {"status": "ready"}

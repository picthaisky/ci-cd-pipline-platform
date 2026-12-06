# ==============================================================================
# Multi-stage Hardened Dockerfile for FastAPI Sample Application
# Stages:
#   builder -> installs production dependencies into /opt/venv
#   test    -> runs ruff + pytest during CI (no host bind mount needed)
#   runtime -> minimal non-root image (copies ONLY /opt/venv from builder + app/)
# ==============================================================================

FROM python:3.12-slim AS builder

WORKDIR /build

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1

RUN python -m venv /opt/venv
ENV PATH="/opt/venv/bin:$PATH"

COPY requirements.txt .
RUN pip install --upgrade pip && pip install -r requirements.txt

# ------------------------------------------------------------------------------
FROM builder AS test

WORKDIR /test

COPY requirements.txt requirements-dev.txt pyproject.toml ./
RUN pip install -r requirements-dev.txt

COPY app/ ./app/
COPY tests/ ./tests/

RUN ruff check app tests && pytest -q

# ------------------------------------------------------------------------------
FROM python:3.12-slim AS runtime

WORKDIR /app

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PATH="/opt/venv/bin:$PATH" \
    APP_NAME=fastapi-demo \
    APP_VERSION=1.0.0 \
    APP_ENV=production

RUN groupadd --gid 1001 appuser && \
    useradd --uid 1001 --gid 1001 --shell /usr/sbin/nologin --create-home appuser

COPY --from=builder /opt/venv /opt/venv
COPY --chown=1001:1001 app/ ./app/

USER 1001:1001

EXPOSE 8000

HEALTHCHECK --interval=20s --timeout=5s --retries=3 --start-period=10s \
  CMD ["python", "-c", "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8000/health', timeout=3)"]

CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]

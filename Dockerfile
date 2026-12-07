FROM ghcr.io/astral-sh/uv:0.13.13@sha256:b22461f453ec935bce4a4c3f81f6a0b108868936a28d19ba268187a561bb27af AS uv

FROM python:3.13.17-alpine3.23@sha256:df8241c52fff8aefebb789ce9e140fb20e9f1f1ff9e5bca28b2064831eb6ff04 AS builder

COPY --from=uv /uv /usr/local/bin/uv
WORKDIR /app

ENV UV_COMPILE_BYTECODE=1 \
    UV_LINK_MODE=copy \
    UV_NO_CACHE=1 \
    UV_PYTHON_DOWNLOADS=never

COPY pyproject.toml uv.lock README.md LICENSE ./
COPY src/ ./src/

RUN uv sync --frozen --no-dev --no-editable

FROM python:3.13.17-alpine3.23@sha256:df8241c52fff8aefebb789ce9e140fb20e9f1f1ff9e5bca28b2064831eb6ff04 AS runtime

LABEL org.opencontainers.image.source="https://github.com/s-block/browser-use-mcp" \
      org.opencontainers.image.licenses="MIT" \
      org.opencontainers.image.version="0.1.0"

WORKDIR /app
COPY --from=builder --chown=10001:10001 /app/.venv /app/.venv

# Keep package installers in the builder.
RUN python -m pip uninstall --yes pip \
    && python -c "import ensurepip, shutil; from pathlib import Path; shutil.rmtree(Path(ensurepip.__file__).parent)" \
    && mkdir -m 0700 /data && chown 10001:10001 /data

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    BROWSER_USE_MCP_STATE_DIR=/data

EXPOSE 8000
VOLUME ["/data"]

HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
    CMD ["/app/.venv/bin/python", "-c", "import os, urllib.request; transport = os.environ.get('BROWSER_USE_MCP_TRANSPORT', 'http').strip().lower(); port = os.environ.get('BROWSER_USE_MCP_PORT', '8000'); transport == 'stdio' or urllib.request.urlopen(f'http://127.0.0.1:{port}/healthz', timeout=2).read()"]

USER 10001:10001

CMD ["/app/.venv/bin/browser-use-mcp"]

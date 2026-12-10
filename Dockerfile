# syntax=docker/dockerfile:1

# Tautulli on the shared Alpine base, rootless from the first process. Tautulli
# vendors its pure-Python dependencies in lib/; the only compiled requirement
# (cryptography) comes from upstream's own baseimage requirements file and is
# installed into a venv in a build stage so the runtime image has no toolchain.
# pip is removed from the venv after the install: nothing uses it at runtime and
# its vendored libraries (urllib3, msgpack, setuptools) only add scanner findings.
FROM ghcr.io/rake-pro/alpine-base:1.0@sha256:8e660bf9e35e5c3804ec5bac269a6cb33450d44c7643f531528fa5e2dc8c87db AS build
ARG VERSION="2.19.2"
ARG TAUTULLI_COMMIT="1034216173d973d1a5e7afc251097037479eef3a"
ARG TAUTULLI_SHA256="8542860832950db6bb0c6aaf27cc2a60b50c483b78da11389fed1fb9eafa0bc1"
ARG REQUIREMENTS_COMMIT="4a4292df4c9d7ce2d7804fddb624371d47d27270"
ARG REQUIREMENTS_SHA256="c53fc70b31d877ff9d9d95a2366021337e4b2df6b5ee8ce16e0656ec35d90bf6"
RUN apk add --no-cache curl python3 py3-pip \
    && python3 -m venv /opt/venv \
    && curl -fsSL -o /tmp/requirements.txt \
        "https://raw.githubusercontent.com/Tautulli/tautulli-baseimage/${REQUIREMENTS_COMMIT}/requirements.txt" \
    && echo "${REQUIREMENTS_SHA256}  /tmp/requirements.txt" | sha256sum -c - \
    && /opt/venv/bin/pip install --no-cache-dir --only-binary=:all: -r /tmp/requirements.txt \
    && rm -rf /opt/venv/bin/pip* /opt/venv/lib/python3*/site-packages/pip /opt/venv/lib/python3*/site-packages/pip-*.dist-info \
    && mkdir -p /out \
    && curl -fsSL -o /tmp/app.tgz "https://github.com/Tautulli/Tautulli/archive/${TAUTULLI_COMMIT}.tar.gz" \
    && echo "${TAUTULLI_SHA256}  /tmp/app.tgz" | sha256sum -c - \
    && tar -xzf /tmp/app.tgz -C /out --strip-components=1 \
    && printf 'v%s\n' "${VERSION}" > /out/version.txt \
    && printf 'master\n' > /out/branch.txt \
    && rm -rf /tmp/app.tgz /tmp/requirements.txt \
    && chmod -R u=rwX,go=rX /out /opt/venv

FROM ghcr.io/rake-pro/alpine-base:1.0@sha256:8e660bf9e35e5c3804ec5bac269a6cb33450d44c7643f531528fa5e2dc8c87db
ARG VERSION
LABEL org.opencontainers.image.source="https://github.com/Rake-Pro/tautulli" \
      org.opencontainers.image.version="${VERSION}"

ENV HOME="/config" \
    TAUTULLI_DOCKER="True" \
    PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

RUN apk add --no-cache python3

COPY --from=build /opt/venv /opt/venv
COPY --from=build /out /app
COPY --chmod=0755 entrypoint.sh /entrypoint.sh

USER 65534:65534
WORKDIR /config
VOLUME ["/config"]
EXPOSE 8181

ENTRYPOINT ["/usr/bin/catatonit", "--", "/entrypoint.sh"]

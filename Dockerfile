# syntax=docker/dockerfile:1
#
# dmrlink3 bridge image (single process: bridge.py IPSC conference bridge)
#
# Base image choice: python:3.12-alpine
#   - Current official Python 3.12 image on latest Alpine (tracked by upstream),
#     tiny footprint, no compilers/build tools in the final layer.
#   - All runtime dependencies have musl wheels, so no gcc/musl-dev is needed.
#   - pip is removed after installation to shrink the image and attack surface.
#   - Runs as non-root dmruser (uid:gid 100:101), matching the legacy image.

FROM python:3.12-alpine

ARG PIP_INDEX_URL=https://pypi.org/simple
ARG VERSION=dev
ARG REVISION=unknown

ENV PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1 \
    PIP_INDEX_URL=${PIP_INDEX_URL} \
    LANG=C.UTF-8

# Runtime dependency only (pin exact version for reproducible builds).
# /home/dmruser and /var/log/dmrlink3 are writable so the legacy LOG_FILE
# (/home/dmruser/dmrlink.log) and the sample config (/var/log/dmrlink3/...)
# both work: log.py's dictConfig instantiates every handler it defines,
# even if LOG_HANDLERS does not use the file handler.
RUN pip install --no-cache-dir "dmr-utils3==0.1.31" \
 && python -m pip uninstall -y pip \
 && rm -rf /root/.cache /usr/local/lib/python3.12/site-packages/pip* /usr/local/bin/pip* \
 && addgroup -g 101 -S dmruser \
 && adduser -u 100 -G dmruser -h /home/dmruser -D -s /sbin/nologin dmruser \
 && mkdir -p /opt/dmrlink/confbridge /var/log/dmrlink3 \
 && chown -R dmruser:dmruser /opt/dmrlink /var/log/dmrlink3 /home/dmruser

WORKDIR /opt/dmrlink/confbridge

COPY --chown=dmruser:dmruser bridge.py config.py const.py dmrlink.py log.py trunk.py ./
COPY --chown=dmruser:dmruser bridge_rules_SAMPLE.py dmrlink-SAMPLE.cfg ./

LABEL org.opencontainers.image.title="dmrlink3-bridge" \
      org.opencontainers.image.description="DMRlink3 IPSC conference bridge (Python 3 / asyncio)" \
      org.opencontainers.image.source="https://github.com/Prondtoo/dmrlink3" \
      org.opencontainers.image.version="${VERSION}" \
      org.opencontainers.image.revision="${REVISION}" \
      org.opencontainers.image.licenses="GPL-3.0-or-later"

USER dmruser

# CMD (not ENTRYPOINT) keeps default behaviour identical to the legacy image
# while still allowing `docker run <image> sh` for troubleshooting.
# -b points at the legacy rule filename so confbridge_rules.py needs no rename.
CMD ["python", "/opt/dmrlink/confbridge/bridge.py", \
     "-c", "/opt/dmrlink/confbridge/dmrlink.cfg", \
     "-b", "/opt/dmrlink/confbridge/confbridge_rules.py"]

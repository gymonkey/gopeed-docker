#!/bin/sh
# 与上游 GopeedLab/gopeed 仓库根目录的 entrypoint.sh 保持一致
chown -R ${PUID}:${PGID} /app

umask ${UMASK}

exec su-exec ${PUID}:${PGID} ./gopeed "$@"

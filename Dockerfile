# syntax=docker/dockerfile:1
# Gopeed 服务端镜像 —— 基于官方预编译产物，不做源码编译
# 构建上下文需包含：
#   ./gopeed          官方 gopeed-web-<ver>-linux-amd64.zip 里解出的二进制（含内嵌 Web UI）
#   ./entrypoint.sh   上游的启动脚本（chown + umask + su-exec 降权）
#
# 本地构建：
#   curl -fsSL -o gopeed.zip \
#     https://github.com/GopeedLab/gopeed/releases/download/v2.0.0/gopeed-web-v2.0.0-linux-amd64.zip
#   python3 -c "import zipfile;zipfile.ZipFile('gopeed.zip').extractall('.')"
#   cp gopeed-web-v2.0.0-linux-amd64/gopeed . && docker build -t gopeed:v2.0.0 .

ARG RUNTIME_IMAGE=alpine:3.23

FROM ${RUNTIME_IMAGE}
LABEL org.opencontainers.image.title="gopeed" \
      org.opencontainers.image.description="Gopeed server (prebuilt web build + download engine)" \
      org.opencontainers.image.source="https://github.com/GopeedLab/gopeed" \
      org.opencontainers.image.licenses="GPL-3.0" \
      org.opencontainers.image.base.name="alpine:3.23"
WORKDIR /app
COPY gopeed ./gopeed
COPY entrypoint.sh ./entrypoint.sh
RUN apk add --no-cache su-exec ca-certificates tzdata && \
    chmod 0755 ./gopeed ./entrypoint.sh
VOLUME ["/app/storage"]
ENV PUID=1000 \
    PGID=1000 \
    UMASK=022
EXPOSE 9999
ENTRYPOINT ["./entrypoint.sh"]

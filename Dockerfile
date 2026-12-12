# syntax=docker/dockerfile:1
# Gopeed 服务端镜像（基于上游 GopeedLab/gopeed 官方 Dockerfile 改写）
# 构建上下文需为上游源码目录（CI 中由 workflow 克隆到 ./src）
# 用法：docker build --build-arg VERSION=v2.0.0 -t gopeed:v2.0.0 ./src -f Dockerfile

ARG GO_IMAGE=golang:1.27.4-alpine3.23
ARG RUNTIME_IMAGE=alpine:3.23

FROM ${GO_IMAGE} AS build
WORKDIR /app
COPY ./go.mod ./go.sum ./
RUN go mod download
COPY . .
ARG VERSION=dev
ENV CGO_ENABLED=0
RUN go build -tags nosqlite,web \
      -ldflags="-s -w \
        -X github.com/GopeedLab/gopeed/pkg/base.Version=${VERSION} \
        -X github.com/GopeedLab/gopeed/pkg/base.InDocker=true" \
      -o dist/gopeed github.com/GopeedLab/gopeed/cmd/web

FROM ${RUNTIME_IMAGE}
LABEL org.opencontainers.image.title="gopeed" \
      org.opencontainers.image.description="Gopeed server (web UI + download engine)" \
      org.opencontainers.image.source="https://github.com/GopeedLab/gopeed" \
      org.opencontainers.image.licenses="GPL-3.0" \
      org.opencontainers.image.base.name="alpine:3.23"
WORKDIR /app
COPY --from=build /app/dist/gopeed ./gopeed
COPY entrypoint.sh ./entrypoint.sh
RUN apk update && \
    apk add --no-cache su-exec ca-certificates tzdata && \
    chmod +x ./entrypoint.sh && \
    rm -rf /var/cache/apk/*
VOLUME ["/app/storage"]
ENV PUID=1000 \
    PGID=1000 \
    UMASK=022
EXPOSE 9999
ENTRYPOINT ["./entrypoint.sh"]

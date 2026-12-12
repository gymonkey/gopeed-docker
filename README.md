# gopeed-docker

自建 [Gopeed](https://gopeed.com/) 服务端镜像：用 GitHub Actions 从上游源码构建，推到 GHCR，供 k0s 集群拉取。

## 为什么自建

- Docker Hub 上 `liwei2633/gopeed:v2.0.0` 的一层在本地解包时报 `gzip: invalid checksum`，pull 无法完成（两个不同镜像源复现同一层 digest，说明是层本身的问题，不是传输损坏）。
- 自建可以固定上游 commit、记录构建产物、随时复现。

## 构建逻辑（与上游官方 Dockerfile 一致）

1. **先构建 Web UI**：`cmd/web/main.go` 里有 `//go:embed dist/*`，源码仓库不含该目录，
   必须先在 `ui/flutter` 用 Flutter 构建：`flutter build web --release`，产物拷到 `cmd/web/dist/`。
   （上游 CI 用的 Flutter 版本是 3.41.6）
2. `golang:1.27.4-alpine3.23` 里 `go mod download` 后编译：
   `go build -tags nosqlite,web -o dist/gopeed github.com/GopeedLab/gopeed/cmd/web`
   并通过 `-ldflags` 注入 `Version` 与 `InDocker=true`。
3. `alpine:3.23` 运行层，装 `su-exec`、`ca-certificates`、`tzdata`，暴露 `9999`。
4. `entrypoint.sh` 直接用上游仓库里的那份（`chown` + `umask` + `su-exec` 降权），本仓库不复制，避免与上游漂移。

## 目录

```
.
├── Dockerfile                 构建定义（上下文需为上游源码目录）
├── .github/workflows/build.yml  CI：克隆上游 → buildx 构建 → 推送 GHCR
├── deploy/gopeed.yaml          k0s 部署清单（Deployment/Service/HTTPRoute）
└── README.md
```

## CI 行为

- 触发：push 到 `main`、打 `v*` tag、或手动 `workflow_dispatch`（可指定上游 ref）。
- 上游 ref 默认 `v2.0.0`（commit `80049500b27232b39574ff95db58e17186cfaec4`）。
- 产物标签：`latest`、`<上游 ref>`、`sha-<本仓库提交>`，平台 `linux/amd64`。
- 使用内置 `GITHUB_TOKEN`（`packages: write`）推 GHCR，无需额外 Secret。

## 本地构建

```bash
git clone --depth 1 --branch v2.0.0 https://github.com/GopeedLab/gopeed src
docker build --build-arg VERSION=v2.0.0 -f Dockerfile -t gopeed:v2.0.0 ./src
```

## 部署

```bash
kubectl apply -f deploy/gopeed.yaml
```

- 访问：`https://gopeed.lmxkh.win:8443/`（HTTP 为 `:8000`）
- 下载目录：宿主 `/home/gymonkey/gopeed/Downloads`
- 状态目录：宿主 `/home/gymonkey/gopeed/storage`
- 端口：容器内 `9999`，只通过 Service 暴露；**不使用 hostPort、不改动 traefik 的 8000/8443**

## 说明

- 上游 Gopeed 采用 GPL-3.0，本仓库仅提供构建封装，二进制版权归上游作者。
- GHCR 包默认私有；若集群拉取，需要把包设为 public 或配置 `imagePullSecret`。

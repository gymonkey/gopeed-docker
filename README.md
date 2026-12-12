# gopeed-docker

自建 [Gopeed](https://gopeed.com/) 服务端镜像：用 GitHub Actions 取**官方预编译产物**打成镜像，推到 GHCR，供 k0s 集群拉取。

## 为什么自建

- Docker Hub 上 `liwei2633/gopeed:v2.0.0` 的一层在本地解包时报 `gzip: invalid checksum`，pull 无法完成（两个不同镜像源复现同一层 digest，说明层本身有问题，不是传输损坏）。
- 自建可以固定上游版本、记录二进制 sha256、随时复现。

## 构建逻辑（不做源码编译）

1. **取官方预编译包**：`gopeed-web-<ver>-linux-amd64.zip`
   （来自 `https://github.com/GopeedLab/gopeed/releases/download/<ver>/`）。
   包内只有一个 `gopeed` 二进制（约 117 MB，Web UI 已内嵌），这就是 web/server 版。
2. **`alpine:3.23` 运行层**：`COPY` 二进制 + `entrypoint.sh`，装 `su-exec`、`ca-certificates`、`tzdata`，暴露 `9999`。
3. **`entrypoint.sh`**：沿用上游仓库根目录那份（`chown -R` + `umask` + `su-exec` 降权），随仓库一起提交。

> 关于为什么不再从源码编译：`cmd/web/main.go` 有 `//go:embed dist/*`，而 `dist/` 不在源码仓库里，
> 必须先用 Flutter 构建 Web UI 才能编译（上游 CI 用 Flutter 3.41.6）。官方正好提供了预编译的 web 版，
> 直接用它更简单也更贴近上游发布物。

## 目录

```
.
├── Dockerfile                 构建定义（上下文为仓库根目录）
├── entrypoint.sh              上游启动脚本
├── .github/workflows/build.yml  CI：下载预编译包 → buildx 构建 → 推送 GHCR
├── deploy/gopeed.yaml          k0s 部署清单（Deployment/Service/HTTPRoute）
└── README.md
```

## CI 行为

- 触发：push 到 `main`、打 `v*` tag、或手动 `workflow_dispatch`（可指定上游版本）。
- 版本默认 `v2.0.0`；镜像标签 `latest`、`<版本>`，平台 `linux/amd64`。
- 构建时记录二进制 `sha256` 写进镜像 label `gopeed.binary.sha256`，便于核对。
- 使用内置 `GITHUB_TOKEN`（`packages: write`）推 GHCR，无需额外 Secret。

## 本地构建

```bash
curl -fsSL -o gopeed.zip \
  https://github.com/GopeedLab/gopeed/releases/download/v2.0.0/gopeed-web-v2.0.0-linux-amd64.zip
unzip -j gopeed.zip '*/gopeed' -d .
chmod +x gopeed
docker build -t gopeed:v2.0.0 .
```

## 部署

```bash
kubectl apply -f deploy/gopeed.yaml
```

- 访问：`https://gopeed.lmxkh.win:8443/`（HTTP 为 `:8000`）
- 下载目录：容器 `/Downloads` ← 宿主 `/media/sda`（466G 数据盘，fuseblk）
  > 预编译版二进制的 `config.downloadDir` 默认就是 `/Downloads`（不是 `/app/Downloads`），
  > 所以清单只挂这一个路径；`/app/Downloads` 是上游 compose 的惯例路径，gopeed 并不引用。
- 状态目录：容器 `/app/storage` ← 宿主 `/home/gymonkey/gopeed/storage`（`gopeed.db`、`logs/`）
- 端口：容器内 `9999`，只通过 Service 暴露；**不使用 hostPort、不改动 traefik 的 8000/8443**
- 启动命令覆盖了上游 `entrypoint.sh`：跳过 `chown -R ${PUID}:${PGID} /app`，
  因为下载目录挂在大容量盘上，递归 chown 会遍历全部文件导致启动极慢；目标目录本身已是 uid 1000 属主。

## 说明

- 上游 Gopeed 采用 GPL-3.0，本仓库仅做打包封装，二进制版权归上游作者。
- GHCR 包默认私有；集群拉取需要把包设为 public 或配置 `imagePullSecret`。

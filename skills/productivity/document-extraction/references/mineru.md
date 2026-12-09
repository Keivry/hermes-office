# MinerU 4.x — 输出、CLI 与 AMD/podman 部署

## 形态与档位

- PyPI 包 `mineru`（4.2.x），CLI 是 `mineru-kit`（4.x 从 `mineru -p` 改名）；`mineru` 是文档库/阅读入口。
- 档位：`flash`（原生 PDF 文本 / Office 原生解析，不下载模型）、`basic`（ONNX 小模型，无 VLM）、`standard`（默认，小模型 + VLM）、`advanced`（同模型，更多算力）。
- 小模型后端 `auto/onnx/torch`；VLM 引擎 `auto/llama-cpp/vllm/lmdeploy/mlx`。Linux x86_64 基础包 = ONNX/WebGPU（经 Vulkan）+ llama.cpp；`[full]` 才带 torch/vLLM（NVIDIA）。
- 基础包已经包含 gradio，WebUI 不需要额外 extra。

## CLI 常用

```bash
mineru-kit hardware detect --json    # 选设备（可能做 ONNX 校准）
mineru-kit hardware info --json      # 只读：硬件、运行时、生效配置

mineru-kit parse doc.pdf -o out.md --tier flash      # 先试文字层
mineru-kit parse doc.pdf -o out.md --tier basic      # ONNX，无 VLM
mineru-kit parse doc.pdf -o out.md --tier standard   # 默认，复杂版面

mineru-kit models download --tier standard --small-backend onnx --vlm-engine llama-cpp --source modelscope
mineru-kit models verify  --tier standard --small-backend onnx --vlm-engine llama-cpp
mineru-kit models show

mineru-kit webui --server-name 0.0.0.0 --server-port 7860
mineru-kit api-server --host 0.0.0.0 --port 8000 --tier standard
```

模型目录：`$MINERU_HOME/models`，`MINERU_HOME` 默认 `~/.mineru`。模型源 `auto/huggingface/modelscope/local`，环境变量 `MINERU_MODEL_SOURCE` 优先于配置文件。离线部署先 `download` + `verify`，再设 `local`。

## 输出格式矩阵（回答“是不是只能出 markdown”时用）

| 入口 | 实际输出 |
|---|---|
| `mineru-kit parse` | `markdown` / `middle_json` / `zip`（仅此三种）|
| `mineru parse` | Markdown；`--json` 是命令响应，不是 middle.json |
| WebUI 下载 | Markdown ZIP、JSON ZIP(Structured Content)、HTML、DOCX、LaTeX ZIP、EPUB、PDF |
| V1 Tasks / file-parse | `default`（MD+MiddleJSON+Structured+图片 ZIP）/ `docx` / `html` / `latex`，可组合 |
| `mineru.render.render()` | MARKDOWN、HTML、LATEX、DOCX、EPUB、PDF、STRUCTURED_CONTENT、CONTENT_LIST、CONTENT_LIST_V2 |

结论：**CLI 确实只吐 markdown/json；但 MinerU 整体不是只能 markdown。** DOCX/PDF 由解析结构重排，不保证版式逐像素还原。

## 扫描件 / 扫描版 .doc 流程

1. `--tier flash` 先跑 `.doc`（Office 原生格式固定走 flash，几秒）。
2. md 里有正文 → 收工；只有图片占位/空白 → 是图壳，flash 不做 OCR。
3. `soffice --headless --convert-to pdf --outdir /tmp x.doc`，再 `mineru-kit parse /tmp/x.pdf --tier standard`。

## 单 WebUI 还是 Router + WebUI（只加载一份 VLM）

- `webui` **不带** `--api-url`：进程内托管一个 loopback Router + 一个 worker（`--local-gpus auto` 单卡 → 1 个），只加载一份 VLM。代价是那个 Router 只绑 `127.0.0.1`、端口随机，**容器外/宿主机访问不到 API**。
- 同时要对外提供 UI 和 API：`router --host 0.0.0.0 --port 8002 --local-gpus auto --worker-tier standard --worker-concurrency 1` 负责推理，`webui --api-url http://mineru-router:8002` 只做前端。`/dev/dri` 只挂 router，webui 不下载也不加载模型。
- `--worker-concurrency` 是**每个 worker 内的并发数**，不是 worker 数量；worker 数由 `--local-gpus` 决定（AMD/CPU 分支下 `auto` 返回 1 个 worker）。
- 绝不要把两个各自加载 VLM 的服务同时起（webui 默认 + 独立 api-server），那是双份显存。
- webui 启动时会 `client.discover()` 探测 API，router 未就绪就直接退出 → `depends_on: {mineru-router: {condition: service_healthy}}`，并用 `restart: unless-stopped` 兜底老 podman 的条件降级。

## 部署路线

- **官方 Docker = NVIDIA only**：`docker/global|china/Dockerfile` 基于 `vllm/vllm-openai`，`docker/compose.yaml` 用 `deploy.resources.reservations.devices` + `driver: nvidia`，固定 `MINERU_MODEL_VLM_ENGINE=vllm`。AMD 直接抄会失败，官方也注明非 NVIDIA 方案待更新。
- **AMD GPU（RDNA3/4）走 Vulkan，不需要 ROCm**：`mineru-llama-cpp` 轮子 `GGML_BACKEND_DL=ON`，Vulkan 后端是 dlopen 模块；缺 `libvulkan.so.1` 或设备时静默回退 CPU。`MINERU_LLAMA_CPP_BACKEND=auto|cpu|vulkan` 可显式指定（显式指定不可用会报错，适合验收）。
- Vulkan 需要：宿主 `amdgpu` 驱动 + `/dev/dri`；镜像内 `libvulkan1` + `mesa-vulkan-drivers`。RDNA4(RX 9070) 需要 Mesa ≥ 25.0（Debian trixie 的 25.0.7 可用；Ubuntu 24.04 / Debian 12 的 Mesa 24.x 认不出 GFX12）。

## podman compose 要点

模板：`templates/mineru-podman.Dockerfile` + `templates/mineru-podman.compose.yaml`。

- `deploy.resources.reservations.devices` 在 podman-compose 里**只映射 `driver: nvidia` 到 CDI**；AMD 用 `devices: ["/dev/dri:/dev/dri"]`。
- rootless podman 必须 `group_add: ["keep-groups"]`，否则访问 `/dev/dri/renderD*` 报 Permission denied（宿主用户需在 `render`/`video` 组且已重新登录）。rootful 时删掉。
- **网络：单服务必须显式 `network_mode: pasta`**。不写的话 compose 会为项目建 `<project>_default` bridge，bridge 必然创建 veth；内核没编 `CONFIG_VETH` 就报 `netavark: create veth pair: Netlink error: Operation not supported (os error 95)`。pasta 不建 veth，podman ≥5.0 + 宿主 `net-misc/passt` 即可；容器内仍绑 `0.0.0.0`，`ports: 127.0.0.1:7860:7860` 照常生效。应急可 `network_mode: host`（删 ports，容器绑 127.0.0.1）。
- 网络选型（pasta vs bridge/veth）与 rootless 设备权限的完整说明见本节上一条。
- **podman-compose 不支持 `profiles`**：写了会把所有服务一起拉起。多个入口拆成独立 compose 文件（如 `compose.api.yaml`），不要靠 profile 隔离，更不要同时 `up` 两个都会加载模型的文件。
- 官方 compose 的 `ulimits: memlock: -1` 在 rootless 下常因硬限制失败，可省略。
- SELinux 主机若报设备标签拒绝，加 `security_opt: ["label=disable"]`。
- 同一镜像多服务重复 `build` 没问题，tag 相同只构建一次。
- **日志噪声（可关）**：`WARNING: radv is not a conformant Vulkan implementation, testing use only.` 由 Mesa 在每次创建 Vulkan instance 时打印（`src/vulkan/util/vk_util.c::vk_warn_non_conformant_implementation()`），不是 MinerU 的问题。设 `MESA_VK_IGNORE_CONFORMANCE_WARNING=1` 即可静音，只影响这句提示，其他错误照常输出；必须在 compose 的 `environment` 里设，容器不继承宿主变量。
- **`down`/`stop` 报 `StopSignal SIGTERM failed ... resorting to SIGKILL`**：MinerU 4.2.x 的 `mineru-kit` 没注册 SIGTERM handler，gradio 又在非主线程起 uvicorn（`capture_signals` 对非主线程 no-op），而 podman 让 entrypoint 直接当 **PID 1**——Linux 的 PID 1 会忽略自己没装 handler 的信号。所以 `stop_grace_period: 30s` 只是把 SIGKILL 推迟到 30 秒，不会优雅退出。加 `init: true`（podman-compose → `--init`，catatonit 做 PID 1）后 SIGTERM 会转发给 `mineru-kit`，按默认动作立即结束；同时顺带回收 router/worker 子进程。宿主缺 catatonit 时 `podman` 会明确报错。

验证顺序：`vulkaninfo --summary` 看到 `RADV GFX1201` → `mineru-kit hardware info --json` 里 VLM engine=`llama-cpp`、设备=`vulkan` → 实际 parse 一页看耗时；多服务时再确认只有一个 `api-server` 子进程常驻。

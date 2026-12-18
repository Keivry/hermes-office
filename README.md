# hermes-office

A `nousresearch/hermes-agent`-based Docker image bundled with:

- [OfficeCLI](https://github.com/iOfficeAI/OfficeCLI)
- [PPT Master](https://github.com/hugohe3/ppt-master)
- [ImageMagick](https://github.com/ImageMagick/ImageMagick)
- [Docling](https://github.com/docling-project/docling)
- [pdfcpu](https://github.com/pdfcpu/pdfcpu)
- [qpdf](https://github.com/qpdf/qpdf)
- [poppler-utils](https://poppler.freedesktop.org/)
- [Bun](https://bun.sh/)
- [ClawMem](https://github.com/yoloshii/ClawMem)
- [RTK](https://github.com/rtk-ai/rtk) (Rust Token Killer) — CLI proxy that reduces LLM token consumption by 60–90% on terminal commands, with Hermes plugin auto-enabled
- [Chrome for Testing](https://googlechromelabs.github.io/chrome-for-testing/) + [chrome-devtools-mcp](https://github.com/ChromeDevTools/chrome-devtools-mcp) — pinned headless browser and its MCP server, baked into the image at version-free paths
- Hermes plugins vendored into the image — `hermes-lcm`, `clawmem`, `rtk-rewrite` all ship from the image and are discovered as `bundled` (`clawmem` in the memory-provider slot, the other two at the plugin root)
- Common CLI utilities: `gh` (GitHub CLI), `jq`/`yq`, `less`, `wget`, `sqlite3` (official tools zip, pinned to match the base image's bundled libsqlite3 — Debian's CLI mismatches `/usr/local/lib` and refuses to run), `git-lfs`, network diagnostics (`dig`/`nslookup`/`host`, `ss`/`ip`, `netstat`, `nc`, `traceroute`, `mtr`), `rsync`, `lsof`, `strace`, `zip`/`zstd`, `tree`, `file`
- image-bundled Hermes companion skills for the office/document toolchain

This repository reuses the same GitHub Actions build/publish pattern as `Keivry/hermes-matrix`, but targets Office document automation, image processing, document/PDF conversion, ClawMem-backed long-term agent memory, and RTK-optimized LLM token usage on terminal commands.

## What gets installed

### OfficeCLI
- Installed as a standalone binary at `/usr/local/bin/officecli`
- Available directly on `PATH`
- Current pinned version in `Dockerfile`: `v1.0.165`

### PPT Master
- Extracted to `/opt/tools/ppt-master`
- Python virtual environment created at `/opt/tools/ppt-master/.venv`
- Dependencies installed from `requirements.txt`
- `libcairo2-dev` + `pkg-config` are included because the current `svglib` dependency chain may pull `rlpycairo` / `pycairo` during install
- Current pinned version in `Dockerfile`: `v7.3.0`

### ImageMagick
- Installed from the distro package as `imagemagick`
- CLI entrypoint is usually `magick`; on some Debian-family builds you may still use `convert`, `identify`, `montage`, etc.

### Docling
- Installed into `/opt/tools/docling/.venv`
- Exposed on `PATH` via `ENV PATH="/opt/tools/docling/.venv/bin:${PATH}"`
- Current pinned version in `Dockerfile`: `2.159.1`
- Installed in two steps for stability:
  1. install exact pinned CPU wheels for `torch==2.14.1+cpu` and `torchvision==0.29.1+cpu`
  2. install `docling==2.159.1` from the normal Python package index
- The upstream Hermes base image sets `[tool.uv] exclude-newer` in `/opt/hermes/pyproject.toml` (still 3 days as of `v1.0.7`); the Dockerfile runs uv installs from `/tmp` to bypass that freshness window for docling and other PyPI installs (docling `2.159.1` was uploaded 2026-12-16, inside the window at pin time, so the bypass is what made the pin installable)
- Since base `v0.21.6` the base image deliberately keeps `uv` off `PATH` (its PM store resolves the pinned binary for dependency preparation only); the Dockerfile re-exposes that same binary via a `/usr/local/bin/uv` symlink for the build and drops the shim once the tool venvs are assembled, so the published image ships no installer on `PATH`
- Current image installs the base `docling` package (not the optional VLM extras)

### pdfcpu
- Installed as a standalone binary at `/usr/local/bin/pdfcpu`
- Current pinned version in `Dockerfile`: `0.16.4`
- Best suited for open-source PDF CLI operations such as merge, split, validate, optimize, watermark, rotate, forms, and image extraction
- 0.16.4 is a security release (`GHSA-2623-w998-vcr4`): unbounded object traversal could exhaust the stack / terminate the process on crafted PDFs (supersedes 0.16.3's `GHSA-jp42-qm45-2x6g` decoded-byte-limit bypass)

### qpdf
- Installed from the distro package as `qpdf`
- Best suited for content-preserving structural PDF transformations, encryption/decryption, page selection, and repair-friendly workflows

### poppler-utils
- Installed from the distro package as `poppler-utils`
- Provides utilities such as `pdfinfo`, `pdftotext`, `pdfimages`, `pdftoppm`, `pdfseparate`, and `pdfunite`

### Bun
- Installed as a pinned standalone binary at `/usr/local/bin/bun`
- Current pinned version in `Dockerfile`: `1.4.5`
- Added because ClawMem requires Bun at runtime

### ClawMem
- Installed globally as `clawmem` at `/usr/local/bin/clawmem` (installed with npm `--prefix /usr/local`; the base image resolves `node` out of its own PM store, so npm's implicit global prefix no longer points at `/usr/local`)
- Current pinned version in `Dockerfile`: `0.43.8`
- The Hermes memory provider plugin is vendored at `/opt/hermes/plugins/memory/clawmem` (discovered as `bundled`): the image copies the npm package's `src/hermes/` payload there **after** the `patches/clawmem/*.patch` roster is applied, so a future patch that touches the plugin payload is picked up. It has to sit in the memory-provider slot — `memory.provider` is resolved by `plugins/memory/find_provider_dir()`, which never looks at the general bundled plugin root, so a copy next to `hermes-lcm`/`rtk-rewrite` would load as a plugin while `memory status` still reported "not installed"
- A same-named plugin under `$HERMES_HOME/plugins/` is archived to `$HERMES_HOME/plugins-retired/` on boot — a user copy outranks a bundled one and would silently shadow the image version. There is no per-boot re-copy any more, so local edits to the plugin survive image updates only until the next retirement.
- The image defaults to **external-model / remote-GPU** style operation:
  - `CLAWMEM_SERVE_MODE=external`
  - `CLAWMEM_NO_LOCAL_MODELS=true`
  - `CLAWMEM_PROFILE=balanced`
- The image also auto-starts a local `clawmem serve` REST sidecar bound to `127.0.0.1:${CLAWMEM_SERVE_PORT:-7438}` unless one is already running
- ClawMem state defaults to persistent paths under `/opt/data`:
  - `INDEX_PATH=/opt/data/state/clawmem/index.sqlite`
  - `CLAWMEM_FOCUS_ROOT=/opt/data/state/clawmem/sessions`
  - transcripts under `/opt/data/clawmem-transcripts`

### Bundled Hermes skills for this image
The image now vendors companion skills under `skills/productivity/` and copies them into `/opt/hermes/skills/` at build time so fresh deployments inherit the routing knowledge along with the tools.

Bundled image-specific skills:
- `document-tool-router`
- `officecli`
- `document-extraction` — includes the MinerU 4.x section plus `references/mineru.md` and the podman/AMD templates (`templates/mineru-podman.*`)
- `imagemagick-cli`
- `pdf-tools`
- `presentation-tools`

This keeps natural-language routing aligned with the actual toolchain in the image, instead of depending on ad-hoc local skills in `/opt/data/skills`.

### Keeping bundled skills in sync (do this on every component bump)

These skills are authored on the runtime host first and copied here, so the two
trees drift. Before cutting a release:

```bash
python3 scripts/check_skill_drift.py            # or --json
#   in sync          -> nothing to do
#   DRIFT / RUNTIME NEWER -> copy runtime -> repo, then ship
#   ARCHIVED at runtime   -> informational: the runtime curated it away while
#                            the image still ships it on purpose
```

Exit status is 1 only when the repo is behind the runtime, so it is safe to wire
into a local pre-push step. When it reports drift: sync the files, then update the
list above and any doc that names the changed skill (this README, plus the skill
itself if it references image paths).

> **分工约定**：官方 Hermes 镜像自带的 `docx` / `xlsx` / `pdf` skills 负责**从零创建**文档（docx-js / openpyxl / reportlab、PDF AcroForm 表单、Word redlining）；本镜像的 `officecli` / `pdf-tools` 负责**编辑已有文件**（DOM 式精确编辑、PDF 工程操作 qpdf/pdfcpu/nano-pdf）。`document-tool-router` 路由卡按此分工路由。

## Included extra system packages

The image adds these packages beyond the official Hermes base image:

- `curl`
- `imagemagick`
- `libcairo2-dev`
- `pandoc`
- `pkg-config`
- `poppler-utils`
- `qpdf`
- `unzip`
- `xz-utils`

Docling-specific Python artifacts are pinned in the Dockerfile rather than installed from floating latest releases, for reproducible builds.

## Hermes plugin installation model

The image ships **three Hermes plugins, all with the same model**: the image owns
the code, the data volume owns the state, and a volume copy of the same plugin is
retired on boot so it can never shadow the image version.

**Bundled plugin locations**

- `hermes-lcm` → `/opt/hermes/plugins/hermes-lcm` — upstream tarball at `LCM_PIN`, then `patches/lcm/001-003` (single-writer guard, migration write avoidance, store self-heal)
- `clawmem` → `/opt/hermes/plugins/memory/clawmem` — the `src/hermes/` payload of the pinned `clawmem` npm package, copied after `patches/clawmem/*.patch` (which target the TypeScript half, not the plugin). **The memory slot is not cosmetic:** `memory.provider` resolves through `plugins/memory/find_provider_dir()`, which scans `<bundled>/memory/<name>`, the user plugin dir and pip entry points — a general bundled plugin at `/opt/hermes/plugins/clawmem` loads as a plugin but is invisible to that resolver, so `hermes memory status` reports *not installed* and the agent quietly falls back to built-in `MEMORY.md`/`USER.md`
- `rtk-rewrite` → `/opt/hermes/plugins/rtk-rewrite` — upstream tarball at `RTK_PLUGIN_PIN`; the plugin is the `pre_tool_call` hook that actually invokes `rtk rewrite`, so it ships with the `rtk` binary

**Discovery precedence is why retirement is mandatory.** `resolve_manifest_winners`
resolves project > user > bundled: a leftover `$HERMES_HOME/plugins/<name>` wins
over the bundled copy, and the image's patches/versions silently stop applying.
`docker/cont-init.d/05-plugin-vendor-retire` therefore moves any such directory to
`$HERMES_HOME/plugins-retired/<name>-<timestamp>` (archived, never deleted) and
prunes the matching entry from `$HERMES_HOME/plugins/.install-metadata.json` —
without that prune, `hermes plugins update` would reinstall a catalog copy on top
of the bundled one and re-introduce the shadow on the next restart.

**Expected state after a boot**

```bash
hermes plugins list | grep -E 'hermes-lcm|rtk-rewrite'   # source: bundled
hermes memory status                                      # Plugin: installed ✓ / available ✓ (clawmem)
ls /opt/data/plugins-retired/                             # archived volume copies
ls /opt/data/plugins/hermes-lcm /opt/data/plugins/clawmem 2>/dev/null  # must not exist
```

`clawmem` is a memory provider, so it shows up under `hermes memory status`
rather than in `hermes plugins list` once it is vendored in the memory slot —
that is the expected shape, not a missing install.

Enabling is still config-driven: `plugins.enabled` in `config.yaml` keeps the
names `hermes-lcm`, `clawmem`, `rtk-rewrite`. `clawmem` additionally needs
`memory.provider: clawmem`, and `rtk-rewrite` is enabled by
`03-hermes-office-setup` on boot.

**What this replaced**

- `clawmem` used to be re-copied from `/opt/tools/clawmem-plugin` into
  `$HERMES_HOME/plugins/clawmem` on **every** boot: image-owned content with a
  `user` identity, so every local edit was discarded and provenance was wrong.
- `rtk-rewrite` used to be a catalog install into the data volume, so a rebuilt
  image never updated it and a **fresh volume had no RTK hook at all** until
  someone ran `hermes plugins install`.
- `hermes-lcm` was already bundled; the two above were aligned to it.

## Runtime environment

Environment variables baked into the image:

- `OFFICECLI_SKIP_UPDATE=1`
- `PPT_MASTER_HOME=/opt/tools/ppt-master`
- `PPT_MASTER_VENV=/opt/tools/ppt-master/.venv`
- `DOCLING_HOME=/opt/tools/docling`
- `DOCLING_VENV=/opt/tools/docling/.venv`
- `CLAWMEM_BIN=/usr/local/bin/clawmem`
- `CLAWMEM_SERVE_PORT=7438`
- `CLAWMEM_SERVE_MODE=external`
- `CLAWMEM_PROFILE=balanced`
- `CLAWMEM_NO_LOCAL_MODELS=true`
- `INDEX_PATH=/opt/data/state/clawmem/index.sqlite`
- `CLAWMEM_FOCUS_ROOT=/opt/data/state/clawmem/sessions`
- `HERMES_CLAWMEM_AUTOSTART_SERVE=true`
- `CHROME_BIN=/opt/tools/chrome/chrome`
- `CHROME_DEVTOOLS_MCP_BIN=/opt/tools/chrome-devtools-mcp/bin/chrome-devtools-mcp`

## ClawMem integration model

This image is designed for the deployment shape you asked for:

1. `hermes-office` bundles the ClawMem runtime, wrapper, and Hermes plugin
2. Hermes resolves the plugin as a bundled memory provider
   (`/opt/hermes/plugins/memory/clawmem`; a leftover
   `$HERMES_HOME/plugins/clawmem` is retired on boot)
3. `clawmem serve` runs inside the Hermes container as a lightweight local REST sidecar
4. embedding / LLM / reranker inference is expected to run on your separate llama.cpp GPU server
5. the Hermes container is told where that GPU host lives via environment variables

### Required runtime env for remote model services

At deploy time, set at least:

```env
CLAWMEM_EMBED_URL=http://<gpu-host>:9088
CLAWMEM_LLM_URL=http://<gpu-host>:9089
CLAWMEM_RERANK_URL=http://<gpu-host>:9090
CLAWMEM_NO_LOCAL_MODELS=true
CLAWMEM_SERVE_MODE=external
```

Verified working port mapping from production: embedding `9088`, LLM `9089`, reranker `9090`.

If the GPU server is remote, do **not** point these variables at `127.0.0.1` or `localhost` from inside the Hermes container; use the GPU host's reachable private IP or DNS name.

### Embedding failover lane (when the GPU host sleeps)

`patches/clawmem/045-clawmem-embed-lane-failover.patch` gives the embed lane the
same treatment 041/043 gave query expansion: a pre-flight TCP probe, a per-fetch
deadline, and an optional second endpoint.

```env
# Optional. Unset = stock behaviour (no failover, 60s cooldown, no probe).
CLAWMEM_EMBED_FALLBACK_URL=http://<always-on-host>:9088
CLAWMEM_EMBED_FALLBACK_DEADLINE_MS=30000   # CPU host: slower than a GPU
CLAWMEM_EMBED_DIM=2560                     # pin the index dimension (cold start)
```

What it buys you, measured on the production REST path with the GPU host off:

- before: `POST /retrieve` blocked **135.98s** on the kernel SYN ladder, so the
  provider's 5s timeout reported `ClawMem REST API unreachable`;
- after: the probe fails in **~15ms** and the fallback answers, or — with no
  fallback configured — the lane is parked after the probe and retrieval
  degrades to FTS in single-digit milliseconds instead of hanging.
- half-dead host (TCP accepts, HTTP never answers): bounded by
  `CLAWMEM_EMBED_DEADLINE_MS`, and the lane is then parked for the probe
  cooldown, so only the first retrieval pays it.

**The fallback host must run the SAME embedding model as the primary.** Vectors
from two different models are not comparable, and this index is a `vec0` table
with a fixed `float[N]` column (`float[2560]` in production, from
`zembed-1-Q4_K_M`). A 768-dim model such as `embeddinggemma-300M` cannot serve
as the fallback: the patch refuses the vector and logs which dimension it got,
because the alternative is silent nonsense scores. When the primary has not
answered yet (cold start with the laptop off), set `CLAWMEM_EMBED_DIM` so the
guard still knows the target size.

Rerank has no failover variable: REST `/retrieve` and `/search` never rerank
(only `causal` mode does), and rerank scores are cached under a provider
identity, so a second reranker is a separate design question rather than a
one-line env var.

`patches/clawmem/046-clawmem-failover-notice.patch` is log-only: it makes the
failover announcement actually appear. In 045 the cooldown notice and the
"serving from the fallback lane" notice shared one notify-once field, so the
cooldown line spent the window and the second line was dropped — an operator saw
*primary is gone* and nothing about requests still being answered. A real
outage now logs exactly two lines, once per lane trip:

```text
[embed] embed lane endpoint <primary-embed-host>:9088 unreachable; embed lane cooling down 300s
[embed] Primary lane unavailable; serving embeddings from the fallback lane http://<always-on-host>:9088
```

Neither line appears while the primary is healthy, and removing 046 restores the
previous silent behaviour without touching control flow.

Optional but recommended:

```env
CLAWMEM_PROFILE=balanced
CLAWMEM_SERVE_PORT=7438
INDEX_PATH=/opt/data/state/clawmem/index.sqlite
CLAWMEM_FOCUS_ROOT=/opt/data/state/clawmem/sessions
```

### Activating the provider in Hermes

The Hermes config needs an external memory provider entry like:

```yaml
memory:
  provider: clawmem
```

After the container starts, verify inside the container:

```bash
hermes memory status
curl http://127.0.0.1:7438/health
# If CLAWMEM_API_TOKEN is set:
# curl -H "Authorization: Bearer <clawmem-api-token>" http://127.0.0.1:7438/health
clawmem doctor
```

## GPU model stack for ClawMem

This repo includes:

- `deploy/clawmem-models/compose.yaml`
- `deploy/clawmem-models/README.md`

These deploy the **QMD native** ClawMem-recommended stack on a separate GPU server using the official `ghcr.io/ggml-org/llama.cpp:server-cuda` image:

- `embeddinggemma-300M-Q8_0.gguf` on `9088`
- `qmd-query-expansion-1.7B-q4_k_m.gguf` on `9089`
- `qwen3-reranker-0.6b-q8_0.gguf` on `9090`

Important llama.cpp tuning note from the production rollout: for the embedding service, setting only `--batch-size 2048` was **not** enough. `clawmem embed` still failed with `increase the physical batch size (current batch size: 512)` until the embedding server also set `--ubatch-size 2048`. The example compose in `deploy/clawmem-models/compose.yaml` now includes both flags for `clawmem-embed`.

For the LLM and reranker services, keep the example on the more conservative `--batch-size 512` unless you have measured headroom and a reason to raise it.

If another service already owns `9089` (for example Qwen3.5), either move that service or change the host-side mapping in the compose file and update `CLAWMEM_LLM_URL` on the Hermes side.

## RTK (Rust Token Killer)

[RTK](https://github.com/rtk-ai/rtk) is a CLI proxy built as a single Rust binary (zero runtime dependencies). It intercepts terminal commands and applies four compression strategies — smart filtering, grouping, truncation, and deduplication — to reduce LLM token consumption by 60–90% on common dev commands like `git status`, `git diff`, `ls`, `grep`, `find`, `cat/read`, test runners, and build commands.

### What's in this image

- **RTK binary** at `/usr/local/bin/rtk` — pinned to `v1.1.0`, **oss edition** (`rtk-oss-x86_64-unknown-linux-musl.tar.gz`, pure Apache-2.0, musl static binary, SHA256-verified at build). Since v1.0.0 upstream ships two editions from one tag: `rtk-<target>` links the BUSL-1.1 `rtk-engine` (source-available; Change Date 2030-09-09 → Apache-2.0), while `rtk-oss-<target>` is Apache-2.0 only. This image takes the oss edition because rtk-hermes only ever calls `rtk rewrite`: the rewrite verdict, every command filter and `rtk gain` live in the Apache half, and the two editions were measured byte-for-byte equivalent for our usage (6/6 rewrite verdicts and the `ls`/`git` compressed output identical; re-verified on the v1.1.0 bump against the v1.0.1 binary). Nothing here uses the engine-only pipeline/plugin surface.
- **rtk-hermes plugin** (`ogallotti/rtk-hermes` v1.2.3) — installed into Hermes' Python venv and auto-enabled in `config.yaml` via the s6 cont-init.d hook

The Hermes plugin automatically rewrites terminal commands through `rtk` *before* execution, so the agent gets token-compressed output without any manual `rtk` prefix needed.

### How it works

```
Agent calls terminal(command="cargo test --nocapture")
  → rtk-hermes pre_tool_call hook intercepts
  → plugin runs: rtk rewrite "cargo test --nocapture"
  → RTK returns: rtk cargo test --nocapture  (-90% tokens)
  → Hermes executes the rewritten command
  → RTK-filtered output reaches the model
```

### Runtime configuration (environment variables)

| Variable | Default | Description |
|---|---|---|
| `RTK_HERMES_MODE` | `rewrite` | `rewrite` (auto-apply), `suggest` (log-only), or `off` (disable) |
| `RTK_HERMES_TIMEOUT_MS` | `2000` | Max ms waiting for `rtk rewrite` per command |
| `RTK_HERMES_PREVIEW_MARKER` | `true` | Prefix rewritten commands with `: RTK &&` in Hermes tool preview |
| `RTK_HERMES_BACKENDS` | `local` | Comma-separated; `local`, `local,ssh`, or `all` |

> **Note:** `RTK_HERMES_BACKENDS` defaults to `local` — SSH and Docker backends are excluded by default since they may not have `rtk` installed on the remote host. Set `RTK_HERMES_BACKENDS=all` if all backends have RTK available.

### Verification inside the container

```bash
rtk --version
rtk rewrite "git status"     # test rewrite mode works
rtk gain                     # token savings dashboard
```

### Troubleshooting

- If RTK is not rewriting commands, check: `env | grep RTK_HERMES_MODE` (should be `rewrite`)
- If the plugin is not loaded, verify `~/.hermes/config.yaml` has `rtk-rewrite` under `plugins.enabled`
- The plugin is designed to **fail open** — if RTK binary is missing, times out, or crashes, the original command runs unchanged
- Check Hermes logs for lines mentioning `rtk_hermes` or `rtk-rewrite`

## Chrome for Testing + chrome-devtools-mcp

The headless browser stack is **image-owned**. It used to live on the data volume
(`$HERMES_HOME/home/.local/...`), where a fresh volume had to re-download 414 MB
and every browser upgrade meant editing `config.yaml`, restarting the MCP watchdog
and hoping the version-numbered CfT path matched.

**What ships**

- `/opt/tools/chrome/chrome` — Chrome for Testing `CHROME_VERSION` (default `159.0.8154.112`), unpacked from the official CfT zip, SHA256-verified at build (`CHROME_SHA256`)
- `/opt/tools/chrome-devtools-mcp/bin/chrome-devtools-mcp` — npm `chrome-devtools-mcp@CHROME_DEVTOOLS_MCP_VERSION` (default `1.17.0`)
- Both are re-exported as `CHROME_BIN` / `CHROME_DEVTOOLS_MCP_BIN`

Neither path carries a version number, on purpose: that is what made the old
wiring break on every upgrade.

**config.yaml wiring**

`mcp_servers.chrome-devtools` needs:

```yaml
mcp_servers:
  chrome-devtools:
    command: /opt/tools/chrome-devtools-mcp/bin/chrome-devtools-mcp
    args:
      - --headless
      - --userDataDir=/opt/data/state/chrome-profile
      - --executablePath=/opt/tools/chrome/chrome
      - --no-usage-statistics
      - --no-page-id-routing
      - --chromeArg=--no-sandbox
      - --chromeArg=--disable-gpu
    timeout: 120
    idle_timeout_seconds: 900
```

`--userDataDir` stays on the volume: the profile (cookies, logins) is state, not
image content.

`docker/cont-init.d/06-chrome-devtools-config` migrates an existing config on
boot, and only when it finds the old wiring — a `command` or `--executablePath`
that still lives under `$HERMES_HOME/home/.local/`. A deliberately different
browser/MCP path is left alone, a config that already matches is a no-op, and the
pre-migration file is kept as `config.yaml.before-chrome-migrate-<timestamp>`.
The one rewrite goes through PyYAML, so comments in `config.yaml` are lost on that
single migration (same trade-off `03-hermes-office-setup` already makes for
`plugins.enabled`).

**Upgrading the browser**

1. `CHROME_VERSION=...` from the [CfT last-known-good](https://googlechromelabs.github.io/chrome-for-testing/last-known-good-versions.json) `Stable` channel
2. download `https://storage.googleapis.com/chrome-for-testing-public/<version>/linux64/chrome-linux64.zip` once and take its `sha256sum` → `CHROME_SHA256`
3. `CHROME_DEVTOOLS_MCP_VERSION` from `npm view chrome-devtools-mcp version`
4. rebuild, `docker compose pull && up -d`, then in the container:
   `/opt/tools/chrome/chrome --version` and `/opt/tools/chrome-devtools-mcp/bin/chrome-devtools-mcp --version`

**Reclaiming the old volume copy**

After the first boot with this image the volume copies are unused; deleting all
three frees ~427 MB:

```bash
rm -rf /opt/data/home/.local/bin/chrome-devtools-mcp \
       /opt/data/home/.local/lib/node_modules/chrome-devtools-mcp \
       /opt/data/home/.local/share/chromium
```

The migration prints this hint once when it finds them.

## Custom providers fronting the OpenCode relay (session affinity)

The base image sends `x-opencode-session` on requests to an OpenCode target so the relay pins a conversation to the same backend (warm prompt cache) and never rejects a request with `400 MissingSessionID` ([#105841](https://github.com/NousResearch/hermes-agent/issues/105841)). Upstream recognises a target by built-in family name, by any `opencode-<family>-*` name, or by an `opencode.ai` host.

A **named custom provider** that fronts the relay from another address (for example `custom:opencode` pointed at an internal proxy instead of `opencode.ai`) is flattened to provider `custom` at runtime and carries the proxy address as its `base_url`, so all three upstream signals miss. Two ways to cover that case:

1. **Config-only (upstream, v0.21.4+)** — annotate the provider entry with the header name. It applies to the main turn and to every auxiliary call (compression, titles, vision), matched by `base_url` route:

   ```yaml
   providers:
     opencode-relay:
       api: http://<proxy-ip>:8878/v1
       api_key: ...
       session_affinity_header: x-opencode-session   # camelCase alias: sessionAffinityHeader
   ```

   Caveat: this path emits the header only once a conversation/session key resolves. It has no `oneshot-<hex>` fallback, so a relay that *hard-requires* the header would still get headerless stateless one-shot requests (standalone prompts, summaries outside a session).

2. **Bundled patch `018-opencode-custom-provider`** — matches the pre-canonicalization provider name against the whole `opencode` / `opencode-*` namespace regardless of `base_url`, and reuses the native path, which *does* generate the `oneshot-` fallback. Use this when the relay hard-requires the header. Purely name-based, so no `config.yaml` annotation is needed.

With the current `config.yaml` (`providers.opencode` / `opencode-chat` → `https://opencode.ai/zen/go/v1`) neither is required: upstream's host match already covers both entries.

## Tool-specific notes

### ImageMagick
Typical usage:

```bash
magick input.png -resize 1600x1600\> output.png
magick input.jpg -gravity south -pointsize 28 -annotate +0+24 "draft" watermarked.jpg
```

If `magick` is unavailable in the packaged version, try the legacy commands:

```bash
convert input.png -resize 1600x1600\> output.png
identify input.png
montage *.png -tile 2x -geometry +16+16 contact-sheet.png
```

### pdfcpu
Typical usage:

```bash
pdfcpu validate report.pdf
pdfcpu merge merged.pdf a.pdf b.pdf
pdfcpu split -m page report.pdf outdir 1 3 5
pdfcpu images extract report.pdf outdir
pdfcpu form export form.pdf fields.json
```

### qpdf
Typical usage:

```bash
qpdf input.pdf --pages . 1-3,5 -- output.pdf
qpdf --encrypt user owner 256 -- input.pdf protected.pdf
qpdf --password=secret --decrypt protected.pdf plain.pdf
```

### poppler-utils
Typical usage:

```bash
pdfinfo report.pdf
pdftotext report.pdf report.txt
pdfimages -all report.pdf img_prefix
pdftoppm -png report.pdf page
pdfunite a.pdf b.pdf merged.pdf
```

### Docling
Typical usage:

```bash
docling report.pdf -o report.md
docling https://arxiv.org/pdf/2206.01062 -o paper.md
docling report.pdf --format json -o report.json
```

### ClawMem
Typical usage:

```bash
node -e 'const fs=require("fs"); const pkg=JSON.parse(fs.readFileSync("/usr/local/lib/node_modules/clawmem/package.json","utf8")); console.log(`clawmem ${pkg.version}`)'
clawmem doctor
clawmem status
clawmem collection list
```

## Presentation and OCR boundaries

The base Hermes image already ships generic `powerpoint` and `ocr-and-documents` skills, but this image does **not** currently promise the full runtime dependency set implied by every path in those skills.

Current recommendation:
- use `officecli` for precise edits to existing `.docx/.xlsx/.pptx`
- use `presentation-tools` (ppt-master branch) for generating a full new editable deck from source material
- use bundled `powerpoint` skill primarily as an analysis/editing reference for existing `.pptx`, not as proof that `markitdown`, `pptxgenjs`, and `soffice` are all bundled here
- use `ocr-and-documents` for routing OCR-heavy requests, but remember this image intentionally does **not** bundle PaddleOCR or marker-pdf-scale heavy OCR stacks

## Typical usage inside the container

### OfficeCLI
```bash
officecli --version
officecli create demo.pptx
officecli view demo.pptx outline
```

### PPT Master
```bash
cd /opt/tools/ppt-master
/opt/tools/ppt-master/.venv/bin/python skills/ppt-master/scripts/project_manager.py init demo --format ppt169
```

### Docling
```bash
docling sample.pdf -o sample.md
```

### pdfcpu
```bash
pdfcpu merge merged.pdf a.pdf b.pdf
```

### ClawMem
```bash
clawmem doctor
curl http://127.0.0.1:7438/health
# If CLAWMEM_API_TOKEN is set:
# curl -H "Authorization: Bearer <clawmem-api-token>" http://127.0.0.1:7438/health
```

## Release checklist (every version bump)

Run these in order; each one has caught a real regression at least once.

1. **Bump the ARGs** in `Dockerfile` (base `HERMES_AGENT_VERSION` first — everything else is verified against it).
2. **Verify each new artifact before committing**: release asset URLs return 302/200, filenames unchanged, SHA256 taken from a **downloaded file** (not a pipe), npm package still contains the paths this Dockerfile copies (`clawmem/src/hermes/`, `chrome-devtools-mcp` bin), CfT zip hash recomputed, archive layout for ppt-master unchanged.
3. **Re-anchor the patch rosters** (`patches/*.patch`) on a pristine tree of the new pins:
   `patch -p1 --dry-run` must exit 0 for every patch in `patches/`, `patches/lcm/` and `patches/clawmem/`. A failing patch is the retirement signal for a fix that landed upstream.
4. **Check skill drift and sync**: `python3 scripts/check_skill_drift.py`; copy any "DRIFT / RUNTIME NEWER" skill from the runtime into `skills/`.
5. **Update this README**: the pinned version shown for every bumped component, the bundled-skill list if skills changed, and any path/ENV this change moved (`/opt/tools/...`, `CHROME_*`, `HERMES_CLAWMEM_*`).
6. **Scan for stale strings** after the bump: `grep -rn "<old-version>" .` across `Dockerfile`, `README.md`, `deploy/`, and the bundled `skills/` tree — several files pin versions independently.
7. **Push, then read the CI log** for the patch-application lines and the component version echoes; a green run alone does not prove the patches landed (see the assertions in the build layer).
8. **Deploy and self-check in the container**: `hermes plugins list` shows `hermes-lcm` / `rtk-rewrite` as `bundled`, `hermes memory status` shows the `clawmem` plugin as *installed ✓ available ✓* (it is a memory provider, so it appears there and not in `plugins list`), `${CHROME_BIN} --version`, `${CHROME_DEVTOOLS_MCP_BIN} --version`, `hermes plugins` never reports a `user` copy of those three, and `config.yaml`'s `mcp_servers.chrome-devtools` points at `/opt/tools/...`.

## Build and publish

The workflow publishes to GHCR as:

- `ghcr.io/<owner>/hermes-office:latest`
- `ghcr.io/<owner>/hermes-office:<hermes-agent-version>`

Triggers:

- push to `main` or `master` affecting `Dockerfile`, `.dockerignore`, workflow, `README.md`, `docker/**`, `deploy/**`, or `skills/**`
- daily scheduled check
- manual `workflow_dispatch`

## Notes

- The scheduled workflow currently checks whether the **base Hermes image** changed, just like `hermes-matrix`.
- Manual dispatch can be used to rebuild after updating pinned upstream versions.
- `PaddleOCR` is intentionally **not** bundled here; you said it will be deployed separately on another server later.
- `unipdf-cli` was intentionally removed because it requires runtime licensing; the image now prefers the open-source stack of `pdfcpu + qpdf + poppler-utils`.
- ClawMem's Hermes plugin currently talks to `clawmem serve` on `127.0.0.1:${CLAWMEM_SERVE_PORT}`; that is why this image runs the REST sidecar locally even when model inference is remote.
- If needed later, upstream-change detection for OfficeCLI releases, PPT Master commits, pdfcpu releases, Docling versions, Bun, and ClawMem versions can be added.

# Base tag: v1.0.7 — patch release (tagged 2026-12-18T07:05Z, tag commit 364f6582025d; body
# date 2026-12-17). Rollup of the 148 PRs merged since v1.0.6: 398 non-merge commits across
# 925 changed files (+34,855 / -5,160), 32 issues closed. Curated notes are again deferred to
# v1.1.0. Headline items: desktop ghost-text prompt suggestions (with a setting to turn them
# off), faster chat opening and session switching in Desktop, Portal chat tabs led by a live
# status mark, Inkling 2 Mini as a local-runtime option (16 GB GPUs / RTX Sparks), plugins
# calling Nous Portal through a credentialed provider request, client feeds read from
# hermes-assets first. The rest of the window is broad hardening/fixes: gateway/cron/mcp/skills
# fixes, a batch of CodeQL secret-redaction fixes (API key previews/endpoints/tokens no longer
# logged), and upstream's Dockerfile now builds `--all-extras` (firecrawl/audio-io baked;
# libportaudio2 added) with Node pinned 26.12.1 -> 26.15.1 (JSON.parse memory-corruption fix).
#
# Nothing setup-visible removes a patch target: no cited upstream PR merged (#77100, #85713,
# #138896, #99680 remain CLOSED-unmerged; #133799, #146765, #109061 are OPEN), and every
# patch's mechanism is still absent from the tagged source. ONE patch needed a RE-ANCHOR:
#   * 039 — approval/write_approval.py gained `_pending_dir()` as the first definition under
#     "Pending store (file-backed)" (pending-write-id validation hardening), so hunk 1's
#     trailing context line changed from `def _pending_path` to `def _pending_dir`. Logic
#     unchanged; the scope block still lands immediately above the Pending store section.
# The other 16 re-applied at fuzz 0 (offset-only drift; 008 +1/+49, 011 +2/+12, 014 +24/+209,
# 016 +1, 018 -122/-3, 032 +217, 035 +2/+7, 036 +5/-130, 037 +34..+67, 038 +121/+208,
# 039 hunk2 +1 & config_defaults -5, 040 -8, 043 +89, 045 +155). The real apply below confirms
# all 17 apply in lexicographic order on a pristine v1.0.7 tree with zero .rej/.orig, one
# marker per patch discriminates (0 in the pristine tree, >0 patched; 014 is a deletion patch
# and asserts the reverse), ruff F821 is clean on every touched file and the 23 touched .py
# files compile under python 3.14.9.
#
# `nousresearch/hermes-agent:v1.0.7` multi-arch index digest
# sha256:23c880e74ba785f7a6a39455a712bf2a1d4c798d63aa29034919a1464383c68f (read back from the
# registry over the Docker Hub manifest API: pull token -> HEAD /v2/.../manifests/v1.0.7 with
# the manifest.list accept header -> docker-content-digest), so this pin and the promoted
# release image cannot drift apart.
#
# Base runtime, read from pm/lock.json of the tagged tree: python 3.14.9 (build 20261021),
# node v26.15.1 (was 26.12.1), npm 12.2.2, uv 0.13.5, pnpm 12.15.0 -- only Node's pinned
# version moved (pm/lock.json is the only runtime file that changed; python/npm/uv/pnpm are
# IDENTICAL to v1.0.6), so every absolute Python interpreter path inside the volume venvs
# stays valid. [tool.uv] exclude-newer is STILL "3 days" (the /tmp installs below still bypass
# it) and SQLITE_AUTOCONF_VERSION is STILL 3530400 (the sqlite CLI pin below is untouched).
# Config schema is STILL 59 -- the migration registry still ends at (59, _migrate_to_59), so
# `hermes config migrate` changes no key on this home. New defaults needing no migrate:
# terminal.ssh_sync_files True, terminal.ssh_passthrough_env True, display.prompt_suggestions
# True, and model_catalog.url moved to hermes-assets.nousresearch.com.
#
# Component pins: ppt-master v7.2.0 -> v7.3.0 (213 changed files; requirements.txt
# byte-identical; native structural infographic + parametric chart/table engines; 13,454 tree
# entries), chrome-devtools-mcp 1.16.0 -> 1.17.0, Chrome 159.0.8154.107 -> 159.0.8154.112 (CfT
# last-known-good patch, same 159 major; new zip sha256 6b10f4a9... pinned below). Unchanged
# (latest on 2026-12-18): officecli v1.0.165, docling 2.159.1, pdfcpu 0.16.4, bun 1.4.5,
# clawmem 0.43.8, gh v2.108.0, rtk-hermes 1.2.3; rtk stays v1.1.0 (v1.4.0 still latest, still
# the no-AVX host caveat); LCM_PIN stays 74fada6e (upstream main is ahead, still no newer
# stable release tag).

ARG HERMES_AGENT_VERSION=v1.0.7
ARG HERMES_OFFICE_VERSION=${HERMES_AGENT_VERSION}
FROM nousresearch/hermes-agent:${HERMES_AGENT_VERSION}

ARG DEBIAN_FRONTEND=noninteractive
ARG OFFICECLI_VERSION=v1.0.165
ARG OFFICECLI_ASSET=officecli-linux-x64
ARG OFFICECLI_REPO=iOfficeAI/OfficeCli
ARG PPT_MASTER_VERSION=v7.3.0
ARG PPT_MASTER_ARCHIVE_URL=https://github.com/hugohe3/ppt-master/archive/refs/tags/${PPT_MASTER_VERSION}.tar.gz
ARG DOCLING_VERSION=2.159.1
ARG TORCH_CPU_WHL=https://download.pytorch.org/whl/cpu/torch-2.14.1%2Bcpu-cp313-cp313-manylinux_2_28_x86_64.whl#sha256=331fa474e26e428e2e6af1143b2fdab19cee492d7d21897b8899ce1c14755662
ARG TORCHVISION_CPU_WHL=https://download.pytorch.org/whl/cpu/torchvision-0.29.1%2Bcpu-cp313-cp313-manylinux_2_28_x86_64.whl#sha256=7b27accfa545169ad070efb8a6679b25d63acc8513bbc0c05937c3ce94c13ea5
ARG PDFCPU_VERSION=0.16.4
ARG PDFCPU_ASSET_URL=https://github.com/pdfcpu/pdfcpu/releases/download/v${PDFCPU_VERSION}/pdfcpu_${PDFCPU_VERSION}_Linux_x86_64.tar.xz
ARG BUN_VERSION=1.4.5
ARG BUN_ASSET_NAME=bun-linux-x64-baseline.zip
ARG BUN_ASSET_URL=https://github.com/oven-sh/bun/releases/download/bun-v${BUN_VERSION}/${BUN_ASSET_NAME}
ARG BUN_SHASUMS_URL=https://github.com/oven-sh/bun/releases/download/bun-v${BUN_VERSION}/SHASUMS256.txt
ARG CLAWMEM_VERSION=0.43.8
# RTK ships two editions from the same tag: `rtk-<target>` (Apache-2.0 CLI linking the
# BUSL-1.1 `rtk-engine`) and `rtk-oss-<target>` (Apache-2.0 only). This image takes the
# oss edition: v1.0.0 split the compression engine out under BUSL-1.1 (source-available,
# Change Date 2030-09-09 -> Apache-2.0), and the oss edition is byte-for-byte equivalent
# for everything this deployment uses -- rtk-hermes only ever calls `rtk rewrite`, and the
# `rewrite` verdict + all command filters + `rtk gain` live in the Apache half. Verified on
# the v1.0.1 bump: 6/6 rewrite verdicts and the `ls`/`git` compressed output are identical
# between editions, and `rtk rewrite` still returns the rc=3 that rtk-hermes accepts
# (_RTK_REWRITE_OK_CODES = {0, 3}). Nothing here uses the engine-only pipeline/plugin
# surface, and nothing referenced the removed `--ultra-compact` flag.
# Verified again on the v1.1.0 bump (2026-11-04): the oss archive still carries a plain
# Apache-2.0 LICENSE, upstream still publishes both editions from the tag, and the same 6
# rewrite verdicts (ls -la / git status / git log / grep -rn / cat / a non-compressible
# python3 -c) come back byte-identical to the v1.0.1 binary, rc=3 included.
# NOT bumped to v1.2.0 / v1.3.0 (2026-11-08) or v1.4.0 (2026-12-17 re-check): the x86_64 musl
# binary dies with SIGILL (exit 132) on this deployment host -- /proc/cpuinfo has no AVX/AVX2 at
# all (Westmere-era flags, Pentium Silver N6005) and the newer builds evidently assume a newer
# baseline, while the v1.1.0 musl binary runs fine on the same host. Upstream publishes no
# x86_64 gnu asset to fall back to. Re-check when the host CPU or the upstream build baseline
# changes.
ARG RTK_VERSION=v1.1.0
ARG RTK_ASSET=rtk-oss-x86_64-unknown-linux-musl.tar.gz
ARG RTK_ASSET_SHA256=4dec94a64035e08189ae82fd5408fe4ae9ae27a665fc07e3e3ec3c4c2d8e8a3e
# Hermes plugin half of RTK, vendored like hermes-lcm (see "Vendored Hermes
# plugins" further down): the rtk binary alone is inert because the pre_tool_call
# hook that runs `rtk rewrite` lives in the plugin. Source is the community
# catalog repo; the pin below was upstream HEAD on 2026-12-09, so vendoring
# freezes nothing that already moved.
ARG RTK_PLUGIN_PIN=4c5f8a5abdfd7980cba5ef02df86b8efe52c00d6
# Chrome for Testing + chrome-devtools-mcp, baked in (see "Chrome for Testing").
# The MCP server and the browser used to live on the data volume
# ($HERMES_HOME/home/.local) where a fresh volume had to re-download 414 MB and
# every browser upgrade meant editing config.yaml + restarting the watchdog.
# chrome-devtools-mcp publishes no artifact checksum; the SHA256 below is the
# hash of the exact CfT zip this ARG names, pinned so a silently re-published
# or region-shifted artifact cannot slip in.
ARG CHROME_VERSION=159.0.8154.112
ARG CHROME_SHA256=6b10f4a9d82f26bff4c2ad4884f3ff955245de7cd8c9ec0745eee485fdd2f4eb
ARG CHROME_DEVTOOLS_MCP_VERSION=1.17.0
ARG GH_VERSION=v2.108.0
ARG GH_ASSET=gh_2.108.0_linux_amd64.tar.gz
ARG GH_ASSET_URL=https://github.com/cli/cli/releases/download/${GH_VERSION}/${GH_ASSET}
# Official sqlite3 CLI matching the base image's bundled libsqlite3 3.53.4 in
# /usr/local/lib. Debian's /usr/bin/sqlite3 (compiled against 3.46.1) resolves
# /usr/local/lib first via ld.so.conf.d and refuses to run with "header and
# source version mismatch". Pin the matching tools zip under /usr/local/bin.
# DO NOT bump this with the base image. The pin is COUPLED to the libsqlite3 the base
# builds: v0.22.7 still sets `SQLITE_AUTOCONF_VERSION=3530400` upstream (re-checked in the
# tagged Dockerfile on this bump -- it has been 3530400 since v0.22.0) and installs
# libsqlite3.so.3.53.4 into /usr/local/lib. A 3.54 CLI resolves that 3.53.4 runtime
# library first (ld.so.conf.d) and refuses to start -- the exact failure this pin
# exists to avoid. Latest-tools-zip (3540000) is deliberately NOT taken. Bump only
# when the base's SQLITE_AUTOCONF_VERSION moves, and with the new zip's SHA256.
ARG SQLITE_VERSION=3530400
ARG SQLITE_ASSET_URL=https://www.sqlite.org/2026/sqlite-tools-linux-x64-${SQLITE_VERSION}.zip
ARG SQLITE_ASSET_SHA256=7a6f4d1720e4bc13faa3d934bfce37b816a496c0a2480deacd64cfd8be6cf224

LABEL org.opencontainers.image.title="hermes-office"
LABEL org.opencontainers.image.description="Hermes Agent image bundled with OfficeCLI, PPT Master, ImageMagick, Docling, pdfcpu, qpdf, poppler-utils, Bun, ClawMem, RTK, and common CLI utilities (gh, jq, less, ...)"
LABEL org.opencontainers.image.source="https://github.com/Keivry/hermes-office"
LABEL org.opencontainers.image.vendor="Keivry"
LABEL org.opencontainers.image.licenses="Apache-2.0, MIT"

ARG HERMES_OFFICE_VERSION
ARG HERMES_AGENT_VERSION

LABEL org.opencontainers.image.version="${HERMES_OFFICE_VERSION}"

USER root

RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    imagemagick \
    libcairo2-dev \
    libicu-dev \
    pandoc \
    patch \
    pkg-config \
    poppler-utils \
    qpdf \
    unzip \
    xz-utils \
    dnsutils \
    file \
    git-lfs \
    iproute2 \
    jq \
    less \
    lsof \
    mtr \
    net-tools \
    netcat-openbsd \
    rsync \
    sqlite3 \
    strace \
    traceroute \
    tree \
    wget \
    yq \
    zip \
    zstd \
    && rm -rf /var/lib/apt/lists/*

RUN curl -fsSL -o /usr/local/bin/officecli \
    "https://github.com/${OFFICECLI_REPO}/releases/download/${OFFICECLI_VERSION}/${OFFICECLI_ASSET}" \
    && chmod +x /usr/local/bin/officecli \
    && officecli --version

RUN curl -fsSL "${PDFCPU_ASSET_URL}" -o /tmp/pdfcpu.tar.xz \
    && tar -xJf /tmp/pdfcpu.tar.xz -C /tmp \
    && install -m 0755 /tmp/pdfcpu_${PDFCPU_VERSION}_Linux_x86_64/pdfcpu /usr/local/bin/pdfcpu \
    && rm -rf /tmp/pdfcpu.tar.xz /tmp/pdfcpu_${PDFCPU_VERSION}_Linux_x86_64

RUN curl -fsSL "${GH_ASSET_URL}" -o /tmp/gh.tar.gz \
    && tar -xzf /tmp/gh.tar.gz -C /tmp \
    && install -m 0755 "/tmp/gh_${GH_VERSION#v}_linux_amd64/bin/gh" /usr/local/bin/gh \
    && rm -rf /tmp/gh.tar.gz "/tmp/gh_${GH_VERSION#v}_linux_amd64" \
    && gh --version

RUN curl -fsSL "${BUN_ASSET_URL}" -o "/tmp/${BUN_ASSET_NAME}" \
    && curl -fsSL "${BUN_SHASUMS_URL}" -o /tmp/SHASUMS256.txt \
    && grep "  ${BUN_ASSET_NAME}$" /tmp/SHASUMS256.txt > /tmp/bun.sha256 \
    && (cd /tmp && sha256sum -c bun.sha256) \
    && unzip -q "/tmp/${BUN_ASSET_NAME}" -d /tmp \
    && install -m 0755 /tmp/bun-linux-x64-baseline/bun /usr/local/bin/bun \
    && rm -rf "/tmp/${BUN_ASSET_NAME}" /tmp/SHASUMS256.txt /tmp/bun.sha256 /tmp/bun-linux-x64-baseline \
    && bun --version

RUN curl -fsSL "https://github.com/rtk-ai/rtk/releases/download/${RTK_VERSION}/${RTK_ASSET}" -o /tmp/rtk.tar.gz \
    && echo "${RTK_ASSET_SHA256}  /tmp/rtk.tar.gz" | sha256sum -c - \
    && tar -xzf /tmp/rtk.tar.gz -C /tmp \
    && install -m 0755 /tmp/rtk /usr/local/bin/rtk \
    && rm -rf /tmp/rtk.tar.gz /tmp/rtk \
    && rtk --version

# ── Chrome for Testing + chrome-devtools-mcp (image-owned) ────────────────
# Both used to live on the data volume under $HERMES_HOME/home/.local: the MCP
# server (13 MB) and Chrome for Testing (414 MB unpacked). Keeping them there
# meant a fresh volume re-downloaded the browser, and every browser bump was a
# manual volume edit plus a config.yaml executablePath change plus a watchdog
# restart. Image-owned instead, at two stable paths that NEVER carry a version
# number (docker/cont-init.d/06-chrome-devtools-config rewrites config.yaml to
# point here; a version in the path is exactly what made the old wiring break
# on every upgrade).
#
# The browser needs no extra apt packages: the base image already carries the
# full Chromium runtime library set (verified: `ldd chrome | grep "not found"`
# is empty in the deployed container).
RUN set -eux; \
    mkdir -p /opt/tools/chrome; \
    curl -fsSL "https://storage.googleapis.com/chrome-for-testing-public/${CHROME_VERSION}/linux64/chrome-linux64.zip" \
        -o /tmp/chrome-linux64.zip; \
    echo "${CHROME_SHA256}  /tmp/chrome-linux64.zip" | sha256sum -c -; \
    unzip -q /tmp/chrome-linux64.zip -d /tmp/chrome-unzip; \
    cp -a /tmp/chrome-unzip/chrome-linux64/. /opt/tools/chrome/; \
    rm -rf /tmp/chrome-linux64.zip /tmp/chrome-unzip; \
    test -x /opt/tools/chrome/chrome; \
    chrome_version="$(/opt/tools/chrome/chrome --version)"; \
    echo "$chrome_version"; \
    printf '%s' "$chrome_version" | grep -q "${CHROME_VERSION}"

# --prefix pins the tree where CHROME_DEVTOOLS_MCP_BIN points; a bare `-g`
# would follow the base's PM-store prefix like the clawmem install above.
RUN set -eux; \
    npm install -g --prefix /opt/tools/chrome-devtools-mcp --no-fund --no-audit \
        "chrome-devtools-mcp@${CHROME_DEVTOOLS_MCP_VERSION}"; \
    test -x /opt/tools/chrome-devtools-mcp/bin/chrome-devtools-mcp; \
    mcp_version="$(/opt/tools/chrome-devtools-mcp/bin/chrome-devtools-mcp --version)"; \
    echo "$mcp_version"; \
    printf '%s' "$mcp_version" | grep -q "${CHROME_DEVTOOLS_MCP_VERSION}"

# Replace the broken Debian sqlite3 CLI with the official 3.53.4 tools zip so
# the CLI version matches the /usr/local/lib libsqlite3 the base image ships.
RUN curl -fsSL "${SQLITE_ASSET_URL}" -o /tmp/sqlite-tools.zip \
    && echo "${SQLITE_ASSET_SHA256}  /tmp/sqlite-tools.zip" | sha256sum -c - \
    && unzip -q /tmp/sqlite-tools.zip -d /tmp/sqlite-tools \
    && install -m 0755 /tmp/sqlite-tools/sqlite3 /usr/local/bin/sqlite3 \
    && rm -rf /tmp/sqlite-tools.zip /tmp/sqlite-tools \
    && sqlite3 --version

# npm 12 (the base's pinned npm -- 12.0.2 in v0.21.6, v0.21.7, v0.22.0, v0.22.1, v0.22.2,
# v0.22.3, v0.22.4, v0.22.5, v0.22.6 AND v0.22.7, checked in pm/lock.json) removed --unsafe-perm
# and now hard-errors on
# unknown CLI flags (EUNKNOWNCONFIG) instead of ignoring them. It was never
# needed here anyway: npm >= 7 runs lifecycle scripts as root by default, and
# clawmem ships no install/postinstall script of its own.
#
# --prefix /usr/local pins the global tree exactly where this image's ENV and
# PATH expect it (/usr/local/bin/clawmem). The base resolves node
# through a symlink into its PM store (/opt/hermes/tools/node-*/bin/node), so
# npm's implicit global prefix follows that store -- a directory that is not on
# the image PATH -- and a bare `-g` install would drop the clawmem CLI where
# neither CLAWMEM_BIN nor PATH can reach it. Asserted below, so it cannot
# regress silently again.
#
# --allow-scripts re-enables the one dependency install script npm 12 blocks by
# default (npm 11, in the previous base, ran it): node-llama-cpp's postinstall
# resolves the llama.cpp native binaries ClawMem loads when local models are on.
RUN npm install -g --prefix /usr/local --no-fund --no-audit \
        --allow-scripts=node-llama-cpp "clawmem@${CLAWMEM_VERSION}" \
    && test -x /usr/local/bin/clawmem \
    && node -e 'const fs=require("fs"); const pkg=JSON.parse(fs.readFileSync("/usr/local/lib/node_modules/clawmem/package.json","utf8")); console.log(`clawmem ${pkg.version}`)'

RUN mkdir -p /opt/tools \
    && curl -fsSL "${PPT_MASTER_ARCHIVE_URL}" -o /tmp/ppt-master.tar.gz \
    && tar -xzf /tmp/ppt-master.tar.gz -C /opt/tools \
    && mv "/opt/tools/ppt-master-${PPT_MASTER_VERSION#v}" /opt/tools/ppt-master \
    && rm -f /tmp/ppt-master.tar.gz \
    && chown -R hermes:hermes /opt/tools

# Hermes venv was created during base image build as root;
# make it writable so rtk-hermes and future pip-installed plugins
# can be added under USER hermes.
RUN chown -R hermes:hermes /opt/hermes/.venv

# The base deliberately keeps uv off PATH: PM resolves the pinned uv
# (0.13.5 in v0.22.7, in its own store) and hands build consumers Python environments,
# not installer executables -- /usr/local/bin gets node, npm and python3 but
# never uv. This image assembles its own third-party tool venvs under
# /opt/tools, so re-expose that same pinned binary through the same mechanism
# the base uses (a /usr/local/bin symlink) for the build only.
#
# pm.uv_launcher() is PM's read-only accessor for that binary; the obvious
# installed_package("uv") refuses it ("uv is internal PM tooling, not an
# application package"). The last uv consumer below removes the shim again, so
# the published image keeps upstream's "no installer on PATH" shape.
RUN UV_BIN="$(python3 -c 'import sys; sys.path.insert(0, "/opt/hermes"); from pm import uv_launcher; print(uv_launcher("uv") or "")')" \
    && test -x "$UV_BIN" \
    && ln -sf "$UV_BIN" /usr/local/bin/uv \
    && uv --version

# Install rtk-hermes into Hermes venv as root (venv may be root-owned in v0.18.0 base)
RUN uv pip install --python /opt/hermes/.venv/bin/python --no-cache-dir \
    "rtk-hermes==1.2.3"

# ── Upstream hotfix patches ──────────────────────────────────────────────
# Apply pending upstream fixes from patches/ (unified diff, `patch -p1`).
# Each .patch is applied in lexicographic order against /opt/hermes; a failing
# patch aborts the build so a half-patched image never ships. Remove a patch
# file once the fix is merged upstream and HERMES_AGENT_VERSION is bumped.
#
# ClawMem is NOT in this roster: it is a global npm install outside /opt/hermes,
# so its patches live in patches/clawmem/ and are applied against the installed
# package root by the "ClawMem package patches" step further down. The glob
# here cannot match them.
#
# As of v1.0.7 (2026-12-18 sweep) the roster is still 17 patches: this bump RETIRED NOTHING and
# RE-ANCHORED ONE (039 -- context only: approval/write_approval.py gained `_pending_dir()` as
# the first definition under the Pending store section, so hunk 1's trailing context line
# moved from `def _pending_path` to `def _pending_dir`).
#   UNCHANGED 16 (007, 008, 011, 014, 015, 016, 018, 032, 035, 036, 037, 038, 040, 043, 044,
#     045): re-checked against the tag, not the issue tracker -- every cited item is either
#     CLOSED-not-merged (#77100, #85713, #138896, #99680) or OPEN (#133799, #146765, #109061),
#     and each patch's discriminator is still absent from the pristine v1.0.7 source (007 0
#     hits, 008 0, 011 0, 015 0, 016 0, 018 0, 032 0, 035 0, 036 0, 037 0, 038 0, 039 0, 040
#     creates cron/scheduler_mcp.py, 043's sweep still in tools/mcp/handlers.py, 044 0, 045 0;
#     014 is a deletion patch and asserts the reverse).
#   Files this window changed inside the patch surface (7 of 23): agent/auxiliary_client.py
#     (case-insensitive header merge), agent/chat_completion_helpers.py (reply_held),
#     approval/write_approval.py (pending-write-id validation), cron/scheduler.py (managed
#     settings without a user config), gateway/slash_commands.py (/restart viability probe),
#     hermes_cli/config_defaults.py (ssh_sync_files/ssh_passthrough_env/prompt_suggestions +
#     model_catalog URL), hermes_constants.py (PROFILE_ID_RE \Z). None touches a patched
#     mechanism: offsets only, apart from 039's re-anchored context line.
#   Verified: 17/17 `patch -p1` real-apply in lexicographic order on a pristine v1.0.7 tarball
#     -> rc=0, fuzz 0 everywhere, zero .rej/.orig; per-patch marker discrimination checked
#     against the pristine tree; ruff --select F821 clean on every touched file; the 23 touched
#     .py files py_compile clean under python 3.14.9.
#
# As of v1.0.6 (2026-12-17 sweep) the roster is still 17 patches: this bump RETIRED NOTHING and
# RE-ANCHORED NOTHING (first sweep where every patch re-applied at fuzz 0; offsets only).
#   UNCHANGED 17 (007, 008, 011, 014, 015, 016, 018, 032, 035, 036, 037, 038, 039, 040, 043,
#     044, 045): re-checked against the tag, not the issue tracker -- every cited item is
#     either CLOSED-not-merged (#77100, #85713, #138896, #99680) or OPEN (#133799, #146765,
#     #109061), and each patch's discriminator is still absent from the pristine v1.0.6 source.
#   Files this window changed inside the patch surface (10 of 23): agent/auxiliary_client.py,
#     agent/chat_completion_helpers.py, agent/codex_responses_adapter.py (GPT-6.3 Astra
#     Persistent mode + timing-item replay), agent/title_generator.py (attachment title
#     previews), gateway/run_startup.py, gateway/slash_commands.py (reload-mcp grants),
#     hermes_cli/config_defaults.py, hermes_constants.py, plugins/web/firecrawl/provider.py,
#     tools/mcp/handlers.py (borrowed resource/prompt tool reconcile). None touches a patched
#     mechanism; offsets only.
#   Verified: 17/17 `patch -p1` real-apply in lexicographic order on a pristine v1.0.6 tarball
#     -> rc=0, fuzz 0 everywhere, zero .rej/.orig; per-patch marker discrimination checked
#     against the pristine tree; ruff --select F821 clean on every touched file; the 23 touched
#     .py files py_compile clean under python 3.14.9.
#
# As of v1.0.4 (2026-12-14 sweep) the roster is still 17 patches: this bump RETIRED NOTHING and
# RE-ANCHORED TWO (011, 037 -- context only, see the header).
#   UNCHANGED 15 (007, 008, 014, 015, 016, 018, 032, 035, 036, 038, 039, 040, 043, 044, 045):
#     re-checked against the tag, not the issue tracker -- every cited item is either
#     CLOSED-not-merged (#77100, #85713, #138896, #99680) or OPEN (#133799, #146765, #109061),
#     and each patch's discriminator is absent from the pristine v1.0.4 source (007 0 hits,
#     008 0, 011 0, 016 0, 018 0, 032 0, 035 0, 036 0, 037 0, 038 0, 039 0, 044 0, 045 0; 043's
#     sweep is still in tools/mcp/handlers.py; 040 creates cron/scheduler_mcp.py and 015's
#     marker is absent from DEFAULT_EXCLUDES; 014 is a deletion patch -- it removes the
#     hard-coded response_format from title_generator.py).
#   Files this tag changed inside the patch surface (7 of 23): gateway/session_lifecycle.py,
#     gateway/session.py and gateway/run_startup.py (RoutingIndexState refactor #168935/#168012),
#     agent/codex_responses_adapter.py (audio/video_read support, #169299/#169673),
#     hermes_cli/config_defaults.py (declarative SectionSchema defaults), agent/chat_completion_helpers.py
#     (audio eviction) and hermes_constants.py (.disk_reserve in LOCAL_RUNTIME_ROOT_DIRS). None of
#     them touches a patched mechanism: 038/008/014/016/039/045 re-applied at offsets only.
#   Verified: 17/17 `patch -p1` real-apply in lexicographic order on a pristine v1.0.4 tarball
#     -> rc=0, fuzz 0 everywhere, zero .rej/.orig; per-patch marker discrimination checked
#     against the pristine tree; ruff --select F821 clean on every touched file; the 23 touched
#     .py files py_compile clean under python 3.14.9 (23 files = 22 modified + cron/scheduler_mcp.py).
#
# As of v1.0.3 (2026-12-13 sweep) the roster is still 17 patches: this bump RETIRED NOTHING and
# RE-ANCHORED ONE (011 -- import-context only, see the header).
#   UNCHANGED 16 (007, 008, 014, 015, 016, 018, 032, 035, 036, 037, 038, 039, 040, 043, 044,
#     045): re-checked against the tag, not the issue tracker -- every cited item is either
#     CLOSED-not-merged (#77100, #85713, #138896, #99680) or OPEN (#133799, #146765), and each
#     patch's discriminator is absent from the pristine v1.0.3 source (007 0 hits, 008 0, 011 0,
#     016 0, 018 0, 032 0, 035 0, 036 0, 037 0, 038 0, 039 0, 043 0, 044 0, 045 0; 040 creates
#     cron/scheduler_mcp.py, and 014 is a deletion patch -- it removes the hard-coded
#     response_format from title_generator.py).
#   Notable upstream changes that do NOT retire anything: the built-in file tools
#     (tools/file_tools*.py, tools/fuzzy_match.py, tools/patch_parser.py, ...) were consolidated
#     into tools/builtin/files/ (#167492, with a hermes_agent/compat move table for old imports);
#     compression.prepare_ahead now defaults ON (inert here -- context.engine is lcm, so
#     agent_init's `isinstance(_cc, ContextCompressor)` branch never runs);
#     compression.codex_responses_native now defaults "auto" (inert here -- it needs provider
#     openai-codex plus an official Codex base URL).
#   Verified: 17/17 `patch -p1` real-apply in lexicographic order on a pristine v1.0.3 tarball
#     -> rc=0, fuzz 0 everywhere, zero .rej/.orig; per-patch marker discrimination checked
#     against the pristine tree; ruff --select F821 clean on every touched file; the 23 touched
#     .py files py_compile clean under python 3.14.9.
#
# As of v1.0.1 (2026-12-11 sweep) the roster is 17 patches: this bump RETIRED NOTHING and
# RE-ANCHORED ONE (011).
#   RE-ANCHORED 011: gateway/session_lifecycle.py replaced `_set_turn_marker_locked` with a
#     CAS-style `_persist_turn_marker(..., expected_token=)` over `_persist_entry_candidate`
#     (prepare/publish closures). The pid plumbing moved into `_persist_turn_marker` and
#     `mark_turn_active` now passes os.getpid(). Zero semantic change. The other two files
#     (gateway/run_startup.py, gateway/session.py) re-applied at offset +3.
#   UNCHANGED 16 (007, 008, 014, 015, 016, 018, 032, 035, 036, 037, 038, 039, 040, 043, 044,
#     045): re-checked against the tag, not the issue tracker -- the cited PRs are still
#     unmerged (#77100, #85285, #85713, #138896, #99680 closed-not-merged; #133799, #146765,
#     #109061 open) and marker greps for every mechanism still find none of them in the
#     pristine v1.0.1 source. 044's diff header also regained its missing `--- a/...` line so
#     `git apply --check` can validate the roster (the build's `patch -p1` never needed it).
#   Verified: every patch `patch -p1` real-applied in lexicographic order on a pristine v1.0.1
#     tarball -> rc=0, zero fuzz, zero .rej/.orig, 23 touched .py files compileall-clean under
#     python 3.14.9.
#
# As of v1.0.0 (2026-12-09 sweep) the roster is 17 patches: this bump RETIRED TWO and
# RE-ANCHORED TWO, and every other file re-applied unchanged.
#   RETIRED 041 (cron revive scheduled servers): v1.0.0's manager._select_new_servers() wakes
#     every configured server whose session is None (runtime._signal_reconnect) and
#     connection.run() re-registers tools on the way back. 041's initiation half is upstream;
#     its diagnostic scope log and its "wait for the wake" intent moved INTO re-anchored 040,
#     so no behaviour is lost.
#   RETIRED 042 (pm: mark pnpm build-only): upstream's `class Pnpm` now carries
#     `build_only = True` and pm/package.py has a `build_only` field documented as "optional on
#     a sealed install" -- the exact drift() exemption 042 faked with `optional = True`.
#   RE-ANCHORED 040 and 043 onto the rewritten MCP package: tools/mcp/registration.py and
#     tools/mcp/discovery.py no longer exist (the 13-module package replaced them), so 040 now
#     ships cron/scheduler_mcp.py::wait_for_ready() against tools.mcp.models/store/manager and
#     043's stale-sweep predicate moved to tools/mcp/handlers.py
#     (_register_connected_into_current_scope).
#   UNCHANGED 15 (007, 008, 011, 014, 015, 016, 018, 032, 035, 036, 037, 038, 039, 044, 045):
#     re-checked against the tag, not the issue tracker -- the cited PRs are still unmerged
#     (#77100, #85285, #85713, #138896, #99680 closed-not-merged; #133799, #146765, #109061
#     open) and each patch's mechanism is still absent from the tagged source.
#   Verified: every patch `patch -p1` real-applied in lexicographic order on a pristine v1.0.0
#     tarball -> rc=0, zero .rej/.orig, 23 touched .py files py_compile clean under python
#     3.14.9; 040 additionally unit-checked on the applied tree (no servers -> immediate;
#     readiness at +0.3s -> returns after one poll; never ready -> bounded by the deadline and
#     WARNed naming the server; probe raising -> non-fatal).
#
# As of v0.22.1 (2026-10-14) the roster was 9 patches: 033 was RETIRED on that bump (see the
# v0.22.1 sweep block below -- upstream main's 357986e58 + 3d8dfc1da landed the same fix, and
# both are ancestors of the tag). The other nine re-applied at fuzz 0 with zero .rej/.orig and
# needed no re-anchoring; 016 reports a standalone FAIL only because it depends on 015, and
# applies clean in lexicographic order. (034 was retired earlier, on the v0.21.7 bump.)
# 036 was ADDED on 2026-10-15 WITHOUT a base bump (roster 9 -> 10) -- see its own block near the
# end of this header. Note the number is the NEXT ONE IN THIS ROSTER, independent of
# patches/clawmem/036: the two rosters are applied by different globs against different trees and
# have never shared a sequence.
# 037 was ADDED on 2026-10-16 WITH the v0.22.2 base bump (roster 10 -> 11) -- see its own block
# near the end of this header.
# 038 was ADDED on 2026-10-16 WITHOUT a base bump (roster 11 -> 12). It is a FOLLOW-UP to 037 on
# the same symptom and a DIFFERENT root cause: 037 pads reasoning_text onto replayed items that
# exist, while a turn whose reasoning sidecar was never persisted replays ZERO items and had
# nothing to pad. BOTH stay -- 037 treats the all-turns-have-sidecars session shape, 038 the
# orphan-turn shape. See its own block near the end of this header.
# As of v0.22.7 (2026-11-04) the roster is 12 patches: that bump RETIRED NOTHING and RE-ANCHORED
# TWO (008 and 037), both re-derived against the tag rather than shipped on fuzz. 008's single
# setup_quick.py hunk only landed with fuzz 2 because upstream added a `#134593` subset guard
# immediately above it; 037's codex.py import hunk FAILED outright because upstream turned that
# one-line import into a multi-line block that also imports responses_endpoint_quirks -- its
# import is now re-anchored after the block, and the two hunks that had applied with fuzz 1 carry
# full context in the regenerated diff. The other ten applied fuzz 0 unchanged (offsets only:
# 011 +28/+7/+11x3/+56x6, 014 +69, 015 +1/+1/+2, 018 +64/+31, 032 +25, 035 +1/+1/+5,
# 036 +1/+21, 038 +37x2; 007 and 016 emitted no offset line at all).
# As of v0.23.5 (2026-11-28) the roster is 18 patches: this bump RETIRED NOTHING and needed
# ZERO RE-ANCHORS. All 18 applied at offset 0 / fuzz 0 in lexicographic order on a pristine
# v0.23.5 tarball; all 24 target files py_compile clean, zero .rej/.orig. Upstream changed 10 of
# the 24 targets between the tags (auxiliary_client, chat_completion_helpers, the checkpoints
# manager, title_generator, cron/scheduler, gateway/run_startup+session+session_lifecycle,
# config_defaults, pm/packages) and every change landed outside the patched hunks (Gemini
# transport split, checkpoint git resolver, held-route bookkeeping, uv-cache seeding). No cited
# PR moved: #77100/#85713/#138896/#99680 remain CLOSED-unmerged and #133799/#146765/#109061
# OPEN; marker greps still find none of the patches' mechanisms in the pristine tree.
# As of v0.23.4 (2026-11-24) the roster is 16 patches: this bump RETIRED NOTHING and needed
# ZERO RE-ANCHORS. All 16 applied fuzz 0 on a pristine v0.23.4 tree. Upstream changed only four
# of the patch-target files (cron/scheduler.py run_job restructure, gateway/run_startup.py status
# reporter, the Matrix adapter's mkdir_under_hermes_home calls, skill_manager_tool's desc-limit
# wiring) and every one of those changes landed outside the patched hunks. No cited PR moved:
# #77100/#85285/#85713/#138896/#99680 remain CLOSED-unmerged and #133799/#146765/#109061 OPEN.
# As of v0.23.3 (2026-11-20) the roster is 16 patches: this bump RETIRED NOTHING and
# RE-ANCHORED FOUR (015, 016, 037, 038). v0.23.3 moved the checkpoint manager from
# tools/checkpoint_manager.py to agent/checkpoints/manager.py (the storage-layer split), so
# 015 (one DEFAULT_EXCLUDES entry) and 016 (bare-repo self-heal + retry) were re-derived
# against the new module -- path change only, zero semantic change. The same release
# refactored _replay_reasoning_items to return _ReplayItem(position, wire) objects; 037's two
# adapter hunks and 038's synthetic-item append were re-anchored onto that shape (the pad goes
# into `wire` before from_stored, and the synthetic item is wrapped in
# _ReplayItem.from_stored({}, ...) so the later sorted(...) has a position). A plain dict
# there would have raised AttributeError on the first orphan turn. The other twelve applied
# fuzz 0 unchanged on a full pristine v0.23.3 tarball; zero .rej.
# As of v0.23.2 (2026-11-17) the roster is 16 patches: this bump RETIRED NOTHING and
# RE-ANCHORED ONE (007), because upstream moved tools/send_message_senders.py to
# gateway/outbound/senders.py (the tool entrypoint stays in send.py; the per-platform
# senders live in senders.py). Re-deriving it exposed a latent bug in the v0.23.1 form:
# senders.py has no `import asyncio`, so the added asyncio.get_running_loop() raised
# NameError inside the helper's try/except, which returned True (legacy direct await)
# and made the bridge dead code. The re-anchor adds the import explicitly. The other
# fifteen applied fuzz 0 unchanged on a full pristine v0.23.2 tarball; zero .rej.
# As of v0.23.1 (2026-11-10) the roster was 15 patches: that bump RETIRED NOTHING and
# RE-ANCHORED THREE (007, 015, 016). 015 was SHRUNK from 4 hunks to 1: v0.23.1 now calls
# _write_default_excludes() on the existing-store path as well as after init, so our
# _ensure_store_excludes() helper became redundant; only the `node-compile-cache/` entry in
# DEFAULT_EXCLUDES is still missing upstream. 016's last hunk was re-anchored from that removed
# helper onto _write_default_excludes(); 007's two context hunks had drifted (fuzz 1) and were
# regenerated from a clean applied tree with full context. The other twelve applied fuzz 0
# unchanged. 015 still precedes 016 in lexicographic order.
# `ls patches/*.patch | wc -l` is the truth, not this paragraph: it read 7 through the
# v2026.9.24 sweep while the disk held 9, and 10 while the disk held 11. Reconcile it
# against the disk every sweep before trusting any count here.
# 040 was ADDED on 2026-11-09 WITHOUT a base bump (roster 13 -> 14, per `ls patches/*.patch`): it vendors upstream PR
# #146765 (OPEN, fix/cron-mcp-startup-readiness) -- a scheduled tick now OBSERVES an in-flight
# MCP recovery for up to 15s (shared with discovery) before the agent snapshots its tool surface,
# and a missed deadline WARNs with the still-recovering server names instead of the scheduler
# silently booking a green tool-less run. Motivating symptom here: v0.22.7 + multiplex_profiles
# true + chrome-devtools -- every cron tick after the process's first stdio idle recycle ran
# without mcp__chrome_devtools__* (interactive sessions kept them) and agent.log carried no MCP
# line at all, because _init_cron_mcp_tools() simply saw an empty discovery result. Scope limit:
# the patch never INITIATES a reconnect, so if "MCP recovery deadline reached" keeps appearing the
# next move is the initiation side (#109061 / #140429), not a re-anchor of 040. Verified on a
# pristine cron/ copy: scheduler.py hunk at offset -20, new module created, both py_compile clean,
# no .orig/.rej; upstream's tests/cron/** hunks are stripped (the image ships no tests/ tree).
# 041 was ADDED on 2026-11-09 in the same breath (roster 14 -> 15) and DEPENDS ON 040: it patches
# cron/scheduler_mcp.py, the module 040 creates, so the lexicographic order is load-bearing and a
# missing 040 fails the build on an unanchorable hunk instead of shipping half a fix (same
# precedent as 016 depending on 015). It is deployment-local, not an upstream PR. 040 only
# OBSERVES a recovery already in flight and stays silent when the run's scope holds no server
# object -- which is exactly this deployment's cron failure mode, so 040 alone would have waited
# zero seconds and changed nothing. 041 initiates the cheapest sufficient action per server (heal
# the profile overlay from a shared live connection, re-wake a recycled stdio session, or spawn
# the server for this run), logs the scope + configured names + not_connected triple every tick,
# and always leaves a WARNING when the tick still ends up with zero MCP tools. Verified on a
# pristine cron/ copy: both patches apply in order, py_compile clean, the result is byte-identical
# to the tree the control-flow, branch and real-29-tool end-to-end tests ran against. Its own
# limit: it repairs the scheduled run, not process-wide registration, and an empty per-profile
# config cannot be conjured -- it is named in the WARNING instead.
# As of 2026-11-10 (on the v0.23.1 base; carried unchanged into v0.23.2) the roster is 16
# patches: 042 was ADDED
# WITHOUT a base bump (roster 15 -> 16). v0.23.1 moved the workspace build from npm to
# pnpm and pm/lock.json now pins pnpm 12.15.0, but pnpm is installed in the build stages
# only -- the runtime stage carries none by design. `class Pnpm` in pm/packages.py has no
# `optional` flag, so pm.drift() treats it as a required runtime package and every CLI
# dispatch plus every gateway boot reports `install out of sync (pnpm: not installed or
# outdated)` with a `rebuild the artifact` remedy that cannot fix it. 042 sets
# `optional = True` (one attribute, no behaviour change beyond drift()); RETIRE it once a
# tag's pm/packages.py marks Pnpm optional/internal or drops pnpm from pm/lock.json.
# Verified: dry-run and real apply rc=0 with zero fuzz/.rej on the 15-patch tree,
# py_compile + repo ruff clean, check_structure clean, and a drift() probe that reports
# {pnpm, node} before the patch and {node} after it.
# 043 was ADDED on 2026-11-25 WITHOUT a base bump (roster 16 -> 17). It is a FOLLOW-UP to
# 040/041 on the same nightly failure and closes the half those two left open. On v0.23.4 the
# 00:30 tick still logged the same triple (the 06:00 tick too, harmlessly -- its job uses no
# MCP tools):
#   MCP scope=/opt/data configured=1 (chrome-devtools) not_connected=-
#   MCP recovery deadline reached: chrome-devtools
#   no MCP tool registered for this run ... -- scheduled tools stay off this tick
# with no "MCP revival ..." line, while the same gateway PID served 33 tools to interactive
# sessions and logs/mcp-stderr.log showed a clean handshake. Two defects, each sufficient on
# its own: (1) mcp_servers_ready() counts a stdio session recycled by idle_timeout_seconds as
# ready (it only checks that a server object exists for the scope), so 041's revive_and_wait()
# skipped _revive_one() and spent the 15s budget observing nothing; (2) the overlay's stale
# sweep in register_connected_into_current_scope() treated "session is None" as a dead
# connection and deregistered the scope's MCP tools, after which the reconnect path skipped
# re-registration because _registered_tool_names was already non-empty. 043 (a) spares
# _is_recycled_stdio() in that stale predicate, (b) gates the revival set on the same
# _registered_and_ready() predicate wait_for_recovery() uses, and (c) re-publishes through an
# idempotent _ensure_registered() after the wake. idle_timeout_seconds stays at 900 on
# purpose: 0 would pin the MCP to /opt/data/state/chrome-profile forever and break the
# bridge fallback with profile_locked_by_gateway_mcp. Deployment-local, not an upstream PR;
# retire it once upstream stops stripping dormant stdio entries (file the issue first -- the
# predicate looks like a regression from the per-scope overlay work). Verified on a pristine
# v0.23.4 tree: both hunks apply at fuzz 0 in lexicographic order after 042, no .rej/.orig,
# py_compile clean, reverse dry-run clean, and a fake-server probe (dormant revived, healthy
# skipped, register-once).
# 044 was ADDED on 2026-11-26 WITHOUT a base bump (roster 17 -> 18). Self-hosted
# Firecrawl (172.16.2.168:3002, latest open-source build) rejects firecrawl-py's
# unconditional scrape defaults maxAge/storeInCache with 400 "Unrecognized key in body";
# upstream main still injects them, so upgrading either side does not fix it. The direct
# self-hosted route now uses the plugin's existing v2 REST client ({url, formats,
# timeout} / {query, limit}) instead of the SDK; a cloud URL, the managed gateway and
# the keyless ring keep their current clients. Behavior-verified RED -> GREEN against
# the live instance: pristine 400 on example.com, patched 958 chars and search 200.
# Re-anchor on _KeylessFirecrawlClient.__init__/_post and the client-construction block
# in _get_firecrawl_client(); retire when SDK injection stops for self-hosted endpoints.
# 17 were retired at v2026.9.11 (v0.21.2):
# 009/010 (empty tool_calls dedup + wire boundary), 012 (gateway stderr
# timestamps) and 013 (update_cmd SyntaxWarning) went in earlier tags; the
# rest were retired on this bump after every one of their upstream merge
# commits was verified an ancestor of v2026.9.11 (gh api
# compare/v2026.9.11...<mergeCommit> == "behind"):
#   017 #101864 opencode-session-affinity | 019 #100972 FIFO overflow rescue |
#   020 #101968 muse-spark tool-use enforcement | 021 #101949 muse-spark 1M
#   context | 022 #101948 muse-spark 1.3 catalog | 023 #101499 /goal admin
#   gate | 024 #100909 Matrix password credential | 025 #101118 shutdown
#   quiesce | 026 #100746 provider-overflow recovery | 027 #101483 GitSpawn
#   RCE | 028 #100967 tool-loop guardrails | 029 #100979 tool-search
#   validation | 030 #100135 init fallback chain.
# NOTE: 020-022 were the Muse Spark vendors. They are dropped because upstream
# now carries them, NOT because this deployment stopped using muse-spark — the
# two reasons happen to coincide.
#
# 2026-09-22 sweep (v2026.9.21 / v0.21.4): roster 8 -> 7. This tag is a patch
# rollup of 1,812 PRs / 5,071 non-merge commits, so upstream drift was expected.
# Every patch was re-verified three ways against a pristine checkout of the tag:
# (a) a real `patch -p1 --dry-run` FORWARD and REVERSE per file, (b) every added
# line searched in the tagged source, (c) the upstream issue/PR state plus
# `gh api compare/v2026.9.21...<mergeCommit>` ancestry. No survivor's fix is
# upstream: #77100 is still CLOSED-not-merged and #44347 / #85207 / #85713 /
# #78888 / #65349 / #83036 are still OPEN, while each flagged bug is still
# present in the tagged source (no active_turn_pid / active_turn_owner_alive,
# no node-compile-cache exclude, _repair_bare_repo_dirs still called ONLY from
# _gc_store, no file_read toolset, no Matrix adapter-loop bridge,
# title_generator still sends response_format).
# 4 of 7 re-applied unchanged (offset-only); 011, 014 and 018 were re-anchored.
#
# All 7 were re-verified against v2026.9.21 by a real `patch -p1` apply in
# lexicographic order on a pristine checkout (rc=0, zero .rej/.orig, every
# touched file compiled), plus a functional check of 018's new signature.
#
# 2026-09-24 sweep (v2026.9.24 / v0.21.5): roster stays at 7. Patch rollup of 460
# PRs / 1,610 non-merge commits (curated notes deferred to v0.22.0) -- drift was
# checked, not assumed: (a) every patch real-applied to a pristine checkout in
# lexicographic order, (b) upstream issue/PR state plus merge-commit ancestry vs
# v2026.9.24, (c) each flagged bug still present in the tagged source.
# No survivor's fix is upstream: #77100 is still CLOSED-not-merged and #44347 /
# #85207 / #85285 / #85713 / #78888 / #65349 / #83036 are still OPEN.
# 007 STAYS despite its closing comment claiming the generic loop bridge covers the
#   same ground: that bridge lives in _send_via_adapter (slack/wecom + the plugin
#   fallback), while matrix dispatches through _CHUNKED_ROUTES ->
#   _send_matrix_via_adapter, and cron standalone delivery still runs the send under
#   asyncio.run() on a fresh thread loop (cron/scheduler_delivery.py) -- the loop
#   mismatch 007 bridges is therefore still reachable.
# 016 STAYS: its upstream triage comment names #65354 as the fix, but that PR is OPEN.
# 011 was RE-ANCHORED: upstream replaced the _now() argument at its mark_turn_active
#   call site with datetime.now(timezone.utc); the other 6 re-applied offset-only.
# Verified: 7 x `patch -p1` on a pristine v2026.9.24 tree -> rc=0, zero .rej/.orig,
# all 12 touched files py_compile clean, per-patch markers present, plus a functional
# check of 018 (custom:opencode -> True, commandcode -> False, x-opencode-session
# merged, oneshot- fallback intact, unrelated custom provider untouched).
#
# 2026-10-09 sweep (v0.21.6): roster 9 -> 8. This tag is the first patch rollup from
# upstream's new stable pipeline -- 2,106 merged PRs / 8,867 non-merge commits / 8,342
# changed files -- and the curated notes are deferred to v0.22.0, so drift was checked,
# not assumed: (a) every patch real-applied to a pristine checkout of the tag in
# lexicographic order, (b) upstream issue/PR state plus merge-commit ancestry vs
# v0.21.6, (c) each flagged bug still present in the tagged source, (d) a functional
# check per patch on the freshly applied tree.
# 031 RETIRED: upstream b46f182f8 "fix(skills): render per-op diffs for staged batch
#   skill writes" landed the same fix and goes further -- _batch_pending_diff() also
#   renders each op against what the previous op left staged, which 031 did not. The
#   PR 031 cited (#99722) is still OPEN, which is exactly why this sweep checks the
#   source and the ancestry instead of the issue state.
# 016 KEPT and REWRITTEN: the checkpoint refactor moved gc into
#   checkpoint_pruning.Pruner.reclaim(), which recreates refs/heads + branches -- but
#   only AFTER a `_git()` call that RAISES on failure. A failed or timed-out gc
#   (upstream documents gc being killed by the store timeout) therefore skips the
#   repair and leaves the store unusable forever: every later command, including the
#   next prune's gc, dies with `fatal: not a git repository`, so the repair can never
#   run again. The old _gc_store() called _repair_bare_repo_dirs() through a _run_git()
#   that never raised, so the refactor made this strictly more fragile. 016 re-adds
#   _repair_bare_repo_dirs() (upstream deleted it) and keeps both the proactive repair
#   and the retry-on-fatal. Mechanism verified, not copied: git needs HEAD + objects/ +
#   refs/ to treat a directory as a repository, removing refs/ reproduces the exact
#   fatal this deployment logged (errors.log.2, 2026-08-21), the repair's
#   mkdir(parents=True) on refs/heads also restores refs/, and _run_git recovers.
# 015 KEPT: DEFAULT_EXCLUDES still lacks node-compile-cache/ and info/exclude is still
#   written only at store init, so a pre-existing store never picks the pattern up.
#   Re-anchored onto v0.21.6's reformatted DEFAULT_EXCLUDES (comment-per-group) and the
#   reshaped _init_store.
# 011 KEPT: #85207/#85285 still OPEN. Upstream added its own active_turn_token /
#   active_turn_started_at pairing, but recover_interrupted_turns() promotes a FRESH
#   marker to resume_pending without ever asking whether the owning process is alive,
#   so the detached-restart double loop 011 closes is still reachable. Re-anchored onto
#   the new _set_turn_marker_locked signature (the old hunks needed fuzz 2).
# 032 KEPT: still a flat `len(out) > 3000` cap in gateway/slash_commands.py, and the
#   truncation note now lives in locales/*.yaml with the same wrong hard-coded
#   ~/.hermes/pending/skills/<id>.json path. Re-anchored to post-process that i18n note.
# 007/008/014/018 unchanged in substance: #77100 CLOSED-not-merged, #44347 OPEN,
#   #85713 OPEN, and 018 is office-specific -- re-checked against the tagged source.
#   All four re-applied offset-only.
# Verified on the v0.21.6 bump: 8 x `patch -p1` on a pristine 818c13be tree -> rc=0,
# zero fuzz, zero .rej/.orig, all 13 touched files byte-identical to the authored tree,
# py_compile + compileall(agent/gateway/tools/hermes_cli) clean, and 38 functional
# assertions across 007/011/014/015/016/018/032 on the freshly applied tree.
#
# 033 ADDED same day (2026-10-09), after the sweep above, roster 8 -> 9: v0.21.6 turned
# enabled plugins into uv workspace members, and pm/workspace.py::_workspace_member()
# writes `[project] name = hermes-plugin-<key>` onto a "virtual" member (no
# [build-system], no tool.uv.package) without ever ensuring a `version`. hermes-lcm
# ships a tooling-only pyproject.toml (only [tool.ruff], no [project] at all), so the
# generated member had a [project] table with a name and no version and uv refused the
# WHOLE workspace: "uv lock exited 2: ... the required project.version field is neither
# set nor present in the project.dynamic list". Every plugin enable/install/update in
# the home then fails with AdmissionRefused, and the left-core migration could not
# install the Home Assistant plugin, leaving `platform 'homeassistant' references
# unknown toolset 'hermes-homeassistant'` behind it. 033 gives the generated virtual
# member the same "0.0.0" placeholder the manifest-only branch already writes, unless
# the plugin declares a static or dynamic version. Local fix: upstream main carries the
# same code (diffed 2026-10-09), so there is nothing to cite upstream yet.
# Verified: `patch -p1` rc=0 on a pristine 818c13be tree (no fuzz, no .rej/.orig,
# py_compile + check_structure clean), and end-to-end in
# ghcr.io/keivry/hermes-office:latest with the file bind-mounted over the image copy:
# `hermes plugins enable hermes-lcm` fails with the production error without it and
# completes (lock + install + enable) with it, generating a member pyproject carrying
# name + version = "0.0.0".
#
# 034 ADDED 2026-10-09, roster 9 -> 10 (a BACKPORT, not a local invention): upstream 51609d82
# ("fix(solstice): load the transport on first use, not at discovery (#134233)", committed
# 2026-10-08T22:06Z) is newer than our base, so the image ships the noise it fixed. The bundled
# solstice provider imported `.transport` at module level, and that transport imports
# agent.gemini_native_adapter, which does a module-level `import httpx`. The PM worker runtime
# (/opt/hermes/pm-runtime, include-system-site-packages=false, deliberately carrying no
# application dependencies) has no httpx, and the left-core migration / dependency sync imports
# hermes_cli.config, which discovers model-provider plugins on import -- so every boot logged
# "Failed to load bundled provider plugin solstice: No module named 'httpx'" on an otherwise
# clean start. That was worse than cosmetic: the lean runtime registered 49 providers instead of
# 50, i.e. the whole solstice profile was dropped, not just its HTTP client. (The gateway venv
# has httpx 0.28.1 and always loaded it fine -- nothing was broken in the real runtime.) 034
# moves INFERENCE_BASE_URL into the package __init__ -- the only thing discovery needs from the
# transport module -- and imports SolsticeClient inside SolsticeProfile.create_client(), so the
# plugin imports wherever profiles are discovered and the transport loads on first use, in a
# process that has the app's HTTP stack.
# RETIRED on the 2026-10-13 (v0.21.7) bump -- see that sweep block above:
# compare/v0.21.7...51609d82 == "behind" and the tagged source carries the same fix, so
# this file was deleted from patches/.
# NOT carried from the same commit: transport.py's `Dict[str, str]` -> `dict[str, str]`
# annotation normalization (unrelated and cosmetic).
# Verified: `patch -p1` rc=0 on a pristine 818c13be tree (no fuzz, no .rej/.orig, py_compile +
# ruff clean, AST assertions on INFERENCE_BASE_URL's single home and the lazy import), and
# end-to-end in ghcr.io/keivry/hermes-office:v0.21.6 with the pair bind-mounted over the
# installed copies: pm-runtime `import hermes_cli.config` prints the warning and reports 49
# providers / solstice absent before, and prints nothing with 50 providers / solstice registered
# after; the gateway venv still reports 50 providers and create_client(api_key=...) returns a
# SolsticeClient on https://generativelanguage.googleapis.com/v1alpha.
#
# 035 ADDED 2026-10-12, roster 10 -> 11 (a LOCAL feature gap, nothing upstream to cite): the
# Matrix adapter only routes a human reaction to the built-in reaction PROMPTS it is currently
# waiting on (in-memory registry, default expires_at 300s), and it silently drops everything
# else; there is no way for an out-of-tree consumer to be told about a click, and no signal at
# all for "un-reacted". The todo/reminder system needs exactly that: a reminder message sent at
# 09:00 must still complete the item when the capsule is clicked hours later, and un-clicking it
# (a removed reaction) must undo the completion. 035 forwards human reactions that no built-in
# prompt claims to the official `set_reaction_handler` hook as `reaction:added`, and handles
# `m.room.redaction` as `reaction:removed` -- Matrix has no "un-react" event, so removing a
# reaction IS a redaction of the reaction event and the payload carries the redacted event id
# (`redacts`). Out-of-tree consumers therefore get a stable contract: reaction payload fields
# `reaction` / `message_ts` / `event_ts` / `redacts`. The built-in prompt path is untouched
# (claimed reactions never reach the hook), so approvals and other prompts behave as before.
# RETIRE if upstream ever routes unclaimed reactions to a public hook.
# Verified on a pristine 818c13be tree: `patch -p1` rc=0 (no fuzz, no .rej/.orig), reverse
# `--dry-run` rc=0, py_compile clean, ruff check + ruff format clean on the added lines, and
# check_structure.py asserts the structural delta exactly -- MatrixAdapter 125 -> 127 methods,
# 1 new top-level function, no class-body indentation drift.
# 2026-10-13 sweep (rc.15-v0.21.7 / v0.21.7): roster 11 -> 10. This is the base that
# carries the dependency-generation fix this deployment was waiting for -- upstream
# fe2b130b, shipped in v0.21.7: pm/recovery.py::_baseline_gaps() compares the image's
# baked extras against the recorded selection and restores whatever is missing on boot
# (VERIFIED in the tagged source: 2 hits in pm/recovery.py of a v0.21.7 tree).
# Drift was checked, not assumed: (a) every patch real-applied to a pristine v0.21.7
# tree in lexicographic order, (b) upstream issue/PR state plus merge-commit ancestry vs
# v0.21.7, (c) each flagged bug still present in the tagged source, (d) a per-patch
# intent assertion on the freshly applied tree.
# 034 RETIRED -- the backport landed. `gh api compare/v0.21.7...51609d82` == "behind"
#   (the fix commit IS an ancestor of the tag); the tag's
#   plugins/model-providers/solstice/__init__.py carries INFERENCE_BASE_URL at module
#   level and imports SolsticeClient inside create_client() (line 49), and a real
#   `patch -p1` reports "Reversed (or previously applied) patch detected" -- exactly the
#   retire condition the 034 block below named. Nothing left to fix, nothing to apply.
# 011 KEPT, RE-ANCHORED. #85207/#85285 still OPEN, and recover_interrupted_turns() still
#   promotes a FRESH marker to resume_pending without asking whether the owning PID is
#   alive -- the detached-restart double loop is still reachable. Exactly one hunk (#4)
#   failed, on a pure text drift: upstream now writes `datetime.now(UTC)` where the
#   patch rewrote `datetime.now(timezone.utc)` at the same call site. The hunk was
#   re-authored against the tagged line (fuzz 0 now, no .rej). Also dropped the quotes
#   from the new helper's `entry: "SessionEntry"` annotation: the file carries
#   `from __future__ import annotations`, so ruff UP037 flags them -- the previous sweep
#   shipped them, ruff check is clean now.
# 016 KEPT, RE-ANCHORED (the user chose rewrite over retire). #65349/#83036 still OPEN
#   and upstream still has NO _repair_bare_repo_dirs anywhere in the tree (`grep -rn` = 0
#   hits, while v2026.9.24 still defined it) -- the patch can no longer lean on a
#   pristine definition and re-declares the helper, which is what it already did.
#   Exactly one hunk (#3) failed: upstream's subprocess.run() call grew `check=False,`.
#   The retry loop was re-authored around the new call. The premise is unchanged -- a
#   failed/timed-out gc still skips Pruner.reclaim()'s repair entirely.
# 033 KEPT as-is. v0.21.7 still writes `[project] name = hermes-plugin-<key>` onto a
#   virtual workspace member without ensuring a version
#   (pm/workspace.py::_workspace_member), and the patch still applies CLEAN -- itself
#   the proof it is unfixed: had upstream done it, the hunk would apply REVERSED like
#   034's did.
# 007/008/014/015/018/032/035 unchanged in substance, all re-applied at fuzz 0:
#   #77100 CLOSED-not-merged; #46365, #57546, #72515 and #72847 all CLOSED but with
#   mergedAt = null (never merged -- the trap this check exists for); #44347, #85713 and
#   #78888 still OPEN; 018's cited fix commit d4f6e5ac is "diverged" from v0.21.7 (not
#   an ancestor, so not in the tag); 032/033/035 cite no upstream issue at all.
# Verified on this bump: 10 x `patch -p1` on a pristine v0.21.7 tree -> rc=0, zero fuzz,
# zero .rej/.orig, and every touched file BYTE-IDENTICAL to the authored tree (`diff -r`
# clean). py_compile + compileall clean on all 15 touched files, ruff check clean,
# check_structure.py clean on both re-anchored files (session_lifecycle 13 -> 13 methods
# + the new top-level helper present; checkpoint_manager 20 -> 20 methods, no class-body
# nesting), plus 19 + 7 intent assertions on the re-anchored trees.
#
# 2026-10-14 sweep (v0.22.0 -- git tag e06df9c2, docker index digest
# sha256:c69536a39e885b8943329bda68cdf44492458b96aa74a212239bde9d2aeb406a): roster stays at
# 10. Base moved rc.15-v0.21.7 -> the bare `v0.22.0` tag. The window is narrow (v0.21.7
# tagger 2026-10-12T05:53:37Z -> v0.22.0 tagger 2026-10-14T03:21:39Z), so drift was checked,
# not assumed: (a) every patch real-applied to a pristine v0.22.0 tree in lexicographic
# order, (b) upstream issue/PR state plus merge-commit ancestry vs v0.22.0, (c) each flagged
# bug still present in the tagged source, (d) the per-file commit enumeration inside the
# window.
# NOTHING RETIRED AND NOTHING RE-ANCHORED -- the first sweep in this repo's record where no
# patch needed touching: every one applied at fuzz 0 with zero .rej/.orig, and the offsets
# that remain are pure context drift (007 +22, 008 +7/+15/+2, 011 -13, 014 +69, 015 +2,
# 018 +182/+64, 033 -11; 016, 032 and 035 applied dead-on). Ancestry agrees: #44347, #85207,
# #85285, #85713, #65354, #78888, #65349 and #83036 are all still OPEN, #77100 is still
# CLOSED-not-merged, and 018's cited fix commit d4f6e5ac is still "diverged" from the tag.
# Each premise was re-confirmed against the tagged source rather than inferred from those
# states: no `file_read` in toolsets.py (008); no active_turn_pid / active_turn_owner_alive
# anywhere in gateway/ or agent/ (011); title_generator.py still carries exactly one
# `extra_body={"response_format"` (014); no `node-compile-cache` in
# checkpoint_manager.DEFAULT_EXCLUDES (015); `_repair_bare_repo_dirs` still 0 hits tree-wide,
# so 016 keeps re-declaring it (016); no `_is_opencode_custom_name` (018);
# `_skill_diff_char_budget` absent while the flat `len(out) > 3000` cap still sits at
# gateway/slash_commands.py:917 (032); plugins/platforms/matrix/adapter.py still never calls
# `set_reaction_handler` and has no m.room.redaction handler (035).
# 033's retirement trigger is now NAMEABLE, and it is the interesting result of this sweep.
# Upstream main fixed the same gap on 2026-10-14T02:51:08Z (committer date) with 357986e58
# "fix(pm): give generated virtual workspace members a project.version" -- the exact change
# 033 makes -- widened by 3d8dfc1da "fix(pm): stage a version for version-less buildable
# plugin members too", which hoists the staging OUT of `if virtual:` so buildable members
# are covered too (a superset of 033). The v0.22.0 tag carries NEITHER: `gh api
# compare/v0.22.0...357986e58` == "diverged" and `compare/v0.22.0...main` == "ahead by 119 /
# behind 0", i.e. both commits are ancestors of main and NOT of the tag (they landed on main
# after the release branch was cut). The tagged source settles it -- pm/workspace.py:273-274
# still sets only [project].name in the virtual branch, and line 284's `version = "0.0.0"`
# belongs to the DIFFERENT manifest-only plugin-deps path further down, which is precisely
# the template 033's header names.
# => 033 STAYS on v0.22.0. RETIRE IT on the first base bump whose tag contains 357986e58:
#    the tell is the `if virtual:` branch staging a project.version (or 033 applying REVERSED).
# Verified on this bump: 10 x `patch -p1` on a pristine v0.22.0 tree -> rc=0 on every patch,
# fuzz=0, FAILED=0, REVERSED=0, zero .rej/.orig, all 15 touched files py_compile clean -- and,
# because that tree was not the one shipped, the built image (hermes-office:test-v0.22.0, from
# this Dockerfile) was exercised end to end: s6 boot with all five cont-init hooks green,
# gateway up under s6 with restarts=0, the cron ticker firing a probe job on schedule, 59
# plugins discovered / 55 enabled with all six of this home's plugins loaded, a real
# api_server session logging `Memory provider 'clawmem' registered (5 tools)` + `activated`,
# and every boot-time dependency re-resolution (pm/recovery.py::_baseline_gaps) exiting 0.
#
# 2026-10-15 sweep (v0.22.1 -- git tag 297552a9, claimTag rc.5-v0.22.1, docker index digest
# sha256:861c9756ed6c558530c73d5c27860343b00c0d5efd6997a1d8ec6416c8a2b485 == stable == latest,
# release published 2026-10-14T23:59:24Z): roster 10 -> 9.
# 033 RETIRED -- this is exactly the base bump the v0.22.0 sweep named as its retirement
#   trigger ("RETIRE IT on the first base bump whose tag contains 357986e58"). The trigger
#   fired: `gh api compare/v0.22.1...357986e58` == behind 2213, `...2a10164cd` == behind 2212,
#   `...3d8dfc1da` == behind 2211 -- all three fix(pm) commits are ancestors of the tag, so
#   the fix IS in v0.22.1. The tagged source confirms it at the level 033 anchored to:
#   pm/workspace.py stages the placeholder version OUTSIDE the `if virtual:` branch
#   (line 281: `if project is not None and "version" not in project and "version" not in
#   project.get("dynamic", ()): project["version"] = "0.0.0"`), i.e. 3d8dfc1da's superset
#   form, while line 274 still only writes [project].name for the virtual branch. A real
#   `patch -p1 --dry-run` of 033 on a pristine v0.22.1 tree now reports "Hunk #1 FAILED at
#   283", and the REVERSE dry-run fails too (upstream reworded the surrounding block), which
#   is the "content superseded" state rather than the "already applied" one. Upstream also
#   generalized the guard: 033 skipped a member that declared ANY version (static or in
#   project.dynamic) by keeping the old manifest-only path; v0.22.1 checks `dynamic`
#   explicitly, which is the PEP 621-correct form.
# THE OTHER NINE all KEEP and needed no re-anchoring: 007, 008, 011, 014, 015, 016, 018, 032,
#   035 re-applied in lexicographic order at fuzz 0 with zero .rej/.orig. (016 alone reports
#   FAILED when dry-run on its own -- it depends on 015's _ensure_store_excludes(), exactly as
#   its header says; in the real ordered apply it lands clean. This is the
#   sequential-patch-dependency trap, not drift.)
# Each premise was re-confirmed against the tagged source, not inferred from issue state:
#   no `file_read` in toolsets.py or hermes_cli/setup_quick.py (008; #44347 still OPEN);
#   no active_turn_pid / active_turn_owner_alive anywhere under gateway/ or agent/ (011;
#   #85207/#85285 still OPEN -- upstream still keys off _is_fresh_gateway_interruption with
#   the old _set_turn_marker_locked signature); exactly one
#   `extra_body={"response_format"` left in title_generator.py, i.e. still unconditional (014);
#   no node-compile-cache/ in checkpoint_manager.DEFAULT_EXCLUDES (015; #78888 OPEN);
#   `_repair_bare_repo_dirs` still 0 hits tree-wide (016; #65349/#83036 OPEN);
#   no `_is_opencode_custom_name` (018, office-specific); `_skill_diff_char_budget` absent
#   while the flat `len(out) > 3000` cap still sits in gateway/slash_commands.py (032);
#   plugins/platforms/matrix/adapter.py still never calls `set_reaction_handler` and has no
#   m.room.redaction handler (035).
# 014 NOTE (premise narrowed, patch KEPT): upstream's 3c675019f landed in this tag and gave
#   the auxiliary client a `_is_structured_output_rejection` retry ladder plus a DeepSeek
#   profile declaring `unsupported_response_formats=("json_schema",)`, and title generation
#   routes through that client -- so an unconditional response_format is no longer a HARD
#   failure. It is still a guaranteed-wasted round trip per session, and #85713 (retry
#   cascade) is still OPEN, which is the condition 014's header names ("Keep until #85713
#   merges upstream"). Not retired on this bump; revisit when #85713 lands.
# VERIFIED on this bump: 9 x `patch -p1` in lexicographic order on a pristine v0.22.1 tree
#   (83 MB tarball from codeload) -> rc=0 on every patch, fuzz=0, zero .rej/.orig, all 14
#   touched files py_compile clean, and 9/9 mechanism assertions PASS on the freshly applied
#   tree (one grep per patch on the symbol the patch was written around). The clawmem roster
#   was checked too: the CLAWMEM roster's own 036 (src/limits.ts, src/llm.ts, src/splitter.ts) still
#   exist in clawmem 0.43.3 and the patch dry-runs clean against the packed tarball.
#
# 2026-10-15 (no base bump; still v0.22.1): roster 9 -> 10. 036 ADDED --
#   matrix-path-like-slash-text-is-not-a-command. A live failure on this deployment
#   (RuntimeStoreError('invalid_params') at 16:19:03 / 16:19:25 / 16:25:23 / 16:25:42 / 16:59:11,
#   two Matrix DM rooms, every failing body a "/"-prefixed message whose first token contains a
#   slash) traced to the Matrix adapter stamping MessageType.COMMAND from a bare leading "/":
#   MessageEvent.get_command() deliberately returns None for a path-like token, the router enters
#   the admission lane exactly when get_command() is falsy, and v0.22.1's durable native admission
#   refuses a COMMAND-typed event that is not a command -- so ordinary text about a path died
#   before any turn ran, while real slash commands were dispatched as commands and were fine.
#   The fix derives the stamped type from the router's own classifier instead of re-testing the
#   prefix. NOT an upstream PR: upstream main still carries the bare-prefix test as of 2026-10-15
#   and no issue covers it (#138895/#138896 are the unrelated Mattermost media_urls case; the
#   prefix test also exists in slack/discord/mattermost/weixin/relay, untouched here).
# VERIFIED: 10 x `patch -p1` in lexicographic order on a fresh pristine v0.22.1 tree -> rc=0 on
#   every patch, fuzz=0, zero .rej/.orig (036's second hunk lands at offset +16, expected: 007 and
#   035 both insert above it), adapter.py py_compile clean, marker `def _matrix_command_message_type(`
#   present exactly once and zero leftover `MessageType.COMMAND if body.startswith`, plus a real
#   behavioural red/green on that same applied tree: with 036 reverse-applied the 3 path-like bodies
#   fail (typed COMMAND, which _validate_native refuses) and with it applied they pass, the 4
#   command-shaped bodies (real slash commands plus resolved and unresolved bang text) keep their
#   previous type either way, and the 3 existing Matrix suites stay at 140 passed. The throwaway
#   test module is NOT shipped -- this roster carries runtime files only.
#
# 2026-10-16 sweep (v0.22.2): roster 10 -> 11. This tag is a release cut from release/0.22.1
#   with the published v0.22.1 as its parent (d923a5eb) -- it is what 0.22.1 was meant to ship;
#   0.22.1 was built from the wrong commit. Drift was checked, not assumed: every patch
#   real-applied to a pristine v0.22.2 checkout in lexicographic order -> rc=0 on all 11, fuzz=0,
#   zero .rej/.orig, all 16 touched files py_compile clean, ruff check clean before AND after on
#   the two files 037 touches, check_structure.py STRUCTURE OK, and 11/11 marker greps present.
#   ZERO RETIRE (no patch's fix is in v0.22.2) and ZERO RE-ANCHOR (offset-only drift; the largest
#   was 018's +187 in chat_completion_helpers.py). 016 again reports a standalone FAIL purely
#   because it depends on 015 -- it applies clean in lexicographic order.
#
#   Upstream-coverage check per patch on this bump: the referenced upstream items are
#   #46310/#57315/#85207/#105841/#82816/#85713 (CLOSED-mixed: 011's #85207 is still OPEN and its
#   fix is NOT in the tag; 014 stays because #85713 is still OPEN per its own header condition),
#   #78888/#65349/#83036 (all still OPEN -> 015/016 stay), 035/036 (local gaps, upstream main still
#   carries the unfixed shape: adapter.py:2166 still stamps MessageType.COMMAND from a bare leading
#   "/", and there is still no set_reaction_handler call). No ancestry flip on any of them.
#
#   037 ADDED (roster 10 -> 11): deepseek-responses-reasoning-text-echo, a vendored upstream
#   PR #133799 (still OPEN/DRAFT; issue #133792 still OPEN) rebased onto v0.22.2 PLUS a fix to the
#   PR's own gate. The PR gates both call sites on needs_reasoning_echo(None, None, base_url),
#   which matches the must-echo table on host OR model; DeepSeek's host entry is api.deepseek.com
#   only and this deployment reaches DeepSeek through the OpenCode Go relay (opencode.ai), so with
#   provider/model dropped the family never matches and the pad never engages. Measured on the
#   v0.22.2 tree: (None, None, relay) -> False; ("custom", "deepseek-v4.1-flash", relay) -> True.
#   Both call sites now pass provider + model. Without that deviation this patch is inert here.
#   Full rationale, the RED->GREEN evidence and the retirement condition are in the patch header.
#
#   038 ADDED on 2026-10-16, NO base bump (roster 11 -> 12):
#   deepseek-responses-orphan-turn-reasoning-synthesis. Same 400 as 037, DIFFERENT root cause, so
#   it does NOT retire 037 -- both apply. 037's setdefault pad is a no-op on a turn that persisted
#   no reasoning sidecar at all (_capture_encrypted_item returns None without an encrypted_content
#   blob, and the relay only mints one when the request carries include:["reasoning.encrypted_content"]),
#   so that turn replays zero items and the relay rejects every further continuation of the session.
#   Measured on the real failing history (session 20261016_082835_80b44738, 473 input items): 17 of
#   106 assistant turns replay zero items; only the LAST one is decisive. Synthesizing the first
#   orphan, or all but the last, still 400s; synthesizing the last, or all, flips to 200. Padding any
#   existing item (all 89, first, last, real text, one char, no blob) stays 400, and dropping all
#   reasoning items stays 400 -- the pad route cannot reach the failing turn. Text must be non-empty
#   ("" and summary-only both 400). H1 synthesizes the missing item inside _replay_reasoning_items
#   (placement is load-bearing: inserting into the post-conversion `items` list breaks
#   function_call/function_call_output pairing and yields "No tool output found ..."), H2 makes
#   _preflight_encrypted forward a reasoning item that has content but no blob (complementing 037,
#   which covers the HAS-blob branch). Runtime file: agent/codex_responses_adapter.py alone.
#   Gate: reuses 037's needs_reasoning_echo(provider, model, base_url) call sites unchanged.
#   Full rationale, the end-to-end evidence and the retirement condition are in the patch header.
#
#   VERIFIED for 038 (2026-10-16): all 12 x `patch -p1` forward-applied in lexicographic order on a
#   fresh pristine v0.22.2 tree -> rc=0 on every patch, fuzz=0, zero .rej/.orig, and the resulting
#   agent/codex_responses_adapter.py md5 8a537bfda34d2d1d3a87a46cce29655f -- the exact tree the
#   end-to-end run below exercised. Behaviour: real failing history through the REAL converter +
#   preflight, gate OFF -> HTTP 400 reasoning_text; gate ON -> HTTP 200 completed (+17 items = the
#   17 orphan turns); short-history regression -> HTTP 200. ruff check (project ruff.toml) clean
#   before and after on the touched file; E501 is not in this repo's ruff select, so the added
#   comment lines' length is not a defect. The file is not ruff-format-clean upstream (166 would-
#   reformat hunks in the pristine file) and 038 adds only 2 more of the same kind, so no format
#   gate is applied to it -- consistent with the file's existing style, e.g. _preflight_encrypted's
#   own multi-line boolean continuation.
#
# VERIFIED on this bump: 11 x `patch -p1` in lexicographic order on a fresh pristine v0.22.2 tree
#   -> rc=0 on every patch, fuzz=0, zero .rej/.orig, all 16 touched files py_compile clean,
#   11/11 marker greps PASS, ruff check clean on 037's two files before and after, and
#   check_structure.py STRUCTURE OK on both. 037 additionally carries a behaviour-level RED->GREEN
#   through the real transport call path plus an end-to-end replay of the real failing history.
#
# 2026-10-22 sweep (v0.22.2 -> v0.22.4; tag objects 5b147ab for 0.22.3 and 4d04303 for 0.22.4,
#   docker index digest sha256:7a692017...): roster stays at 12. ZERO RETIRE, ONE RE-ANCHOR
#   (007, below) -- offset-only drift on the other 8 that moved, and 3 landed exactly where they
#   were written. Drift was checked, not assumed, on TWO trees:
#   (a) the tag: all 12 x `patch -p1` in lexicographic order on a pristine v0.22.4 checkout ->
#       rc=0 on every patch, zero .rej/.orig, and NO patch emitted "Reversed (or previously
#       applied)" -- which is the retirement signal, and it never fired. Offsets were
#       zero except 018 (+175 in agent/chat_completion_helpers.py, +32 in auxiliary_client.py),
#       014 (+69), 011 (+27), 032 (+20), 036 (+17), 008 (+15), 037 (+12), 015 (+2) and 007 (-88):
#       pure line-number drift inside the same hunks, i.e. the base moved, not our anchors.
#   (b) upstream main (default-branch tarball, same date): same result -- all 12 x rc=0. A fix
#       that merges upstream lands on main first and would surface here as a reversal or a
#       rejected hunk. Neither happened, so NO survivor's fix is upstream -- not even outside
#       the tag, which matters because v0.22.3/0.22.4 ship no curated notes to read.
#
#   007 RE-ANCHORED (the only patch that needed touching). On the first pass it applied rc=0 but
#   GNU patch reported "Hunk #2 succeeded at 413 with fuzz 1": hunk #2's LEADING context was
#   `return _error(f"Signal send failed: {e}")` from `_send_signal`, and between v0.22.2 and
#   v0.22.4 upstream moved that whole sender out of tools/send_message_senders.py into
#   plugins/platforms/signal/standalone.py -- `_send_signal` and the string "Signal send failed"
#   are gone from the module (grep: 0 hits; 1 hit in the new plugin file). The hunk still landed
#   in the right place (trailing anchor `# "ephemeral connect ..."` + `_send_matrix_via_adapter`
#   matched), which is why fuzz is a warning and not a failure -- but a fuzz-1 landing is silent
#   drift, so the patch was re-anchored: hunk #2's leading context is now the `_resolve_slack_dm`
#   tail, and the regenerated patch (diff of pristine v0.22.4 vs the applied tree) applies at
#   fuzz 0 with rc=0 and produces a byte-identical file (md5 ca7a89a0a85ab167f937071964938681,
#   the same bytes the fuzz-1 landing produced -- the re-anchor changes the anchor, not the code).
#   This is also the first time this roster's own fuzz column was re-measured with a grep that
#   cannot swallow "with fuzz N": the earlier claim of an all-fuzz-0 sweep came from a regex that
#   matched the offset clause and dropped the fuzz clause. Trust `grep -oE "with fuzz [0-9]+"`.
#
#   Both trees: all 16 touched files py_compile clean, and `ruff check --config ruff.toml` on
#   those 16 returns "All checks passed!" on the PRISTINE tree as well as the patched one
#   (identical output before and after -- no lint debt introduced). 12/12 marker greps are
#   present in the patched tree and EMPTY in the pristine one (the single exception, `kept_tools`,
#   only matches an upstream test file that already used the name; the patch's own code is not
#   there). That is the per-patch "the flagged bug is still present" check: title_generator.py:523
#   still sends extra_body={"response_format": _TITLE_RESPONSE_FORMAT} unconditionally; no
#   active_turn_owner_alive in gateway/run_startup.py; no node-compile-cache/ in
#   checkpoint_manager.DEFAULT_EXCLUDES; _repair_bare_repo_dirs still absent; no
#   _is_opencode_custom_name; no _skill_diff_char_budget against the flat 3000-char cap; no
#   set_reaction_handler call in the Matrix adapter and no _matrix_command_message_type.
#
#   Upstream-coverage check per patch on this bump (all re-queried 2026-10-22):
#   #85207 still OPEN -> 011 stays. Note the 0.22.3/0.22.4 gateway work fixed HOST-LOCK
#   liveness (boot epoch, recycled-PID rejection, read-only record checks) -- a different layer
#   from 011's mid-turn restart exclusivity, and no ancestry flip on the issue.
#   #85713 -- 014's own named retirement condition ("keep until #85713 merges upstream") -- is
#   now CLOSED **WITHOUT MERGING**: merged=false, merge_commit_sha=null, head 900ffbda0 diverged
#   from v0.22.4 (ahead 2 / behind 35,620). 014 therefore STAYS, but its condition can no longer
#   be satisfied by that PR: it is no longer a "wait for the merge" patch but a vendor deviation
#   to re-decide on its own merits. Re-checked at code level: the unconditional
#   response_format is still in the shipped tag, so it still costs one rejected round trip per
#   fresh session (no longer a hard failure -- upstream's _is_structured_output_rejection retry
#   ladder absorbs it).
#   #78888 / #65349 / #83036 all still OPEN -> 015/016 stay.
#   #57315, #46310, #82816, #105841 were already CLOSED (2026-07-05, 2026-06-28, 2026-08-19,
#   2026-09-19) long before this roster cited them, as context references rather than open
#   blockers; no state change, and their fixes never landed on the anchors our patches use
#   (markers still empty in the pristine tree).
#   #133799 still OPEN/DRAFT + #133792 still OPEN -> 037/038 stay. #138895/#138896 are CLOSED but
#   that fix (Mattermost empty media lists) never touched the Matrix adapter's bare-prefix
#   stamping -> 036 stays.
#
#   ClawMem roster (separate glob, applied against the installed npm package root): the packed
#   clawmem@0.43.5 tarball still ships src/limits.ts, src/llm.ts and src/splitter.ts, and
#   patches/clawmem/036 dry-runs clean against it (hunks land at +8 / +17); src/hermes/ still
#   carries plugin.yaml, so the plugin-staging step is unaffected by the 0.43.3 -> 0.43.5 bump.
#
#   Component pins bumped in the same commit (checked against the registries, not the docs):
#   officecli v1.0.157 -> v1.0.158; ppt-master v6.7.0 -> v6.7.2 (requirements.txt is
#   byte-identical between the two tags, so the venv layer's dependency set does not change);
#   docling 2.139.0 -> 2.141.0 (docling-slim[standard] wants torch<3,>=2.2.2 and torchvision<1,
#   so the 2.14.1+cpu / 0.29.1+cpu wheels stay -- 2.14.1 is still the newest cp313 CPU wheel
#   published); pdfcpu 0.16.2 -> 0.16.3 (SECURITY: GHSA-jp42-qm45-2x6g -- decoded-byte limit
#   bypass plus local image access in create/form input); clawmem 0.43.3 -> 0.43.5; gh v2.102.0
#   -> v2.103.0. UNCHANGED on purpose: bun 1.4.3 and rtk v1.0.1 are still the latest releases,
#   and the sqlite CLI pin stays at 3530400 because SQLITE_AUTOCONF_VERSION is still 3530400 in
#   the base.
#
# 2026-10-23 sweep (v0.22.4 -> v0.22.5; docker index digest sha256:9c556157...): roster stays
#   at 12. ZERO RETIRE, ZERO RE-ANCHOR -- the quietest bump this roster has had. Evidence:
#   (a) real-apply on a pristine v0.22.5 tree (sparse clone of the tag: agent/, gateway/,
#       hermes_cli/, plugins/platforms/matrix/, tools/, toolsets.py): all 12 x `patch -p1` in
#       lexicographic order -> rc=0, and `grep -oE "with fuzz [0-9]+"` on each patch's own output
#       found NO fuzz clause at all. Zero .rej/.orig. Offsets are pure line-number drift in the
#       same hunks: 018 (+175 chat_completion_helpers, +32 auxiliary_client), 014 (+69), 011
#       (+27 x6 session_lifecycle, +7/+9/+6/+6/+2 session.py + slash_commands), 036 (+21, +1),
#       032 (+20), 008 (+15, +6, +2), 037 (+12 x2), 035 (+5, +1, +1), 015 (+2, +1, +1).
#       007, 016, 038 and 018's agent/opencode_affinity.py file landed at offset 0 -- no Hunk
#       line printed at all.
#   (b) all 16 touched files `py_compile` clean; `ruff check --config pyproject.toml` returns
#       "All checks passed!" on the PATCHED tree AND on the pristine one (identical output, no
#       lint debt introduced); `scripts/check_structure.py <patched> <pristine>` rc=0 on all 16
#       (warnings only, each naming the new top-level helpers the patches are supposed to add:
#       _matrix_raw_event / _matrix_command_message_type / _ensure_store_excludes /
#       _repair_bare_repo_dirs / _matrix_adapter_loop_matches / _matrix_bridge_to_adapter_loop /
#       _is_opencode_custom_name / active_turn_owner_alive). No class body lost a method.
#   (c) 12/12 markers unique to the patched tree, EMPTY in the pristine one (008's marker is
#       `disabled = all_keys - keep`, since `kept_tools` also matches an upstream test; 018 is
#       judged on `_is_opencode_custom_name` + the `requested_provider=_runtime_main_value(...)`
#       kwarg -- upstream's `merge_session_affinity_headers` exists in BOTH trees, so that symbol
#       is not a marker by itself). 014's markers are the absence of `_TITLE_RESPONSE_FORMAT` in
#       agent/title_generator.py plus `title_generator.py:524` still sending
#       `extra_body={"response_format": _TITLE_RESPONSE_FORMAT}` unconditionally in the pristine
#       tree. So every flagged bug is still present in v0.22.5 -- none of the 12 had its premise
#       fixed.
#   (d) which window commits could have invalidated an anchor: two files of ours were touched by
#       the v0.22.5 window (231 non-merge commits) -- agent/chat_completion_helpers.py (a merge of
#       the window-plans branch) and hermes_cli/setup_quick.py ("Quick Setup offers to keep a
#       model imported from another agent"). Both still carry the pre-fix code our hunks anchor
#       on (proof: fuzz 0 in (a)), and neither commit addresses a roster issue. Everything else
#       in the window (Nous sign-in, pluggable delegation backends, plugin slash commands with
#       option picking, `hermes import-agent` / OpenClaw migration, `hermes mcp serve` and the
#       Singularity backend moving OUT of core into plugins, Desktop/Store packaging, Electron 44,
#       Pillow 13, dependency security bumps) is either base-image-internal or outside this image's
#       surface -- terminal.backend here is `local`, and mcp_servers in config.yaml is a CLIENT
#       entry (chrome-devtools), not `hermes mcp serve`.
#   (e) upstream-coverage / issue re-query, 2026-10-23: #85207 OPEN -> 011 stays. #78888, #65349,
#       #83036 OPEN -> 015/016 stay. #133799 (PR, OPEN) + #133792 (issue, OPEN) -> 037/038 stay.
#       #85713 is still CLOSED WITHOUT MERGING (014's own named retirement condition, void since
#       the v0.22.4 sweep): merged=false, and the code check above shows the unconditional
#       response_format is still shipped, so 014 stays a vendor deviation to re-decide on its own
#       merits, not a "wait for the merge" patch. #138895 CLOSED / #138896 CLOSED-merged fixed
#       Mattermost empty media lists and never touched the Matrix adapter's bare-`/` prefix
#       stamping -> 036 stays. #46310 (2026-06-28), #57315 (2026-07-05), #72351 (2026-09-17),
#       #82816 (2026-08-19), #105841 (2026-09-19) were already CLOSED as context references;
#       no state change, and none of their fixes landed on our anchors (see (c)).
#   (f) ClawMem roster untouched: clawmem stays at 0.43.5 (npm latest), so patches/clawmem/036's
#       packed-package target is byte-identical to the v0.22.4 sweep; nothing re-verified beyond
#       the version identity.
#
#   Component pins bumped in the same commit (each checked against its registry, not the docs):
#   ppt-master v6.7.2 -> v6.7.3 (its two tags' root requirements.txt differ by ONE line -- an
#   added `# -*- coding: utf-8 -*-` header -- so the venv dependency set is unchanged; archive top
#   dir is still ppt-master-6.7.3/); docling 2.141.0 -> 2.142.0 (uploaded 2026-10-22; docling-slim
#   [standard] still wants torch<3,>=2.2.2 + torchvision<1, so the 2.14.1+cpu / 0.29.1+cpu wheels
#   stay; the release carries the Pillow-13 compatibility fix and a docling-core 2.103.1 floor);
#   bun 1.4.3 -> 1.4.4 (SHASUMS256 entry e0446eb5... verified against the downloaded archive, and
#   the zip still unpacks to bun-linux-x64-baseline/bun). UNCHANGED on purpose: officecli v1.0.158
#   and pdfcpu 0.16.3 and rtk v1.0.1 and gh v2.103.0 are all still the latest releases, clawmem
#   0.43.5 likewise, and the sqlite CLI pin stays at 3530400 because SQLITE_AUTOCONF_VERSION is
#   still 3530400 in the v0.22.5 base Dockerfile.
#
# 2026-11-04 sweep (v0.22.5 -> v0.22.7; docker index digest sha256:e6d81ae5...): roster stays at
#   12. ZERO RETIRE, TWO RE-ANCHORS (008, 037). Evidence:
#   (a) real-apply on a pristine v0.22.7 tree (blob-filtered sparse clone of the tag: agent/,
#       gateway/, hermes_cli/, plugins/platforms/matrix/, tools/, toolsets.py, pm/) in
#       lexicographic order -> 12/12 rc=0 after the two re-anchors, `grep -oE "with fuzz [0-9]+"`
#       empty on every patch, zero .rej/.orig. First pass status: 037 FAILED one hunk
#       (agent/transports/codex.py, the import) and 008 landed with fuzz 2; the other ten were
#       already clean. Offsets are pure line-number drift -- see the roster paragraph above.
#   (b) both re-anchors are context-only, no semantic change: 008's hunk was re-derived from the
#       applied tree so it carries upstream's new `#134593` guard as real context; 037's import
#       line moved after upstream's multi-line `from agent.codex_responses_adapter import (...)`
#       block (that block now also imports responses_endpoint_quirks), and the regenerated diff
#       also gives the two previously fuzz-1 hunks their full context. Each was reproduced from a
#       clean pristine copy (r08 / r37), applied ALONE, then `git diff` -> new patch body with the
#       header comment kept. Never regenerated from the half-patched roster tree.
#   (c) all 16 touched files `py_compile` clean; `ruff check --config pyproject.toml` ->
#       "All checks passed!" on the patched tree (same as pristine, no lint debt introduced);
#       `scripts/check_structure.py <patched> <pristine>` rc=0 on all 16 (warnings only, each
#       naming the new top-level helper the patches add -- _matrix_raw_event /
#       _matrix_command_message_type / _ensure_store_excludes / _repair_bare_repo_dirs /
#       _matrix_adapter_loop_matches / _matrix_bridge_to_adapter_loop / _is_opencode_custom_name /
#       active_turn_owner_alive). No class body lost a method.
#   (d) 12/12 markers unique to the patched tree and EMPTY in the pristine one -- i.e. every
#       flagged bug is still present in v0.22.7: no send_message matrix bridge helper, no
#       `disabled = all_keys - keep`, no active_turn_owner_alive import in run_startup.py, still
#       `_TITLE_RESPONSE_FORMAT` plus an unconditional `extra_body={"response_format": ...}` in
#       title_generator.py, no node-compile-cache / _ensure_store_excludes, no
#       _repair_bare_repo_dirs, no _is_opencode_custom_name, no _skill_diff_char_budget, no
#       set_reaction_handler call in the Matrix adapter, still
#       `MessageType.COMMAND if body.startswith("/")`, and no require_reasoning_text_echo.
#   (e) upstream-coverage / issue re-query, 2026-11-04: #85207 OPEN (its PR #85285 OPEN) -> 011
#       stays. #78888, #65349, #83036 OPEN -> 015/016 stay. #44347 OPEN -> 008 stays. #77100 is
#       CLOSED, NOT merged -> 007 stays. #133799 (PR, OPEN/DRAFT) + #133792 (issue, OPEN) ->
#       037/038 stay. #85713 still CLOSED WITHOUT MERGING and #82816 CLOSED as context -> 014
#       stays a vendor deviation (its named retirement condition remains void). #57315 closed,
#       but its fix is the `#134593` guard upstream added ABOVE our anchor: that guard only skips
#       TOOLSETS entries which are not checklist rows, while `file_read` IS a row after this
#       patch, so the kept-superset subtraction 008 fixes is still shipped -> 008 stays.
#   (f) ClawMem roster untouched: clawmem is still 0.43.5 (npm latest), so
#       patches/clawmem/036's packed-package target (src/llm.ts present, asserted in the build)
#       is byte-identical to the v0.22.5 sweep.
#
#   Component pins bumped in the same commit (each checked against its registry, not the docs):
#   officecli v1.0.158 -> v1.0.160 (asset is still a bare `officecli-linux-x64` ELF; `--version`
#   prints 1.0.160; `--help` differs only by argv[0] plus a new query-item `compact`/`fields` field
#   in the batch docs -> additive, no flag renames); ppt-master v6.7.3 -> v6.8.0 (both tags' root
#   requirements.txt are IDENTICAL -> the venv dependency set is unchanged; archive top dir is
#   ppt-master-6.8.0/); docling 2.142.0 -> 2.146.0 (no breaking note in 2.143..2.146 -- the notes
#   are VLM presets and format fixes; docling-slim[standard] still wants torch<3,>=2.2.2 +
#   torchvision<1, so 2.14.1+cpu / 0.29.1+cpu stay: torch 2.15.0+cpu DOES exist for cp313, but the
#   CPU index carries no torchvision 0.29.2/cp313 wheel, so bumping torch alone would break the
#   pair); pdfcpu 0.16.3 -> 0.16.4 (SECURITY: GHSA-2623-w998-vcr4 unbounded object traversal;
#   additive Go API only, archive layout unchanged); rtk v1.0.1 -> v1.1.0 (oss edition still pure
#   Apache-2.0, sha256 4dec94a6..., 6/6 rewrite verdicts byte-identical to v1.0.1); gh v2.103.0 ->
#   v2.103.3. UNCHANGED on purpose: bun 1.4.4 (latest), clawmem 0.43.5 (latest), rtk-hermes 1.2.3
#   (latest) and the sqlite CLI pin at 3530400 (SQLITE_AUTOCONF_VERSION is still 3530400 in the
#   v0.22.7 base Dockerfile).
#
# 2026-12-02 sweep (v0.23.5 -> v0.23.6; docker index digest sha256:0baca7f8...): roster stays at
#   18. ZERO RETIRE, SEVEN RE-ANCHORED (008, 011, 035, 039, 040, 041, 043) because upstream split
#   modules. Evidence:
#   (a) real-apply on a pristine v0.23.6 tree in lexicographic order -> 18/18 rc=0, offset 0,
#       fuzz 0, zero .rej/.orig; all 23 touched files (22 modified + the new cron/scheduler_mcp.py)
#       py_compile clean.
#   (b) what moved: toolsets.py -> tools/toolsets.py (CONFIGURABLE_TOOLSETS and TOOLSETS both live
#       there now; a generated shim keeps `from toolsets import ...` working); tools/mcp_tool*.py
#       -> the tools/mcp/ package (origin state in tools/mcp/client.py, reached as
#       tools.mcp.common._core; discovery/config/registration/scope/loop keep their symbols);
#       tools/write_approval.py -> approval/write_approval.py (tools/ copy is now a shim);
#       cron/scheduler.py grew into cron/scheduler_*.py modules. 008 re-anchored onto
#       tools/toolsets.py, 039 onto approval/write_approval.py, 040/041/043 onto the tools.mcp
#       paths (logic unchanged, only import targets and one context line in scheduler.py).
#   (c) ancestry re-check: cited PRs unchanged -- #77100/#85713/#85285/#138896/#99680
#       CLOSED-not-merged, #133799/#146765/#109061 OPEN -- so nothing is superseded by another
#       commit in this window.
#   (d) config schema 54 -> 55: _migrate_to_55 records the Labs platform move (Feishu/Lark, QQ
#       Bot, DingTalk and Weixin leave core for plugins), so `hermes config migrate` has one step
#       to run after this bump.
#   (e) base Dockerfile is no longer byte-identical: python_deps installs `--extra matrix-e2ee`
#       beside `--extra matrix`. The inherited image handles it; nothing below depends on it.
#   (f) components: docling 2.154.0 -> 2.155.0 (2026-11-30; docling-slim[standard] still wants
#       torch>=2.2.2,<3 and torchvision<1, so 2.14.1+cpu / 0.29.1+cpu stay); ppt-master v6.10.0
#       -> v6.10.1 (archive top dir ppt-master-6.10.1/, requirements.txt still at the root).
#       UNCHANGED on purpose: officecli v1.0.163, gh v2.106.0, pdfcpu 0.16.4, bun 1.4.5, clawmem
#       0.43.8, rtk v1.1.0 (v1.3.0 musl STILL SIGILLs on this no-AVX host -- re-tested today)
#       and the sqlite CLI pin 3530400 (base SQLITE_AUTOCONF_VERSION is still 3530400).
#
# 2026-12-02 (mid-cycle, NO base bump; roster 18 -> 19): 045 added.
#   Why: secure_parent_dir() in hermes_constants.py chmods a credential file's parent to 0700
#   unconditionally -- it exempts "/", top-level dirs and the install tree, but NOT HERMES_HOME,
#   and it ignores HERMES_HOME_MODE, which apply_secure_dir_policy() two functions away does
#   honour. This deployment shares /opt/data read-only with a host account via
#   `setfacl -m u:1000:r-x -m m::r-x` (0750) for log/skill inspection. v0.23.6 rewrites auth.json
#   on boot and on every credential-pool token rotation (credential_lifecycle / plugin_oauth /
#   auth_oauth_grants writers, none of which exist in v0.23.5), so seconds after each restart that
#   trailer put the directory back to 0700 -- and POSIX keeps an ACL's mask in the group bits, so
#   the declared user:1000 entry kept its r-x but became effective ---: the share silently died on
#   every boot. Downgrading to v0.23.5 made the symptom vanish, which is how the writer was
#   identified. The same directory also passes through 0770 (volume mount default) at boot, which
#   is what trips hermes-lcm's "parent directory is writable by another user" SQLite guard.
#   What 045 does: inside HERMES_HOME a declared HERMES_HOME_MODE wins; otherwise the chmod is
#   skipped when group/other already lack write (0700/0750/0755 survive, 0770/0777 are still
#   tightened to 0700). Credential parents outside the home behave exactly as before.
#   Evidence: 19/19 apply offset 0 / fuzz 0 on a pristine v0.23.6 tree in lexicographic order,
#   zero .rej/.orig; hermes_constants.py py_compile clean; ruff check --isolated 2 -> 2 (zero
#   new); check_structure.py STRUCTURE OK (+2 top-level functions). Behaviour probe against real
#   directories: 0750 -> 0750 (pristine: 0700), 0755 -> 0755, 0700/0770/0777 -> 0700,
#   HERMES_HOME_MODE=0750 -> 0750, =0770 refused -> 0700, parent outside the home -> 0700.
#
# 2026-11-30 sweep (v0.23.4 -> v0.23.5; docker index digest sha256:bc79a80f...): roster stays at
#   18. ZERO RETIRE, ZERO RE-ANCHORS. Evidence:
#   (a) real-apply on a pristine v0.23.5 tarball in lexicographic order -> 18/18 rc=0, offset 0,
#       fuzz 0, zero .rej/.orig; all 24 target files py_compile clean (runtime venv 3.14.9).
#   (b) upstream diff over the 24 patch-target files touched only ten, all outside the patched
#       hunks: agent/auxiliary_client.py + agent/chat_completion_helpers.py (Gemini transport
#       moved to provider profiles), agent/checkpoints/manager.py (resolve_usable_git),
#       agent/title_generator.py (finish_reason=length warning), cron/scheduler.py (skipped
#       delivery targets), gateway/run_startup.py + session.py + session_lifecycle.py
#       (held-route bookkeeping, catalog-platform recovery), hermes_cli/config_defaults.py
#       (comment/program_resume keys), pm/packages.py (uv-cache seeding). Marker greps found no
#       equivalent implementation for any patch.
#   (c) ancestry re-check: cited PRs unchanged -- #77100/#99680/#85713/#138896 CLOSED-not-merged,
#       #133799/#146765/#109061 OPEN -- so nothing is superseded by another commit.
#   (d) config schema unchanged: hermes_cli/config_migrations.py is identical between tags and
#       the ladder still ends at step 54; no config-migration work for this bump.
#   (e) ClawMem stays 0.43.8 (npm latest): all six patches apply fuzz 0, no re-anchor.
#   (f) components: docling 2.152.0 -> 2.154.0 (2026-11-24/25 patch releases: iWork table
#       cells, .msg NUL/Exchange fixes, optional Tesseract DPI; docling-slim[standard] still
#       wants torch>=2.2.2,<3 and torchvision<1, so 2.14.1+cpu / 0.29.1+cpu stay); gh v2.105.0
#       -> v2.106.0 (asset gh_2.106.0_linux_amd64.tar.gz returns 200). UNCHANGED on purpose:
#       officecli v1.0.163, ppt-master v6.10.0, pdfcpu 0.16.4, bun 1.4.5, clawmem 0.43.8, rtk
#       v1.1.0 (v1.2.x musl still SIGILLs on this no-AVX host) and the sqlite CLI pin 3530400.
#
# 2026-11-24 sweep (v0.23.3 -> v0.23.4; docker index digest sha256:ef0650d5...): roster stays at
#   16. ZERO RETIRE, ZERO RE-ANCHORS. Evidence:
#   (a) real-apply on a pristine v0.23.4 tree in lexicographic order -> 16/16 rc=0, zero fuzz,
#       zero .rej/.orig. (042 needs pm/packages.py checked out explicitly: that patch has no
#       `diff --git` header, so a sparse tree built from those headers misses its target; the
#       hunk lands at +6 exactly as on v0.23.3 and the file is unchanged across these tags.)
#   (b) upstream diff over the 21 patch-target files touched only four, all outside the patched
#       hunks (see the roster note above); marker greps found no equivalent implementation.
#   (c) ancestry re-check: cited PRs unchanged -- #77100/#85285/#85713/#138896/#99680 CLOSED-not-
#       merged, #133799/#146765/#109061 OPEN -- so nothing is superseded by another commit.
#   (d) config schema unchanged: hermes_cli/config_migrations.py is identical between tags and
#       the ladder still ends at step 54; no config-migration work for this bump.
#   (e) ClawMem 0.43.6 -> 0.43.8 (npm latest): all six patches apply, but 041's store.ts import
#       hunk needed a re-anchor -- 0.43.8 added `assertSemanticThreshold` to the adjacent
#       relation-weight import, which pushed the old context to fuzz 2; regenerated at fuzz 0.
#       The Dockerfile's semantic assertions (14 greps + Bun TS export scan) pass on the packed
#       and patched 0.43.8 tree.
#   (f) components: officecli v1.0.162 -> v1.0.163 (asset is still the bare
#       officecli-linux-x64 ELF); docling 2.151.1 -> 2.152.0 (2026-11-23 patch release;
#       docling-slim[standard] still wants torch>=2.2.2,<3 and torchvision<1, so the
#       2.14.1+cpu / 0.29.1+cpu pair stays). UNCHANGED on purpose: ppt-master v6.10.0, pdfcpu
#       0.16.4, bun 1.4.5, gh v2.105.0, rtk v1.1.0 (v1.2.x musl still SIGILLs on this no-AVX
#       host) and the sqlite CLI pin at 3530400.
#
# 2026-11-20 sweep (v0.23.2 -> v0.23.3; docker index digest sha256:3e9fe4c6...): roster stays at
#   16. ZERO RETIRE, FOUR RE-ANCHORS (015, 016, 037, 038). Evidence:
#   (a) real-apply on a pristine v0.23.3 tree (codeload tarball of tag v0.23.3) in
#       lexicographic order -> first pass 12/16 rc=0 with zero fuzz; 015/016 could not find
#       tools/checkpoint_manager.py (moved to agent/checkpoints/manager.py), 037 FAILED two
#       adapter hunks after the _ReplayItem refactor, and 038 applied only with fuzz 1 and
#       appended a bare dict where the consumer now expects _ReplayItem. After the re-anchors:
#       16/16 rc=0, zero fuzz, zero .rej/.orig.
#   (b) all 22 touched files py_compile clean (runtime venv, python 3.14.9); ruff check per
#       file identical error counts to pristine on every one; 13/13 touched modules import
#       under the runtime venv.
#   (c) upstream-coverage / issue re-query, 2026-11-20 (all still unmerged): #77100
#       CLOSED-not-merged -> 007 stays. #44347 OPEN -> 008 stays. #85207 OPEN + PR #85285
#       CLOSED-not-merged -> 011 stays. #85713 CLOSED-not-merged -> 014 stays a vendor
#       deviation. #78929/#78944 OPEN -> 015 stays. #65349/#83036 OPEN -> 016 stays. #133799
#       OPEN/DRAFT + #133792 OPEN -> 037/038 stay. #146765 / #109061 OPEN -> 040/041 stay.
#       #138895/#138896 CLOSED-not-merged (Mattermost, never touches Matrix's `/` stamping)
#       -> 036 stays. 042 is deployment-local and upstream's `class Pnpm` still has no
#       `optional` flag -> stays. No patch is superseded by a v0.23.3 fix in another form:
#       every marked bug is still present in the pristine tree (008's file_read toolset,
#       011's active_turn_owner_alive, 014's response_format, 032's _skill_diff_char_budget,
#       035's reaction hook, 036's bare-prefix stamping, 039's write_approval_scope,
#       040/041's scheduler_mcp all absent).
#   (d) behaviour probes on the patched tree: a fresh checkpoint store's info/exclude carries
#       node-compile-cache/, and a store with refs/ + branches/ deleted returns rc=0 from
#       _run_git after the self-heal. DeepSeek: a persisted reasoning item gains
#       content[{type:reasoning_text}]; an orphan turn synthesizes one _ReplayItem from the
#       turn's own reasoning_content (or " "); _preflight_encrypted forwards both.
#   (e) ClawMem roster untouched: clawmem is still npm-latest 0.43.6 (re-checked
#       2026-11-20), so all six patches still apply to the same packed package, zero fuzz.
#
#   Component pins bumped in the same commit (each checked against its registry, not the docs):
#   ppt-master v6.9.0 -> v6.10.0 (root requirements.txt BYTE-IDENTICAL between the two tags, so
#   the venv dependency set is unchanged; archive top dir ppt-master-6.10.0/); docling
#   2.150.1 -> 2.151.1 (2026-11-19 patch release; docling-slim[standard] still wants
#   torch<3,>=2.2.2 + torchvision<1, so the 2.14.1+cpu / 0.29.1+cpu pair stays); bun 1.4.4 ->
#   1.4.5 (baseline asset + SHASUMS256.txt present); gh v2.104.0 -> v2.105.0 (asset
#   gh_2.105.0_linux_amd64.tar.gz, 15,050,573 bytes). UNCHANGED on purpose: officecli v1.0.162
#   (latest), pdfcpu 0.16.4 (latest), clawmem 0.43.6 (latest), rtk v1.1.0 (v1.2.x musl still
#   SIGILLs on this host: no AVX, and no needed feature), rtk-hermes 1.2.3 (latest), the torch
#   pair, sqlite 3530400 (base Dockerfile unchanged).
#
# 2026-11-17 sweep (v0.23.1 -> v0.23.2; docker index digest sha256:d6746a08...): roster stays at
#   16. ZERO RETIRE, ONE RE-ANCHOR (007). Evidence:
#   (a) real-apply on a pristine v0.23.2 tree (full codeload tarball of commit 28f57ed) in
#       lexicographic order -> first pass 15/16 rc=0 with `grep -oE "with fuzz [0-9]+"` empty;
#       007 could not find tools/send_message_senders.py at all (upstream MOVED it to
#       gateway/outbound/senders.py; the send_message entrypoint is now send.py). After the
#       re-anchor: 16/16 rc=0, zero fuzz, zero .rej/.orig. Offsets are pure line drift:
#       011 +23/+14/+18x2/+21/+17/+75x6, 014 +25/+204, 015 -6, 016 -5x3/-13, 018 -36/+12,
#       032 +30, 035 -63/-134/-135, 036 +3/-120, 038 +37x2, 039 -37/+3x2, 040 -22, 041 -2,
#       042 +6; 007 and 037 emitted no offset line.
#   (b) 007's re-anchor is a file move, not a semantic change -- both context hunks and the
#       live-adapter branch apply verbatim in the new module. Re-deriving it exposed a latent
#       bug in the v0.23.1 form: senders.py never imported asyncio, so the guard's
#       asyncio.get_running_loop() raised NameError inside its own try/except, returned True
#       ("same loop"), and left the cron loop-mismatch bridge permanently dead. The
#       re-anchored patch adds `import asyncio`; `grep -n "^import asyncio"` must hit line 3.
#   (c) all 23 touched files py_compile clean (incl. the new cron/scheduler_mcp.py).
#       `ruff check --config pyproject.toml` per file: identical counts to pristine on 22,
#       and tools/write_approval.py 2 -> 0 (the patch REMOVES lint debt, adds none).
#   (d) markers still absent from the pristine tree: _matrix_bridge_to_adapter_loop /
#       _matrix_adapter_loop_matches (007), _repair_bare_repo_dirs (016), the file_read
#       toolset (008), etc. -- every flagged bug is still shipped upstream. 015's marker
#       changed shape at v0.23.1 (upstream owns _write_default_excludes now), so its check
#       is the DEFAULT_EXCLUDES entry, not the old helper name.
#   (e) upstream-coverage / issue re-query, 2026-11-17 (all `merged_at = null`): #77100
#       CLOSED-not-merged -> 007 stays. #44347 OPEN -> 008 stays. #85207 OPEN, its PR #85285
#       CLOSED-not-merged on 2026-11-13 -> 011 stays. #85713 CLOSED-not-merged -> 014 stays a
#       vendor deviation. #78929/#78944 OPEN, #65349/#83036 OPEN -> 015/016 stay. #133799 OPEN
#       + #133792 OPEN -> 037/038 stay. #146765 / #109061 OPEN -> 040/041 stay. #138895 /
#       #138896 CLOSED-not-merged (Mattermost, never touched Matrix's `/`-prefix stamping)
#       -> 036 stays. 042 is deployment-local and upstream's `class Pnpm` still has no
#       `optional` flag -> stays.
#   (f) ClawMem roster untouched: clawmem is still npm-latest 0.43.6 (0.43.6 remains latest on
#       2026-11-17), so patches/clawmem/* targets the same packed package verified at v0.23.1.
#
#   Component pins bumped in the same commit (each checked against its registry, not the docs):
#   officecli v1.0.160 -> v1.0.162 (asset is still the bare `officecli-linux-x64` ELF, downloaded
#   and `--version` prints 1.0.162); docling 2.150.0 -> 2.150.1 (2026-11-14 patch release;
#   docling-slim[standard] still pins the same torch/torchvision ranges); gh v2.103.3 -> v2.104.0
#   (asset `gh_2.104.0_linux_amd64.tar.gz` exists, 15,007,172 bytes). UNCHANGED: ppt-master
#   v6.9.0, pdfcpu 0.16.4, bun 1.4.4, clawmem 0.43.6, rtk-hermes 1.2.3 (all still latest); torch
#   2.14.1+cpu / torchvision 0.29.1+cpu (torch 2.15.0/cp313 exists but torchvision has no
#   0.30.x/cp313 wheel -- the pair stays ABI-matched); rtk v1.1.0 (v1.2.0 musl still SIGILLs on
#   this host: no AVX); sqlite 3530400 (SQLITE_AUTOCONF_VERSION is still 3530400 in v0.23.2).
#
# 2026-11-10 sweep (v0.22.7 -> v0.23.1; docker index digest sha256:276d4468...): roster stays at
#   15. ZERO RETIRE, THREE RE-ANCHORS (007, 015, 016). Evidence:
#   (a) real-apply on a pristine v0.23.1 tree (full codeload tarball of the tag) in lexicographic
#       order -> 15/15 rc=0, `grep -oE "with fuzz [0-9]+"` empty on every patch, zero .rej.
#       First pass status: 015 FAILED two hunks and 016 FAILED its last hunk (both anchored on
#       015's helper), 007 landed with fuzz 1; the other twelve were already clean.
#   (b) all three re-anchors are context-only, no semantic change: 015 was re-derived as the
#       single DEFAULT_EXCLUDES hunk after confirming upstream's _write_default_excludes() runs
#       on both the existing-store and post-init paths; 016's _init_store hunk now anchors on
#       _write_default_excludes(); 007 was regenerated from a clean copy that had ONLY 007
#       applied. Never regenerated from the half-patched roster tree.
#   (c) behavior probes on the patched tree: a fresh store's info/exclude contains
#       node-compile-cache/, an "older" store missing the line gets it back on reopen, and a
#       store with refs/ and branches/ deleted returns git status rc=0 after _run_git repairs
#       both directories.
#   (d) all 22 touched files py_compile clean; `ruff check --config pyproject.toml` ->
#       "All checks passed!"; `scripts/check_structure.py <patched> <pristine>` rc=0 on all 21
#       modified files; 21/21 patched modules import under the runtime venv (incl. the new
#       cron/scheduler_mcp.py and the Matrix adapter).
#   (e) 15/15 markers unique to the patched tree and EMPTY in the pristine one (014 runs the
#       other way: `extra_body={"response_format": _TITLE_RESPONSE_FORMAT}` 1 -> 0).
#   (f) config migration on a copy of the live config.yaml: 52 -> 53, and the ONLY diff is the
#       _config_version line (agent.clarify_timeout stays 600 -- migration 53 only rewrites the
#       old 3600 default). Patched 039 still wins: skills.write_approval_scope reads back as
#       "create". Defaults resolve as expected (webapp disabled, bot_loop_guard enabled).
#   (g) ClawMem roster untouched and re-verified against 0.43.6: all six patches apply in
#       lexicographic order with zero fuzz/.rej, the Dockerfile's 11 semantic greps pass, and
#       bun's TS scanner parses all five touched files. 0.43.5 -> 0.43.6 changes only
#       package.json/README/docs plus clawmem.ts/indexer.ts/limits.ts/splitter.ts; llm.ts and
#       store.ts are BYTE-IDENTICAL, so no upstream fix superseded 040/041/043.
#
#   Component pins bumped in the same commit (each checked against its registry, not the docs):
#   ppt-master v6.8.0 -> v6.9.0 (both tags' root requirements.txt are IDENTICAL, archive top dir
#   is ppt-master-6.9.0/); docling 2.146.0 -> 2.150.0 (2.147..2.150 carry no breaking/deprecation
#   note; docling-slim[standard] still requires torch<3,>=2.2.2 + torchvision<1, so the pinned
#   CPU pair stays); clawmem 0.43.5 -> 0.43.6 (npm latest; plugin staging path still
#   src/hermes/{__init__.py,plugin.yaml}). UNCHANGED: officecli v1.0.160, pdfcpu 0.16.4, gh
#   v2.103.3, bun 1.4.4 (all still latest), torch 2.14.1+cpu / torchvision 0.29.1+cpu (the CPU
#   index still has no torchvision 0.29.2/cp313 wheel), sqlite 3530400 (coupled to the base's
#   libsqlite3), and rtk v1.1.0 -- v1.2.0's musl binary SIGILLs on this host (no AVX at all),
#   see the RTK block above.
#
# Previous sweeps:
# v0.22.0 / e06df9c2 (2026-10-14): roster stayed at 10, zero retire / zero re-anchor. See the
#   dedicated v0.22.0 block above for 033's then-unmet retirement trigger.
# v2026.9.14 / v0.21.3: roster stayed at 8; 7 of 8 re-applied offset-only and
#   014 was re-anchored (upstream inserted reasoning_config={"enabled": False}
#   at its call site).
# v2026.9.11 / v0.21.2: all 8 re-anchored after upstream's decomposition moved
#   007 -> tools/send_message_senders.py, 008 -> hermes_cli/setup_quick.py,
#   011 -> gateway/session.py + session_lifecycle.py + run_startup.py, and 018
#   onto a rewritten agent/opencode_affinity.py.
# RETIRED at v2026.9.21 — 004 (narrow direct_api_call streaming). Its premise is
#   gone. It returned False for non-openrouter/nous providers so cron/delegation
#   turns kept the streaming wire, because at authoring time
#   should_use_direct_api_call()==True meant the NON-streaming path. Upstream
#   #100906 (c5b99a3, verified an ancestor of the tag) now routes those contexts
#   to interruptible_streaming_api_call instead: the request still runs INLINE on
#   the conversation thread (the #62151 nested-pool deadlock stays closed) but
#   STREAMS on the wire, which is exactly the liveness property 004 wanted.
#   #71268 is CLOSED as fixed by that commit. Keeping 004 would now be actively
#   harmful: returning False pushes a custom-provider cron turn back onto a
#   worker thread (_NonStreamRequest is documented as "on a worker thread"),
#   reintroducing the nested-pool wedge.
# 007 = upstream #77100 (CLOSED, not merged): Matrix adapter loop-mismatch
#   bridge — keep until #77100 merges upstream.
# 008 = upstream #44347 (open): file_read toolset (read-only subset of file:
#   read_file + search_files, NO write/patch) — sandboxed read-only agents
#   (skill-audit) can inspect files without a write path. Trimmed to the 3
#   runtime files (toolsets.py / hermes_cli/setup_quick.py /
#   hermes_cli/tools_config.py); PR tests/website hunks excluded (not shipped
#   in the production image — including them makes `patch` fail and abort the
#   build). Keep until #44347 merges upstream.
# 011 = upstream #85207 (open): gateway restart mid-turn can spawn TWO parallel
#   conversation loops on one session (detached restart overlap), duplicating
#   the whole history and delivering divergent finals. Durable active-turn
#   marker now records the owning gateway PID; boot recovery/auto-resume refuse
#   to start a second loop while the owner is alive (PR #85285, open). Keep
#   until #85285 merges upstream. RE-ANCHORED on the v2026.9.21 bump: upstream
#   added a `transport_profile` argument to the SessionEntry(...) constructor,
#   which drifted only hunk #4's trailing context (the single
#   `model_override=..., **plain` line became three).
#   RE-ANCHORED AGAIN on the v0.21.6 bump: upstream grew its own turn-marker
#   pair and `_set_turn_marker_locked` now takes (session_key, entry, token,
#   started_at) with an aware-UTC timestamp, and the auto-resume freshness test
#   became `_is_fresh_gateway_interruption(...)`. Both are context-only drifts
#   for 011 -- the old patch still applied, but with fuzz 2 on two hunks, which
#   is why it was regenerated rather than shipped as-is.
#   RE-ANCHORED AGAIN on the v0.21.7 bump: upstream switched that same call site to
#   `datetime.now(UTC)`, which is the exact line hunk #4 rewrites, so the hunk was
#   re-authored against the tagged text. The new helper's annotation also lost its
#   quotes (UP037 -- `from __future__ import annotations` is in the file).
# 014 = upstream #82816/#85713 (open): title_generator unconditionally sent
#   OpenAI-only response_format json_schema strict -> Console Go / DeepSeek /
#   Anthropic all 400 ("This response_format type is unavailable now") on every
#   fresh session. This patch drops response_format entirely; _extract_title_text
#   already falls back through JSON-dict -> loose regex -> prose+think-strip, so
#   titles still work. Keep until #85713 (retry-cascade) merges upstream.
#   RE-ANCHORED on the v2026.9.21 bump: upstream's call site is now
#   `max_tokens=TITLE_MAX_TOKENS, temperature=None` (was `64` / `0.3`), which
#   drifted only hunk #2's leading context. Upstream STILL sends
#   response_format unconditionally (now line ~456), so the patch is unchanged
#   in substance.
# 015 = upstream #78888 (open): checkpoint_manager DEFAULT_EXCLUDES missing
#   node-compile-cache/ — the desktop/TUI launcher writes this cache (can be
#   root-owned) into <workdir>/tmp/node-compile-cache/, so `git add -A` aborts
#   with Permission denied (rc=128) and affected workdirs get zero checkpoints.
#   Adds the exclude + _ensure_store_excludes() so existing stores also pick it
#   up. Trimmed to tools/checkpoint_manager.py (PR tests excluded). Keep until
#   #78929/#78944 merge upstream. v0.23.3 moved that module to
#   agent/checkpoints/manager.py; the patch was re-anchored there (path-only). RE-ANCHORED on the v0.21.6 bump: upstream
#   reformatted DEFAULT_EXCLUDES to one pattern per line with a comment per
#   group and reshaped _init_store, so both the list hunk and the init hunk were
#   rewritten. _ensure_store_excludes() is now append-only (an operator's own
#   lines in info/exclude are preserved) and is also called on the
#   existing-store path, which upstream never refreshes.
# 016 = fix(checkpoints): bare-store self-heal for `fatal: not a git repository:
#   '/.../checkpoints/store'`. git's is_git_directory() requires HEAD plus an
#   objects/ and a refs/ directory; when the store loses one of them every command
#   fails — including the `git gc` of the next prune, so the store can never repair
#   itself and every checkpoint silently fails. This deployment logged exactly that
#   on 2026-08-21 (errors.log.2: `git add -A` rc=128, spamming for over an hour).
#   The patch adds a proactive mkdir-if-missing before every git call in _run_git, a
#   retry-on-fatal that self-heals once and re-runs, and an early repair when
#   _init_store opens an existing store.
#   v0.21.6 owns the same repair but reaches it from a worse place: gc moved into
#   checkpoint_pruning.Pruner.reclaim(), after a `_git()` that RAISES on failure, so a
#   failed or timed-out gc now skips the repair entirely (v2026.9.24's _gc_store()
#   called it through a _run_git() that never raised). See the sweep paragraph above.
#   An earlier draft of this comment blamed `git gc` for deleting an empty refs/heads/;
#   that is NOT reproducible (git 2.47.3 keeps the dir on gc and on pack-refs --prune)
#   and was dropped rather than shipped. Refs: #65349 (concurrent gc),
#   #79334/#79335 (size-cap loop), #83036 (GC tmp packs/corruption), local 015/#78888.
#   Depends on 015: its _init_store hunk calls _ensure_store_excludes(), which 015
#   defines — add and remove the two together. Keep until upstream merges the
#   bare-repo-dir fix.
#   RE-ANCHORED AGAIN on the v0.21.7 bump, and REWRITTEN rather than retired (the
#   user's call): upstream deleted _repair_bare_repo_dirs from the tree entirely (0 grep
#   hits vs v2026.9.24), so the patch keeps re-declaring it, and hunk #3 was re-authored
#   around the new `check=False,` in subprocess.run(). The premise held -- the store a
#   failed gc leaves behind still has no repair path of its own.
# 018 = hermes-office specific (NOT upstream): named custom providers fronting
#   the relay (custom:opencode -> proxy IP) flatten to provider "custom" at
#   runtime, so is_opencode_target misses on BOTH signals; thread
#   requested_provider through and match the name against the whole
#   `opencode` / `opencode-*` namespace after stripping the `custom:` prefix
#   (_is_opencode_custom_name). Since v2026.9.11 upstream's is_opencode_target
#   ALSO matches by base_url host "opencode.ai", so 018 is a no-op for
#   providers pointed at opencode.ai and only earns its keep for a base_url
#   elsewhere (the commented-out internal proxy). The family check still runs
#   first: hermes_cli.models stays the single owner of the canonical families.
#   RE-ANCHORED and KEPT on the v2026.9.21 bump: upstream rewrote the module
#   (merge_opencode_session_headers -> merge_session_affinity_headers) and added
#   an opt-in `providers.<name>.session_affinity_header` config knob (documented
#   in the README section "Custom providers fronting the OpenCode relay"). The
#   knob was NOT treated as a replacement, because it has no `oneshot-<hex>`
#   fallback: a relay that hard-requires the header (OpenCode Go 400s with
#   MissingSessionID, #105841) would still see headerless stateless requests.
#   The knob is also matched by base_url route, so it covers only entries the
#   operator explicitly annotates. 018 matches by NAME, so it stays effective
#   for any base_url. Revisit if upstream gives the knob the same fallback.
# 032 = hermes-office specific (NOT upstream, and no upstream issue either):
#   gateway/slash_commands.py caps `/skills diff` at a flat 3000 chars for every
#   platform, while the delivery adapters declare far larger single-message limits
#   (Matrix _SPLIT_THRESHOLD = max_message_length - 100 = 15900, Feishu 4000,
#   Discord 1900). A staged batch that renders completely (~6.6 KB for 2 ops)
#   therefore arrives truncated on the one platform that could carry it in a single
#   message. The same block also points users at ~/.hermes/pending/skills/<id>.json,
#   which does not exist when HERMES_HOME is not ~/.hermes (this deployment:
#   /opt/data); v0.21.6 moved that sentence into locales/*.yaml while keeping the
#   wrong path, so 032 post-processes the rendered note and re-points it.
#   _skill_diff_char_budget() reads the adapter's own _SPLIT_THRESHOLD, falls back to
#   max_message_length - 100, then to 3000, and returns max(3000, limit) — widening
#   only, so no platform is ever handed a smaller diff than it got before.
# NOTE: --no-backup-if-mismatch is required, not cosmetic. GNU patch's default is
# --backup-if-mismatch, so every patch that applies with an offset (007/008/014/018
# do) leaves a <file>.orig copy next to the patched file in /opt/hermes.
COPY patches/ /tmp/hermes-patches/
RUN set -eux; \
    if ls /tmp/hermes-patches/*.patch >/dev/null 2>&1; then \
        for p in /tmp/hermes-patches/*.patch; do \
            echo "==> Applying $(basename "$p")"; \
            (cd /opt/hermes && patch -p1 --no-backup-if-mismatch < "$p"); \
        done; \
    fi; \
    rm -rf /tmp/hermes-patches

# ── ClawMem package patches ──────────────────────────────────────────────
# ClawMem is a global npm install (/usr/local/lib/node_modules/clawmem), not
# part of the Hermes source tree, so the roster above cannot reach it:
# patches/clawmem/*.patch are applied here, against the installed package root,
# in lexicographic order. Same contract as above -- a patch that does not apply
# exits nonzero and aborts the build (which is also the retirement signal: a
# clawmem bump that fixes the bug upstream makes the anchored patch fail), and
# `ls patches/clawmem/*.patch | wc -l` is the truth, not any prose count.
# Applied after the CLAWMEM_VERSION install above and before any runtime use;
# the glob above matches files only, so it never picks these up. Retire the
# patch together with the ENV/script workarounds it supersedes.
# Roster (prose, not authority): 036-clawmem-surrogate-safe-truncate,
# 040-clawmem-query-expansion-lane, 041-clawmem-query-lane-offline-guard,
# 042-clawmem-reasoning-effort-off, 043-clawmem-query-lane-failover,
# 044-clawmem-doctor-probe-reasoning-effort,
# 045-clawmem-embed-lane-failover,
# 046-clawmem-failover-notice.
# Numbers are next-free GLOBALLY, not
# per-roster: 036-039 are already taken by the top-level roster, so the clawmem
# patch takes 040 rather than a second 037. (036 exists in both rosters by
# coincidence -- they have never shared a sequence.)
COPY patches/clawmem/ /tmp/clawmem-patches/
RUN set -eux; \
    CLAWMEM_PKG=/usr/local/lib/node_modules/clawmem; \
    test -f "$CLAWMEM_PKG/src/llm.ts"; \
    if ls /tmp/clawmem-patches/*.patch >/dev/null 2>&1; then \
        for p in /tmp/clawmem-patches/*.patch; do \
            echo "==> Applying $(basename "$p") (clawmem pkg)"; \
            (cd "$CLAWMEM_PKG" && patch -p1 --no-backup-if-mismatch < "$p"); \
        done; \
    fi; \
    rm -rf /tmp/clawmem-patches

# ── ClawMem patch semantic assertions ────────────────────────────────────
# `patch -p1` returning 0 proves the TEXT matched, not that the change landed
# where it is USED: a hunk that applies with fuzz into a renamed-but-similar
# region still exits 0 and ships a silently dead patch. These checks fail the
# build unless:
#   040  the query lane is exported and wired into the one expansion call site;
#   041  its offline guard is on that same branch (probe gate + fuse);
#   042  `off` is an accepted reasoning_effort value (Command Code's spelling);
#   043  the failover lane is exported and consulted on the fallback path only;
#   044  the doctor's endpoint probe sends the configured reasoning_effort, so a
#        reasoning model is not reported as "wrong service on the port";
#   045  the embed lane has its own probe + deadline fuse and a failover
#        instance that is only consulted on the failure path, with a
#        dimension guard so two models can never share one index;
#   046  the fallback-lane announcement has its own dedupe field, so the
#        cooldown line can no longer swallow it (log-only; a silent failover
#        reads like a dead service while it is still answering).
# The bun check is a real TS parse (Bun.Transpiler.scan), not a second grep, so
# a hunk that breaks the module syntax dies here too; it never executes the
# module, so no env/side effects are needed.
# Retire this block together with patches/clawmem/040-*.patch through 046-*.patch.
RUN set -eux; \
    CLAWMEM_PKG=/usr/local/lib/node_modules/clawmem; \
    grep -q 'export function getExpansionLlamaCpp' "$CLAWMEM_PKG/src/llm.ts"; \
    grep -q 'const llm = getExpansionLlamaCpp()' "$CLAWMEM_PKG/src/store.ts"; \
    grep -q 'provider: expandLaneFingerprint()' "$CLAWMEM_PKG/src/store.ts"; \
    grep -q 'remoteLlmProbe: queryLaneProbe()' "$CLAWMEM_PKG/src/llm.ts"; \
    grep -q 'await this.remoteLlmReachable()' "$CLAWMEM_PKG/src/llm.ts"; \
    grep -q 'const fuse = opts?.deadline ?? queryLaneFuseDeadline()' "$CLAWMEM_PKG/src/store.ts"; \
    grep -q 'deadline: fuse' "$CLAWMEM_PKG/src/store.ts"; \
    grep -q '"off", "none", "minimal", "low", "medium", "high", "xhigh", "max"' "$CLAWMEM_PKG/src/llm.ts"; \
    grep -q 'export function getExpansionFallbackLlamaCpp' "$CLAWMEM_PKG/src/llm.ts"; \
    grep -q 'const failover = getExpansionFallbackLlamaCpp()' "$CLAWMEM_PKG/src/store.ts"; \
    grep -q 'if (!isFallbackExpansion(retried, query)) results = retried' "$CLAWMEM_PKG/src/store.ts"; \
    grep -q 'reasoningEffort?: string | null' "$CLAWMEM_PKG/src/llm.ts"; \
    grep -q 'reasoning_effort: opts.reasoningEffort' "$CLAWMEM_PKG/src/llm.ts"; \
    grep -q 'normalizeRemoteLlmReasoningEffort(process.env.CLAWMEM_LLM_REASONING_EFFORT)' "$CLAWMEM_PKG/src/clawmem.ts"; \
    grep -q 'export function getEmbedFallbackLlamaCpp' "$CLAWMEM_PKG/src/llm.ts"; \
    grep -q 'remoteEmbedProbe: embedLaneProbe()' "$CLAWMEM_PKG/src/llm.ts"; \
    grep -q 'await this.remoteEmbedReachable()' "$CLAWMEM_PKG/src/llm.ts"; \
    grep -q 'const fuse = this.embedDeadline(' "$CLAWMEM_PKG/src/llm.ts"; \
    grep -q 'return this.acceptFallbackEmbed(result, fallback.remoteEmbedUrl ?? undefined)' "$CLAWMEM_PKG/src/llm.ts"; \
    grep -q 'CLAWMEM_EMBED_FALLBACK_URL' "$CLAWMEM_PKG/src/llm.ts"; \
    grep -q 'private noteEmbedFailoverActive(message: string)' "$CLAWMEM_PKG/src/llm.ts"; \
    test "$(grep -c 'noteEmbedFailoverActive' "$CLAWMEM_PKG/src/llm.ts")" -eq 2; \
    test "$(grep -c 'this.embedFailoverNotifiedUntil = 0;' "$CLAWMEM_PKG/src/llm.ts")" -eq 2; \
    CLAWMEM_ASSERT_FILE="$CLAWMEM_PKG/src/llm.ts" bun -e 'const t=new Bun.Transpiler({loader:"ts"});const {exports}=t.scan(await Bun.file(process.env.CLAWMEM_ASSERT_FILE).text());for(const n of ["getExpansionLlamaCpp","getExpansionFallbackLlamaCpp","getEmbedFallbackLlamaCpp"]){if(!exports.includes(n)){console.error(`assertion FAILED: ${n} not exported`);process.exit(1)}}console.log("assertion OK: query lane + failover + embed failover exported")'

# ── hermes-lcm plugin: vendored + patched (single-writer guard) ────────────
# Upstream: https://github.com/stephenschoettler/hermes-lcm  pin 74fada6
# (plugin.yaml 1.0.0-rc.1). Verified 2026-12-09.
#
# Why vendored: the plugin used to live only in the data volume
# (/opt/data/plugins/hermes-lcm), where *every* Hermes process that loaded it
# — `hermes tools list`, `hermes send`, `hermes -z`, cron scripts, ad-hoc
# AIAgent builders — opened the gateway's live WAL database. MessageStore's
# constructor runs DDL + run_versioned_migrations() (a real UPSERT write into
# `metadata`), and a guest's close unlinks the owner's -wal/-shm. Observed
# damage (2026-12-09): `sqlite_autoindex_metadata_1` btreeInitPage() error 11,
# dangling sidecars under the gateway, LCM silently degraded to the built-in
# compressor for hours.
#
# Image-owned so it is patchable at build time like patches/clawmem/. The
# data-volume copy is retired on boot by
# docker/cont-init.d/05-plugin-vendor-retire — a user plugin of the same
# name SHADOWS a bundled one (resolve_manifest_winners: project > user >
# bundled), so leaving it would silently defeat these patches.
#
# patches/lcm/:
#   001  owner lease: only the live owner opens/migrates the DB; any other
#        process registers no context engine (built-in compressor) instead.
#   002  skip the redundant `set_schema_version` UPSERT when the version did
#        not advance — that write ran in every process loading the plugin.
#   003  reopen the store once on sqlite3.DatabaseError instead of degrading
#        until the next gateway restart.
# Drop condition: retire 001-003 once upstream ships an owner/guest split that
# stops a second process from migrating the shared WAL database. Re-anchor
# (`patch -p1 --dry-run` on a pristine tree) on every LCM_PIN bump.
ARG LCM_PIN=74fada6e753812060708a8928069461d5c367609
RUN set -eux; \
    curl -fsSL "https://codeload.github.com/stephenschoettler/hermes-lcm/tar.gz/${LCM_PIN}" -o /tmp/lcm.tar.gz; \
    mkdir -p /tmp/lcm-src; \
    tar -xzf /tmp/lcm.tar.gz -C /tmp/lcm-src --strip-components=1; \
    mkdir -p /opt/hermes/plugins/hermes-lcm; \
    cp -a /tmp/lcm-src/. /opt/hermes/plugins/hermes-lcm/; \
    rm -rf /opt/hermes/plugins/hermes-lcm/.github \
           /opt/hermes/plugins/hermes-lcm/bench \
           /opt/hermes/plugins/hermes-lcm/benchmarking \
           /opt/hermes/plugins/hermes-lcm/benchmarks \
           /opt/hermes/plugins/hermes-lcm/tests \
           /opt/hermes/plugins/hermes-lcm/.ruff_cache; \
    rm -rf /tmp/lcm-src /tmp/lcm.tar.gz
COPY patches/lcm/ /tmp/lcm-patches/
# Apply + assert: `patch -p1` rc=0 only proves the text matched, so the guards
# below also prove each behavioural change is present and the module compiles.
RUN set -eux; \
    for p in /tmp/lcm-patches/*.patch; do \
        echo "==> Applying $(basename "$p") (hermes-lcm plugin)"; \
        (cd /opt/hermes/plugins/hermes-lcm && patch -p1 --no-backup-if-mismatch < "$p"); \
    done; \
    rm -rf /tmp/lcm-patches; \
    test -f /opt/hermes/plugins/hermes-lcm/owner_lease.py; \
    grep -q 'guest_reason' /opt/hermes/plugins/hermes-lcm/__init__.py; \
    grep -q 'entry_version' /opt/hermes/plugins/hermes-lcm/db_bootstrap.py; \
    grep -q 'def reopen' /opt/hermes/plugins/hermes-lcm/store.py; \
    grep -q '_self_heal_store_after_db_error' /opt/hermes/plugins/hermes-lcm/engine.py; \
    /opt/hermes/.venv/bin/python -m py_compile \
        /opt/hermes/plugins/hermes-lcm/owner_lease.py \
        /opt/hermes/plugins/hermes-lcm/__init__.py \
        /opt/hermes/plugins/hermes-lcm/engine.py \
        /opt/hermes/plugins/hermes-lcm/store.py \
        /opt/hermes/plugins/hermes-lcm/db_bootstrap.py

# ── Vendored Hermes plugins: clawmem + rtk-rewrite ────────────────────────
# Same install model as hermes-lcm above: image-owned under
# /opt/hermes/plugins/, discovered as `bundled`, and any data-volume copy of the
# same name is retired on boot by docker/cont-init.d/05-plugin-vendor-retire
# (resolve_manifest_winners: project > user > bundled, so a volume copy wins and
# would silently defeat the image version).
#
# One exception to "under /opt/hermes/plugins/": clawmem is a *memory provider*,
# and that category is resolved by a different scanner (plugins/memory/
# find_provider_dir) that only reads <bundled>/memory/<name>, the user plugin
# dir, and pip entry points — so it goes one level deeper, in the memory slot.
# rtk-rewrite and hermes-lcm stay at the top level (hook/plugin + context-engine
# registration both come through the general plugin loader).
#
# clawmem: the Hermes plugin is a generated payload inside the clawmem npm
# package (src/hermes/), so it is copied AFTER the package patches above — if a
# future patch ever touches src/hermes/, the copy below must stay downstream of
# it. The TypeScript half stays where npm installed it; only the plugin dir moves.
# Before this, cont-init erased and re-copied $HERMES_HOME/plugins/clawmem on
# every boot: the content was image-owned but the identity was `user`, so local
# edits vanished at each start and `plugins list` reported the wrong provenance.
#
# It MUST land in the memory-provider slot, not next to the other plugins.
# Hermes resolves `memory.provider` through plugins/memory/__init__.py
# find_provider_dir(), which scans exactly three places: <bundled>/memory/<name>,
# the data volume's user plugin dir, and pip entry points. A general bundled
# plugin at /opt/hermes/plugins/clawmem loads fine as a plugin (and patches it
# as one) but is INVISIBLE to that resolver, so `memory status` reports
# "configured but not installed" and the agent silently falls back to built-in
# MEMORY.md/USER.md. Verified against the base tree: find_provider_dir() returns
# None for the general slot and the dir for the memory slot.
RUN set -eux; \
    mkdir -p /opt/hermes/plugins/memory/clawmem; \
    cp -a /usr/local/lib/node_modules/clawmem/src/hermes/. /opt/hermes/plugins/memory/clawmem/; \
    test -f /opt/hermes/plugins/memory/clawmem/plugin.yaml

# rtk-rewrite: the rtk binary alone rewrites nothing — this plugin IS the
# pre_tool_call hook that shells out to `rtk rewrite`. It used to be a catalog
# install into the data volume, so a rebuilt image never updated it, a fresh
# volume had no hook until someone ran `hermes plugins install`, and its
# `.install-metadata.json` entry could resurrect a shadowing copy. Vendored from
# the same community repo the catalog points at (RTK_PLUGIN_PIN == upstream HEAD
# on 2026-12-09), tests/.github pruned like the other vendored trees.
RUN set -eux; \
    curl -fsSL "https://codeload.github.com/kerrz2020/hermes-rtk-rewrite/tar.gz/${RTK_PLUGIN_PIN}" -o /tmp/rtk-plugin.tar.gz; \
    mkdir -p /tmp/rtk-plugin; \
    tar -xzf /tmp/rtk-plugin.tar.gz -C /tmp/rtk-plugin --strip-components=1; \
    mkdir -p /opt/hermes/plugins/rtk-rewrite; \
    cp -a /tmp/rtk-plugin/. /opt/hermes/plugins/rtk-rewrite/; \
    rm -rf /opt/hermes/plugins/rtk-rewrite/.git \
           /opt/hermes/plugins/rtk-rewrite/.github \
           /opt/hermes/plugins/rtk-rewrite/tests; \
    rm -rf /tmp/rtk-plugin /tmp/rtk-plugin.tar.gz; \
    test -f /opt/hermes/plugins/rtk-rewrite/plugin.yaml; \
    grep -q 'rtk rewrite' /opt/hermes/plugins/rtk-rewrite/__init__.py

COPY skills/ /opt/hermes/skills/
# s6-overlay cont-init.d hooks: run after base stage2 setup (01-hermes-setup),
# handle rtk-rewrite plugin enablement, vendored-plugin retirement, the
# chrome-devtools config path migration, and ClawMem sidecar autostart.
COPY docker/cont-init.d/ /etc/cont-init.d/

USER root

# Create venvs as root — chown back to hermes so runtime access works.
# NOTE 1: uv picks a "default stable" Python for a bare `uv venv` and it moves with uv releases:
#         0.11+ downloaded CPython 3.11 (base v2026.8.19), and 0.13.0 -- the uv in the v0.22.5
#         through v0.23.1 bases -- moved the default to 3.15. Either way the default breaks the
#         cp313 torch wheels, so both venvs below pin `--python 3.13` explicitly.
# NOTE 2: base images since v2026.8.19 set [tool.uv] exclude-newer in
#         /opt/hermes/pyproject.toml -- it was "14 days", and since at least v0.22.5 (re-checked on
#         the v0.23.1 bump) it is "3 days". Since the Dockerfile inherits WORKDIR /opt/hermes, uv
#         resolves that config and refuses packages published inside the window (e.g. docling
#         2.124.0 then, and docling 2.150.0 on THIS bump: uploaded 2026-11-10T07:57Z, built the
#         same day). Run from /tmp to bypass -- that cd is what makes a fresh pin installable at
#         all, not a style choice.
RUN cd /tmp \
    && uv venv --python 3.13 /opt/tools/ppt-master/.venv \
    && uv pip install --python /opt/tools/ppt-master/.venv/bin/python --no-cache-dir -r /opt/tools/ppt-master/requirements.txt \
    && mkdir -p /opt/tools/docling \
    && uv venv --python 3.13 /opt/tools/docling/.venv \
    && uv pip install --python /opt/tools/docling/.venv/bin/python --no-cache-dir \
        "${TORCH_CPU_WHL}" "${TORCHVISION_CPU_WHL}" \
    && uv pip install --python /opt/tools/docling/.venv/bin/python --no-cache-dir \
        "docling==${DOCLING_VERSION}"

# Root-owned venv files under /opt/tools — chown to hermes for runtime access.
# This is the last uv consumer in the build, so drop the build-only uv shim.
RUN chown -R hermes:hermes /opt/tools \
    && rm -f /usr/local/bin/uv

ENV OFFICECLI_SKIP_UPDATE=1
ENV PPT_MASTER_HOME=/opt/tools/ppt-master
ENV PPT_MASTER_VENV=/opt/tools/ppt-master/.venv
ENV DOCLING_HOME=/opt/tools/docling
ENV DOCLING_VENV=/opt/tools/docling/.venv
ENV CLAWMEM_BIN=/usr/local/bin/clawmem
ENV CLAWMEM_SERVE_PORT=7438
ENV CLAWMEM_SERVE_MODE=external
ENV CLAWMEM_PROFILE=balanced
ENV CLAWMEM_NO_LOCAL_MODELS=true
ENV INDEX_PATH=/opt/data/state/clawmem/index.sqlite
ENV CLAWMEM_FOCUS_ROOT=/opt/data/state/clawmem/sessions
# The clawmem plugin is vendored at /opt/hermes/plugins/memory/clawmem (bundled
# memory-provider slot); the old HERMES_CLAWMEM_PLUGIN_SOURCE / SYNC_PLUGIN pair
# is gone with the per-boot re-copy it drove.
ENV HERMES_CLAWMEM_AUTOSTART_SERVE=true
# Stable, version-free paths for the baked browser stack. cont-init
# 06-chrome-devtools-config rewrites config.yaml's chrome-devtools entry to these.
ENV CHROME_BIN=/opt/tools/chrome/chrome
ENV CHROME_DEVTOOLS_MCP_BIN=/opt/tools/chrome-devtools-mcp/bin/chrome-devtools-mcp
ENV PATH="/opt/tools/docling/.venv/bin:${PATH}"

RUN /opt/tools/ppt-master/.venv/bin/python --version \
    && /opt/tools/ppt-master/.venv/bin/python -c "import pptx, fitz, PIL, requests, bs4; print('ppt-master deps ok')" \
    && /opt/tools/docling/.venv/bin/python --version \
    && /opt/tools/docling/.venv/bin/docling --version \
    && bun --version \
    && test -x "${CLAWMEM_BIN}" \
    && test -f /opt/hermes/plugins/memory/clawmem/plugin.yaml \
    && test -f /opt/hermes/plugins/rtk-rewrite/plugin.yaml \
    && test -f /opt/hermes/plugins/hermes-lcm/plugin.yaml \
    && test -x "${CHROME_BIN}" \
    && "${CHROME_BIN}" --version \
    && test -x "${CHROME_DEVTOOLS_MCP_BIN}" \
    && "${CHROME_DEVTOOLS_MCP_BIN}" --version \
    && node -e 'const fs=require("fs"); const pkg=JSON.parse(fs.readFileSync("/usr/local/lib/node_modules/clawmem/package.json","utf8")); console.log(`clawmem ${pkg.version}`)' \
    && rtk --version \
    && gh --version \
    && git lfs version \
    && pdfcpu version \
    && qpdf --version \
    && pdfinfo -v \
    && if command -v magick >/dev/null 2>&1; then magick -version; else convert -version; fi

# hermes-office v0.23.5 → v0.23.6 upgrade checklist

Written 2026-12-02, together with the v0.23.6 sweep. Test evidence lives in the Dockerfile
header ("2026-12-02 sweep") and in this repo's git history; this file is the **post-upgrade
check order** — run it top to bottom after the new image is deployed.

- Upstream base: `nousresearch/hermes-agent:v0.23.6`
  (index digest `sha256:0baca7f8fc79c3cac0b06d3537e8d2e98b5ee1283f2d7d73a763d42cabfa579b`)
- Patch roster: 19 (`007, 008, 011, 014, 015, 016, 018, 032, 035, 036, 037, 038, 039, 040, 041,
  042, 043, 044, 045`) — **zero retired, seven re-anchored** (008, 011, 035, 039, 040, 041, 043)
  in the v0.23.6 sweep, plus **one added mid-cycle without a base bump** (045, `hermes_constants.py`
  `secure_parent_dir()`). All 19 apply at offset 0 / fuzz 0 on a pristine v0.23.6 tree, zero
  `.rej/.orig`. 045 exists because v0.23.6 rewrites `auth.json` on boot and the write path chmods
  `HERMES_HOME` to `0700`, which silently destroys an ACL share (see §1 and §9)
- ClawMem patch roster: 6 (`036, 040, 041, 042, 043, 044`), unchanged against clawmem 0.43.8
- Config schema: **55** (was 54) — `hermes config migrate` runs exactly one new step
  (`_migrate_to_55`: records the Labs platform move so Feishu/Lark, QQ Bot, DingTalk and Weixin
  install as plugins instead of loading from core)
- Base runtime: python 3.14.9 (build 20261021), node 26.12.1, npm 12.2.2, uv 0.13.5, pnpm 12.15.0
  — identical to v0.23.5. The base Dockerfile is **not** byte-identical this time: its
  `python_deps` stage now installs `--extra matrix-e2ee` beside `--extra matrix`

## What upstream changed in this window

v0.23.6 is a patch rollup over v0.23.5: 2,533 non-merge commits, 4,998 files
(+165,466/−103,936), 586 merged PRs, 974 closed issues (measured at `a6d60eda2aa6`). The release
text is short and names only what changes for some setups:

- **Feishu / Lark, QQ Bot, DingTalk and Weixin leave core for plugins.** An existing home that
  used one gets the plugin installed automatically; Feishu installs by default and stays idle
  until configured. This deployment configures none of those platforms, so nothing to install —
  but `hermes config migrate` still records the step.
- **The ByteRover and RetainDB memory providers are removed.** Not configured here.

Everything else in the window is deferred to v0.24.0's curated notes. What actually matters for
this repo is **module layout**, because it moved under seven patches:

- `toolsets.py` → `tools/toolsets.py` (a generated root shim keeps `from toolsets import …` working)
- `tools/mcp_tool*.py` → the `tools/mcp/` package (origin state in `tools/mcp/client.py`, exposed
  as `tools.mcp.common._core`; `discovery`, `config`, `registration`, `scope`, `loop` keep their
  symbols; only `tools/mcp_tool_discovery.py` still has a shim)
- `tools/write_approval.py` → `approval/write_approval.py` (`tools/` copy is now a shim)
- `cron/scheduler.py` grew into `cron/scheduler_*.py` modules

## 0. Before touching the live container

```bash
cp -a /opt/data/config.yaml /opt/data/config.yaml.bak-$(date +%Y%m%dT%H%M%SZ)
```

Rollback (config only):

```bash
cp -a /opt/data/config.yaml.bak-<timestamp> /opt/data/config.yaml
hermes gateway restart
```

Image rollback: change the compose tag back to `ghcr.io/keivry/hermes-office:v0.23.5`
(or the previous digest) and `docker compose up -d`.

## 1. Image identity (before looking at behaviour)

1. `docker inspect <container> --format '{{.Config.Image}} {{.Image}}'` and compare `.Image`
   with `docker image inspect ghcr.io/keivry/hermes-office:v0.23.6 --format '{{index .RepoDigests 0}}'`.
   A `pull` alone does not replace a running container — the container must be recreated.
2. In the container: `hermes --version` must print `v0.23.6`.
3. Check the patch layer really contains the patches (not just "the RUN command succeeded"):
   the expected patch surface is **24 files: 23 modified + `cron/scheduler_mcp.py` (created by
   040)**. (It was 23 before 045 added `hermes_constants.py`; 008 no longer touches
   `hermes_cli/tools_config.py` because `CONFIGURABLE_TOOLSETS` moved to `tools/toolsets.py`.)
   Spot checks — symbols, not paths, because five paths moved this window:

   ```bash
   grep -n 'node-compile-cache' /opt/hermes/agent/checkpoints/manager.py
   grep -n '_repair_bare_repo_dirs' /opt/hermes/agent/checkpoints/manager.py
   grep -n 'require_reasoning_text_echo' /opt/hermes/agent/codex_responses_adapter.py
   grep -n '_ReplayItem.from_stored({}' /opt/hermes/agent/codex_responses_adapter.py
   grep -n '^import asyncio' /opt/hermes/gateway/outbound/senders.py
   grep -n '_matrix_bridge_to_adapter_loop' /opt/hermes/gateway/outbound/senders.py
   grep -n '_is_recycled_stdio' /opt/hermes/tools/mcp/registration.py
   grep -n '_ensure_registered' /opt/hermes/cron/scheduler_mcp.py
   grep -n 'revive_and_wait' /opt/hermes/cron/scheduler.py
   grep -n '_is_self_hosted_direct' /opt/hermes/plugins/web/firecrawl/provider.py
   grep -n '400 Unrecognized key' /opt/hermes/plugins/web/firecrawl/provider.py
   grep -n 'write_approval_scope' /opt/hermes/approval/write_approval.py /opt/hermes/hermes_cli/config_defaults.py
   grep -n 'file_read' /opt/hermes/tools/toolsets.py
   grep -n 'optional = True' /opt/hermes/pm/packages.py   # inside class Pnpm
   grep -n '_is_under_hermes_home' /opt/hermes/hermes_constants.py      # 045
   grep -n 'HERMES_HOME_MODE' /opt/hermes/hermes_constants.py          # 045
   ```

   All must hit. A miss on `tools/mcp/registration.py` or `approval/write_approval.py` means the
   patch layer is wrong, not that the module moved again — those two paths are the v0.23.6 names.

## 2. Config migration

```bash
hermes config migrate
```

Expected: `_config_version: 55` and **one** step runs (`_migrate_to_55`). Also confirm:

- `skills.write_approval_scope` still reads back as `create` (patch 039);
- `webapp` absent or `enabled: false`;
- `mcp_servers.chrome-devtools` still points at the volume binary and the **new** volume
  Chromium path (`linux-158.0.8127.91`);
- no `feishu`/`qq`/`dingtalk`/`weixin` platform block appeared just because the step ran.

## 3. Volume-bound Python venvs (most common silent breakage)

The base keeps the same `python-3.14.9+20261021` build directory, so absolute links in volume
venvs stay valid. Check anyway:

```bash
for f in /opt/data/state/*/venv/pyvenv.cfg; do grep -q '/opt/hermes/tools' "$f" && echo "AT RISK: $f"; done
```

Any hit: rebuild that venv with a Python installed **on the data volume**
(`uv python install 3.13` under `/opt/data`), not with the image interpreter. Symptom cluster:
plugin slash commands become `Unrecognized`, reaction hooks go silent, cron scripts report
`Script Error`.

This sweep re-verified all 11 volume venvs at `--outdated` 0 and `pip check` clean:
`.venv` (pandas 3.1.2), `skill-audit`, `smsgate-webhook`, `dingtalk-oa`, `dingtalk-org`,
`matrix-send`, `miniflux` (json-repair 0.64.10 / regex 2026.11.30), `pdf-translate`,
`pdf2zh/uvenv` (uv 0.13.12), `todo`, `store/dingtalk-oa`. `pdf2zh/venv312` stays pinned to
upstream-supported versions.

## 4. Plugins (volume-installed)

```bash
hermes plugins list
```

- All six must load: `clawmem`, `disk-cleanup`, `hermes-lcm`, `rtk-rewrite`, `security-guidance`,
  `todo`.
- The four platforms that moved to plugins this window are opt-in; this config enables none, so a
  missing `feishu` entry is correct, not a regression.

## 5. MCP servers and the browser stack

```bash
ls -l /opt/data/home/.local/bin/chrome-devtools-mcp
/opt/data/home/.local/share/chromium/chrome/linux-158.0.8127.91/chrome --version
```

- `chrome-devtools-mcp` is **1.14.0** (npm latest, unchanged this sweep).
- Chromium is **158.0.8127.91** (CfT stable moved .88 → .91). The volume copy was installed and
  `config.yaml` now points at it; the **old .88 and .36 trees are intentionally left in place**
  until the new container has started once with the new path — the live gateway caches MCP launch
  args at startup, so a running `.88` browser survives until that restart. Delete them after
  the deploy smoke passes.
- Patches 040/041/043 were re-anchored onto `tools.mcp.*`; behaviour is unchanged. Check the first
  scheduled tick after deploy for `MCP revival 'chrome-devtools' -> …` / `N MCP tool(s) available`
  and that the run has the full MCP tool surface, not zero.

## 6. Matrix / gateway

- Patch 007: cron standalone Matrix delivery on a fresh loop must not log
  `Timeout context manager should be used inside a task`; verify a **cron-delivered Matrix
  message actually arrives**, not just that the log is clean.
- Patch 035: reaction events must still be forwarded to hooks (`set_reaction_handler`).
- Patch 036: a message whose text starts with `/` but looks like a path must NOT be treated as a
  command.
- Patch 011: restart exclusivity — only one restart owner; no double-restart during a drain.
  Its upstream PR #85285 is still **closed without merging**, so the patch is still required.
- E2EE: the base now installs the `matrix-e2ee` extra explicitly. Send one encrypted-room message
  from the gateway and one from a cron job; both must arrive with `BAD_ACCOUNT_KEY` absent from
  the log.

## 7. Agent behaviour that has patch-level fixes

- **Checkpoints** (015/016): trigger a file write and confirm `.hermes/checkpoints` gets a commit
  and `info/exclude` contains `node-compile-cache/`; then `rm -rf <store>/refs <store>/branches`
  and trigger another write — the store must self-heal instead of logging
  `fatal: not a git repository`.
- **Title generation** (014): a new session must not log
  `Title generation failed: 400 ... response_format`.
- **DeepSeek reasoning echo** (037/038): a multi-turn DeepSeek conversation with tool calls must
  not log `The reasoning_text ... must be passed back to the API`.
- **Skills gate** (039): with `skills.write_approval: true` and
  `skills.write_approval_scope: create`, `patch` and supporting-file writes apply immediately;
  `create` / `edit` / `delete` / `SKILL.md` writes still stage. The gate now reads through
  `approval/write_approval.py`; the `tools/write_approval.py` path is a shim and must not be
  patched directly.
- **File-read toolset** (008): `file_read` must appear in the quick-setup/toolset surface, now
  defined in `tools/toolsets.py`.

## 8. Cron jobs

- List every job and confirm `model` / provider still resolve (`custom:commandcode`).
- Run one job manually: deliver path, tool surface, and MCP registration are the three things
  that historically break across a base bump.
- Check `hermes cron` output for `Script Error` / missing interpreter, which points back to §3.
- **MCP revival (040/041/043)**: after ≥15 min of MCP idleness, a tick must log
  `MCP scope=… configured=1 (chrome-devtools) not_connected=…` and either
  `MCP revival 'chrome-devtools' -> repaired|reconnected` or a WARNING naming what could not be
  revived. The failure signature these three remove is the triple
  `MCP recovery deadline reached` + `no MCP tool registered for this run` + silent zero tools.

## 9. Post-deploy smoke (in the container)

```bash
hermes --version
hermes config show | head -40
hermes plugins list
hermes mcp list
python3 -c "import agent.checkpoints.manager, agent.codex_responses_adapter; import cron.scheduler_mcp; import gateway.outbound.senders; import approval.write_approval; import tools.toolsets; print('imports ok')"
```

Then send one Matrix DM, one cron delivery, and one skill-write, and confirm each in the log.

**045 check — the home mode must survive a credential write.** `auth.json` is rewritten at boot
and on every credential-pool rotation, so a single restart is enough to prove it:

```bash
stat -c '%a %n' /opt/data /opt/data/auth.json      # after restart + one turn
python3 -c "import os;m=os.stat('/opt/data').st_mode&0o777;print(oct(m),'group/other-writable:',bool(m&0o022))"
```

Expected: `750` (or whatever the host set) and `False`. On the unpatched v0.23.6 image this reads
`700` within seconds of the gateway starting. With an ACL share in place, `getfacl -p /opt/data`
from the host must still show `mask::r-x` and `user:<uid>:r-x #effective:r-x` — the trap is that a
declared `r-x` with `mask::---` still *looks* configured while giving nothing. Do not re-apply
`setfacl` as a "fix": if the mask has to be repaired repeatedly, 045 is not in the image.

## 10. pnpm drift warning (roster 042)

042 is carried unchanged (pnpm is still 12.15.0 and still build-stage-only upstream; `class Pnpm`
still has no `optional` flag). After deploying an image that contains 042:

- `hermes status` / `hermes doctor` print **no** `install out of sync` line;
- `/opt/data/logs/gateway.log` gains no new occurrence after the restart;
- the check itself is still live:
  `/opt/hermes/.venv/bin/python -c 'import sys; sys.path.insert(0,"/opt/hermes"); import pm; print(pm.activate())'`
  → `[]`.

## 11. Component-pin spot checks

```bash
officecli --version    # 1.0.163
docling --version      # 2.155.0
gh --version           # 2.106.0
pdfcpu version         # 0.16.4
bun --version          # 1.4.5
clawmem --version      # 0.43.8
rtk --version          # 1.1.0  (v1.3.0 musl still SIGILLs on this host: no AVX)
sqlite3 --version      # 3.53.4 (3530400)
```

ppt-master is `v6.10.1` (no CLI version flag; `ls /opt/tools/ppt-master` and the Dockerfile ARG
are the evidence).

## 12. What did NOT change (don't chase it)

- Patch 018 (OpenCode custom-provider affinity) is still a no-op against the live
  `opencode.ai` base_url and still earns its keep only for an off-host relay.
- The cited upstream PRs did not move: #77100, #85285, #85713, #138896 and #99680 remain
  closed-not-merged; #133799, #146765 and #109061 remain open. Nothing is superseded.
- `rtk` stays at v1.1.0: the v1.3.0 x86_64 musl oss build was downloaded and run today —
  it still dies with SIGILL (exit 132) on this no-AVX host, and upstream publishes no x86_64 gnu
  asset.
- The sqlite CLI pin stays 3530400: the base's `SQLITE_AUTOCONF_VERSION` is still 3530400, and a
  3.54 CLI refuses to run against the 3.53.4 runtime library.
- `officecli` (v1.0.163), `pdfcpu` (0.16.4), `bun` (1.4.5), `clawmem` (0.43.8) and `gh`
  (v2.106.0) are already latest.

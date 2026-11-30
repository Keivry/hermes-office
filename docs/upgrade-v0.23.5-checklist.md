# hermes-office v0.23.4 → v0.23.5 upgrade checklist

Written 2026-11-30, together with the v0.23.5 sweep. Test evidence lives in the Dockerfile
header ("2026-11-30 sweep") and in this repo's git history; this file is the **post-upgrade
check order** — run it top to bottom after the new image is deployed.

- Upstream base: `nousresearch/hermes-agent:v0.23.5`
  (index digest `sha256:bc79a80fc9cb97521f4380c5d5b2ad88e2469e50fc1d5027339bbb42cc206854`)
- Patch roster: 18 (`007, 008, 011, 014, 015, 016, 018, 032, 035, 036, 037, 038, 039, 040, 041,
  042, 043, 044`) — this bump retired nothing and re-anchored nothing: all 18 applied at
  offset 0 / fuzz 0 on a pristine v0.23.5 tree, zero `.rej/.orig`
- ClawMem patch roster: 6 (`036, 040, 041, 042, 043, 044`), unchanged against clawmem 0.43.8
- Config schema: **54**, unchanged — `hermes_cli/config_migrations.py` is identical between the
  two tags, so `hermes config migrate` is a no-op for this bump
- Base runtime: python 3.14.9 (build 20261021), node 26.12.1, npm 12.2.2, uv 0.13.5, pnpm 12.15.0
  — identical to v0.23.4; `pm/lock.json` and the base `Dockerfile` are byte-identical across tags

## What upstream changed in this window

v0.23.5 is a patch rollup over v0.23.4: 1,262 non-merge commits, 1,146 files (+57,989/−5,346),
338 merged PRs, 92 closed issues (measured at `a428f5344f77`). Upstream deliberately ships a
stub release and defers the curated notes to v0.24.0; the release text names:

- CLI/TUI: OSC 7577 program-resume protocol
- Gateway: idle chats compact in the background on every route; bounded default-plugins
  preflight before local start; plugin OAuth entries can pin their redirect URI; plugin API
  surfaces for turn origin / session creation / cron scheduling / gateway silence helpers
- Tools: `read_file` tails with a negative offset and lists directories; `search_files` states
  when a content search is the whole answer
- Providers: Solstice moved to the stateless Interactions API; Gemini transport folded into
  provider profiles (`agent/gemini_urls.py`)
- Dashboard "your dashboard is moving" notice; raw arrow keys in pickers; profile
  rename/move/remove routing fixes

**None of these removes or replaces a patch target.** Upstream touched 10 of the 24 patch-target
files — `agent/auxiliary_client.py`, `agent/chat_completion_helpers.py`,
`agent/checkpoints/manager.py`, `agent/title_generator.py`, `cron/scheduler.py`,
`gateway/run_startup.py`, `gateway/session.py`, `gateway/session_lifecycle.py`,
`hermes_cli/config_defaults.py`, `pm/packages.py` — and every change landed outside the patched
hunks.

## 0. Before touching the live container

```bash
cp -a /opt/data/config.yaml /opt/data/config.yaml.bak-$(date +%Y%m%dT%H%M%SZ)
```

Rollback (config only):

```bash
cp -a /opt/data/config.yaml.bak-<timestamp> /opt/data/config.yaml
hermes gateway restart
```

Image rollback: change the compose tag back to `ghcr.io/keivry/hermes-office:v0.23.4`
(or the previous digest) and `docker compose up -d`.

## 1. Image identity (before looking at behaviour)

1. `docker inspect <container> --format '{{.Config.Image}} {{.Image}}'` and compare `.Image`
   with `docker image inspect ghcr.io/keivry/hermes-office:v0.23.5 --format '{{index .RepoDigests 0}}'`.
   A `pull` alone does not replace a running container — the container must be recreated.
2. In the container: `hermes --version` must print `v0.23.5`.
3. Check the patch layer really contains the patches (not just "the RUN command succeeded"):
   the expected patch surface is **24 files: 23 modified + `cron/scheduler_mcp.py` (created by
   040)**. Spot checks:

   ```bash
   grep -n 'node-compile-cache' /opt/hermes/agent/checkpoints/manager.py
   grep -n '_repair_bare_repo_dirs' /opt/hermes/agent/checkpoints/manager.py
   grep -n 'require_reasoning_text_echo' /opt/hermes/agent/codex_responses_adapter.py
   grep -n '_ReplayItem.from_stored({}' /opt/hermes/agent/codex_responses_adapter.py
   grep -n '^import asyncio' /opt/hermes/gateway/outbound/senders.py
   grep -n '_matrix_bridge_to_adapter_loop' /opt/hermes/gateway/outbound/senders.py
   grep -n '_is_recycled_stdio' /opt/hermes/tools/mcp_tool_registration.py
   grep -n '_ensure_registered' /opt/hermes/cron/scheduler_mcp.py
   grep -n '_is_self_hosted_direct' /opt/hermes/plugins/web/firecrawl/provider.py
   grep -n '400 Unrecognized key' /opt/hermes/plugins/web/firecrawl/provider.py
   ```

   All ten must hit. No path moved in this bump, so a miss means the patch layer is wrong,
   not that the module was relocated.

## 2. Config migration

```bash
hermes config migrate
```

Expected: `_config_version: 54` and **no migration step runs**. v0.23.5 adds
`tui.program_resume: true` beside `tui.program_status` without a schema step. Also confirm:

- `skills.write_approval_scope` still reads back as `create` (patch 039);
- `webapp` absent or `enabled: false`;
- `mcp_servers.chrome-devtools` still points at the volume binary and the volume Chromium path.

## 3. Volume-bound Python venvs (most common silent breakage)

The base keeps the same `python-3.14.9+20261021` build directory, so absolute links in volume
venvs stay valid. Check anyway:

```bash
for f in /opt/data/state/*/venv/pyvenv.cfg; do grep -q '/opt/hermes/tools' "$f" && echo "AT RISK: $f"; done
```

Any hit: rebuild that venv with a Python installed **on the data volume** (`uv python install 3.13`
under `/opt/data`), not with the image interpreter. Symptom cluster: plugin slash commands become
`Unrecognized`, reaction hooks go silent, cron scripts report `Script Error`.

This sweep upgraded every volume venv to zero outdated packages (`.venv`, `skill-audit`,
`smsgate-webhook`, `dingtalk-oa`, `dingtalk-org`, `matrix-send`, `miniflux`, `pdf-translate`,
`pdf2zh/uvenv`, `todo`, `store/dingtalk-oa`); `pdf2zh/venv312` stays pinned to
upstream-supported versions.

## 4. Plugins (volume-installed)

```bash
hermes plugins list
```

- All six must load: `clawmem`, `disk-cleanup`, `hermes-lcm`, `rtk-rewrite`, `security-guidance`, `todo`.
- No bundled plugin entrypoint was renamed in this window.

## 5. MCP servers and the browser stack

```bash
ls -l /opt/data/home/.local/bin/chrome-devtools-mcp
/opt/data/home/.local/share/chromium/chrome/linux-158.0.8127.88/chrome --version
```

- `chrome-devtools-mcp` is **1.14.0** after this sweep (npm 1.13.0 → 1.14.0; old tree backed up
  under `/opt/data/backup/components-20261130/`).
- Chromium stays at **158.0.8127.88** (CfT stable is still that build), so
  `--executablePath=/opt/data/home/.local/share/chromium/chrome/linux-158.0.8127.88/chrome`
  is unchanged.
- Patches 040/041/043 (cron MCP recovery/revive/re-register) are unchanged. Check the first
  scheduled tick after deploy for `MCP ... recovering` / `revived` lines and that the run has
  the full MCP tool surface, not zero.

## 6. Matrix / gateway

- Patch 007: cron standalone Matrix delivery on a fresh loop must not log
  `Timeout context manager should be used inside a task`; verify a **cron-delivered Matrix
  message actually arrives**, not just that the log is clean.
- Patch 035: reaction events must still be forwarded to hooks (`set_reaction_handler`).
- Patch 036: a message whose text starts with `/` but looks like a path must NOT be treated as
  a command (`MessageType.COMMAND` stamping now comes from `get_command()`).
- Patch 011: restart exclusivity — only one restart owner; no double-restart during a drain.
  Its upstream PR #85285 is still **closed without merging**, so the patch is still required.
- E2EE: send one encrypted-room message from the gateway and one from a cron job; both must
  arrive with `BAD_ACCOUNT_KEY` absent from the log.

## 7. Agent behaviour that has patch-level fixes

- **Checkpoints** (015/016): trigger a file write and confirm `.hermes/checkpoints` gets a
  commit and `info/exclude` contains `node-compile-cache/`; then `rm -rf <store>/refs
  <store>/branches` and trigger another write — the store must self-heal instead of logging
  `fatal: not a git repository`. Note v0.23.5 swapped `shutil.which("git")` for
  `resolve_usable_git()` in this module; that is upstream's own change and sits outside both
  patches.
- **Title generation** (014): a new session must not log
  `Title generation failed: 400 ... response_format`. v0.23.5 adds a `finish_reason=length`
  warning below the patched lines; no conflict.
- **DeepSeek reasoning echo** (037/038): a multi-turn DeepSeek conversation with tool calls must
  not log `The reasoning_text ... must be passed back to the API`, including the orphan-turn
  case (`agent/codex_responses_adapter.py` is byte-identical across the two tags).
- **Skills gate** (039): `create` writes should be auto-approved; `edit` / `delete` still require
  approval.
- **File-read toolset** (008): `file_read` must appear in the quick-setup/toolset surface.

## 8. Cron jobs

- List every job and confirm `model` / provider still resolve (`custom:commandcode`).
- Run one job manually: deliver path, tool surface, and MCP registration are the three things
  that historically break across a base bump.
- Check `hermes cron` output for `Script Error` / missing interpreter, which points back to §3.
- **MCP revival (043)**: after ≥15 min of MCP idleness (the `idle_timeout_seconds` recycle), a
  tick must log `MCP revival 'chrome-devtools' -> repaired` (or `-> reconnected`) and
  `N MCP tool(s) available`. The failure signature 043 removes is the triple
  `MCP recovery deadline reached: <name>` + `no MCP tool registered for this run ...` +
  `scheduled tools stay off this tick`, with no revival line.

## 9. Post-deploy smoke (in the container)

```bash
hermes --version
hermes config show | head -40
hermes plugins list
hermes mcp list
python3 -c "import agent.checkpoints.manager, agent.codex_responses_adapter; import cron.scheduler_mcp; import gateway.outbound.senders; print('imports ok')"
```

Then send one Matrix DM, one cron delivery, and one skill-write, and confirm each in the log.

## 10. pnpm drift warning (roster 042)

042 is carried unchanged (pnpm is still 12.15.0 and still build-stage-only upstream; `class Pnpm`
still has no `optional` flag). After deploying an image that contains 042:

- `hermes status` / `hermes doctor` print **no** `install out of sync` line;
- `/opt/data/logs/gateway.log` gains no new occurrence after the restart;
- the check itself is still live:
  `/opt/hermes/.venv/bin/python -c 'import sys; sys.path.insert(0,"/opt/hermes"); import pm; print(pm.activate())'`
  → `[]`.

If the line is still there, confirm `grep -n "optional = True" /opt/hermes/pm/packages.py` hits
inside `class Pnpm` and that the build log shows
`==> Applying 042-pm-pnpm-build-only.patch`.

## 11. Component-pin spot checks

```bash
officecli --version    # 1.0.163
docling --version      # 2.154.0
gh --version           # 2.106.0
pdfcpu version         # 0.16.4
bun --version          # 1.4.5
clawmem --version      # 0.43.8
rtk --version          # 1.1.0  (v1.2.x musl SIGILLs on this host: no AVX)
sqlite3 --version      # 3.53.4 (3530400)
```

## 12. What did NOT change (don't chase it)

- Patch 018 (OpenCode custom-provider affinity) is still a no-op against the live
  `opencode.ai` base_url and still earns its keep only for an off-host relay.
- The cited upstream PRs did not move: #77100, #85713, #138896 and #99680 remain
  closed-not-merged; #133799, #146765 and #109061 remain open. Nothing is superseded by
  another commit in this window.
- `rtk` stays at v1.1.0: the v1.2.x x86_64 musl build still SIGILLs on this no-AVX host and
  upstream publishes no gnu asset for x86_64.
- `officecli` (v1.0.163), `ppt-master` (v6.10.0), `pdfcpu` (0.16.4), `bun` (1.4.5), `clawmem`
  (0.43.8) and the sqlite CLI pin (3530400) are already latest/coupled and were not bumped.

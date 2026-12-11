# hermes-office v1.0.0 → v1.0.1 upgrade checklist

Written 2026-12-11 with the v1.0.1 sweep. Test evidence lives in the Dockerfile header
("Base tag: v1.0.1" + "As of v1.0.1" roster block) and in this repo's git history; this file
is the **post-upgrade check order** — run it top to bottom after the new image is deployed.

- Upstream base: `nousresearch/hermes-agent:v1.0.1` (patch release, 2026-12-10)
  (index digest `sha256:46cb0bc70cdcbacd875b6594c28bc57c71b802fb8858742f2661cdc2405268d2`)
- Published image: `ghcr.io/keivry/hermes-office:v1.0.1` (= `:latest`), index digest
  `sha256:4d53ef0277024a41d4fce65b0679ba5c35150dbf10d105ce0df816371734939b`
- Patch roster: **17** (`007, 008, 011, 014, 015, 016, 018, 032, 035, 036, 037, 038, 039, 040,
  043, 044, 045`) — **nothing retired**, **one re-anchored** (011), sixteen unchanged.
  All 17 apply in lexicographic order on a pristine v1.0.1 tree, zero fuzz and zero `.rej/.orig`.
- Patch surface: **23 files — 22 modified + `cron/scheduler_mcp.py` (created by 040)**.
- ClawMem patch roster: 6 (`036, 040, 041, 042, 043, 044`), unchanged against clawmem 0.43.8.
- Config schema: **57** (was 56). The 56 → 57 step unsets `delegation.max_iterations` only
  when it still equals the old default 250. This deployment sets 150, so nothing changes.
- Base runtime: python 3.14.9 (build 20261021), node 26.12.1, npm 12.2.2, uv 0.13.5,
  pnpm 12.15.0 — identical to v1.0.0, so volume venv interpreter paths stay valid.

## What upstream changed in this window

v1.0.1 has a **stub release body** (2 KB): it rolls up the ~311 PRs merged since v1.0.0 and
defers the curated notes to v1.1.0. Measured at `1432f26bd6`: **1,545 commits**, **3,044
changed files** (+143,078 / −41,776). Type mix: 996 `fix`, 226 `test`, 83 `docs`, 56
`refactor`, 41 `feat`. Top areas: gateway 200, desktop 196, cli 82, mcp 45, agent 43,
plugins 38, profiles 30, docker 29, cron 19, skills 19, terminal 19, approval 19.

What matters for this deployment:

- **Session lifecycle refactor.** `_set_turn_marker_locked` is gone; marker writes now go
  through a CAS-style `_persist_turn_marker(..., expected_token=)` over
  `_persist_entry_candidate`. This is the only patch-target change in the window — 011 was
  re-anchored onto it.
- **Gateway restarts.** `api_server` port-wait decisions now read the *other* account's
  adopted service home/address correctly (`fix(gateway)` series around 2026-12-09/10), and
  a generated unit's watchdog follows the value the gateway actually resolves.
- **Approval hardening.** Deny rules fail closed on unreadable / NUL-bearing / empty
  `config.yaml`; `${name@P}` prompt expansion is treated as an unread command; `PS4` is
  qualified. Worth re-checking any local `approvals.deny` rules.
- **Persistence/compaction.** Cold resume history reads moved off the SQLite writer and
  side readers re-check the opened file; `wal_active_on` verifies the connection-bound
  `application_id` (directly relevant to the LCM DB's single-writer/guest-read split);
  durable compaction write failures now surface in default logs.
- **MCP.** keepalive-ping failure falls back to `list_tools`; transport-level 401/403 is
  kept on ping errors; `InputRequiredResult` is answered; OAuth token-file handling fixed.
- **Terminal/credentials.** 1Password session and Connect credentials are withheld from
  child processes; plugin-declared `strip_env_keys` is honoured by `execute_code` and
  remote passthrough too.
- **Plugins.** Capability-consent review in the installer; exact-key provider selection;
  no detached Git maintenance during updates; update probe no longer reads the cwd repo.
- **Desktop/webapp (not used here):** draft-URL sync, unified Settings › Models page,
  Stable/Canary/Main update-channel picker, AppImage/Linux release pipeline split.
- **PM performance.** Parallel tool preparation / staging / digest refresh; independent
  missing tools install in dependency waves.

## 0. Before touching the live container

```bash
cp -a /opt/data/config.yaml /opt/data/config.yaml.bak-$(date +%Y%m%dT%H%M%SZ)
```

Rollback (config only): `cp -a /opt/data/config.yaml.bak-<ts> /opt/data/config.yaml && hermes gateway restart`.

Image rollback: set the compose tag back to `ghcr.io/keivry/hermes-office:v1.0.0` and
`docker compose up -d`. The repo-side rollback for this bump:

```bash
cd /opt/data/github-work/hermes-office
git checkout 83392b2        # last v1.0.0-era commit (clawmem embed failover)
```

## 1. Image identity (before looking at behaviour)

1. `docker inspect <container> --format '{{.Config.Image}} {{.Image}}'` vs
   `docker image inspect ghcr.io/keivry/hermes-office:v1.0.1 --format '{{index .RepoDigests 0}}'`.
   A `pull` alone does not replace a running container — recreate it.
2. `hermes --version` must print `v1.0.1`.
3. Patch layer is really in the image (symbols, not paths):

   ```bash
   grep -n 'active_turn_owner_alive'       /opt/hermes/gateway/session_lifecycle.py   # 011
   grep -n 'active_turn_pid'               /opt/hermes/gateway/session.py             # 011
   grep -n '_matrix_bridge_to_adapter_loop' /opt/hermes/gateway/outbound/senders.py  # 007
   grep -n '_SKILL_DIFF_CHAR_FALLBACK'     /opt/hermes/gateway/slash_commands.py     # 032
   grep -n '_matrix_raw_event'             /opt/hermes/plugins/platforms/matrix/adapter.py  # 035
   grep -n '_matrix_command_message_type'  /opt/hermes/plugins/platforms/matrix/adapter.py  # 036
   grep -n 'node-compile-cache'            /opt/hermes/agent/checkpoints/manager.py   # 015
   grep -n '_repair_bare_repo_dirs'        /opt/hermes/agent/checkpoints/manager.py   # 016
   grep -n 'require_reasoning_text_echo'   /opt/hermes/agent/codex_responses_adapter.py  # 037
   grep -n '_ReplayItem.from_stored({}'    /opt/hermes/agent/codex_responses_adapter.py  # 038
   grep -n 'is_opencode_target'            /opt/hermes/agent/opencode_affinity.py    # 018
   grep -n 'write_approval_scope'          /opt/hermes/approval/write_approval.py \
                                          /opt/hermes/hermes_cli/config_defaults.py  # 039
   grep -n 'file_read'                     /opt/hermes/tools/toolsets.py              # 008
   grep -n '_is_recycled_stdio()'          /opt/hermes/tools/mcp/handlers.py          # 043
   grep -n 'def wait_for_ready'            /opt/hermes/cron/scheduler_mcp.py          # 040
   grep -n 'wait_for_ready('               /opt/hermes/cron/scheduler.py              # 040 call site
   grep -n '_is_self_hosted_direct'        /opt/hermes/plugins/web/firecrawl/provider.py  # 044
   grep -n '_home_mode_override'           /opt/hermes/hermes_constants.py            # 045
   ```

## 2. Config migration

```bash
hermes config migrate
```

Expected: `_config_version: 57`, **zero** changes for this deployment because
`delegation.max_iterations` is `150` (the step only rewrites the stale default `250`).
Confirm `skills.write_approval_scope` still reads `create`, `mcp_servers.chrome-devtools`
unchanged, and no `feishu`/`qq`/`dingtalk`/`weixin` block appeared.

## 3. Volume-bound Python venvs

```bash
for f in /opt/data/state/*/venv/pyvenv.cfg; do grep -q '/opt/hermes/tools' "$f" && echo "AT RISK: $f"; done
```

Python build is unchanged this bump, so no absolute link moved.

## 4. Plugins (volume-installed)

`hermes plugins list` — all six must load: `clawmem`, `disk-cleanup`, `hermes-lcm`,
`rtk-rewrite`, `security-guidance`, `todo`. ClawMem stays 0.43.8 and its 6-patch roster is
unchanged.

## 5. MCP servers and the browser stack

```bash
ls -l /opt/data/home/.local/bin/chrome-devtools-mcp    # volume copy; image ships 1.16.0
hermes mcp list
```

- MCP launch args are still cached at gateway start; a Chromium path change needs a restart.
- Expected log lines: `MCP server '<name>' (stdio): registered N tool(s)`; on idle
  `stdio session recycled after idle_timeout_seconds; waiting for lazy reconnect`.

## 6. Matrix / gateway

- Patch 007: a cron-delivered Matrix message must arrive, no
  `Timeout context manager should be used inside a task`.
- Patch 035: reaction events reach hooks; the todo capsule still completes/undoes.
- Patch 036: `/opt/data ...` / `/tmp/x ...` text is chat text, not a command.
- Patch 011: a detached restart never resumes a session whose previous turn is still live in
  the old process; expect `Skipping auto-resume ... previous gateway process (pid N) still
  owns an in-flight turn` instead of a double reply.
- E2EE: one encrypted-room message from the gateway and one from cron, `BAD_ACCOUNT_KEY` absent.

## 7. Agent behaviour that has patch-level fixes

- **Checkpoints** (015/016): `info/exclude` contains `node-compile-cache/`; after
  `rm -rf <store>/refs <store>/branches` the next write self-heals.
- **Title generation** (014): no `400 ... response_format` on a fresh session.
- **DeepSeek reasoning echo** (037/038): a tool-heavy multi-turn conversation must not log
  `The reasoning_text ... must be passed back to the API`.
- **Skills gate** (039): with scope `create`, `patch` and supporting-file writes apply
  immediately; `create`/`edit`/`delete`/`SKILL.md` still stage.
- **File-read toolset** (008): `file_read` present.
- **OpenCode affinity** (018): still a no-op against `opencode.ai`; earns its keep only for an
  off-host relay.
- **Subagents**: no step cap by default; this deployment pins
  `delegation.max_iterations: 150`.

## 8. Cron jobs

- List every job; confirm `model`/`provider` still resolve (`custom:commandcode`).
- Run one job manually: delivery, tool surface, MCP registration are the three things that
  historically break across a base bump.
- **040/043 expectations** — after an MCP idle recycle, a tick must log

  ```
  Job '<id>': MCP scope=/opt/data configured=1 (chrome-devtools) not_connected=...
  Job '<id>': N MCP tool(s) available
  ```

  and, on a 15s budget expiry, a WARNING naming the server. A green run with zero `mcp__*`
  tools and no log line at all is the failure this pair removes.

## 9. Post-deploy smoke (in the container)

```bash
hermes --version
hermes config show | head -40
hermes plugins list
hermes mcp list
python3 -c "import agent.checkpoints.manager, agent.codex_responses_adapter, agent.opencode_affinity, cron.scheduler_mcp, gateway.outbound.senders, gateway.session_lifecycle, approval.write_approval, tools.mcp.handlers, tools.toolsets; print('imports ok')"
```

Then send one Matrix DM, one cron delivery, one skill write, and confirm each in the log.

**045 check — the home mode must survive a credential write.**

```bash
stat -c '%a %n' /opt/data /opt/data/auth.json
python3 -c "import os;m=os.stat('/opt/data').st_mode&0o777;print(oct(m),'group/other-writable:',bool(m&0o022))"
```

Expected `750` (or whatever the host set) and `False`; `getfacl -p /opt/data` on the host still
shows `mask::r-x`.

## 10. Component pins

```bash
gh --version          # 2.107.0    (was 2.106.1)
docling --version     # 2.158.0    (was 2.157.0)
officecli --version   # v1.0.164   (unchanged, latest)
pdfcpu version        # 0.16.4     (unchanged, latest)
bun --version         # 1.4.5      (unchanged, latest)
clawmem --version     # 0.43.8     (unchanged, latest)
rtk --version         # 1.1.0      (v1.3.0 musl still SIGILLs: no AVX on this host)
sqlite3 --version     # 3.53.4 (3530400), unchanged with the base
```

chrome-devtools-mcp is `1.16.0` in the image (`ARG CHROME_DEVTOOLS_MCP_VERSION`); Chrome for
Testing stays `159.0.8154.59`.

## 11. What did NOT change (don't chase it)

- No patch retired: all 17 mechanisms are still absent from the tagged upstream source.
- `rtk` stays v1.1.0 (no-AVX host), sqlite CLI stays 3530400 (base autoconf pin).
- Config schema moves 56 → 57, but the only step targets the stale `delegation.max_iterations`
  default and is a no-op here.
- Base runtime (python/node/npm/uv/pnpm) is byte-identical to v1.0.0, so no venv rebuild.

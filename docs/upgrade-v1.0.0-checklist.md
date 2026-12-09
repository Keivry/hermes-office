# hermes-office v0.23.6 → v1.0.0 upgrade checklist

Written 2026-12-09 with the v1.0.0 sweep. Test evidence lives in the Dockerfile header
("As of v1.0.0" block) and in this repo's git history; this file is the **post-upgrade
check order** — run it top to bottom after the new image is deployed.

- Upstream base: `nousresearch/hermes-agent:v1.0.0` ("The Olympus Release", 2026-12-08)
  (index digest `sha256:0e964bd756f03328d591d12e5457259fdc494f014defc800dfe36798f9d392a8`)
- Patch roster: **17** (`007, 008, 011, 014, 015, 016, 018, 032, 035, 036, 037, 038, 039, 040,
  043, 044, 045`) — **two retired** (041, 042), **two re-anchored** (040, 043), fifteen
  unchanged. All 17 apply in lexicographic order on a pristine v1.0.0 tree, zero `.rej/.orig`.
- Patch surface: **23 files — 22 modified + `cron/scheduler_mcp.py` (created by 040)**.
- ClawMem patch roster: 6 (`036, 040, 041, 042, 043, 044`), unchanged against clawmem 0.43.8.
- Config schema: **56 — unchanged**. `hermes config migrate` runs **zero** steps.
- Base runtime: python 3.14.9 (build 20261021), node 26.12.1, npm 12.2.2, uv 0.13.5,
  pnpm 12.15.0 — identical to v0.23.6, so volume venv interpreter paths stay valid.

## What upstream changed in this window

v1.0.0 rolls up v0.23.1–v0.23.6 and documents them properly (~22,110 commits, ~5,345 PRs).
What actually touches this deployment:

- **MCP subsystem rewrite.** `tools/mcp/registration.py` and `tools/mcp/discovery.py` are gone;
  the package is now `connection / manager / handlers / runtime / store / schema / transport /
  models / policy / events / errors / elicitation / auth`. Dormant servers are woken
  automatically (`manager._select_new_servers()` → `runtime._signal_reconnect()`), servers back
  off instead of respawning, and `/mcp` is a live picker. This is why 040/043 were re-anchored
  and 041 retired.
- **PM gained `build_only`.** `class Pnpm` now carries `build_only = True`, which is what 042
  faked with `optional = True` — 042 retired.
- **Slash commands consolidated:** `/reload-mcp` → `/reload mcp`, `/reload-skills` →
  `/reload skills`, `/verbose` is the one detail command, `/loop` absorbs `/heartbeat`. Retired
  names answer with the new spelling, but **update any cron prompt or skill that spells the old
  form**.
- **Subagents have no step cap by default** (`delegation.max_iterations` restores one).
- **Webhook signature v1 is rejected** — `X-Webhook-Signature-V2` + `X-Webhook-Timestamp` only.
- **Feishu/Lark, Weixin, QQ Bot, DingTalk, WeCom, Yuanbao, ByteRover, RetainDB left core** for
  plugins (auto-installed for homes that used them). None is configured here.
- **`SessionDB` / `hermes_state` are gone**, replaced by a stand-in that warns once. No volume
  plugin imports them (checked), so no plugin action.

## 0. Before touching the live container

```bash
cp -a /opt/data/config.yaml /opt/data/config.yaml.bak-$(date +%Y%m%dT%H%M%SZ)
```

Rollback (config only): `cp -a /opt/data/config.yaml.bak-<ts> /opt/data/config.yaml && hermes gateway restart`.

Image rollback: set the compose tag back to `ghcr.io/keivry/hermes-office:v0.23.6` and
`docker compose up -d`. The repo-side rollback for this bump:

```bash
cd /opt/data/github-work/hermes-office
git checkout a889f10        # last v0.23.6 commit (patch 045)
git bundle verify /opt/data/backup/components-20261209/hermes-office-pre-v1.0.0.bundle
```

## 1. Image identity (before looking at behaviour)

1. `docker inspect <container> --format '{{.Config.Image}} {{.Image}}'` vs
   `docker image inspect ghcr.io/keivry/hermes-office:v1.0.0 --format '{{index .RepoDigests 0}}'`.
   A `pull` alone does not replace a running container — recreate it.
2. `hermes --version` must print `v1.0.0`.
3. Patch layer is really in the image (symbols, not paths — several modules moved):

   ```bash
   grep -n 'node-compile-cache'            /opt/hermes/agent/checkpoints/manager.py   # 015
   grep -n '_repair_bare_repo_dirs'        /opt/hermes/agent/checkpoints/manager.py   # 016
   grep -n 'require_reasoning_text_echo'   /opt/hermes/agent/codex_responses_adapter.py  # 037
   grep -n '_ReplayItem.from_stored({}'    /opt/hermes/agent/codex_responses_adapter.py  # 038
   grep -n 'is_opencode_target'            /opt/hermes/agent/opencode_affinity.py    # 018
   grep -n '_matrix_bridge_to_adapter_loop' /opt/hermes/gateway/outbound/senders.py  # 007
   grep -n 'active_turn_owner_alive'       /opt/hermes/gateway/run_startup.py        # 011
   grep -n '_SKILL_DIFF_CHAR_FALLBACK'     /opt/hermes/gateway/slash_commands.py     # 032
   grep -n '_matrix_raw_event'             /opt/hermes/plugins/platforms/matrix/adapter.py  # 035
   grep -n '_matrix_command_message_type'  /opt/hermes/plugins/platforms/matrix/adapter.py  # 036
   grep -n 'write_approval_scope'          /opt/hermes/approval/write_approval.py \
                                           /opt/hermes/hermes_cli/config_defaults.py  # 039
   grep -n 'file_read'                     /opt/hermes/tools/toolsets.py              # 008
   grep -n '_is_recycled_stdio()'          /opt/hermes/tools/mcp/handlers.py          # 043
   grep -n 'def wait_for_ready'            /opt/hermes/cron/scheduler_mcp.py          # 040
   grep -n 'wait_for_ready('               /opt/hermes/cron/scheduler.py              # 040 call site
   grep -n '_is_self_hosted_direct'        /opt/hermes/plugins/web/firecrawl/provider.py  # 044
   grep -n '_home_mode_override'           /opt/hermes/hermes_constants.py            # 045
   grep -n 'build_only = True'             /opt/hermes/pm/packages.py                 # upstream, 042 retired
   # retired patches must be ABSENT:
   grep -c 'revive_and_wait' /opt/hermes/cron/scheduler_mcp.py || true   # 041 retired -> 0
```

## 2. Config migration

```bash
hermes config migrate
```

Expected: still `_config_version: 56`, **no** step runs. Confirm `skills.write_approval_scope`
reads back `create` (039), `webapp` absent/`enabled: false`, `mcp_servers.chrome-devtools`
unchanged, and no `feishu`/`qq`/`dingtalk`/`weixin` block appeared.

## 3. Volume-bound Python venvs

```bash
for f in /opt/data/state/*/venv/pyvenv.cfg; do grep -q '/opt/hermes/tools' "$f" && echo "AT RISK: $f"; done
```

Python build is unchanged this bump, so no absolute link moved. Any hit still means "rebuild
that venv with a data-volume python".

## 4. Plugins (volume-installed)

`hermes plugins list` — all six must load: `clawmem`, `disk-cleanup`, `hermes-lcm`,
`rtk-rewrite`, `security-guidance`, `todo`. Watch for
`SessionDB`/`hermes_state` deprecation warnings: the stand-in is expected once, removal is
v0.27.0.

## 5. MCP servers and the browser stack

```bash
ls -l /opt/data/home/.local/bin/chrome-devtools-mcp    # 1.15.0 after this sweep
hermes mcp list                                        # new picker; same two-lesson surface
```

- `/mcp` (or `hermes mcp`) now steers servers live: reconnect, sign in/out, per-tool toggles.
- MCP launch args are still cached at gateway start; a Chromium path change needs a restart.
- Expect `MCP server '<name>' (stdio): registered N tool(s)` on connect and
  `MCP server '<name>': stdio session recycled after idle_timeout_seconds; waiting for lazy
  reconnect` when idle — both are v1.0.0 log lines, not regressions.

## 6. Matrix / gateway

- Patch 007: a cron-delivered Matrix message must arrive, and no
  `Timeout context manager should be used inside a task`.
- Patch 035: reaction events still reach hooks (`set_reaction_handler`); clicking a todo
  capsule still completes it, un-reacting still undoes it.
- Patch 036: a message whose text starts with `/` but looks like a path is not a command.
- Patch 011: restart exclusivity — one restart owner, no double loop during a drain.
- E2EE: one encrypted-room message from the gateway and one from cron, `BAD_ACCOUNT_KEY` absent.
- **New:** `/reload-mcp` and `/reload-skills` now answer with the new spelling. Update cron
  prompts, skills and notes that still spell the old form.

## 7. Agent behaviour that has patch-level fixes

- **Checkpoints** (015/016): a file write creates a commit; `info/exclude` contains
  `node-compile-cache/`; after `rm -rf <store>/refs <store>/branches` the next write self-heals
  instead of `fatal: not a git repository`.
- **Title generation** (014): no `400 ... response_format` in a new session.
- **DeepSeek reasoning echo** (037/038): a multi-turn DeepSeek conversation with tool calls must
  not log `The reasoning_text ... must be passed back to the API`.
- **Skills gate** (039): with `skills.write_approval: true` and scope `create`, `patch` and
  supporting-file writes apply immediately; `create`/`edit`/`delete`/`SKILL.md` still stage.
- **File-read toolset** (008): `file_read` present in the toolset surface.
- **OpenCode affinity** (018): still a no-op against `opencode.ai` directly; it earns its keep
  only for an off-host relay.
- **Subagents**: no step cap by default now. If a runaway helper is a concern, set
  `delegation.max_iterations` explicitly.

## 8. Cron jobs

- List every job; confirm `model`/`provider` still resolve (`custom:commandcode`).
- Run one job manually: delivery, tool surface, MCP registration are the three things that
  historically break across a base bump.
- **040/043 expectations** — after an MCP idle recycle, a tick must log

  ```
  Job '<id>': MCP scope=/opt/data configured=1 (chrome-devtools) not_connected=...
  Job '<id>': N MCP tool(s) available
  ```

  and, if a server cannot be revived in the 15s budget, a WARNING naming it:
  `MCP recovery deadline reached: <name> -- the snapshot keeps N tool(s)`. The failure this
  pair removes is a green run with zero `mcp__*` tools and no log line at all.
- `wait_for_ready()` never initiates a reconnect (v1.0.0's discovery does). A server that is
  permanently parked still yields the warning above — that is expected, not a patch failure.

## 9. Post-deploy smoke (in the container)

```bash
hermes --version
hermes config show | head -40
hermes plugins list
hermes mcp list
python3 -c "import agent.checkpoints.manager, agent.codex_responses_adapter, agent.opencode_affinity, cron.scheduler_mcp, gateway.outbound.senders, approval.write_approval, tools.mcp.handlers, tools.toolsets; print('imports ok')"
```

Then send one Matrix DM, one cron delivery, one skill write, and confirm each in the log.

**045 check — the home mode must survive a credential write.**

```bash
stat -c '%a %n' /opt/data /opt/data/auth.json      # after restart + one turn
python3 -c "import os;m=os.stat('/opt/data').st_mode&0o777;print(oct(m),'group/other-writable:',bool(m&0o022))"
```

Expected `750` (or whatever the host set) and `False`; `getfacl -p /opt/data` on the host still
shows `mask::r-x`. Do not re-apply `setfacl` as a fix — if the mask keeps breaking, 045 is not
in the image.

## 10. Component pins

```bash
officecli --version    # v1.0.164   (was v1.0.163)
gh --version           # 2.106.1    (was 2.106.0)
docling --version      # 2.157.0    (was 2.155.0)
pdfcpu version          # 0.16.4    (unchanged, latest)
bun --version          # 1.4.5      (unchanged, latest)
clawmem --version      # 0.43.8     (unchanged, latest)
rtk --version          # 1.1.0      (v1.3.0 musl still SIGILLs: no AVX on this host)
sqlite3 --version      # 3.53.4 (3530400), unchanged with the base
```

ppt-master is `v6.11.0` (no CLI version flag; check the Dockerfile ARG and
`ls /opt/tools/ppt-master`).

## 11. What did NOT change (don't chase it)

- Patch 018's opencode affinity is still a no-op for the live `opencode.ai` base_url.
- `rtk` stays v1.1.0 (no-AVX host), sqlite CLI stays 3530400 (base autoconf pin).
- Config schema stays 56 — no migration step, no new keys required.
- 042's symptom must stay gone **without** a patch: `hermes status` / `hermes doctor` print no
  `install out of sync (pnpm: ...)` line, because upstream's `build_only` flag now carries it.

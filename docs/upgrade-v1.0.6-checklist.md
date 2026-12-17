# hermes-office v1.0.4 → v1.0.6 upgrade checklist

Written 2026-12-17 with the v1.0.6 sweep (skipping v1.0.5, which was tagged the same day).
Test evidence lives in the Dockerfile header ("Base tag: v1.0.6" + "As of v1.0.6" roster
block) and in this repo's git history; this file is the **post-upgrade check order** — run it
top to bottom after the new image is deployed.

- Upstream base: `nousresearch/hermes-agent:v1.0.6` (tagged 2026-12-16T23:03Z, tag commit
  `bfc3c81caa28`; v1.0.5 tagged 2026-12-16T13:28Z at `e84079c39520`)
  (index digest `sha256:31757ca295c4f050a47c2712bf9f2dcb5bc5d0ce3478c9709aa730d81388638b`)
- Published image: `ghcr.io/keivry/hermes-office:v1.0.6` (= `:latest`), index digest
  `sha256:88a3030de58383630812551b75cdbff618b91a3bc4b681369492df2962cc3178`
  (CI run `49945342629` green 2026-12-17; patch layer `sha256:a14f8355bbbd…` pulled back from
  GHCR: 23/23 patched `.py` files byte-identical to the audited tree, whiteout
  `/tmp/.wh.hermes-patches` present; CI log shows 17 `==> Applying` + DONE, Chrome for Testing
  159.0.8154.107, clawmem 0.43.8, rtk 1.1.0, gh 2.108.0, docling 2.159.1, ppt-master deps ok).
- Patch roster: **17** (`007, 008, 011, 014, 015, 016, 018, 032, 035, 036, 037, 038, 039, 040,
  043, 044, 045`) — **nothing retired**, **nothing re-anchored** (first sweep with zero
  re-anchors; every patch re-applied at fuzz 0, offset-only drift).
- Patch surface: **23 files — 22 modified + `cron/scheduler_mcp.py` (created by 040)**.
- ClawMem patch roster: **8** (`036, 040, 041, 042, 043, 044, 045, 046`), unchanged against
  clawmem 0.43.8 (still npm latest).
- hermes-lcm patch roster: **3** (owner lease, migration-write avoidance, store self-heal),
  unchanged against `LCM_PIN=74fada6e…` (repo main is 31 commits ahead, but there is still no
  newer stable release tag — release-tag policy stands).
- Config schema: **59** (unchanged). The migration registry still ends at
  `(59, _migrate_to_59)`; `hermes config migrate` changes no key on this home (stamp already 59).
- Base runtime: python 3.14.9 (build 20261021), node 26.12.1, npm 12.2.2, uv 0.13.5,
  pnpm 12.15.0 — identical to v1.0.4. `pm/lock.json` and upstream's `Dockerfile` are
  byte-identical across v1.0.4/v1.0.5/v1.0.6; the only `pyproject.toml` change adds the new
  `hermes_secret_port` package to the package list. `[tool.uv] exclude-newer` is still
  "3 days" and `SQLITE_AUTOCONF_VERSION` is still 3530400.

## What upstream changed in this window

Two rollup patch releases (curated notes again deferred to v1.1.0):

- **v1.0.5** — 358 merged PRs since v1.0.4; 1,413 non-merge commits, 1,694 files
  (+67,467 / −12,060), 44 closed issues. Named in the notes: desktop keeps the latest reply in
  view when a long chat resizes; plugins can keep skill edits out of automatic background
  reviews; named SSH machines become agent devices (`hermes machines`); completion sound
  volume; sidebar-reveal toggle; Codex quota reset times; media models (Kling 4.5 Preview,
  HappyWan reference audio, video end frames, camera controls); plugin catalog entries.
- **v1.0.6** — 246 non-merge commits, 511 files since v1.0.5. Hermes Cloud mobile push relay
  fix (#171223 — retry mobile setup once the gateway is on v1.0.6); desktop crash-recovery
  notice; chat shrinks inline images and guards against resetting the session when a provider
  rejects an oversized request (#167519); terminal gateway timeout messages name what did not
  answer.

What matters for this deployment:

- **No migration and no new config defaults** (`hermes_cli/config_defaults*.py` diff is a
  comment only); `plugins.auto_apply` stays `true` as in v1.0.4.
- **Plugin loader** (`plugins/plugin_loader.py`): user plugins now load under a per-directory
  synthetic package (`user_namespace()`), so two profiles' same-named user plugins no longer
  share import-time state; a cached module whose `__file__` is elsewhere is refused with a
  WARNING instead of reused. Volume plugins here (`google` catalog, `todo` manual) are
  unaffected; expect no new warnings unless two profiles define the same plugin name.
- **New bundled plugin `plugins/secret_store`** + new `hermes_secret_port` package: nothing to
  configure on this home.
- **Matrix adapter is byte-identical** between v1.0.4 and v1.0.6, so 035/036 re-applied
  unchanged (that is also why the offsets there are only line-number shifts).
- **Codex responses adapter** gained GPT-6.3 Astra Persistent mode / timing-item replay; 037/038
  re-applied at offsets +34..+67 / +118/+197 — the mechanism is still absent upstream.
- `goals`, `approval`, `cron`, `mcp` and `skills` surface changes in this window are all
  additive; none of the patched mechanisms (011, 032, 039, 040, 043, 044, 045) landed upstream.

## 0. Before touching the live container

```bash
cp -a /opt/data/config.yaml /opt/data/config.yaml.bak-$(date +%Y%m%dT%H%M%SZ)
```

Rollback (config only): `cp -a /opt/data/config.yaml.bak-<ts> /opt/data/config.yaml && hermes gateway restart`.

Image rollback — `:v1.0.4` and `:latest` move with the publish; pin the previous image digest:

```bash
# v1.0.4 published index digest (rollback pin)
ghcr.io/keivry/hermes-office@sha256:9d6714c6ff1e6932dd79cc3c1c0b1cb997e35b7ccc76e2747fb96211dc346145
```

Repo-side rollback: `cd /opt/data/github-work/hermes-office && git checkout f7998fa` (last
v1.0.4-era checklist commit; the bump itself is the child of it).

## 1. Image identity (before looking at behaviour)

1. `docker inspect <container> --format '{{.Config.Image}} {{.Image}}'` vs
   `docker image inspect ghcr.io/keivry/hermes-office:v1.0.6 --format '{{index .RepoDigests 0}}'`.
   A `pull` alone does not replace a running container — recreate it.
2. `hermes --version` must print `v1.0.6`.
3. Patch layer is really in the image (symbols, not paths):

   ```bash
   grep -n 'active_turn_owner_alive'        /opt/hermes/gateway/session_lifecycle.py   # 011
   grep -n 'active_turn_pid'                /opt/hermes/gateway/session.py             # 011
   grep -n '_matrix_bridge_to_adapter_loop' /opt/hermes/gateway/outbound/senders.py    # 007
   grep -n '_SKILL_DIFF_CHAR_FALLBACK'      /opt/hermes/gateway/slash_commands.py      # 032
   grep -n '_matrix_raw_event'              /opt/hermes/plugins/platforms/matrix/adapter.py  # 035
   grep -n '_matrix_command_message_type'   /opt/hermes/plugins/platforms/matrix/adapter.py  # 036
   grep -n 'node-compile-cache'             /opt/hermes/agent/checkpoints/manager.py   # 015
   grep -n '_repair_bare_repo_dirs'         /opt/hermes/agent/checkpoints/manager.py   # 016
   grep -n 'require_reasoning_text_echo'    /opt/hermes/agent/codex_responses_adapter.py  # 037/038
   grep -n '_is_opencode_custom_name'       /opt/hermes/agent/opencode_affinity.py     # 018
   grep -n 'write_approval_scope'           /opt/hermes/approval/write_approval.py \
                                            /opt/hermes/hermes_cli/config_defaults.py  # 039
   grep -n 'file_read'                      /opt/hermes/tools/toolsets.py               # 008
   grep -c '_is_recycled_stdio'             /opt/hermes/tools/mcp/handlers.py           # 043 -> 2
   grep -n 'def wait_for_ready'             /opt/hermes/cron/scheduler_mcp.py           # 040
   grep -n 'wait_for_ready('                /opt/hermes/cron/scheduler.py               # 040 call site
   grep -n '_is_self_hosted_direct'         /opt/hermes/plugins/web/firecrawl/provider.py  # 044
   grep -n '_home_mode_override'            /opt/hermes/hermes_constants.py             # 045
   grep -c '_TITLE_RESPONSE_FORMAT'         /opt/hermes/agent/title_generator.py        # 014 -> 0
   ```

## 2. Config migration

```bash
hermes config migrate
```

Expected: no key changed, `_config_version` stays `59` (schema unchanged in this tag). Everything
else unchanged (`delegation.max_iterations: 150`, `skills.write_approval_scope: create`,
`goals.max_turns: 20`, `mcp_servers` untouched).

## 3. Volume-bound Python venvs

```bash
for f in /opt/data/state/*/venv/pyvenv.cfg; do grep -q '/opt/hermes/tools' "$f" && echo "AT RISK: $f"; done
```

Python build and interpreter paths are unchanged this bump, so no absolute link moved.

## 4. Plugins (volume-installed)

`hermes plugins list` — `clawmem`, `disk-cleanup`, `hermes-lcm`, `rtk-rewrite`,
`security-guidance`, `todo` must load, plus `google` (catalog, 1.1.0 / b39209a8450d).
ClawMem stays 0.43.8 with its 8-patch roster; hermes-lcm stays at `74fada6e` with its 3
patches. The new bundled `secret_store` plugin should appear in the list (built-in, not from
the volume).

## 5. MCP servers and the browser stack

```bash
ls -l /opt/data/home/.local/bin/chrome-devtools-mcp    # image-owned copy: 1.16.0
/opt/tools/chrome/chrome --version                      # 159.0.8154.107
hermes mcp list
```

- MCP launch args are still cached at gateway start; a Chromium path change needs a restart.
- Expected log lines: `MCP server '<name>' (stdio): registered N tool(s)`; on idle
  `stdio session recycled after idle_timeout_seconds; waiting for lazy reconnect`.
- 040/043 keep a recycled stdio server's tools advertised; a green nightly tick with zero
  `mcp__*` tools means 043 stopped applying: `grep -c '_is_recycled_stdio' …` must be 2.

## 6. Matrix / gateway

- Patch 007: a cron-delivered Matrix message must arrive, no
  `Timeout context manager should be used inside a task`.
- Patch 035: reaction events reach hooks; the todo capsule still completes/undoes.
- Patch 036: `/opt/data ...` / `/tmp/x ...` text is chat text, not a command.
- Patch 011: a detached restart never resumes a session whose previous turn is still live in
  the old process; expect `Skipping auto-resume ... previous gateway process (pid N) still
  owns an in-flight turn` instead of a double reply.
- E2EE: one encrypted-room message from the gateway and one from cron, `BAD_ACCOUNT_KEY` absent.
- New in v1.0.6, unrelated to patches: oversized requests answer with a shrunk inline image
  instead of a session reset (#167519) — watch for the image-shrink log line if a large paste
  triggers it.

## 7. Agent behaviour that has patch-level fixes

- **Checkpoints** (015/016): `info/exclude` contains `node-compile-cache/`; after
  `rm -rf <store>/refs <store>/branches` the next write self-heals.
- **Title generation** (014): no `400 ... response_format` on a fresh session.
- **DeepSeek reasoning echo** (037/038): a tool-heavy multi-turn conversation must not log
  `The reasoning_text ... must be passed back to the API`. #133799 is still OPEN/DRAFT.
- **Skills gate** (039): with scope `create`, `patch` and supporting-file writes apply
  immediately; `create`/`edit`/`delete`/`SKILL.md` still stage.
- **File-read toolset** (008): `file_read` present in `hermes tools list`.
- **Subagents**: no step cap by default; this deployment pins `delegation.max_iterations: 150`.

## 8. Cron jobs

- List every job; confirm `model`/`provider` still resolve (`custom:commandcode`).
- Run one job manually: delivery, tool surface, MCP registration are the three things that
  historically break across a base bump.
- **040/043 expectations** — after an MCP idle recycle, a tick must log

  ```
  Job '<id>': MCP scope=/opt/data configured=1 (chrome-devtools) not_connected=...
  Job '<id>': N MCP tool(s) available
  ```

  and, on a 15s budget expiry, a WARNING naming the server.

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

## 10. Component pins (bumped this sweep)

Four pins moved (all verified against their upstream on 2026-12-17):

- **ppt-master v7.1.0 → v7.2.0** (59 changed files, all skill/reference prompt docs;
  `requirements.txt` byte-identical; archive top dir `ppt-master-7.2.0`; 13,387 entries vs
  13,380; `skills/ppt-master/scripts/project_manager.py` present)
- **docling 2.159.0 → 2.159.1** (patch; `docling-slim==2.159.1`, torch range still
  `>=2.2.2,<3`, so torch 2.14.1+cpu / torchvision 0.29.1+cpu stay; uploaded 2026-12-16,
  inside the base exclude-newer window — the Dockerfile's `/tmp` `cd` is what makes the pin
  installable)
- **gh v2.107.0 → v2.108.0** (asset `gh_2.108.0_linux_amd64.tar.gz` resolves 200)
- **Chrome for Testing 159.0.8154.59 → 159.0.8154.107** (CfT last-known-good; same 159 major;
  downloaded zip sha256 `76051ef38b0273029d6593f9a6667e626dc7b7ae1651d036c62986782777bc6c`,
  `chrome --version` reports `159.0.8154.107`)

Unchanged on purpose: officecli v1.0.165, pdfcpu 0.16.4, bun 1.4.5, clawmem 0.43.8,
chrome-devtools-mcp 1.16.0 (all latest on 2026-12-17), rtk v1.1.0 (**v1.4.0 re-tested
2026-12-17: its oss musl binary still SIGILLs with rc=132 on this no-AVX Pentium Silver
N6005 host**), rtk-hermes 1.2.3 and `RTK_PLUGIN_PIN` (already upstream HEAD), sqlite3 3.53.4
(3530400, coupled to the base image's libsqlite3), and `LCM_PIN` (no newer stable tag).

Verify in the deployed image:

```bash
officecli --version   # v1.0.165
docling --version     # 2.159.1
pdfcpu version        # 0.16.4
bun --version         # 1.4.5
clawmem --version     # 0.43.8
rtk --version         # 1.1.0
gh --version          # 2.108.0
/opt/tools/chrome/chrome --version   # 159.0.8154.107
grep -m1 '"version"' /opt/tools/ppt-master/skills/ppt-master/SKILL.md 2>/dev/null || true
/opt/tools/ppt-master/.venv/bin/python -c "import google.genai as g; print(g.__version__)"
```

## 11. What did NOT change (don't chase it)

- No patch retired and none re-anchored: no cited upstream PR merged (#77100, #85713,
  #138896, #99680 CLOSED-unmerged; #133799, #146765, #109061 OPEN), and each mechanism is
  still absent from the tagged source.
- Base runtime (python/node/npm/uv/pnpm), `pm/lock.json` and upstream's Dockerfile are
  byte-identical to v1.0.4, so no venv rebuild and no `[tool.uv]` change.
- Config schema stays 59; no new migration, no new defaults.
- `rtk` stays v1.1.0 (no-AVX host), sqlite CLI stays 3530400 (base autoconf pin), `LCM_PIN`
  stays `74fada6e` (release-tag policy).

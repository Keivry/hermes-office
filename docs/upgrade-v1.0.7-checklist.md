# hermes-office v1.0.6 → v1.0.7 upgrade checklist

Written 2026-12-18 with the v1.0.7 sweep. Test evidence lives in the Dockerfile header
("Base tag: v1.0.7" + "As of v1.0.7" roster block) and in this repo's git history; this
file is the **post-upgrade check order** — run it top to bottom after the new image is
deployed.

- Upstream base: `nousresearch/hermes-agent:v1.0.7` (tagged 2026-12-18T07:05Z, body date
  2026-12-17, tag commit `364f6582025d`)
  (index digest `sha256:23c880e74ba785f7a6a39455a712bf2a1d4c798d63aa29034919a1464383c68f`)
- Published image: `ghcr.io/keivry/hermes-office:v1.0.7` (= `:latest`), index digest
  `sha256:eb224939ea9e308988cf5964f2a6e927a157f4801456094d9ad60522424fd131`
  (CI run `50254333410` green 2026-12-18; CI log shows all 17 `==> Applying` + DONE,
  Chrome for Testing 159.0.8154.112, clawmem 0.43.8, rtk 1.1.0, gh 2.108.0, docling 2.159.1,
  ppt-master deps ok, chrome-devtools-mcp 1.17.0).
- Patch roster: **17** (`007, 008, 011, 014, 015, 016, 018, 032, 035, 036, 037, 038, 039, 040,
  043, 044, 045`) — **nothing retired**, **one re-anchored** (039: hunk 1 trailing context
  line changed from `def _pending_path` to `def _pending_dir` because upstream added
  `_pending_dir()` under the Pending store section; logic unchanged). The other 16 re-applied
  at fuzz 0, offset-only drift.
- Patch surface: **23 files — 22 modified + `cron/scheduler_mcp.py` (created by 040)**.
- ClawMem patch roster: **8** (`036, 040, 041, 042, 043, 044, 045, 046`), unchanged against
  clawmem 0.43.8 (still npm latest).
- hermes-lcm patch roster: **3** (owner lease, migration-write avoidance, store self-heal),
  unchanged against `LCM_PIN=74fada6e…` (upstream main is ahead, still no newer stable
  release tag — release-tag policy stands).
- Config schema: **59** (unchanged). The migration registry still ends at
  `(59, _migrate_to_59)`; `hermes config migrate` changes no key on this home (stamp already
  59). New defaults in this tag need no migrate: `terminal.ssh_sync_files` True,
  `terminal.ssh_passthrough_env` True, `display.prompt_suggestions` True, and
  `model_catalog.url` moved to `hermes-assets.nousresearch.com`.
- Base runtime, read from `pm/lock.json`: python 3.14.9 (build 20261021), node **26.15.1**
  (was 26.12.1), npm 12.2.2, uv 0.13.5, pnpm 12.15.0. Only Node's pinned version moved;
  Python/npm/uv/pnpm are identical to v1.0.6, so all volume venv interpreter paths stay
  valid. `[tool.uv] exclude-newer` is still "3 days" and `SQLITE_AUTOCONF_VERSION` is still
  3530400. Upstream Dockerfile changed: it now builds `--all-extras` (firecrawl and audio-io
  extras baked, adds `libportaudio2`), and `pyproject.toml` only bumps the project version +
  a comment.

## What upstream changed in this window

v1.0.7 is a rollup patch release (curated notes still deferred to v1.1.0): **148 merged
PRs**, 398 non-merge commits, 925 changed files (+34,855 / −5,160), 32 closed issues.

Named in the release body:

- Desktop: next-prompt ghost-text suggestions in the composer (with a setting to turn
  them off); faster chat opening and session switching; Portal chat tabs led by a live
  status mark.
- Local runtime: Inkling 2 Mini option for 16 GB GPUs / 32 GB RTX Sparks.
- Plugins: catalog plugins can call Nous Portal through a credentialed provider request.
- Client feeds: model/plugin catalogs are read from hermes-assets first.

The rest of the window (per merged PR titles) is broad hardening/fixes:

- **Desktop/dashboard**: 36 desktop fixes + perf work, 8 dashboard fixes, 3 dashboard-auth
  fixes, 2 webapp fixes.
- **Gateway/platform**: waiting messages and background results delivered in one turn;
  `/restart` verifies a viable interpreter before stopping (Windows Store update case);
  unregistered secondary profiles kept off the launch pairing store; Docker attachments
  sent from a copy pinned at the validated path; Slack/BlueBubbles/Google Chat/Line fixes;
  A2A keeps peer calls on the configured origin and keeps `@` refs literal.
- **Agent/cron/mcp/skills**: bounded/compressed history is never opened on assistant
  `tool_calls`; `/goal` waits on subagents, not terminal jobs; managed `skills.disabled`
  pins reach the skill index; MCP keeps OAuth tokens with the server URL they were granted
  for; cron applies managed settings without a user config file.
- **Security/CodeQL**: a long batch of credential-redaction fixes (API key previews, setup
  output, endpoint URLs, provider lookup logs, bot tokens, TLS warnings), MCP refreshed
  token files created privately, pending write IDs validated, profile IDs reject trailing
  newline (`PROFILE_ID_RE` now uses `\Z`), dashboard upload dirs validated.
- **Docker**: upstream image now builds `--all-extras` (firecrawl, audio-io); Node pinned
  26.15.1 for the `JSON.parse` memory-corruption fix.

What matters for this deployment:

- **One patch re-anchor**: 039 hunk 1 context only; 16 others applied at fuzz 0. No cited
  upstream PR merged, every discriminator still absent from pristine v1.0.7.
- **Matrix adapter is byte-identical** between v1.0.6 and v1.0.7, so 035/036 re-applied
  unchanged; `plugins/plugin_loader.py` is also byte-identical, so the volume plugin setup
  is unaffected.
- **Plugin catalog `google` bumped to 1.1.1 (4ddf7c2c)** — the volume copy was updated to
  this pin during the local sweep.
- **Upstream base now bakes firecrawl** (`--all-extras`), so missing web_extract deps on a
  fresh image are no longer an issue; 044's self-hosted REST patch still applies to the
  provider source.
- **Node 26.12.1 → 26.15.1** is the only runtime change; no absolute Python path moved.
- **Config schema stays 59**, no migration. New defaults take effect on this home without
  a stamp change (`terminal.ssh_sync_files`, `terminal.ssh_passthrough_env`,
  `display.prompt_suggestions`, `model_catalog.url`).

## 0. Before touching the live container

```bash
cp -a /opt/data/config.yaml /opt/data/config.yaml.bak-$(date +%Y%m%dT%H%M%SZ)
```

Rollback (config only): `cp -a /opt/data/config.yaml.bak-<ts> /opt/data/config.yaml && hermes gateway restart`.

Image rollback — `:v1.0.6` and `:latest` move with the publish; pin the previous image digest:

```bash
# v1.0.6 published index digest (rollback pin)
ghcr.io/keivry/hermes-office@sha256:88a3030de58383630812551b75cdbff618b91a3bc4b681369492df2962cc3178
```

Repo-side rollback: `cd /opt/data/github-work/hermes-office && git checkout 7794228` (last
v1.0.6-era checklist commit; the bump itself is the child of it). `patches/039-...patch`
is the only patch file changed by the bump; check it out too.

## 1. Image identity (before looking at behaviour)

1. `docker inspect <container> --format '{{.Config.Image}} {{.Image}}'` vs
   `docker image inspect ghcr.io/keivry/hermes-office:v1.0.7 --format '{{index .RepoDigests 0}}'`.
   A `pull` alone does not replace a running container — recreate it.
2. `hermes --version` must print `v1.0.7`.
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
   grep -n 'file_read'                      /opt/hermes/tools/toolsets.py              # 008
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

Expected: no key changed, `_config_version` stays `59` (schema unchanged in this tag).
Everything else unchanged (`delegation.max_iterations: 150`,
`skills.write_approval_scope: create`, `goals.max_turns: 20`, `mcp_servers` untouched).

## 3. Volume-bound Python venvs

```bash
for f in /opt/data/state/*/venv/pyvenv.cfg; do grep -q '/opt/hermes/tools' "$f" && echo "AT RISK: $f"; done
```

Python build and interpreter paths are unchanged this bump (only Node moved), so no
absolute link moved.

## 4. Plugins (volume-installed)

`hermes plugins list` — `clawmem`, `disk-cleanup`, `hermes-lcm`, `rtk-rewrite`,
`security-guidance`, `todo` must load, plus `google` (catalog, **1.1.1 / 4ddf7c2c7ed6**).
ClawMem stays 0.43.8 with its 8-patch roster; hermes-lcm stays at `74fada6e` with its 3
patches. The bundled `secret_store` plugin should appear in the list (built-in, not from
the volume).

## 5. MCP servers and the browser stack

```bash
ls -l /opt/data/home/.local/bin/chrome-devtools-mcp    # image-owned copy: 1.17.0
/opt/tools/chrome/chrome --version                      # 159.0.8154.112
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
- Upstream v1.0.7: `/restart` now probes for a viable interpreter before stopping; in a
  container the supervisor path skips the probe. Waiting messages and background results
  are drained in one turn — watch for a single combined delivery after a long turn.

## 7. Agent behaviour that has patch-level fixes

- **Checkpoints** (015/016): `info/exclude` contains `node-compile-cache/`; after
  `rm -rf <store>/refs <store>/branches` the next write self-heals.
- **Title generation** (014): no `400 ... response_format` on a fresh session.
- **DeepSeek reasoning echo** (037/038): a tool-heavy multi-turn conversation must not log
  `The reasoning_text ... must be passed back to the API`. #133799 is still OPEN/DRAFT.
- **Skills gate** (039): with scope `create`, `patch` and supporting-file writes apply
  immediately; `create`/`edit`/`delete`/`SKILL.md` still stage. Pending write IDs are now
  validated upstream (`[0-9a-f]{8}`), so check one `write_file` approval still stages and
  lists cleanly.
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
- Upstream v1.0.7: cron now applies managed settings without a user config file; verify a
  job's model/provider still come from `/opt/data/config.yaml`.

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

Three pins moved (verified against upstream on 2026-12-18):

- **ppt-master v7.2.0 → v7.3.0** (213 changed files; `requirements.txt` byte-identical;
  adds pure-Python native structural infographic engine + parametric Chart/Table generator;
  archive top dir `ppt-master-7.3.0`, 13,454 tree entries)
- **chrome-devtools-mcp 1.16.0 → 1.17.0** (npm latest, published 2026-12-17; Node engine
  range `^20.19.0 || ^22.12.0 || >=23` still satisfied by base Node 26.15.1)
- **Chrome for Testing 159.0.8154.107 → 159.0.8154.112** (CfT last-known-good; same 159
  major; downloaded zip sha256 `6b10f4a9d82f26bff4c2ad4884f3ff955245de7cd8c9ec0745eee485fdd2f4eb`,
  `chrome --version` reports `159.0.8154.112`)

Unchanged on purpose: officecli v1.0.165, docling 2.159.1, pdfcpu 0.16.4, bun 1.4.5,
clawmem 0.43.8, gh v2.108.0, rtk-hermes 1.2.3, sqlite3 3.53.4 (3530400, coupled to the
base image's libsqlite3), and `LCM_PIN` (no newer stable tag). rtk v1.1.0 stays
(v1.4.0 is still latest and its oss musl binary still has the no-AVX-host SIGILL caveat;
re-check when the host CPU or upstream build baseline changes).

Verify in the deployed image:

```bash
officecli --version   # v1.0.165
docling --version     # 2.159.1
pdfcpu version        # 0.16.4
bun --version         # 1.4.5
clawmem --version     # 0.43.8
rtk --version         # 1.1.0
gh --version          # 2.108.0
/opt/tools/chrome/chrome --version   # 159.0.8154.112
/opt/tools/chrome-devtools-mcp/bin/chrome-devtools-mcp --version  # 1.17.0
grep -m1 '"version"' /opt/tools/ppt-master/skills/ppt-master/SKILL.md 2>/dev/null || true
/opt/tools/ppt-master/.venv/bin/python -c "import google.genai as g; print(g.__version__)"
```

## 11. What did NOT change (don't chase it)

- No patch retired: no cited upstream PR merged (#77100, #85713, #138896, #99680
  CLOSED-unmerged; #133799, #146765, #109061 OPEN), and each mechanism is still absent from
  the tagged source. Only 039's hunk-1 context line was re-anchored.
- Python / npm / uv / pnpm are identical to v1.0.6, so no venv rebuild and no `[tool.uv]`
  change. Node moved 26.12.1 → 26.15.1.
- Config schema stays 59; no new migration.
- rtk stays v1.1.0 (no-AVX host), sqlite CLI stays 3530400 (base autoconf pin), `LCM_PIN`
  stays `74fada6e` (release-tag policy).

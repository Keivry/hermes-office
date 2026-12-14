# hermes-office v1.0.1 → v1.0.3 upgrade checklist

Written 2026-12-13 with the v1.0.3 sweep. Test evidence lives in the Dockerfile header
("Base tag: v1.0.3" + "As of v1.0.3" roster block) and in this repo's git history; this file
is the **post-upgrade check order** — run it top to bottom after the new image is deployed.

> **Executed 2026-12-14 against the live container** (PID 1 restarted 02:04:55Z):
> `hermes --version` = v1.0.3 / upstream 0d114645; every patch marker present (014 asserted
> as a deletion: 0 hits); `_config_version: 58` with `voice.voice_chat_mode: chained` added;
> all seven plugins loaded incl. `google 1.1.0` and clawmem active; MCP discovery finished
> and `browser_exec` drove Chromium successfully; cron jobs ran `ok` after the boot;
> `/opt/data` stayed 0750; `hermes doctor` = all checks passed. No ERROR/CRITICAL lines
> since boot.

- Upstream base: `nousresearch/hermes-agent:v1.0.3` (patch release, 2026-12-12)
  (index digest `sha256:a573bcc2879965f535d2f4be4dae7165df041f162872afde5ad5d87064682761`)
- Published image: `ghcr.io/keivry/hermes-office:v1.0.3` (= `:latest`), index digest
  `sha256:3b75e21badfd7b712c74c0106b24491a203b881c2cb8ce300530d1b6b4f8ba0e`
- Patch roster: **17** (`007, 008, 011, 014, 015, 016, 018, 032, 035, 036, 037, 038, 039, 040,
  043, 044, 045`) — **nothing retired**, **one re-anchored** (011: import context only),
  sixteen unchanged at fuzz 0.
- Patch surface: **23 files — 22 modified + `cron/scheduler_mcp.py` (created by 040)**.
  Verified in the published image: patch layer 23/23 files byte-identical to the audited tree.
- ClawMem patch roster: **8** (`036, 040, 041, 042, 043, 044, 045, 046`), unchanged against
  clawmem 0.43.8 (still npm latest).
- hermes-lcm patch roster: **3** (owner lease, migration-write avoidance, store self-heal),
  unchanged against `LCM_PIN=74fada6e…` — see the follow-up note at the end.
- Config schema: **58** (was 57). The 57 → 58 step pins `voice.voice_chat_mode: chained`
  on a home that never picked an engine; this deployment has no such key, so migrate ADDS it.
- Base runtime: python 3.14.9 (build 20261021), node 26.12.1, npm 12.2.2, uv 0.13.5,
  pnpm 12.15.0 — identical to v1.0.1. Upstream's `Dockerfile` is byte-identical between the
  two tags, so `[tool.uv] exclude-newer` (3 days) and `SQLITE_AUTOCONF_VERSION` (3530400)
  are unchanged too.

## What upstream changed in this window

v1.0.3 has a **stub release body** (2.7 KB): it rolls up the ~372 PRs merged since v1.0.2 and
defers the curated notes to v1.1.0. Measured on the tag tree: **1,744 commits** between
v1.0.1 and v1.0.3 (**1,714 non-merge**). Type mix: 816 `fix`, 203 `test`, 176 `chore`,
161 `feat`, 43 `refactor`, 24 `perf`. Top areas: desktop 341, gateway 182, voice 141,
plugin-catalog 141, slack 35, cli 15, pm 14, compression/compaction 16.

What matters for this deployment:

- **Built-in file tools consolidated** into `tools/builtin/files/` (#167492):
  `tools/fuzzy_match.py`, `tools/file_tools*.py`, `tools/file_operations*.py`,
  `tools/patch_parser.py`, `tools/read_extract.py`, `tools/escape_drift_autocorrect.py`,
  `tools/binary_extensions.py` are gone. Old imports resolve through
  `hermes_agent/compat/moves.py`. No vendored plugin, skill script or patch here imports the
  removed paths (checked).
- **Compression.** `compression.prepare_ahead` now defaults **on**: near the compaction
  trigger an auxiliary pass writes the next summary in the background, and `/compress` /
  gateway hygiene reuse it. **Inert on this deployment** — the prepared pass is armed only
  when `agent_init` sees a `ContextCompressor`, and `context.engine` is `lcm`.
- **Native Responses compaction.** `compression.codex_responses_native` now defaults
  `"auto"`; `auto` only engages for `provider: openai-codex` on an official Codex base URL,
  so the custom `codex_responses` relay routes are unaffected.
- **Cron.** Referenced script files are now read in a child process with bounded reads, so a
  stalled read cannot hold the SQLite registry lock.
- **Gateway/session store.** The remaining route mutations (`reset`, model override, profile
  rekey/purge, resume-pending) moved off `SessionStore._lock`; relay replies are replayed
  after reconnect; restart recovery judges the turn running now rather than the chain opener.
- **Plugins.** An updated plugin's platform adapter / dashboard API hot-reloads; the live
  catalog is refreshed once on an explicit update check.
- **Voice/desktop (not used here).** Gemini Transcribe 1, ElevenLabs Realtime, Grok Voice,
  GPT-Live, spoken progress lines, model-sheet search — desktop/voice surfaces only.
- **Config.** New `cli.answer_wrap`; `voice.openai.voice` default is now empty (picks
  `marin`/`alloy` by model); `aux.voice_chat` gets `reasoning_effort: none`.

## 0. Before touching the live container

```bash
cp -a /opt/data/config.yaml /opt/data/config.yaml.bak-$(date +%Y%m%dT%H%M%SZ)
```

Rollback (config only): `cp -a /opt/data/config.yaml.bak-<ts> /opt/data/config.yaml && hermes gateway restart`.

Image rollback: the previous tag still exists and is unchanged —

```bash
# v1.0.1 index digest (do not rely on :latest, it now points at v1.0.3)
ghcr.io/keivry/hermes-office@sha256:4d53ef0277024a41d4fce65b0679ba5c35150dbf10d105ce0df816371734939b
```

Point compose at that digest and `docker compose up -d --force-recreate`. Repo-side rollback:

```bash
cd /opt/data/github-work/hermes-office
git checkout 44e1680        # last v1.0.1-era commit
```

## 1. Image identity (before looking at behaviour)

1. `docker inspect <container> --format '{{.Config.Image}} {{.Image}}'` vs
   `docker image inspect ghcr.io/keivry/hermes-office:v1.0.3 --format '{{index .RepoDigests 0}}'`.
   A `pull` alone does not replace a running container — recreate it.
2. `hermes --version` must print `v1.0.3`.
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
   grep -n 'is_opencode_target'             /opt/hermes/agent/opencode_affinity.py     # 018
   grep -n 'write_approval_scope'           /opt/hermes/approval/write_approval.py \
                                            /opt/hermes/hermes_cli/config_defaults.py  # 039
   grep -n 'file_read'                      /opt/hermes/tools/toolsets.py               # 008
   grep -n '_is_recycled_stdio()'           /opt/hermes/tools/mcp/handlers.py           # 043
   grep -n 'def wait_for_ready'             /opt/hermes/cron/scheduler_mcp.py           # 040
   grep -n 'wait_for_ready('                /opt/hermes/cron/scheduler.py               # 040 call site
   grep -n '_is_self_hosted_direct'         /opt/hermes/plugins/web/firecrawl/provider.py  # 044
   grep -n '_home_mode_override'            /opt/hermes/hermes_constants.py             # 045
   ```

## 2. Config migration

```bash
hermes config migrate
```

Expected: `_config_version: 58`, and exactly one added key —
`voice.voice_chat_mode: chained`. Everything else unchanged (`delegation.max_iterations: 150`,
`skills.write_approval_scope: create`, `mcp_servers` untouched, no `feishu`/`qq`/`dingtalk`/
`weixin` block). If you actually want the new live speech-to-speech default, set
`voice.voice_chat_mode: auto` explicitly — do not rely on the migration.

## 3. Volume-bound Python venvs

```bash
for f in /opt/data/state/*/venv/pyvenv.cfg; do grep -q '/opt/hermes/tools' "$f" && echo "AT RISK: $f"; done
```

Python build is unchanged this bump, so no absolute link moved.

## 4. Plugins (volume-installed)

`hermes plugins list` — `clawmem`, `disk-cleanup`, `hermes-lcm`, `rtk-rewrite`,
`security-guidance`, `todo` must load, plus `google` (catalog, **1.1.0 / b39209a8** —
updated 2026-12-13 in this sweep). ClawMem stays 0.43.8 with its 8-patch roster; hermes-lcm
stays at `74fada6e` with its 3 patches.

## 5. MCP servers and the browser stack

```bash
ls -l /opt/data/home/.local/bin/chrome-devtools-mcp    # image-owned copy: 1.16.0
hermes mcp list
```

- MCP launch args are still cached at gateway start; a Chromium path change needs a restart.
- Expected log lines: `MCP server '<name>' (stdio): registered N tool(s)`; on idle
  `stdio session recycled after idle_timeout_seconds; waiting for lazy reconnect`.
- New in v1.0.3: `tools/mcp/handlers.py` still advertises a recycled server's tools — that
  is exactly what 043 protects. If the nightly tick books a green run with zero `mcp__*`
  tools, 043 stopped applying: check `grep -c '_is_recycled_stdio' /opt/hermes/tools/mcp/handlers.py`.

## 6. Matrix / gateway

- Patch 007: a cron-delivered Matrix message must arrive, no
  `Timeout context manager should be used inside a task`.
- Patch 035: reaction events reach hooks; the todo capsule still completes/undoes.
- Patch 036: `/opt/data ...` / `/tmp/x ...` text is chat text, not a command.
- Patch 011: a detached restart never resumes a session whose previous turn is still live in
  the old process; expect `Skipping auto-resume ... previous gateway process (pid N) still
  owns an in-flight turn` instead of a double reply.
- E2EE: one encrypted-room message from the gateway and one from cron, `BAD_ACCOUNT_KEY` absent.
- New in v1.0.3, unrelated to patches but worth watching after the bump: relay reply replay
  after reconnect, and the session-store lock removal. Neither touches the Matrix adapter
  (byte-identical between the tags).

## 7. Agent behaviour that has patch-level fixes

- **Checkpoints** (015/016): `info/exclude` contains `node-compile-cache/`; after
  `rm -rf <store>/refs <store>/branches` the next write self-heals.
- **Title generation** (014): no `400 ... response_format` on a fresh session. The file is
  byte-identical upstream, so this cannot have been fixed for us.
- **DeepSeek reasoning echo** (037/038): a tool-heavy multi-turn conversation must not log
  `The reasoning_text ... must be passed back to the API`.
- **Skills gate** (039): with scope `create`, `patch` and supporting-file writes apply
  immediately; `create`/`edit`/`delete`/`SKILL.md` still stage.
- **File-read toolset** (008): `file_read` present in `hermes tools list`.
- **OpenCode affinity** (018): still a no-op against `opencode.ai`; earns its keep only for an
  off-host relay.
- **Subagents**: no step cap by default; this deployment pins `delegation.max_iterations: 150`.

## 8. Cron jobs

- List every job; confirm `model`/`provider` still resolve (`custom:commandcode`).
- Run one job manually: delivery, tool surface, MCP registration are the three things that
  historically break across a base bump.
- v1.0.3 changed how cron reads referenced script files (child process, bounded). A job that
  shells out to a large/stalled file should now fail closed with a log line instead of
  holding the registry lock.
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

Nothing moved this round — every pin was already the latest release on 2026-12-13:

```bash
gh --version          # 2.107.0
docling --version     # 2.158.0
officecli --version   # v1.0.164
pdfcpu version        # 0.16.4
bun --version         # 1.4.5
clawmem --version     # 0.43.8
rtk --version         # 1.1.0   (v1.3.0 musl still SIGILLs: no AVX on this host)
sqlite3 --version     # 3.53.4 (3530400), unchanged with the base
```

chrome-devtools-mcp is `1.16.0` in the image (`ARG CHROME_DEVTOOLS_MCP_VERSION`); Chrome for
Testing stays `159.0.8154.59`. `rtk-hermes` stays `1.2.3` (latest) and `RTK_PLUGIN_PIN` is
still upstream HEAD.

## 11. What did NOT change (don't chase it)

- No patch retired: no cited upstream PR merged (#77100, #85713, #138896, #99680
  CLOSED-unmerged; #133799, #146765 OPEN), and each mechanism is still absent from the
  tagged source.
- Base runtime (python/node/npm/uv/pnpm) and upstream's Dockerfile are identical to v1.0.1,
  so no venv rebuild and no `[tool.uv]` change.
- `rtk` stays v1.1.0 (no-AVX host), sqlite CLI stays 3530400 (base autoconf pin).

## 12. hermes-lcm pin policy (decided 2026-12-14)

**Wait for a release tag — do not bump `LCM_PIN` to upstream HEAD.**

- Current pin: `74fada6e…` (main-branch commit, 2026-12-02, "Merge PR #694 …coerce threshold
  tokens cap"). The plugin manifest still reports `1.0.0-rc.1`, which is also the newest tag
  in the repo (`v1.0.0-rc.1`, 2026-09-04, prerelease) — the pin is *newer* than the newest
  tag, so "match the release" today means "stay where we are".
- Upstream HEAD `6d5b9462d` (2026-12-08) is 31 commits ahead, but it is unreleased main.
  The user's call: track a cut release, not a moving branch.
- Re-check on the next base bump: `gh api repos/stephenschoettler/hermes-lcm/tags` and
  `…/releases`; if a stable (non-prerelease) tag newer than the pin appears, bump to that
  tag's commit and re-run `patches/lcm/*.patch` (001/002/003 apply to HEAD with offsets only
  as of 2026-12-13).

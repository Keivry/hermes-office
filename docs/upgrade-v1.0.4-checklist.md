# hermes-office v1.0.3 → v1.0.4 upgrade checklist

Written 2026-12-15 with the v1.0.4 sweep. Test evidence lives in the Dockerfile header
("Base tag: v1.0.4" + "As of v1.0.4" roster block) and in this repo's git history; this file
is the **post-upgrade check order** — run it top to bottom after the new image is deployed.

> **Executed 2026-12-15 against the live container** (PID 1 started 06:08Z, after the
> 03:44–03:56Z CI build): `hermes --version` = v1.0.4 / upstream 3158e077; every patch marker
> present (014 asserted as a deletion: 0 hits); `_config_version` 58 → 59 with **no other
> config diff**; all seven enabled plugins load (google 1.1.0 catalog b39209a8, hermes-lcm
> 1.0.0-rc.1, rtk-rewrite 1.0.1, security-guidance 0.1.0, disk-cleanup 2.0.0, todo 1.0.0) and
> clawmem 0.43.8 is active as the memory provider; MCP `chrome-devtools` enabled and
> `list_pages` answered; all 11 cron jobs' last runs are `ok`; `/opt/data` 750,
> group/other-writable False; `hermes doctor` = All checks passed; component versions
> officecli 1.0.165 / docling 2.159.0 / ppt-master 7.1.0 (google-genai 3.9.0) / pdfcpu 0.16.4
> / bun 1.4.5 / rtk 1.1.0 / gh 2.107.0 / sqlite 3.53.4. Logs since boot show no ERROR (only the
> SIGTERM shutdown line and the Matrix initial-sync-skip WARNING). Note `plugins.auto_apply`
> resolves to `true` (new v1.0.4 default) — still undecided whether to pin it false.

- Upstream base: `nousresearch/hermes-agent:v1.0.4` (patch release, tagged 2026-12-14T12:10Z,
  tag commit `3158e0779a`)
  (index digest `sha256:d4d5a7ccb8970eb225a094b96e310c3ab72f7ce271d79e9c54e91b5e7bf2bd7b`)
- Published image: `ghcr.io/keivry/hermes-office:v1.0.4` (= `:latest`), index digest
  `sha256:9d6714c6ff1e6932dd79cc3c1c0b1cb997e35b7ccc76e2747fb96211dc346145`
  (CI run `49457472924` green 2026-12-15; patch layer pulled back from GHCR: 23/23 files
  byte-identical to the audited tree, whiteout present; FROM resolved to
  `nousresearch/hermes-agent:v1.0.4@sha256:d4d5a7cc…bd7b`; 17 `==> Applying` + DONE).
- Patch roster: **17** (`007, 008, 011, 014, 015, 016, 018, 032, 035, 036, 037, 038, 039, 040,
  043, 044, 045`) — **nothing retired**, **two re-anchored** (011: class-line context, 037:
  signature context), fifteen unchanged at fuzz 0.
- Patch surface: **23 files — 22 modified + `cron/scheduler_mcp.py` (created by 040)**.
- ClawMem patch roster: **8** (`036, 040, 041, 042, 043, 044, 045, 046`), unchanged against
  clawmem 0.43.8 (still npm latest).
- hermes-lcm patch roster: **3** (owner lease, migration-write avoidance, store self-heal),
  unchanged against `LCM_PIN=74fada6e…` — no newer stable release tag (still only
  `v1.0.0-rc.1` prerelease, older than the pin).
- Config schema: **59** (was 58). The 58 → 59 step drops a saved deprecated
  `voice.gpt_live.model: gpt-live-1`. This deployment has no such key: `hermes config migrate`
  changes NO config key — it only bumps `_config_version` 58 → 59 (verified with v1.0.4's
  `plan_migrations` on a copy of this home's config.yaml: `config_added=[]`, `doc_changed=false`).
- Base runtime: python 3.14.9 (build 20261021), node 26.12.1, npm 12.2.2, uv 0.13.5,
  pnpm 12.15.0 — identical to v1.0.3. `pm/lock.json` and upstream's `Dockerfile` are
  byte-identical between the two tags; the only `pyproject.toml` diff is a pytest-only
  `faulthandler_timeout`. `[tool.uv] exclude-newer` (3 days) and `SQLITE_AUTOCONF_VERSION`
  (3530400) are unchanged.

## What upstream changed in this window

v1.0.4 is another **rollup** release (5 KB body): ~146 merged PRs since v1.0.3, curated notes
again deferred to v1.1.0. Release-measured at `3158e0779add`: **480 non-merge commits**,
**1,353 changed files** (+59,788 / −14,989), **146 merged PRs**, **49 closed issues**.
Overwhelmingly desktop / voice / plugin-catalog again.

What matters for this deployment:

- **Plugin auto-update is ON by default** (`plugins.auto_apply` default `False → True`,
  #169001). This home has no `plugins.auto_apply` key, so after the bump the 24h gateway
  check will **apply** available catalog / tracked-git plugin updates without asking
  (currently: `google` is catalog, up to date; `todo` is manual). ⚠️ Watch this — if manual
  control is wanted, `hermes config set plugins.auto_apply false` (note: the 169001 summary
  says unsigned/unconsented items are skipped, but the behaviour change is real).
- **Fallback provider now answers when the primary client cannot be built** (#169027): a
  credential-resolving primary whose client construction raises falls through the init-time
  fallback chain (previously every turn failed with "Something went wrong").
- **Config writes are cross-process locked / compare-and-set** (#168539, #169440) and
  migrations are planned as a pure function before touching disk.
- **`goals.max_turns` default 20 → 250** — this home sets `goals.max_turns: 20` explicitly,
  so it is unaffected.
- **New defaults, no migration needed**: `agent.audio_input_mode` / `agent.video_input_mode`
  (`"auto"`), `worktree_min_free_gb: 2`, `security.require_https_downloads: false`.
- **Compression**: `compression.prepare_ahead` stays ON by default (v1.0.3) and is still
  **inert on this deployment** — the prepared pass is armed only inside
  `agent_init` when the compressor is a `ContextCompressor`, and `context.engine` is `lcm`.
  #168687/#168742 ("compaction is instant by default") only reuse the prepared summary.
- **Audio / video_read on the codex responses adapter** (#169299, #169673): new
  `client_video_read` signature param + `input_audio` parts. None of it is exercised by this
  router, but it is what forced 037's signature hunk to re-anchor.
- **SessionStore routing-state refactor** (#168935, #168012 — `RoutingIndexState` moved
  off `SessionStore`/`SessionLifecycleMixin`): the only reason 011 needed a context refresh.
  Its `active_turn_pid` fields (`gateway/session.py`) and the lifecycle hunks are untouched.
- **Gateway**: credential lookups moved off the event loop (#169848), first chat after a
  restart no longer pays model-client startup cost (#169836), streamed events encoded once
  per viewer (#169693).
- **Cron**: satellite cron jobs relay through the Team Gateway Relay (#169547); local npm
  CLIs whose node entry imports a large bundle are no longer refused (#169241).
- **Voice / desktop** (not used here): GPT-Live on Nous Portal, live mic words, composer
  autocomplete, audio/video native input.

## 0. Before touching the live container

```bash
cp -a /opt/data/config.yaml /opt/data/config.yaml.bak-$(date +%Y%m%dT%H%M%SZ)
```

Rollback (config only): `cp -a /opt/data/config.yaml.bak-<ts> /opt/data/config.yaml && hermes gateway restart`.

Image rollback — the previous tag is gone (`:v1.0.3` and `:latest` now point at v1.0.4), pin
the **previous image digest** instead:

```bash
# v1.0.3 published index digest (rollback pin)
ghcr.io/keivry/hermes-office@sha256:3b75e21badfd7b712c74c0106b24491a203b881c2cb8ce300530d1b6b4f8ba0e
```

Repo-side rollback: `cd /opt/data/github-work/hermes-office && git checkout b60b2a0` (last
v1.0.3-era checklist commit; the bump itself is the child of it).

## 1. Image identity (before looking at behaviour)

1. `docker inspect <container> --format '{{.Config.Image}} {{.Image}}'` vs
   `docker image inspect ghcr.io/keivry/hermes-office:v1.0.4 --format '{{index .RepoDigests 0}}'`.
   A `pull` alone does not replace a running container — recreate it.
2. `hermes --version` must print `v1.0.4`.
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

Expected: `_config_version: 59`, and **no other line changed** (58 → 59 only drops a saved
`voice.gpt_live.model: gpt-live-1`; this home has none). Everything else unchanged
(`delegation.max_iterations: 150`, `skills.write_approval_scope: create`, `goals.max_turns: 20`,
`mcp_servers` untouched, no `feishu`/`qq`/`dingtalk`/`weixin` block).

**Decide on `plugins.auto_apply`** — with no key set, v1.0.4 defaults it to `true`
(plugin updates auto-apply on the 24h check). If manual control is preferred:
`hermes config set plugins.auto_apply false`.

## 3. Volume-bound Python venvs

```bash
for f in /opt/data/state/*/venv/pyvenv.cfg; do grep -q '/opt/hermes/tools' "$f" && echo "AT RISK: $f"; done
```

Python build is unchanged this bump, so no absolute link moved.

## 4. Plugins (volume-installed)

`hermes plugins list` — `clawmem`, `disk-cleanup`, `hermes-lcm`, `rtk-rewrite`,
`security-guidance`, `todo` must load, plus `google` (catalog, 1.1.0 / b39209a8450d).
ClawMem stays 0.43.8 with its 8-patch roster; hermes-lcm stays at `74fada6e` with its 3
patches. Nothing in `plugins/` changed on the volume in this sweep (see §10).

## 5. MCP servers and the browser stack

```bash
ls -l /opt/data/home/.local/bin/chrome-devtools-mcp    # image-owned copy: 1.16.0
hermes mcp list
```

- MCP launch args are still cached at gateway start; a Chromium path change needs a restart.
- Expected log lines: `MCP server '<name>' (stdio): registered N tool(s)`; on idle
  `stdio session recycled after idle_timeout_seconds; waiting for lazy reconnect`.
- 040/043 keep a recycled stdio server's tools advertised; a green nightly tick with zero
  `mcp__*` tools means 043 stopped applying: `grep -c '_is_recycled_stdio' /opt/hermes/tools/mcp/handlers.py`
  must be 2.

## 6. Matrix / gateway

- Patch 007: a cron-delivered Matrix message must arrive, no
  `Timeout context manager should be used inside a task`.
- Patch 035: reaction events reach hooks; the todo capsule still completes/undoes.
- Patch 036: `/opt/data ...` / `/tmp/x ...` text is chat text, not a command.
- Patch 011: a detached restart never resumes a session whose previous turn is still live in
  the old process; expect `Skipping auto-resume ... previous gateway process (pid N) still
  owns an in-flight turn` instead of a double reply.
- E2EE: one encrypted-room message from the gateway and one from cron, `BAD_ACCOUNT_KEY` absent.
- New in v1.0.4, unrelated to patches: credential lookups off the event loop (#169848) and
  the model-client warm start after a gateway restart (#169836) — watch first-message latency.

## 7. Agent behaviour that has patch-level fixes

- **Checkpoints** (015/016): `info/exclude` contains `node-compile-cache/`; after
  `rm -rf <store>/refs <store>/branches` the next write self-heals.
- **Title generation** (014): no `400 ... response_format` on a fresh session.
  `agent/title_generator.py` is untouched between v1.0.3 and v1.0.4.
- **DeepSeek reasoning echo** (037/038): a tool-heavy multi-turn conversation must not log
  `The reasoning_text ... must be passed back to the API`. Upstream's v1.0.4 adapter changes
  are audio/video only; #133799 is still OPEN, mechanism still absent.
- **Skills gate** (039): with scope `create`, `patch` and supporting-file writes apply
  immediately; `create`/`edit`/`delete`/`SKILL.md` still stage.
- **File-read toolset** (008): `file_read` present in `hermes tools list`.
- **Subagents**: no step cap by default; this deployment pins `delegation.max_iterations: 150`.
- **Fallback** (upstream, not a patch): with a primary that cannot build a client, the turn
  should now land on the fallback model instead of failing (#169027).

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

Three pins moved (all verified against their upstream on 2026-12-14):

- **officecli v1.0.164 → v1.0.165** (patch; asset `officecli-linux-x64` exists)
- **ppt-master v6.11.0 → v7.1.0** (v7 = authoring prompt-architecture overhaul + Nano Banana 3
  image backend; `requirements.txt` only raises `google-genai>=3.8.0` for py≥3.11, the script
  entrypoints the companion skill names all still exist in the v7.1.0 tree; archive top dir is
  `ppt-master-7.1.0/`)
- **docling 2.158.0 → 2.159.0** (docling-slim torch range still `>=2.2.2,<3`, so
  torch 2.14.1+cpu / torchvision 0.29.1+cpu stay; uploaded 2026-12-14, inside the base
  exclude-newer window — the Dockerfile's `/tmp` `cd` is what makes the pin installable)

Unchanged on purpose: pdfcpu 0.16.4, bun 1.4.5, clawmem 0.43.8, Chrome 159.0.8154.59,
chrome-devtools-mcp 1.16.0, gh v2.107.0 (all latest on 2026-12-14), rtk v1.1.0 (v1.3.0 musl
still SIGILLs on this no-AVX host), rtk-hermes 1.2.3, sqlite3 3.53.4 (3530400), and
`LCM_PIN` (no newer stable release tag).

Verify in the deployed image:

```bash
officecli --version   # v1.0.165
docling --version     # 2.159.0
pdfcpu version        # 0.16.4
bun --version         # 1.4.5
clawmem --version     # 0.43.8
rtk --version         # 1.1.0
gh --version          # 2.107.0
grep -m1 '"version"' /opt/tools/ppt-master/skills/ppt-master/SKILL.md 2>/dev/null || true
/opt/tools/ppt-master/.venv/bin/python -c "import google.genai as g; print(g.__version__)"
```

## 11. What did NOT change (don't chase it)

- No patch retired: no cited upstream PR merged (#77100, #85713, #138896, #99680
  CLOSED-unmerged; #133799, #146765, #109061 OPEN), and each mechanism is still absent from the
  tagged source.
- Base runtime (python/node/npm/uv/pnpm), `pm/lock.json` and upstream's Dockerfile are
  byte-identical to v1.0.3, so no venv rebuild and no `[tool.uv]` change.
- `rtk` stays v1.1.0 (no-AVX host), sqlite CLI stays 3530400 (base autoconf pin).
- Volume components (`/opt/data` side) swept separately on 2026-12-15: only the four volume
  venvs' `pyyaml` (6.0.4 → 6.0.5) and `/opt/data/.venv`'s `xlsxwriter` (3.3.5 → 3.3.6) moved;
  go 1.27.5, openspec 2.4.1, ruff 0.17.7, pytest 9.2.0, shellcheck-py 0.11.0.1, clawmem 0.43.8
  and the `google` plugin were already latest. `state/pdf-translate/venv`'s flatbuffers and
  `state/pdf2zh/venv312` stay pinned (documented skips).

## 12. hermes-lcm pin policy (still in force)

**Wait for a release tag — do not bump `LCM_PIN` to upstream HEAD.** Re-checked 2026-12-15:
`gh api repos/stephenschoettler/hermes-lcm/releases` still tops out at `v1.0.0-rc.1`
(prerelease, 2026-09-04) — older than the pinned 2026-12-02 commit. Nothing to do this bump.

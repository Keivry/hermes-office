# Upgrade note — image-owned plugins & browser stack

Applies to the image built from the commit that moved `clawmem` and `rtk-rewrite`
into the image (`clawmem` in the memory-provider slot
`/opt/hermes/plugins/memory/clawmem`, `rtk-rewrite` at the plugin root) and baked
Chrome for Testing + `chrome-devtools-mcp` into the image.

If you are coming from the *first* cut of this change, `clawmem` briefly sat at
`/opt/hermes/plugins/clawmem`. That location loads as a plain plugin but is
invisible to `memory.provider`, so `hermes memory status` reported
"configured but not installed" and the agent silently used built-in
`MEMORY.md`/`USER.md`. The memory slot fixes it; nothing on the volume needs to
change for this correction.


## What changes on the volume at first boot

| Thing | Before | After |
|---|---|---|
| `$HERMES_HOME/plugins/clawmem` | re-copied from the image **every** boot, reported as `user` | archived once to `plugins-retired/`, then `bundled` from the image |
| `$HERMES_HOME/plugins/rtk-rewrite` | catalog install on the volume, never updated by an image rebuild | archived once to `plugins-retired/`, then `bundled` |
| `.install-metadata.json` | had a `rtk-rewrite` entry | entry pruned (otherwise `plugins update` reinstalls a shadowing copy) |
| `$HERMES_HOME/home/.local/{bin,lib/node_modules,share}` browser | authoritative | unused; ~427 MB reclaimable |
| `config.yaml` `mcp_servers.chrome-devtools` | volume paths, CfT path carries a version number | migrated to `/opt/tools/chrome*` once, with a `config.yaml.before-chrome-migrate-*` backup |

`hermes-lcm` was already image-owned; nothing changes for it.

## Deploy sequence

```bash
docker compose pull
docker compose up -d
```

Then inside the container:

```bash
hermes plugins list | grep -E 'hermes-lcm|rtk-rewrite'          # both: bundled
hermes memory status                                            # clawmem: installed ✓ available ✓
ls /opt/data/plugins-retired/                                   # clawmem-<ts>, rtk-rewrite-<ts>
${CHROME_BIN} --version                                          # Chrome for Testing <pinned>
${CHROME_DEVTOOLS_MCP_BIN} --version                             # 1.15.x
grep -A2 'chrome-devtools:' /opt/data/config.yaml                # /opt/tools/... paths
```

Check the cont-init output in the container log for:

```
vendor-retire: clawmem data-volume copy -> /opt/data/plugins-retired/clawmem-<ts> ...
vendor-retire: pruned catalog metadata for clawmem, rtk-rewrite
chrome-migrate: rewrote chrome-devtools paths in /opt/data/config.yaml (backup: ...)
```

## Rollback

- Plugins: `mv /opt/data/plugins-retired/<name>-<ts> /opt/data/plugins/<name>` and restore the `rtk-rewrite` entry in `.install-metadata.json` if you need `plugins update` to see it again.
- config: `cp /opt/data/config.yaml.before-chrome-migrate-<ts> /opt/data/config.yaml` (paste back any unrelated edits made since).
- Full image rollback: deploy the previous tag; the volume copies stay archived, so also restore them as above if you depend on their exact content.

## Caveats

- The retirement runs **before** the gateway starts; it never touches a running
  plugin directory, and it archives rather than deletes.
- `memory.provider` is resolved by `plugins/memory/find_provider_dir()`, which
  reads only `<bundled>/memory/<name>`, the user plugin dir and pip entry
  points. That is why `clawmem` lives one level deeper than the other two
  vendored plugins, and why `hermes plugins list` no longer lists it — use
  `hermes memory status`.
- `clawmem` local edits no longer survive a boot (they never really did — the old
  hook overwrote them on every start); park local changes in
  `plugins-retired/` or upstream them.
- The config migration is one-shot and only rewrites paths that still point under
  `$HERMES_HOME/home/.local/`. A custom `command`/`--executablePath` is left alone.
- `--userDataDir` is deliberately **not** migrated: the browser profile stays on
  the volume.

#!/usr/bin/env python3
"""Report drift between the skills vendored in this repo and the runtime copies.

The repo ships `skills/productivity/*` into the image (`COPY skills/ /opt/hermes/skills/`).
Those directories are authored locally first and copied here, so at every
component bump the two trees can disagree in either direction:

  * runtime newer      -> the image is stale; sync repo <- runtime
  * archived at runtime-> the image ships a skill the runtime curated away
  * repo-only file     -> the image is missing content that exists locally

Run it before cutting a release:

    python3 scripts/check_skill_drift.py                 # human readable
    python3 scripts/check_skill_drift.py --json          # machine readable
    python3 scripts/check_skill_drift.py --home /opt/data

Exit status: 0 when every repo skill matches its runtime counterpart (or the
runtime copy is intentionally absent), 1 when there is actionable drift.
`--strict` additionally fails on runtime copies that are absent, which is the
right gate when the runtime tree is guaranteed to exist.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import sys

SKIP_DIRS = {".git", "__pycache__", ".curator_backups"}


def walk_files(root: str) -> dict[str, str]:
    found: dict[str, str] = {}
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames[:] = sorted(d for d in dirnames if d not in SKIP_DIRS)
        for name in sorted(filenames):
            path = os.path.join(dirpath, name)
            if os.path.islink(path) or not os.path.isfile(path):
                continue
            with open(path, "rb") as fh:
                found[os.path.relpath(path, root)] = hashlib.sha256(fh.read()).hexdigest()
    return found


def compare(repo_dir: str, run_dir: str, archive_dir: str) -> dict:
    repo = walk_files(repo_dir)
    runtime = walk_files(run_dir) if os.path.isdir(run_dir) else {}
    state = "ok"
    if not os.path.isdir(run_dir):
        state = "archived" if os.path.isdir(archive_dir) else "absent"
    changed = sorted(k for k in repo.keys() & runtime.keys() if repo[k] != runtime[k])
    repo_only = sorted(repo.keys() - runtime.keys())
    runtime_only = sorted(runtime.keys() - repo.keys())
    if state == "ok":
        state = "drift" if (changed or repo_only) else "in-sync"
        if state == "in-sync" and runtime_only:
            state = "runtime-newer"
    return {
        "state": state,
        "repo_files": len(repo),
        "runtime_files": len(runtime),
        "changed": changed,
        "repo_only": repo_only,
        "runtime_only": runtime_only,
    }


def main() -> int:
    repo_root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--home", default=os.environ.get("HERMES_HOME", "/opt/data"),
                    help="runtime HERMES_HOME holding skills/ (default: $HERMES_HOME or /opt/data)")
    ap.add_argument("--repo", default=os.path.join(repo_root, "skills"),
                    help="repo skills tree (default: ./skills next to this script)")
    ap.add_argument("--json", action="store_true", help="emit JSON instead of a report")
    ap.add_argument("--strict", action="store_true", help="treat absent runtime copies as failures")
    args = ap.parse_args()

    runtime_skills = os.path.join(args.home, "skills")
    archive = os.path.join(runtime_skills, ".archive")

    results: dict[str, dict] = {}
    for category in sorted(os.listdir(args.repo)):
        cat_path = os.path.join(args.repo, category)
        if not os.path.isdir(cat_path):
            continue
        for name in sorted(os.listdir(cat_path)):
            skill_path = os.path.join(cat_path, name)
            if not os.path.isdir(skill_path):
                continue
            key = f"{category}/{name}"
            results[key] = compare(
                skill_path,
                os.path.join(runtime_skills, category, name),
                os.path.join(archive, name),
            )

    actionable = [
        k for k, v in results.items()
        if v["state"] in ("drift", "runtime-newer")
        or (args.strict and v["state"] == "absent")
    ]

    if args.json:
        print(json.dumps({"runtime_skills": runtime_skills, "skills": results,
                          "actionable": actionable}, indent=2, ensure_ascii=False))
        return 1 if actionable else 0

    print(f"repo skills : {args.repo}")
    print(f"runtime     : {runtime_skills}")
    print("")
    width = max(len(k) for k in results) if results else 0
    labels = {
        "in-sync": "in sync",
        "drift": "DRIFT (repo stale)",
        "runtime-newer": "RUNTIME NEWER (extra files locally)",
        "archived": "ARCHIVED at runtime",
        "absent": "absent at runtime",
    }
    for key, info in results.items():
        print(f"{key.ljust(width)}  {labels.get(info['state'], info['state'])}")
        for group, label in (("changed", "changed"), ("repo_only", "repo only"), ("runtime_only", "runtime only")):
            for rel in info[group][:10]:
                print(f"{' ' * (width + 2)}{label}: {rel}")
            if len(info[group]) > 10:
                print(f"{' ' * (width + 2)}{label}: ... {len(info[group]) - 10} more")
    print("")
    print("Legend: `archived` means the runtime curated the skill away while the image still")
    print("ships it (kept on purpose); `absent` means it was never installed on this host.")
    print("Neither fails the gate — only stale content in the repo does.")
    print("")
    if actionable:
        print("actionable drift:")
        for key in actionable:
            print(f"  - {key}: {labels.get(results[key]['state'], results[key]['state'])}")
        print("")
        print("Reminder: after syncing a skill, update README.md's bundled-skill list and any")
        print("doc that names the changed skill.")
        return 1
    print("no actionable drift")
    return 0


if __name__ == "__main__":
    sys.exit(main())

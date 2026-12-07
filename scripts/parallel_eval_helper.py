#!/usr/bin/env python3
"""Helper for parallel HW-IF-Bench evaluation: balanced case sharding, resume filtering, and result merging."""

from __future__ import annotations

import argparse
import json
import shutil
import sys
from collections import Counter
from datetime import datetime, timezone
from pathlib import Path
from typing import Any


def load_succeeded_keys(batch_dir: Path) -> set[tuple[str, str]]:
    """Collect all (group_id, variant_id) keys already marked succeeded in merged or shard results."""
    succeeded: set[tuple[str, str]] = set()
    candidates = [batch_dir / "results.jsonl"]
    shards_dir = batch_dir / "shards"
    if shards_dir.is_dir():
        candidates.extend(sorted(shards_dir.glob("*/results.jsonl")))
    for path in candidates:
        if not path.is_file():
            continue
        for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
            if not line.strip():
                continue
            try:
                row = json.loads(line)
            except json.JSONDecodeError:
                continue
            if row.get("status") == "succeeded" and row.get("group_id") and row.get("variant_id"):
                succeeded.add((str(row["group_id"]), str(row["variant_id"])))
    return succeeded


def cmd_plan(args: argparse.Namespace) -> int:
    groups_file = Path(args.groups_file).resolve(strict=True)
    batch_dir = Path(args.batch_dir).resolve()
    out_dir = Path(args.out_dir).resolve()
    out_dir.mkdir(parents=True, exist_ok=True)

    groups = json.loads(groups_file.read_text(encoding="utf-8-sig"))
    if not isinstance(groups, list) or not groups:
        raise ValueError("groups file must be a non-empty JSON list")

    wanted_groups = {g.strip() for g in args.groups.split(",") if g.strip()} if args.groups else None
    wanted_variants = {v.strip() for v in args.variants.split(",") if v.strip()} if args.variants else None

    if wanted_groups is not None:
        known_groups = {str(g["group_id"]) for g in groups}
        missing = sorted(wanted_groups - known_groups)
        if missing:
            raise ValueError(f"unknown group_id(s): {missing}")

    if wanted_variants is not None:
        known_variants = {str(v["variant_id"]) for g in groups for v in g.get("variants", [])}
        missing = sorted(wanted_variants - known_variants)
        if missing:
            raise ValueError(f"unknown variant_id(s): {missing}")

    succeeded = load_succeeded_keys(batch_dir) if args.resume else set()

    # Build ordered list of (group_dict_without_variants, variant_dict)
    # Round-robin across variants of each group so heavy groups (e.g. 97-file legal)
    # are evenly spread across different workers rather than piling on one worker.
    selected_groups = [
        g for g in groups if wanted_groups is None or str(g["group_id"]) in wanted_groups
    ]
    total_selected = 0
    skipped = 0
    pending_pairs: list[tuple[dict[str, Any], dict[str, Any]]] = []
    # Sort groups by attachment count desc first so heavy groups distribute evenly across workers
    selected_groups_sorted = sorted(
        selected_groups,
        key=lambda g: (-len(g.get("attached_files", [])), str(g["group_id"])),
    )
    for g in selected_groups_sorted:
        gid = str(g["group_id"])
        g_meta = {k: v for k, v in g.items() if k != "variants"}
        for v in g.get("variants", []):
            vid = str(v["variant_id"])
            if wanted_variants is not None and vid not in wanted_variants:
                continue
            total_selected += 1
            if (gid, vid) in succeeded:
                skipped += 1
                continue
            pending_pairs.append((g_meta, v))

    # Persist master benchmark_groups.json for score_seed_runs.py if not already present
    master_groups_dst = batch_dir / "benchmark_groups.json"
    if not master_groups_dst.exists():
        shutil.copy2(groups_file, master_groups_dst)

    workers = max(1, int(args.workers))
    active_workers = min(workers, len(pending_pairs))
    shard_files: list[dict[str, Any]] = []

    if active_workers > 0:
        buckets: list[list[tuple[dict[str, Any], dict[str, Any]]]] = [[] for _ in range(active_workers)]
        for idx, pair in enumerate(pending_pairs):
            buckets[idx % active_workers].append(pair)

        for w_idx, bucket in enumerate(buckets):
            # Re-group bucket entries by group_id preserving order
            grouped: dict[str, dict[str, Any]] = {}
            for g_meta, v in bucket:
                gid = str(g_meta["group_id"])
                if gid not in grouped:
                    grouped[gid] = {**g_meta, "variants": []}
                grouped[gid]["variants"].append(v)
            shard_groups = list(grouped.values())
            shard_path = out_dir / f"shard_w{w_idx}.json"
            shard_path.write_text(
                json.dumps(shard_groups, ensure_ascii=False, indent=2) + "\n",
                encoding="utf-8",
            )
            # Collect exact attachment subpaths under attached_files/ needed by this shard only
            att_roots: set[str] = set()
            for g_obj in shard_groups:
                for raw_path in g_obj.get("attached_files", []):
                    p = Path(str(raw_path))
                    parts = p.parts
                    if len(parts) >= 2 and parts[0] == "attached_files":
                        att_roots.add(parts[1])
            att_list = sorted(att_roots)
            att_list_path = out_dir / f"shard_w{w_idx}_attachments.txt"
            att_list_path.write_text(
                ("\n".join(att_list) + "\n") if att_list else "",
                encoding="utf-8",
            )
            shard_files.append(
                {
                    "worker_idx": w_idx,
                    "path": str(shard_path),
                    "attachments_list": str(att_list_path),
                    "attachment_dirs": att_list,
                    "cases": len(bucket),
                    "groups": len(shard_groups),
                }
            )

    manifest = {
        "total_selected": total_selected,
        "already_succeeded": skipped,
        "pending": len(pending_pairs),
        "requested_workers": workers,
        "active_workers": active_workers,
        "shards": shard_files,
    }
    (out_dir / "manifest.json").write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    print(json.dumps(manifest, ensure_ascii=False))
    return 0


def _read_jsonl(path: Path) -> list[dict[str, Any]]:
    rows: list[dict[str, Any]] = []
    if not path.is_file():
        return rows
    for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
        if not line.strip():
            continue
        try:
            rows.append(json.loads(line))
        except json.JSONDecodeError:
            continue
    return rows


def cmd_merge(args: argparse.Namespace) -> int:
    batch_dir = Path(args.batch_dir).resolve(strict=True)
    shards_dir = batch_dir / "shards"

    # Collect existing merged rows (if resuming) + all shard rows in chronological order
    all_rows: list[dict[str, Any]] = []
    existing_merged = batch_dir / "results.jsonl"
    if existing_merged.is_file():
        all_rows.extend(_read_jsonl(existing_merged))

    shard_run_dirs: list[Path] = []
    if shards_dir.is_dir():
        for d in sorted(shards_dir.iterdir()):
            if d.is_dir() and (d / "results.jsonl").is_file():
                shard_run_dirs.append(d)
                all_rows.extend(_read_jsonl(d / "results.jsonl"))

    # Choose best row per (group_id, variant_id): succeeded wins over non-succeeded;
    # among equal priority, later finished_at / later appearance wins.
    best_by_key: dict[tuple[str, str], tuple[int, str, int, dict[str, Any]]] = {}
    for seq, row in enumerate(all_rows):
        gid = row.get("group_id")
        vid = row.get("variant_id")
        if not gid or not vid:
            continue
        key = (str(gid), str(vid))
        prio = 1 if row.get("status") == "succeeded" else 0
        ts = str(row.get("finished_at") or row.get("started_at") or "")
        cand = (prio, ts, seq, row)
        prev = best_by_key.get(key)
        if prev is None or (cand[0], cand[1], cand[2]) >= (prev[0], prev[1], prev[2]):
            best_by_key[key] = cand

    merged_rows: list[dict[str, Any]] = []
    for (gid, vid), (_prio, _ts, _seq, row) in sorted(best_by_key.items()):
        dst_dir = batch_dir / gid / vid
        src_dir = Path(str(row.get("task_dir") or ""))
        if src_dir.is_dir() and src_dir.resolve() != dst_dir.resolve():
            dst_dir.parent.mkdir(parents=True, exist_ok=True)
            if dst_dir.exists():
                shutil.rmtree(dst_dir)
            shutil.copytree(src_dir, dst_dir)
        updated = dict(row)
        updated["task_dir"] = str(dst_dir)
        merged_rows.append(updated)

    # Atomic write merged results.jsonl
    tmp_results = batch_dir / ".results.jsonl.tmp"
    with tmp_results.open("w", encoding="utf-8", newline="\n") as fh:
        for row in merged_rows:
            fh.write(json.dumps(row, ensure_ascii=False) + "\n")
    tmp_results.replace(batch_dir / "results.jsonl")

    # Optionally clean up workspace-baseline inside finished shards to save disk space
    if args.cleanup_baselines:
        for d in shard_run_dirs:
            baseline_dir = d / "workspace-baseline"
            if baseline_dir.is_dir() and (d / "summary.json").is_file():
                try:
                    summ = json.loads((d / "summary.json").read_text(encoding="utf-8"))
                    if summ.get("fatal") is None:
                        shutil.rmtree(baseline_dir, ignore_errors=True)
                except Exception:
                    pass

    status_counts = Counter(r.get("status", "unknown") for r in merged_rows)
    succeeded_n = status_counts.get("succeeded", 0)
    failed_n = len(merged_rows) - succeeded_n
    summary = {
        "status": "succeeded" if failed_n == 0 and len(merged_rows) > 0 else "failed",
        "total_recorded": len(merged_rows),
        "succeeded": succeeded_n,
        "failed": failed_n,
        "status_counts": dict(status_counts),
        "shards_merged": len(shard_run_dirs),
        "merged_at": datetime.now(timezone.utc).isoformat(),
    }
    (batch_dir / "summary.json").write_text(
        json.dumps(summary, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    print(json.dumps(summary, ensure_ascii=False))
    return 0 if failed_n == 0 else 1


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="cmd", required=True)

    p_plan = sub.add_parser("plan", help="Shard remaining cases across N workers")
    p_plan.add_argument("--groups-file", required=True)
    p_plan.add_argument("--batch-dir", required=True)
    p_plan.add_argument("--out-dir", required=True)
    p_plan.add_argument("--workers", type=int, required=True)
    p_plan.add_argument("--groups", default="")
    p_plan.add_argument("--variants", default="")
    p_plan.add_argument("--resume", action="store_true")
    p_plan.set_defaults(func=cmd_plan)

    p_merge = sub.add_parser("merge", help="Merge shard results into unified batch directory")
    p_merge.add_argument("--batch-dir", required=True)
    p_merge.add_argument("--cleanup-baselines", action="store_true")
    p_merge.set_defaults(func=cmd_merge)

    args = parser.parse_args()
    return args.func(args)


if __name__ == "__main__":
    sys.exit(main())

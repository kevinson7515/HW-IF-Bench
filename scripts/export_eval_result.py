#!/usr/bin/env python3
"""Export lightweight, path-sanitized evaluation results into results/<release>/<model_id>/.

Only copies the 3 core scoring artifacts (eval_summary.json, eval_summary.md, eval_details.csv)
and writes a structured meta.json, avoiding large trajectory archives and local judge caches.
"""

from __future__ import annotations

import argparse
import datetime as dt
import json
import re
import shutil
import subprocess
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
REQUIRED_FILES = ("eval_summary.json", "eval_summary.md", "eval_details.csv")
MODEL_ID_RE = re.compile(r"^[A-Za-z0-9][A-Za-z0-9._-]{0,127}$")
SUSPICIOUS_PATTERNS = (
    ("host_path", re.compile(r"(?:/mnt/home/|/home/[A-Za-z0-9._-]+/|/Users/[A-Za-z0-9._-]+/)")),
    ("api_key", re.compile(r"\bsk-[A-Za-z0-9_-]{16,}\b")),
)


def _git_short_head() -> str:
    try:
        out = subprocess.check_output(
            ["git", "rev-parse", "--short", "HEAD"],
            cwd=str(REPO_ROOT),
            stderr=subprocess.DEVNULL,
            text=True,
        )
        return out.strip()
    except Exception:
        return "unknown"


def _to_repo_relative(path_str: str) -> str:
    if not path_str:
        return path_str
    raw = str(path_str).strip()
    try:
        rel = Path(raw).resolve().relative_to(REPO_ROOT.resolve())
        return rel.as_posix()
    except Exception:
        pass
    # Fallback: strip anything before known repo-top directories
    for marker in ("dsh-runs/", "benchmark/", "results/", "docs/", "seed_pipeline/"):
        idx = raw.find(marker)
        if idx != -1:
            return raw[idx:]
    return Path(raw).name


def _resolve_scoring_dir(run_dir: Path) -> tuple[Path, str]:
    if (run_dir / "eval_summary.json").is_file():
        batch_id = run_dir.parent.name if run_dir.name == "scoring_report" else run_dir.name
        return run_dir, batch_id
    candidate = run_dir / "scoring_report"
    if (candidate / "eval_summary.json").is_file():
        return candidate, run_dir.name
    raise FileNotFoundError(
        f"Cannot find eval_summary.json in {run_dir} or {candidate}. "
        "Please run seed_pipeline/score_seed_runs.py first."
    )


def _sanitize_summary_md(text: str, raw_run_dir: str, rel_run_dir: str) -> str:
    if raw_run_dir:
        text = text.replace(raw_run_dir, rel_run_dir)
    repo_prefix = str(REPO_ROOT.resolve()) + "/"
    text = text.replace(repo_prefix, "")
    return text


def _scan_text_warnings(path: Path) -> list[str]:
    content = path.read_text(encoding="utf-8", errors="replace")
    warnings: list[str] = []
    for label, pattern in SUSPICIOUS_PATTERNS:
        m = pattern.search(content)
        if m:
            warnings.append(f"{path.name}: matched {label} ({m.group(0)!r})")
    return warnings


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Export lightweight HW-IF-Bench scoring reports for incremental Git sync."
    )
    parser.add_argument(
        "--run-dir",
        required=True,
        help="Path to dsh-runs/<batch_id> (or its scoring_report subdirectory).",
    )
    parser.add_argument(
        "--model-id",
        required=True,
        help="Exact model ID (e.g., deepseek-v4.1-flash-1017, openPangu-v22-s2-pro, glm-5.3-flash).",
    )
    parser.add_argument(
        "--release",
        default="v2_1_588",
        help="Benchmark release subdirectory under results/ (default: v2_1_588).",
    )
    parser.add_argument(
        "--harness",
        default="dsh",
        help="Agent harness identifier (default: dsh).",
    )
    parser.add_argument(
        "--judge-model",
        default="deepseek-v4-pro",
        help="Judge model used for TC / Thinking evaluation (default: deepseek-v4-pro).",
    )
    parser.add_argument(
        "--tc-ground-truth",
        default="benchmark/tc_ground_truth_98.jsonl",
        help="Ground-truth reference file used during TC judging (default: benchmark/tc_ground_truth_98.jsonl).",
    )
    parser.add_argument(
        "--notes",
        default="",
        help="Optional free-text notes recorded in meta.json.",
    )
    args = parser.parse_args()

    if not MODEL_ID_RE.match(args.model_id):
        print(
            f"[export][ERROR] Invalid --model-id {args.model_id!r}. "
            "Use exact model ID containing only [A-Za-z0-9._-].",
            file=sys.stderr,
        )
        return 2

    run_dir = Path(args.run_dir).expanduser()
    if not run_dir.is_absolute():
        run_dir = (REPO_ROOT / run_dir).resolve()

    scoring_dir, batch_id = _resolve_scoring_dir(run_dir)
    for fname in REQUIRED_FILES:
        if not (scoring_dir / fname).is_file():
            print(f"[export][ERROR] Missing required file: {scoring_dir / fname}", file=sys.stderr)
            return 2

    out_dir = REPO_ROOT / "results" / args.release / args.model_id
    out_dir.mkdir(parents=True, exist_ok=True)

    # 1. Load & sanitize eval_summary.json
    summary = json.loads((scoring_dir / "eval_summary.json").read_text(encoding="utf-8"))
    raw_run_dir = str(summary.get("run_dir", ""))
    rel_run_dir = _to_repo_relative(raw_run_dir) if raw_run_dir else f"dsh-runs/{batch_id}"
    summary["run_dir"] = rel_run_dir
    if "groups_path" in summary:
        summary["groups_path"] = _to_repo_relative(str(summary["groups_path"]))

    summary_json_out = out_dir / "eval_summary.json"
    summary_json_out.write_text(
        json.dumps(summary, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )

    # 2. Sanitize eval_summary.md
    md_text = (scoring_dir / "eval_summary.md").read_text(encoding="utf-8")
    md_text = _sanitize_summary_md(md_text, raw_run_dir, rel_run_dir)
    summary_md_out = out_dir / "eval_summary.md"
    summary_md_out.write_text(md_text, encoding="utf-8")

    # 3. Copy eval_details.csv
    details_csv_out = out_dir / "eval_details.csv"
    shutil.copy2(scoring_dir / "eval_details.csv", details_csv_out)

    # 4. Write meta.json
    meta = {
        "model_id": args.model_id,
        "release": args.release,
        "harness": args.harness,
        "batch_id": batch_id,
        "groups_path": summary.get("groups_path", ""),
        "judge_model": args.judge_model,
        "tc_ground_truth": args.tc_ground_truth,
        "scored_at": summary.get("scored_at", ""),
        "exported_at": dt.datetime.now(dt.timezone.utc).isoformat(),
        "git_commit": _git_short_head(),
        "overall": summary.get("overall", {}),
        "run_status_counts": summary.get("run_status_counts", {}),
    }
    if args.notes:
        meta["notes"] = args.notes

    meta_out = out_dir / "meta.json"
    meta_out.write_text(
        json.dumps(meta, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )

    # 5. Hygiene check
    warnings: list[str] = []
    for p in (summary_json_out, summary_md_out, details_csv_out, meta_out):
        warnings.extend(_scan_text_warnings(p))

    total_kb = sum(p.stat().st_size for p in (summary_json_out, summary_md_out, details_csv_out, meta_out)) / 1024
    rel_out = out_dir.relative_to(REPO_ROOT).as_posix()
    print(f"[export] Exported {args.model_id} -> {rel_out}/ ({total_kb:.1f} KB)")
    if warnings:
        print("[export][WARN] Potential sensitive/local strings detected:")
        for w in warnings:
            print(f"  - {w}")
    else:
        print("[export] Hygiene check: PASS (no host paths or key patterns detected)")
    print(f"[export] Next: git add {rel_out} && git commit -m \"results({args.release}): add {args.model_id}\" && git push origin main")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())


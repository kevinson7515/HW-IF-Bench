#!/usr/bin/env bash
# 多工作区并行评测启动器（在单机上以 N 路隔离 worker 并行跑 HW-IF-Bench V2.1，支持断点续跑与自动合并出分）
#
# 原理：
#   - 在 dsh-runs/.workers/w0..w(N-1) 为每个 worker 准备隔离的 deepseek-harness 副本（共享只读 node_modules 软链，
#     各自独立 attached_files / DSH_HOME / DSH_LOCK_ROOT，彻底避免工作区 diff 串台与 flock 互锁）。
#   - 按 (group_id, variant_id) 轮询切片，把重型题（如 97 附件法律题）的 S1..S6 均匀打散到不同 worker。
#   - 全部跑完（或 Ctrl+C 中断）后自动合并成标准 dsh-runs/<batch_id>/ 目录并自动运行确定性 IF 评分。
#
# 常用启动方式：
#   1. 静态预检（验证 worker 隔离工作区、配置和数据集，0 费用）：
#      bash scripts/run_seed_eval_parallel.sh --mode smoke --model pangu505b --workers 2 --check-only
#
#   2. 1 题 6 变体并行冒烟（6 路并发同时跑 S1..S6，约 1~3 分钟）：
#      bash scripts/run_seed_eval_parallel.sh --mode smoke --model pangu505b --workers 6
#
#   3. 6 题 / 10 题高难挑战集并行评测（推荐 6~8 并发，稳压 16 并发上限）：
#      bash scripts/run_seed_eval_parallel.sh --mode pilot --model pangu505b --workers 6 --groups "$HARD6"
#      bash scripts/run_seed_eval_parallel.sh --mode pilot --model pangu505b --workers 8 --groups "$HARD10"
#
#   4. 全量 98 题 588 条并行评测（同样支持 --resume <batch_id> 断点续跑，且续跑时可自由调整 --workers）：
#      bash scripts/run_seed_eval_parallel.sh --mode full --model pangu505b --workers 8
#      bash scripts/run_seed_eval_parallel.sh --mode full --model pangu505b --workers 8 --resume <batch_id>

set -Eeuo pipefail

BENCH_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
DSH_DIR="$BENCH_ROOT/deepseek-harness"
HELPER_PY="$BENCH_ROOT/scripts/parallel_eval_helper.py"
DEFAULT_GROUPS="$BENCH_ROOT/benchmark/releases/hw_if_bench_v2_1_588/benchmark_groups_v2_1_588.json"

MODE="smoke"
MODEL="pangu505b"
WORKERS="6"
GROUPS_FILE="$DEFAULT_GROUPS"
CUSTOM_GROUPS=""
CUSTOM_VARIANTS=""
RESUME_BATCH=""
CASE_TIMEOUT="1800"
CHECK_ONLY="0"
AUTO_SCORE="1"
WITH_TC_JUDGE="0"
WITH_THINKING_JUDGE="0"
JUDGE_MODEL=""
JUDGE_WORKERS="12"
KEEP_BASELINES="0"
CONTEXT_WINDOW=""
MAX_TOKENS=""
STAGGER_SECONDS="2"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --mode)                MODE="$2"; shift 2 ;;
    --model)               MODEL="$2"; shift 2 ;;
    --workers|-j)          WORKERS="$2"; shift 2 ;;
    --groups-file)         GROUPS_FILE="$2"; shift 2 ;;
    --groups)              CUSTOM_GROUPS="$2"; shift 2 ;;
    --variants)            CUSTOM_VARIANTS="$2"; shift 2 ;;
    --resume)              RESUME_BATCH="$2"; shift 2 ;;
    --timeout)             CASE_TIMEOUT="$2"; shift 2 ;;
    --context-window)      CONTEXT_WINDOW="$2"; shift 2 ;;
    --max-tokens)          MAX_TOKENS="$2"; shift 2 ;;
    --stagger)             STAGGER_SECONDS="$2"; shift 2 ;;
    --check-only)          CHECK_ONLY="1"; shift ;;
    --no-score)            AUTO_SCORE="0"; shift ;;
    --with-tc-judge)       WITH_TC_JUDGE="1"; shift ;;
    --with-thinking-judge) WITH_THINKING_JUDGE="1"; shift ;;
    --judge-model)         JUDGE_MODEL="$2"; shift 2 ;;
    --judge-workers)       JUDGE_WORKERS="$2"; shift 2 ;;
    --keep-baselines)      KEEP_BASELINES="1"; shift ;;
    *) echo "ERROR: 未知参数 $1" >&2; exit 1 ;;
  esac
done

if ! [[ "$WORKERS" =~ ^[1-9][0-9]*$ ]]; then
  echo "ERROR: --workers 必须是正整数：$WORKERS" >&2
  exit 1
fi
if ! [[ "$STAGGER_SECONDS" =~ ^[0-9]+$ ]]; then
  echo "ERROR: --stagger 必须是非负整数秒：$STAGGER_SECONDS" >&2
  exit 1
fi
if [[ -n "$CONTEXT_WINDOW" ]]; then
  if ! [[ "$CONTEXT_WINDOW" =~ ^[1-9][0-9]*$ ]]; then
    echo "ERROR: --context-window 必须是正整数：$CONTEXT_WINDOW" >&2
    exit 1
  fi
  export DSH_MODEL_CONTEXT_WINDOW="$CONTEXT_WINDOW"
fi
if [[ -n "$MAX_TOKENS" ]]; then
  if ! [[ "$MAX_TOKENS" =~ ^[1-9][0-9]*$ ]]; then
    echo "ERROR: --max-tokens 必须是正整数：$MAX_TOKENS" >&2
    exit 1
  fi
  export DSH_MODEL_MAX_TOKENS="$MAX_TOKENS"
fi
if (( WORKERS > 20 )); then
  echo "[parallel] WARNING: --workers=$WORKERS 大于 20，可能触发模型网关或 E2B 并发沙箱上限（Hobby 账号通常 20），建议单 Key 12~16。" >&2
fi

if [[ -z "$GROUPS_FILE" || ! -f "$GROUPS_FILE" ]]; then
  echo "ERROR: 找不到 benchmark_groups JSON 文件：$GROUPS_FILE" >&2
  exit 1
fi
GROUPS_FILE="$(readlink -f -- "$GROUPS_FILE")"

# 加载本地环境变量（网关、Key、直连配置）
if [[ -f "$BENCH_ROOT/scripts/env.local.sh" ]]; then
  # shellcheck source=/dev/null
  source "$BENCH_ROOT/scripts/env.local.sh"
fi

# 1. 校验统一附件源目录存在（每个 worker 后续仅精准同步本分片所需的 task_* 附件，避免跨题污染）
ATTACH_SRC="$BENCH_ROOT/benchmark/attached_files"
if [[ ! -d "$ATTACH_SRC" ]]; then
  echo "ERROR: 找不到附件目录：$ATTACH_SRC" >&2
  exit 1
fi

# 2. 按模型选择 provider、patch 与默认密钥路径
case "$MODEL" in
  v4.1-flash|deepseek-v4.1-flash-1017)
    MODEL_TAG="v41flash"
    export DSH_MODEL_PROVIDER="company-deepseek"
    export DSH_PATCH_FILE="$BENCH_ROOT/dsh-config/deepseek-v4.1-flash-1017.patch.yml"
    DEFAULT_KEY_FILE="$BENCH_ROOT/.secrets/deepseek-api-key"
    ;;
  v4-pro|deepseek-v4-pro)
    MODEL_TAG="v4pro"
    export DSH_MODEL_PROVIDER="company-deepseek"
    export DSH_PATCH_FILE="$BENCH_ROOT/dsh-config/deepseek.patch.yml"
    DEFAULT_KEY_FILE="$BENCH_ROOT/.secrets/deepseek-api-key"
    ;;
  glm-5.3|glm)
    MODEL_TAG="glm53"
    export DSH_MODEL_PROVIDER="company-glm"
    export DSH_PATCH_FILE="$BENCH_ROOT/dsh-config/glm.patch.yml"
    DEFAULT_KEY_FILE="$BENCH_ROOT/.secrets/glm-api-key"
    GATEWAY_SHARED_FALLBACK="1"
    ;;
  glm-5.3-flash|glm-flash)
    MODEL_TAG="glm53flash"
    export DSH_MODEL_PROVIDER="company-glm"
    export DSH_PATCH_FILE="$BENCH_ROOT/dsh-config/glm-5.3-flash.patch.yml"
    DEFAULT_KEY_FILE="$BENCH_ROOT/.secrets/glm-api-key"
    GATEWAY_SHARED_FALLBACK="1"
    ;;
  qwen3.8-flash|qwen)
    MODEL_TAG="qwen38flash"
    export DSH_MODEL_PROVIDER="company-qwen"
    export DSH_PATCH_FILE="$BENCH_ROOT/dsh-config/qwen3.8-flash.patch.yml"
    DEFAULT_KEY_FILE="$BENCH_ROOT/.secrets/qwen-api-key"
    GATEWAY_SHARED_FALLBACK="1"
    ;;
  minimax-m3|MiniMax-M3|minimax)
    MODEL_TAG="minimaxm3"
    export DSH_MODEL_PROVIDER="company-minimax"
    export DSH_PATCH_FILE="$BENCH_ROOT/dsh-config/minimax-m3.patch.yml"
    DEFAULT_KEY_FILE="$BENCH_ROOT/.secrets/minimax-api-key"
    GATEWAY_SHARED_FALLBACK="1"
    ;;
  pangu-v21|openPangu-v21-pro|pangu)
    MODEL_TAG="panguv21"
    export DSH_MODEL_PROVIDER="pangu"
    export DSH_PATCH_FILE="$BENCH_ROOT/dsh-config/pangu.patch.yml"
    DEFAULT_KEY_FILE="$BENCH_ROOT/.secrets/pangu-api-key"
    ;;
  pangu92b|pangu92b_wandr)
    MODEL_TAG="pangu92b"
    export DSH_MODEL_PROVIDER="pangu92b"
    export DSH_PATCH_FILE="$BENCH_ROOT/dsh-config/pangu92b.patch.yml"
    DEFAULT_KEY_FILE="$BENCH_ROOT/.secrets/pangu92b-api-key.yml"
    ;;
  pangu505b-agent1|pangu505b|505BV22-B001-llt1029-stage1-24556-Agent1)
    MODEL_TAG="pangu505b_agent1"
    export DSH_MODEL_PROVIDER="pangu92b"
    export DSH_PATCH_FILE="$BENCH_ROOT/dsh-config/pangu505b-agent1.patch.yml"
    DEFAULT_KEY_FILE="$BENCH_ROOT/.secrets/pangu505b-api-key.yml"
    ;;
  pangu-v22-s2|pangu-v22-s2-pro|openPangu-v22-s2-pro)
    MODEL_TAG="pangu_v22_s2_pro"
    export DSH_MODEL_PROVIDER="pangu92b"
    export PANGU92B_BASE_URL="${PANGU_V22_S2_BASE_URL:-http://101.245.71.190:9080/v1}"
    export DSH_PATCH_FILE="$BENCH_ROOT/dsh-config/pangu-v22-s2-pro.patch.yml"
    DEFAULT_KEY_FILE="$BENCH_ROOT/.secrets/pangu-v22-s2-pro-api-key.yml"
    ;;
  *)
    echo "ERROR: 不支持的 --model=$MODEL（可选：v4.1-flash | v4-pro | glm-5.3 | glm-5.3-flash | qwen3.8-flash | MiniMax-M3 | pangu-v21 | pangu92b | pangu505b | pangu-v22-s2）" >&2
    exit 1
    ;;
esac

# 若同网关模型未单独建 .secrets/<model>-api-key，自动回退到共享网关密钥文件（若存在）
if [[ "${GATEWAY_SHARED_FALLBACK:-0}" == "1" && -z "${DSH_API_KEY_FILE:-}" && ! -f "$DEFAULT_KEY_FILE" ]]; then
  if [[ -f "$BENCH_ROOT/.secrets/gateway-api-key" ]]; then
    DEFAULT_KEY_FILE="$BENCH_ROOT/.secrets/gateway-api-key"
  elif [[ -f "$BENCH_ROOT/.secrets/deepseek-api-key" ]]; then
    DEFAULT_KEY_FILE="$BENCH_ROOT/.secrets/deepseek-api-key"
  fi
fi

# 3. 选择目标题组
SELECTED_GROUPS=""
if [[ -n "$CUSTOM_GROUPS" ]]; then
  SELECTED_GROUPS="$CUSTOM_GROUPS"
elif [[ "$MODE" == "smoke" ]]; then
  SELECTED_GROUPS="G-customer-airline-000"
elif [[ "$MODE" == "pilot" ]]; then
  SELECTED_GROUPS="G-coding-astropy-12891,G-legal-cb100-001,G-finance-3m-2019-2021-cfo-net-income,G-customer-airline-000,G-search-candidate-001,G-travel-chinatravel-002,G-travel-chinatravel-003,G-edu-browsecomp-003,G-culture-deepsearchqa-002,G-openweb-dsqa-386"
elif [[ "$MODE" == "full" ]]; then
  SELECTED_GROUPS=""
else
  echo "ERROR: 不支持的 --mode=$MODE（可选：smoke | pilot | full）" >&2
  exit 1
fi

# 4. 通用 DSH 环境变量
export DSH_HTTP_PROXY="${DSH_HTTP_PROXY-}"
export NODE_OPTIONS="--dns-result-order=ipv4first ${NODE_OPTIONS:-}"
export DSH_INSIDE_CONTAINER=1
export WORK="${WORK:-$HOME}"
export DSH_RUN_ROOT="${DSH_RUN_ROOT:-$BENCH_ROOT/dsh-runs}"

if [[ -z "${DSH_CONDA_ENV:-}" ]]; then
  if [[ -d "$HOME/.conda/envs/dsh" ]]; then
    DSH_CONDA_ENV="$HOME/.conda/envs/dsh"
  else
    DSH_CONDA_ENV="$HOME/anaconda3/envs/dsh"
  fi
fi
export DSH_CONDA_ENV
DSH_PYTHON="$DSH_CONDA_ENV/bin/python"

export DSH_BATCH_MODE="benchmark"
export DSH_SIM_USER="${DSH_SIM_USER:-0}"
export DSH_APPLY_VARIANT_PROMPT="1"
export DSH_APPLY_USER_QUERY_APPEND="1"
export DSH_BENCHMARK_CASE_TIMEOUT_SECONDS="$CASE_TIMEOUT"
export DSH_API_KEY_FILE="${DSH_API_KEY_FILE:-$DEFAULT_KEY_FILE}"
export DSH_VISION_API_KEY_FILE="${DSH_VISION_API_KEY_FILE:-$BENCH_ROOT/.secrets/deepseek-api-key}"
export DSH_SERPER_API_KEY_FILE="${DSH_SERPER_API_KEY_FILE:-$BENCH_ROOT/.secrets/serper-api-key}"
export DSH_E2B_API_KEY_FILE="${DSH_E2B_API_KEY_FILE:-$BENCH_ROOT/.secrets/e2b-api-key}"

# 5. 确定批次目录与轮次（每次 --resume 自动开启新 round，天然兼容变更 --workers）
if [[ -n "$RESUME_BATCH" ]]; then
  BATCH_ID="$RESUME_BATCH"
  IS_RESUME="1"
else
  BATCH_ID="eval_${MODE}_${MODEL_TAG}_p${WORKERS}_$(date '+%Y%m%d-%H%M%S')"
  IS_RESUME="0"
fi
BATCH_DIR="$DSH_RUN_ROOT/$BATCH_ID"
mkdir -p "$BATCH_DIR/shards" "$BATCH_DIR/logs"

ROUND_NUM=1
while [[ -d "$BATCH_DIR/shard_inputs/r${ROUND_NUM}" ]]; do
  ROUND_NUM=$((ROUND_NUM + 1))
done
ROUND_TAG="r${ROUND_NUM}"
ROUND_INPUT_DIR="$BATCH_DIR/shard_inputs/$ROUND_TAG"

# 6. 规划分片（自动过滤已 succeeded 的条目）
PLAN_ARGS=(
  plan
  --groups-file "$GROUPS_FILE"
  --batch-dir "$BATCH_DIR"
  --out-dir "$ROUND_INPUT_DIR"
  --workers "$WORKERS"
)
if [[ -n "$SELECTED_GROUPS" ]]; then
  PLAN_ARGS+=(--groups "$SELECTED_GROUPS")
fi
if [[ -n "$CUSTOM_VARIANTS" ]]; then
  PLAN_ARGS+=(--variants "$CUSTOM_VARIANTS")
fi
if [[ "$IS_RESUME" == "1" ]]; then
  PLAN_ARGS+=(--resume)
fi

PLAN_JSON="$(python3 "$HELPER_PY" "${PLAN_ARGS[@]}")"
ACTIVE_WORKERS="$(python3 -c 'import json,sys; print(json.loads(sys.argv[1])["active_workers"])' "$PLAN_JSON")"
PENDING_CASES="$(python3 -c 'import json,sys; print(json.loads(sys.argv[1])["pending"])' "$PLAN_JSON")"
ALREADY_OK="$(python3 -c 'import json,sys; print(json.loads(sys.argv[1])["already_succeeded"])' "$PLAN_JSON")"
TOTAL_SEL="$(python3 -c 'import json,sys; print(json.loads(sys.argv[1])["total_selected"])' "$PLAN_JSON")"

echo "[parallel] 批次：$BATCH_ID（round=$ROUND_TAG | model=$MODEL | provider=$DSH_MODEL_PROVIDER）"
echo "[parallel] 用例统计：总选中=$TOTAL_SEL | 已成功跳过=$ALREADY_OK | 本轮待跑=$PENDING_CASES | 启用并发=$ACTIVE_WORKERS"
echo "[parallel] 输出目录：$BATCH_DIR"

if [[ "$PENDING_CASES" == "0" ]]; then
  echo "[parallel] 所有选中变体均已 succeeded，无需重跑。直接合并并刷新报表..."
  python3 "$HELPER_PY" merge --batch-dir "$BATCH_DIR" --cleanup-baselines || true
  if [[ "$AUTO_SCORE" == "1" && -f "$BATCH_DIR/results.jsonl" ]]; then
    SCORE_ARGS=(--run-dir "$BATCH_DIR" --groups "$GROUPS_FILE" --judge-workers "$JUDGE_WORKERS")
    [[ "$WITH_TC_JUDGE" == "1" ]] && SCORE_ARGS+=(--with-tc-judge)
    [[ "$WITH_THINKING_JUDGE" == "1" ]] && SCORE_ARGS+=(--with-thinking-judge)
    [[ -n "$JUDGE_MODEL" ]] && SCORE_ARGS+=(--judge-model "$JUDGE_MODEL")
    python3 "$BENCH_ROOT/seed_pipeline/score_seed_runs.py" "${SCORE_ARGS[@]}" || true
  fi
  exit 0
fi

# 7. 准备隔离工作区（复用 dsh-runs/_workers/w0..w(N-1)，共享只读 node_modules 软链，
#    排除无关测试/文档/旧 query 干扰文件，且每个 worker 仅精准放入本分片用到的 task_* 附件）
WORKERS_ROOT="${DSH_WORKERS_ROOT:-$DSH_RUN_ROOT/_workers}"
mkdir -p "$WORKERS_ROOT"

echo "[parallel] 同步 $ACTIVE_WORKERS 个隔离 worker 工作区至 $WORKERS_ROOT（按分片精准隔离附件）..."
SYNC_PIDS=()
for (( i=0; i<ACTIVE_WORKERS; i++ )); do
  (
    W_REPO="$WORKERS_ROOT/w${i}"
    W_HOME="$WORKERS_ROOT/w${i}_home"
    W_LOCKS="$WORKERS_ROOT/w${i}_locks"
    ATT_LIST_FILE="$ROUND_INPUT_DIR/shard_w${i}_attachments.txt"
    mkdir -p "$W_REPO" "$W_HOME" "$W_LOCKS"
    chmod 700 "$W_LOCKS"
    # 若上次某 worker 意外残留 pending journal，清理以便重新同步干净工作区
    shopt -s nullglob
    for jf in "$W_LOCKS"/*.benchmark-pending.json; do
      echo "[parallel][w${i}] 检测到残留 journal ($jf)，已自动清理以便重新同步工作区" >&2
      rm -f "$jf"
    done
    shopt -u nullglob
    rsync -a --delete --delete-excluded \
      --filter='P /node_modules' \
      --exclude='/.git' \
      --exclude='/node_modules' \
      --exclude='/attached_files' \
      --exclude='/snapshots' \
      --exclude='/.agents' \
      --exclude='/docs' \
      --exclude='/benchmarks' \
      --exclude='/website' \
      --exclude='/user_query*.jsonl' \
      --exclude='/scripts/benchmark.README*.md' \
      "$DSH_DIR/" "$W_REPO/"
    ln -sfn "$DSH_DIR/node_modules" "$W_REPO/node_modules"
    # 精准隔离附件：只保留本 worker 分片用到的 attached_files/<task_X>
    rm -rf "$W_REPO/attached_files"
    mkdir -p "$W_REPO/attached_files"
    if [[ -f "$ATT_LIST_FILE" ]]; then
      while IFS= read -r att_entry; do
        [[ -z "$att_entry" ]] && continue
        if [[ -d "$ATTACH_SRC/$att_entry" ]]; then
          rsync -a "$ATTACH_SRC/$att_entry/" "$W_REPO/attached_files/$att_entry/"
        elif [[ -f "$ATTACH_SRC/$att_entry" ]]; then
          cp -a "$ATTACH_SRC/$att_entry" "$W_REPO/attached_files/$att_entry"
        else
          echo "ERROR: [w${i}] 缺少附件源：$ATTACH_SRC/$att_entry" >&2
          exit 1
        fi
      done < "$ATT_LIST_FILE"
    fi
  ) &
  SYNC_PIDS+=($!)
done
for pid in "${SYNC_PIDS[@]}"; do
  wait "$pid"
done
echo "[parallel] $ACTIVE_WORKERS 个隔离工作区准备完成！"

# 8. 静态预检（在全部隔离工作区校验 shard schema 与精准附件路径完整）
echo "[parallel] 在隔离工作区执行静态校验..."
for (( i=0; i<ACTIVE_WORKERS; i++ )); do
  (cd "$WORKERS_ROOT/w${i}" && "$DSH_PYTHON" "$WORKERS_ROOT/w${i}/scripts/run-benchmark.py" --check "$ROUND_INPUT_DIR/shard_w${i}.json" >/dev/null)
done
echo "[parallel] 全部 $ACTIVE_WORKERS 个分片静态校验 PASS！"

if [[ "$CHECK_ONLY" == "1" ]]; then
  echo "[parallel] --check-only 模式完成，未启动真实推理。"
  exit 0
fi

# 9. 并行启动全部 worker，并支持 Ctrl+C 优雅中断与部分结果合并
WORKER_PIDS=()
INTERRUPTED="0"

cleanup_workers() {
  INTERRUPTED="1"
  echo "" >&2
  echo "[parallel] 收到中断信号，正在向 ${#WORKER_PIDS[@]} 个 worker 发送 SIGTERM 以优雅还原工作区..." >&2
  for pid in "${WORKER_PIDS[@]}"; do
    if kill -0 "$pid" 2>/dev/null; then
      kill -TERM "$pid" 2>/dev/null || true
    fi
  done
}
trap cleanup_workers INT TERM

for (( i=0; i<ACTIVE_WORKERS; i++ )); do
  SHARD_FILE="$ROUND_INPUT_DIR/shard_w${i}.json"
  SHARD_ID="${ROUND_TAG}_w${i}"
  W_REPO="$WORKERS_ROOT/w${i}"
  W_HOME="$WORKERS_ROOT/w${i}_home"
  W_LOCKS="$WORKERS_ROOT/w${i}_locks"
  W_TMP="$WORKERS_ROOT/w${i}_tmp"
  mkdir -p "$W_TMP"
  W_LOG="$BATCH_DIR/logs/${SHARD_ID}.log"
  CASES_N="$(python3 -c 'import json,sys; print(json.loads(sys.argv[1])["shards"][int(sys.argv[2])]["cases"])' "$PLAN_JSON" "$i")"

  echo "[parallel] 启动 worker w${i}：${CASES_N} 条变体 | 日志：$W_LOG"
  (
    export DSH_REPO_ROOT="$W_REPO"
    export DSH_SCRIPT_PATH="$W_REPO/run.sh"
    export DSH_TOOLS_PATCH_FILE="$W_REPO/batch-tools.patch.yml"
    export DSH_HOME="$W_HOME"
    export DSH_LOCK_ROOT="$W_LOCKS"
    export TMPDIR="$W_TMP"
    export DSH_RUN_ROOT="$BATCH_DIR/shards"
    export DSH_BATCH_ID="$SHARD_ID"
    export DSH_BENCHMARK_RESUME="0"
    export DSH_BENCHMARK_FAST_BASELINE="${DSH_BENCHMARK_FAST_BASELINE:-1}"
    unset DSH_BENCHMARK_GROUPS DSH_BENCHMARK_VARIANTS DSH_BENCHMARK_LIMIT || true
    cd "$W_REPO"
    exec bash "$W_REPO/run.sh" "$SHARD_FILE"
  ) > "$W_LOG" 2>&1 &
  WORKER_PIDS+=($!)
  if (( STAGGER_SECONDS > 0 && i + 1 < ACTIVE_WORKERS )); then
    sleep "$STAGGER_SECONDS"
  fi
done

echo "[parallel] 全部 $ACTIVE_WORKERS 个 worker 已并行运行中！实时监控进度可执行："
echo "  watch -n 10 \"grep -h '\\[benchmark\\].*\\(succeeded\\|failed\\|timeout\\)' $BATCH_DIR/logs/${ROUND_TAG}_w*.log | tail -n 20\""

ANY_FAIL="0"
for (( i=0; i<ACTIVE_WORKERS; i++ )); do
  pid="${WORKER_PIDS[$i]}"
  set +e
  wait "$pid"
  rc=$?
  set -e
  if [[ "$rc" != "0" ]]; then
    ANY_FAIL="1"
    echo "[parallel] worker w${i} 结束（exit=$rc），详见 $BATCH_DIR/logs/${ROUND_TAG}_w${i}.log"
  else
    echo "[parallel] worker w${i} 全部成功完成！"
  fi
done

# 10. 合并所有分片结果到统一批次目录，并自动运行确定性 IF 评分
echo "[parallel] 正在合并各 worker 结果至 $BATCH_DIR ..."
MERGE_ARGS=(merge --batch-dir "$BATCH_DIR")
if [[ "$KEEP_BASELINES" != "1" ]]; then
  MERGE_ARGS+=(--cleanup-baselines)
fi
set +e
MERGE_OUT="$(python3 "$HELPER_PY" "${MERGE_ARGS[@]}")"
MERGE_RC=$?
set -e
echo "[parallel] 合并汇总：$MERGE_OUT"

if [[ "$AUTO_SCORE" == "1" && -f "$BATCH_DIR/results.jsonl" ]]; then
  echo "[parallel] 自动运行评分与报表生成（IF$( [[ "$WITH_TC_JUDGE" == "1" ]] && echo '+TC' )$( [[ "$WITH_THINKING_JUDGE" == "1" ]] && echo '+Thinking' )）..."
  SCORE_ARGS=(--run-dir "$BATCH_DIR" --groups "$GROUPS_FILE" --judge-workers "$JUDGE_WORKERS")
  [[ "$WITH_TC_JUDGE" == "1" ]] && SCORE_ARGS+=(--with-tc-judge)
  [[ "$WITH_THINKING_JUDGE" == "1" ]] && SCORE_ARGS+=(--with-thinking-judge)
  [[ -n "$JUDGE_MODEL" ]] && SCORE_ARGS+=(--judge-model "$JUDGE_MODEL")
  python3 "$BENCH_ROOT/seed_pipeline/score_seed_runs.py" "${SCORE_ARGS[@]}" || true
fi

if [[ "$INTERRUPTED" == "1" ]]; then
  echo "[parallel] 已保存当前已完成进度。后续可用 --resume $BATCH_ID 断点续跑。"
  exit 130
fi
if [[ "$ANY_FAIL" != "0" || "$MERGE_RC" != "0" ]]; then
  echo "[parallel] 存在部分失败/超时变体，可用 --resume $BATCH_ID 自动只重跑失败条目。"
  exit 1
fi
exit 0

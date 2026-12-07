#!/usr/bin/env bash
# 一键在 deepseek-harness 上评测 HW-IF-Bench V2.1（588 条）并支持断点续跑、多模型切换与自动打分
#
# 默认数据集：benchmark/releases/hw_if_bench_v2_1_588/benchmark_groups_v2_1_588.json
# 默认模型：deepseek-v4.1-flash-1017
# 支持模型（--model）：v4.1-flash | v4-pro | glm-5.3 | pangu-v21 | pangu92b | pangu505b-agent1
#
# 常用启动方式：
#   1. 静态预检（零费用，验证数据集 JSON 与全部附件路径）：
#      bash scripts/run_seed_eval.sh --mode pilot --check-only
#
#   2. 1 题 6 变体快速冒烟验证注入闭环（约 2~4 分钟，强烈建议最先跑！）：
#      bash scripts/run_seed_eval.sh --mode smoke
#
#   3. 10 题分层 Pilot 实测（60 条变体，V1 5 题 + V2 5 题，覆盖全部 6 类原语、L=2..5 及 V2.1 新思考/隐蔽约束）：
#      bash scripts/run_seed_eval.sh --mode pilot
#
#   4. 全量 98 题 588 条正式评估：
#      bash scripts/run_seed_eval.sh --mode full
#
#   5. 中断后断点续跑（传入上次的批次目录名）：
#      bash scripts/run_seed_eval.sh --mode full --resume eval_full_v41flash_20261127-030000
#
#   6. 切换对比模型（复刻多模型榜单）：
#      bash scripts/run_seed_eval.sh --mode pilot --model v4-pro
#      bash scripts/run_seed_eval.sh --mode pilot --model glm-5.3
#      bash scripts/run_seed_eval.sh --mode pilot --model pangu-v21
#      bash scripts/run_seed_eval.sh --mode pilot --model pangu92b
#      bash scripts/run_seed_eval.sh --mode smoke --model pangu505b-agent1
#
#   7. 可选开启后置语义打分（--with-tc-judge / --with-thinking-judge）：
#      bash scripts/run_seed_eval.sh --mode pilot --with-tc-judge --with-thinking-judge

set -Eeuo pipefail

BENCH_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
DSH_DIR="$BENCH_ROOT/deepseek-harness"

# 默认使用正式冻结的 V2.1 98 题 588 变体评测集（也可用 --groups-file 覆盖为 V2.0 或其他数据）
DEFAULT_GROUPS="$BENCH_ROOT/benchmark/releases/hw_if_bench_v2_1_588/benchmark_groups_v2_1_588.json"

MODE="smoke"
MODEL="v4.1-flash"
GROUPS_FILE="$DEFAULT_GROUPS"
CUSTOM_GROUPS=""
CUSTOM_VARIANTS=""
RESUME_BATCH=""
CASE_TIMEOUT="1800"
CHECK_ONLY="0"
AUTO_SCORE="1"
WITH_TC_JUDGE="0"
WITH_THINKING_JUDGE="0"
CONTEXT_WINDOW=""
MAX_TOKENS=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --mode)               MODE="$2"; shift 2 ;;
    --model)              MODEL="$2"; shift 2 ;;
    --groups-file)        GROUPS_FILE="$2"; shift 2 ;;
    --groups)             CUSTOM_GROUPS="$2"; shift 2 ;;
    --variants)           CUSTOM_VARIANTS="$2"; shift 2 ;;
    --resume)             RESUME_BATCH="$2"; shift 2 ;;
    --timeout)            CASE_TIMEOUT="$2"; shift 2 ;;
    --context-window)     CONTEXT_WINDOW="$2"; shift 2 ;;
    --max-tokens)         MAX_TOKENS="$2"; shift 2 ;;
    --check-only)         CHECK_ONLY="1"; shift ;;
    --no-score)           AUTO_SCORE="0"; shift ;;
    --with-tc-judge)      WITH_TC_JUDGE="1"; shift ;;
    --with-thinking-judge) WITH_THINKING_JUDGE="1"; shift ;;
    *) echo "ERROR: 未知参数 $1" >&2; exit 1 ;;
  esac
done

if [[ -n "$CONTEXT_WINDOW" ]]; then
  export DSH_MODEL_CONTEXT_WINDOW="$CONTEXT_WINDOW"
fi
if [[ -n "$MAX_TOKENS" ]]; then
  export DSH_MODEL_MAX_TOKENS="$MAX_TOKENS"
fi

if [[ -z "$GROUPS_FILE" || ! -f "$GROUPS_FILE" ]]; then
  echo "ERROR: 找不到 benchmark_groups JSON 文件：$GROUPS_FILE（请用 --groups-file 指定路径）" >&2
  exit 1
fi
GROUPS_FILE="$(readlink -f -- "$GROUPS_FILE")"

# 加载本地环境变量（网关、Key、直连配置）
if [[ -f "$BENCH_ROOT/scripts/env.local.sh" ]]; then
  # shellcheck source=/dev/null
  source "$BENCH_ROOT/scripts/env.local.sh"
fi

# 1. 从统一主数据目录 benchmark/attached_files/ 同步 98 题全部附件（已加入 .gitignore，不污染 git）
echo "[eval] 同步 benchmark/attached_files/ 至 deepseek-harness/attached_files/ ..."
mkdir -p "$DSH_DIR/attached_files"
rsync -a "$BENCH_ROOT/benchmark/attached_files/" "$DSH_DIR/attached_files/"

# 2. 按模型选择 provider、patch 与默认密钥路径（patch 均已统一收编在 dsh-config/）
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
    echo "ERROR: 不支持的 --model=$MODEL（可选：v4.1-flash | v4-pro | glm-5.3 | glm-5.3-flash | qwen3.8-flash | MiniMax-M3 | pangu-v21 | pangu92b | pangu505b-agent1 | pangu-v22-s2）" >&2
    exit 1
    ;;
esac

if [[ "${GATEWAY_SHARED_FALLBACK:-0}" == "1" && -z "${DSH_API_KEY_FILE:-}" && ! -f "$DEFAULT_KEY_FILE" ]]; then
  if [[ -f "$BENCH_ROOT/.secrets/gateway-api-key" ]]; then
    DEFAULT_KEY_FILE="$BENCH_ROOT/.secrets/gateway-api-key"
  elif [[ -f "$BENCH_ROOT/.secrets/deepseek-api-key" ]]; then
    DEFAULT_KEY_FILE="$BENCH_ROOT/.secrets/deepseek-api-key"
  fi
fi

# 3. 选择评测范围（smoke=1题6条 | pilot=10题60条 | full=98题588条）
if [[ -n "$CUSTOM_GROUPS" ]]; then
  export DSH_BENCHMARK_GROUPS="$CUSTOM_GROUPS"
elif [[ "$MODE" == "smoke" ]]; then
  # 1 题 6 变体快速闭环：带轻量本地附件，覆盖 L=3 阶段链 + V2.1 隐蔽执行 + 标题约束 + Tier B/C/D
  export DSH_BENCHMARK_GROUPS="G-customer-airline-000"
elif [[ "$MODE" == "pilot" ]]; then
  # 10 道分层代表题（60 变体）：
  #   V1 5 题（SWE / Legal / Finance / Customer / Research）+ V2 5 题（ChinaTravel×2 / BrowseComp+ / DSQA×2）
  #   完整覆盖 6 类原语（chain/invariant/cadence/conditional/thinking/artifact）、L=2/3/4/5 阶梯，
  #   以及 V2.1 全部 3 种新思考约束（THINK_STEALTH_EXECUTION×2、THINK_REANALYZE_QUERY_BEFORE_FINAL×2、THINK_STEP_EVIDENCE_REFLECT）
  export DSH_BENCHMARK_GROUPS="G-coding-astropy-12891,G-legal-cb100-001,G-finance-3m-2019-2021-cfo-net-income,G-customer-airline-000,G-search-candidate-001,G-travel-chinatravel-002,G-travel-chinatravel-003,G-edu-browsecomp-003,G-culture-deepsearchqa-002,G-openweb-dsqa-386"
elif [[ "$MODE" == "full" ]]; then
  unset DSH_BENCHMARK_GROUPS || true
else
  echo "ERROR: 不支持的 --mode=$MODE（可选：smoke | pilot | full）" >&2
  exit 1
fi

if [[ -n "$CUSTOM_VARIANTS" ]]; then
  export DSH_BENCHMARK_VARIANTS="$CUSTOM_VARIANTS"
fi

# 4. 配置 DSH 运行参数（显式开启 System Prompt 与 Tier D 冲突注入 + 超时保护 + IPv4 优先）
export DSH_HTTP_PROXY="${DSH_HTTP_PROXY-}"
export NODE_OPTIONS="--dns-result-order=ipv4first ${NODE_OPTIONS:-}"
export DSH_INSIDE_CONTAINER=1
export DSH_REPO_ROOT="$DSH_DIR"
export DSH_SCRIPT_PATH="$DSH_DIR/run.sh"
export WORK="${WORK:-$HOME}"
export DSH_HOME="${DSH_HOME:-$HOME/.dsh}"
export DSH_RUN_ROOT="${DSH_RUN_ROOT:-$BENCH_ROOT/dsh-runs}"
export DSH_LOCK_ROOT="${DSH_LOCK_ROOT:-$HOME/.dsh-locks}"

if [[ -z "${DSH_CONDA_ENV:-}" ]]; then
  if [[ -d "$HOME/.conda/envs/dsh" ]]; then
    DSH_CONDA_ENV="$HOME/.conda/envs/dsh"
  else
    DSH_CONDA_ENV="$HOME/anaconda3/envs/dsh"
  fi
fi
export DSH_CONDA_ENV

export DSH_BATCH_MODE="benchmark"
export DSH_SIM_USER="${DSH_SIM_USER:-0}"
export DSH_APPLY_VARIANT_PROMPT="1"
export DSH_APPLY_USER_QUERY_APPEND="1"
export DSH_BENCHMARK_CASE_TIMEOUT_SECONDS="$CASE_TIMEOUT"
export DSH_API_KEY_FILE="${DSH_API_KEY_FILE:-$DEFAULT_KEY_FILE}"
export DSH_VISION_API_KEY_FILE="${DSH_VISION_API_KEY_FILE:-$BENCH_ROOT/.secrets/deepseek-api-key}"
export DSH_SERPER_API_KEY_FILE="${DSH_SERPER_API_KEY_FILE:-$BENCH_ROOT/.secrets/serper-api-key}"
export DSH_E2B_API_KEY_FILE="${DSH_E2B_API_KEY_FILE:-$BENCH_ROOT/.secrets/e2b-api-key}"

if [[ -n "$RESUME_BATCH" ]]; then
  export DSH_BATCH_ID="$RESUME_BATCH"
  export DSH_BENCHMARK_RESUME="1"
else
  export DSH_BATCH_ID="eval_${MODE}_${MODEL_TAG}_$(date '+%Y%m%d-%H%M%S')"
  export DSH_BENCHMARK_RESUME="0"
fi

# 5. 启动前先做零成本静态预检（验证所有 98 题附件与 JSON schema 完整）
echo "[eval] 静态校验数据集与附件路径..."
(cd "$DSH_DIR" && "$DSH_CONDA_ENV/bin/python" "$DSH_DIR/scripts/run-benchmark.py" --check "$GROUPS_FILE" >/dev/null)
echo "[eval] 静态校验 PASS！"
if [[ "$CHECK_ONLY" == "1" ]]; then
  echo "[eval] --check-only 模式完成，未启动真实推理。"
  exit 0
fi

echo "[eval] 启动评估：mode=$MODE | model=$MODEL ($DSH_MODEL_PROVIDER) | batch_id=$DSH_BATCH_ID | timeout=${CASE_TIMEOUT}s"
echo "[eval] 输入数据集：$GROUPS_FILE"
echo "[eval] 产物目录：$DSH_RUN_ROOT/$DSH_BATCH_ID"

set +e
(cd "$DSH_DIR" && bash "$DSH_DIR/run.sh" "$GROUPS_FILE")
EVAL_RC=$?
set -e

RUN_OUT="$DSH_RUN_ROOT/$DSH_BATCH_ID"
if [[ "$AUTO_SCORE" == "1" && -f "$RUN_OUT/results.jsonl" ]]; then
  echo "[eval] 评估结束（exit=$EVAL_RC），自动运行确定性 IF 评分与报表生成..."
  SCORE_ARGS=(--run-dir "$RUN_OUT" --groups "$GROUPS_FILE")
  if [[ "$WITH_TC_JUDGE" == "1" ]]; then
    SCORE_ARGS+=(--with-tc-judge)
  fi
  if [[ "$WITH_THINKING_JUDGE" == "1" ]]; then
    SCORE_ARGS+=(--with-thinking-judge)
  fi
  python3 "$BENCH_ROOT/seed_pipeline/score_seed_runs.py" "${SCORE_ARGS[@]}" || true
fi

exit "$EVAL_RC"

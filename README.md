# HW-IF-Bench

## 📖 项目简介

本项目提供一个可复现的 Agent 指令遵循（IF）与任务完成度（TC）评测环境，主要解决以下问题：

- **统一 Harness**：通过标准化的 Agent Harness（`deepseek-harness`）驱动模型完成多轮工具调用、任务规划与结果产出，并支持系统提示词约束注入、Tier D 对抗追问、多 worker 隔离并行、断点续跑与工作区自动恢复。
- **可复现基线与种子库构建**：内置以 `deepseek-v4-pro` 驱动的 98 题统一基线指纹（`benchmark/`），并基于工作流种子库流水线（`seed_pipeline/`）自动生成 47 种反默认约束变体与确定性评分规则（现行 **V2.1 冻结集**共 98 题 × 6 变体 = **588 条**）。
- **配置隔离**：敏感凭证与本地覆盖项分别通过 `.secrets/` 与 `scripts/env.local.sh` 管理，避免硬编码。

> ⚠️ 本项目产生的基线与评测数据仅用于内部评测与回归对比，不代表任何官方发布结论。

---

## 📂 目录结构

```
.
├── .secrets/                # 敏感凭证配置（API Key 等，不纳入版本控制）
├── benchmark/               # 统一主数据目录：98 题母题、附件、GT 参考答案与冻结 V2.1 评测集
├── seed_pipeline/           # 工作流种子库约束生产、确定性 IF 校验与接 GT 的自动打分引擎
├── deepseek-harness/        # Agent Harness 实现（被测 Agent 的执行框架）
├── dsh-config/              # Harness 模型配置补丁（deepseek / glm / qwen / minimax / pangu）
├── scripts/                 # 一键并行/串行评测与生成脚本（env.local.sh 已忽略）
├── docs/                    # 项目总览与阶段进展报告
├── results/                 # 轻量化评测结果汇总（按版本/精确模型ID隔离，仅存评分报表）
└── archive/                 # 历史归档（旧版生成器、旧版评分器与早期拆分数据）
```

### 各目录 / 文件说明

| 路径 | 类型 | 说明 |
| --- | --- | --- |
| `.secrets/` | 配置 | 存放 API Key 等敏感信息。**已加入 `.gitignore`，严禁提交到仓库。** |
| `benchmark/` | 数据 | 合并 V1（老 50 题）与 V2（新 48 题）共 98 题的母题、统一附件（`attached_files/`）、TC 客观参考答案（`tc_ground_truth_98.jsonl`）、基线指纹（`baseline_v4pro_98.json`）及现行冻结 588 条评测集（`releases/hw_if_bench_v2_1_588/`）。 |
| `seed_pipeline/` | 代码 | 基于 6 阶段生命周期 DAG 与 47 种声明式种子的约束生产、反默认回放、全局配额调度与运行后自动打分引擎（`score_seed_runs.py` 自动接入 `tc_ground_truth_98.jsonl`）。 |
| `deepseek-harness/` | 代码 | Agent Harness 的实现，负责驱动模型、执行工具调用、收集轨迹与工作区快照恢复。 |
| `dsh-config/` | 配置 | 模型运行补丁（含 `deepseek.patch.yml`、`deepseek-v4.1-flash-1017.patch.yml`、`glm.patch.yml`、`glm-5.3-flash.patch.yml`、`qwen3.8-flash.patch.yml`、`minimax-m3.patch.yml`、`pangu*.patch.yml`），均内置高并发 `retryPolicy` 与可覆盖 `contextWindow`/`maxTokens`。 |
| `scripts/` | 脚本 | 多路隔离并行评测启动器（`run_seed_eval_parallel.sh` + `parallel_eval_helper.py`）、单路评测脚本（`run_seed_eval.sh`）与生成脚本；本地配置 `scripts/env.local.sh` 已被忽略。 |
| `docs/` | 文档 | 现行总览（`docs/README.md`）与 V2.1 阶段进展及全量实测对比报告（`docs/Progress_Report_1210.md`）。 |
| `results/` | 结果 | 轻量化的跨模型评分结果目录（`results/v2_1_588/<exact_model_id>/`），仅存 `eval_summary.json/md`、`eval_details.csv` 与 `meta.json`（禁止入库轨迹压缩包）。 |
| `archive/` | 归档 | 留存历史生成器、旧版评分器、早期拆分数据与历史文档。 |

---

## 🚀 快速开始（协作者 5 分钟上手评测）

### 1. 环境准备

- **Python / Conda**：需要名为 `dsh` 的 Conda 环境（Python >= 3.11，含 `pyyaml`、`e2b`、`e2b-code-interpreter` 等），以及 Node.js >= 22.19 与 `pnpm`。
  - 默认自动查找 `$HOME/.conda/envs/dsh` 或 `$HOME/anaconda3/envs/dsh`；若路径不同，可在 `scripts/env.local.sh` 中指定 `export DSH_CONDA_ENV="/path/to/envs/dsh"`。
- **安装 Harness 依赖**（首次拉库执行一次）：
  ```bash
  cd deepseek-harness && pnpm install && cd ..
  ```

### 2. 配置凭证（`.secrets/` + `scripts/env.local.sh`）

1. 在项目根目录创建 `.secrets/` 并写入单行 API Key（**必须设置权限 `chmod 600`**，否则 `run.sh` 会出于安全校验拒绝启动）：
   ```bash
   mkdir -p .secrets && chmod 700 .secrets

   # 必需的基础工具 Key（以及 DeepSeek 裁判 Key）
   echo "你的_DEEPSEEK_OR_GATEWAY_KEY" > .secrets/deepseek-api-key
   echo "你的_SERPER_KEY"              > .secrets/serper-api-key
   echo "你的_E2B_KEY"                 > .secrets/e2b-api-key

   # 可选：若 glm / qwen / minimax 使用独立 Key，分别写入对应文件；
   # 若与网关共用同一个 Key，留空不建即可，脚本会自动回退使用 gateway-api-key 或 deepseek-api-key
   # echo "你的_GLM_KEY"     > .secrets/glm-api-key
   # echo "你的_QWEN_KEY"    > .secrets/qwen-api-key
   # echo "你的_MINIMAX_KEY" > .secrets/minimax-api-key

   chmod 600 .secrets/*
   ```
2. 复制环境变量模板并按需覆盖网关地址、代理或默认上下文上限（`scripts/env.local.sh` 已忽略，切勿提交）：
   ```bash
   cp scripts/env.example.sh scripts/env.local.sh
   # 按需编辑 scripts/env.local.sh（例如 COMPANY_GATEWAY_BASE_URL、DSH_HTTP_PROXY 等）
   ```

### 3. 并行运行 V2.1 全量 588 评测（推荐）

默认评测集为 **`benchmark/releases/hw_if_bench_v2_1_588/benchmark_groups_v2_1_588.json`**（98 题 × 6 变体 = 588 条）。

**当前内置支持的 `--model` 选项**：
- `v4.1-flash`（`deepseek-v4.1-flash-1017`）
- `v4-pro`（`deepseek-v4-pro`）
- `glm-5.3`、`glm-5.3-flash`
- `qwen3.8-flash`
- `MiniMax-M3`（别名 `minimax-m3`）
- `pangu-v21`、`pangu92b`

#### Step 1：静态预检 + 1 题 6 变体冒烟（必跑，~2 分钟验证环境与网关）
```bash
# 0 费用静态预检（验证隔离工作区、配置与数据集）
bash scripts/run_seed_eval_parallel.sh --mode smoke --model glm-5.3-flash --workers 2 --check-only

# 1 题 6 变体冒烟（验证 API 连通性、E2B、Serper 与自动评分闭环）
bash scripts/run_seed_eval_parallel.sh --mode smoke --model glm-5.3-flash --workers 6
```

#### Step 2：全量 98 题 588 条并行评测（含自动 IF + TC + Thinking 打分）
```bash
bash scripts/run_seed_eval_parallel.sh \
  --mode full \
  --model glm-5.3-flash \
  --workers 12 \
  --stagger 3 \
  --timeout 1800 \
  --with-tc-judge \
  --with-thinking-judge \
  --judge-workers 16 \
  --judge-model deepseek-v4-pro
```

#### Step 3：常用参数、监控与断点续跑
- **按模型临时调整上下文窗口 / 输出上限**（默认 `262144 / 32768`）：
  ```bash
  --context-window 131072 --max-tokens 32768
  ```
- **实时监控进度**（启动时终端也会打印对应命令）：
  ```bash
  watch -n 10 "grep -h '\[benchmark\].*\(succeeded\|failed\|timeout\)' dsh-runs/<batch_id>/logs/r*_w*.log | tail -n 20"
  ```
- **断点续跑 / 补跑失败条目**（自动跳过已 `succeeded` 的用例，支持降低并发稳妥收尾）：
  ```bash
  bash scripts/run_seed_eval_parallel.sh \
    --mode full --model glm-5.3-flash --workers 6 \
    --timeout 1800 --with-tc-judge --with-thinking-judge \
    --judge-workers 16 --judge-model deepseek-v4-pro \
    --resume <batch_id>
  ```
- **单独重跑/补跑评分（不重跑推理，自动复用缓存并接入 `tc_ground_truth_98.jsonl`）**：
  ```bash
  source scripts/env.local.sh 2>/dev/null || true
  python3 seed_pipeline/score_seed_runs.py \
    --run-dir dsh-runs/<batch_id> \
    --groups benchmark/releases/hw_if_bench_v2_1_588/benchmark_groups_v2_1_588.json \
    --with-tc-judge --with-thinking-judge --judge-workers 16 --judge-model deepseek-v4-pro
  ```
- **并发建议**：单个 E2B Hobby 账号并发沙箱上限通常为 20；若与协作者共用 Serper Key，建议**每边开 `--workers 10~12`、`--stagger 3`**。
- **增量同步轻量结果到仓库**（跑完并打分后一键脱敏导出至 `results/v2_1_588/<exact_model_id>/`，仅 ~210 KB，不含 `.tar.gz` 轨迹包）：
  ```bash
  python3 scripts/export_eval_result.py \
    --run-dir dsh-runs/<batch_id> \
    --model-id <exact_model_id> \
    --judge-model deepseek-v4-pro
  git add results/v2_1_588/<exact_model_id>
  git commit -m "results(v2_1_588): add <exact_model_id>"
  git push origin main
  ```
  详细规范见 [`results/v2_1_588/README.md`](./results/v2_1_588/README.md)。

### 4. 约束生产与单元测试（`seed_pipeline/`）

```bash
# 运行单元与全量 98 题集成测试
python3 -m unittest seed_pipeline/tests/test_seed_pipeline.py -v

# 基于 benchmark/baseline_v4pro_98.json 重新生成 98 题 588 条约束集（开启 LLM 语义增强）
bash scripts/run_seed_generation.sh --with-llm --llm-workers 4

# 支持对任意外部新 Query JSONL 生成约束数据集
bash scripts/run_seed_generation.sh --input-jsonl /path/to/queries.jsonl --with-llm
```

如需单进程串行跑或排查单题问题，可使用 `bash scripts/run_seed_eval.sh --mode smoke --model <model>`；如需在 Slurm 集群运行，可参考 `deepseek-harness/run.sh`。运行轨迹与评分报表默认输出至 `dsh-runs/` 目录。

---

## 🧪 基线指纹与约束体系

`benchmark/baseline_v4pro_98.json` 保存了 98 道母题在 `deepseek-v4-pro` 下的无约束基线指纹与轨迹证据，主要用途：

- 通过确定性基线回放过滤送分候选，结合 `seed_pipeline/workflow_seeds.yaml` 构建 100% 反默认的流程、思考与产物约束变体（`S1–S6`，覆盖 Tier A/B/C/D）；
- 评测期直接复用同一套确定性校验器（`seed_pipeline/verifiers.py`）计算 IF 通过率及各维度衰减曲线。

详细方法论、47 种约束定义、全量 588 双模型实测对比与后续体系演进见 [`docs/Progress_Report_1210.md`](./docs/Progress_Report_1210.md)。

---

## 📬 联系方式

如有问题或建议，欢迎通过 Issue 反馈。

# HW-IF-Bench 项目总览与使用指南（V2.1）

> **HW-IF-Bench** 用来评测大模型 Agent 在多轮工具调用过程中，**“听不听话（IF, Instruction Following）”** 与 **“听话之后还能不能把事办好（TC, Task Completion）”**。
>
> 当前仓库已完成 V2.1 数据冻结与多模型并行评测升级：**[`benchmark/`](../benchmark/)** 是唯一主数据目录（现行冻结集为 `hw_if_bench_v2_1_588`，共 98 题 × 6 变体 = 588 条），**[`seed_pipeline/`](../seed_pipeline/)** 是唯一现行构建与自动打分引擎，历史 v5.10 模板代码、旧拆分数据及早期阶段文档均已归档至 [`archive/`](../archive/)。

---

## 1. 仓库目录结构（现行主线）

```text
HW-IF-Bench/
├── benchmark/                              # 【唯一主数据目录：V1 老 50 题 + V2 新 48 题 = 98 题】
│   ├── queries_98.jsonl                    # 统一 98 道母题（id 1~98，含 source_split）
│   ├── tc_ground_truth_98.jsonl            # 48 道 V2 客观真值参考答案（打分引擎自动加载）
│   ├── attached_files/                     # 统一 task_1 ~ task_67 共 62 个任务附件包
│   ├── baseline_v4pro_98.json              # 98 题 deepseek-v4-pro 无约束基线指纹与轨迹证据
│   └── releases/
│       ├── hw_if_bench_v2_1_588/           # 【现行正式冻结集】V2.1 588 条评测集 + 审计报告
│       └── hw_if_bench_v2_588/             # V2.0 历史基线发布包留存
├── seed_pipeline/                          # 【唯一现行构建与自动打分引擎】
│   ├── workflow_seeds.yaml                 # 47 条声明式约束种子库（流程原语 L=2~5 + 思考 + 产物）
│   ├── profiler.py                         # 零手工标注任务能力画像器（支持 98 题及任意新 Query）
│   ├── scheduler.py                        # 反默认回放 + MRV 全局配额调度 + V1/V2 分层配平 + 审计自愈
│   ├── verifiers.py                        # 纯 Python 确定性校验器（生成期反默认与评测期打分同源）
│   ├── llm_enhancer.py                     # 可插拔 LLM 语义增强与网关探活/缓存层
│   ├── run_seed_generator.py               # 约束数据集生成入口
│   ├── score_seed_runs.py                  # 运行后自动 IF + Thinking + 接 GT 的并发 TC 打分与报表生成
│   ├── export_human_review.py              # 导出人工审查包（高危切片 MD + 抽样 MD + 588 条 CSV）
│   └── tests/test_seed_pipeline.py         # 单元与 98 题全量集成测试
├── deepseek-harness/                       # Agent 批处理执行框架（personaSuffix / Tier D 注入、断点续跑）
├── dsh-config/                             # 模型配置补丁（deepseek / v4.1-flash / glm / qwen / minimax / pangu）
├── scripts/                                # 一键并行/串行评测与生成脚本（env.local.sh 已 .gitignore）
│   ├── run_seed_eval_parallel.sh           # 多 worker 隔离工作区并行评测主入口（推荐）
│   ├── parallel_eval_helper.py             # 分片调度、结果合并与断点续跑辅助器
│   ├── export_eval_result.py               # 一键脱敏导出轻量评分结果至 results/v2_1_588/<model_id>/
│   ├── run_seed_eval.sh                    # 单路串行评测脚本（适合单题排查）
│   ├── run_seed_generation.sh              # 约束数据集生成脚本
│   └── env.example.sh                      # 本地环境变量覆盖模板（复制为 env.local.sh 使用）
├── docs/                                   # 现行文档
│   ├── README.md                           # 本项目总览与导航
│   └── Progress_Report_1210.md             # V2.1 阶段进展与全量 588 双模型实测对比报告
├── results/v2_1_588/                       # 轻量化多模型评测结果同步区（按精确模型 ID 独立建目录）
├── dsh-runs/                               # [.gitignore] 本地运行轨迹与评分报表目录
└── archive/                                # 【历史归档留存区】旧版生成器/评分器/拆分数据及历史阶段报告
```

---

## 2. 常用一键操作命令

详细环境准备、`.secrets/` 凭证配置与多模型并发参数说明，请先阅读根目录的 **[`README.md`](../README.md)**。

```bash
# 1. 运行全套单元与 98 题集成测试
python3 -m unittest seed_pipeline/tests/test_seed_pipeline.py -v

# 2. 生产 / 重生成 98 题 588 条约束集（或对任意外部新 Query JSONL 生成）
bash scripts/run_seed_generation.sh --with-llm --llm-workers 4
bash scripts/run_seed_generation.sh --input-jsonl /path/to/queries.jsonl --with-llm

# 3. 并行启动 V2.1 评测（支持 v4.1-flash / v4-pro / glm-5.3-flash / qwen3.8-flash / MiniMax-M3 等）
bash scripts/run_seed_eval_parallel.sh --mode smoke --model glm-5.3-flash --workers 2 --check-only  # 0 费用静态预检
bash scripts/run_seed_eval_parallel.sh --mode smoke --model glm-5.3-flash --workers 6               # 1 题 × 6 变体冒烟
bash scripts/run_seed_eval_parallel.sh \
  --mode full --model glm-5.3-flash --workers 12 --stagger 3 --timeout 1800 \
  --with-tc-judge --with-thinking-judge --judge-workers 16 --judge-model deepseek-v4-pro            # 全量 588 并行 + 自动打分

# 4. 断点续跑失败/超时条目（自动跳过已 succeeded 用例，可按需降并发稳妥收尾）
bash scripts/run_seed_eval_parallel.sh \
  --mode full --model glm-5.3-flash --workers 6 --stagger 5 --timeout 2400 \
  --with-tc-judge --with-thinking-judge --judge-workers 16 --judge-model deepseek-v4-pro \
  --resume <batch_id>

# 5. 对已完成评估目录单独重算 IF 或补跑 Thinking / TC Judge（自动复用缓存并加载 tc_ground_truth_98.jsonl）
source scripts/env.local.sh 2>/dev/null || true
python3 seed_pipeline/score_seed_runs.py \
  --run-dir dsh-runs/<batch_id> \
  --groups benchmark/releases/hw_if_bench_v2_1_588/benchmark_groups_v2_1_588.json \
  --with-tc-judge --with-thinking-judge --judge-workers 16 --judge-model deepseek-v4-pro
```

---

## 3. 文档导航

1. **[`Progress_Report_1210.md`](./Progress_Report_1210.md)** —— **现行主技术报告（V2.1 全量版）**，系统涵盖：
   - 98 道母题（V1 专业工作 50 题 + V2 日常与真实搜索 48 题）的分类分布与样例；
   - 6 阶段生命周期、47 种约束定义与真实评测形态；
   - `Pangu505B` 与 `DeepSeek-V4.1-Flash` 在 V2.1 全量 588 样本上的实测对比、行为画像与典型案例剖析；
   - 面向后续演进的正交约束坐标系（横轴载体 × 纵轴时间作用域）与六门禁闭环质检设计。
2. **[`../README.md`](../README.md)** —— **协作者快速上手指南**（Conda / pnpm 环境、`.secrets/` 权限配置、模型别名与并发建议）。
3. **[`../archive/README.md`](../archive/README.md)** —— **历史归档清单**（留存旧版 v5.10 静态模板实现、早期评分器、旧拆分数据，以及归档于 `archive/legacy_reports_202612/` 的过往阶段报告）。

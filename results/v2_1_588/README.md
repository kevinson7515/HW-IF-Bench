# HW-IF-Bench V2.1 轻量化评测结果汇总（`results/v2_1_588/`）

本目录用于多人协作**增量式同步**不同模型在 V2.1 冻结集（`benchmark_groups_v2_1_588.json`，588 条）上的结构化评测结果。每个模型占一个独立子目录，互不冲突，且体积控制在 ~210 KB / 模型。

---

## 1. 命名与文件规范

1. **目录名必须使用严格模型 ID**（与 `dsh-config/*.patch.yml` 中的 `model:` 字段一致，以便准确区分同系列不同版本/权重）：
   - 例如：`deepseek-v4.1-flash-1017`、`openPangu-v22-s2-pro`、`glm-5.3-flash`、`qwen3.8-flash`、`MiniMax-M3`、`deepseek-v4-pro` 等；
   - 不要使用泛称（如 `pangu-505B`、`deepseek`、`glm`）。
2. **每个模型目录仅包含 4 个轻量文件**：
   - `eval_summary.json`（结构化汇总指标，路径已脱敏为相对路径）
   - `eval_summary.md`（单模型汇总简报）
   - `eval_details.csv`（588 条逐题明细，用于跨模型同口径横向对比与交叉分析）
   - `meta.json`（元信息：模型 ID、Harness、裁判模型、GT、完成数、导出时间与 commit）
3. **严禁提交大文件与本地缓存**（`.gitignore` 已自动屏蔽）：
   - 禁止提交 `*.tar.gz`、`*.zip`、`trajectories/` 原始轨迹包以及 `*_cache.json`。原始轨迹请保留在运行机本地或网盘按需调阅。

---

## 2. 一键导出与增量推送流程

完成全量 588 推理与 `score_seed_runs.py`（接 `benchmark/tc_ground_truth_98.jsonl`、默认裁判 `deepseek-v4-pro`）打分后，执行以下命令即可自动脱敏并导出：

```bash
python3 scripts/export_eval_result.py \
  --run-dir dsh-runs/<batch_id> \
  --model-id <exact_model_id> \
  --judge-model deepseek-v4-pro \
  --notes "可选备注（如完成数与超时说明）"

# 仅提交自己新增的模型子目录（天然零冲突）
git pull origin main
git add results/v2_1_588/<exact_model_id>
git commit -m "results(v2_1_588): add <exact_model_id>"
git push origin main
```

---

## 3. 当前已同步模型一览

| 模型目录（精确 Model ID） | 执行完成 | 总体 IF | 总体 TC | Joint Success | 裁判模型 |
| :--- | :---: | :---: | :---: | :---: | :---: |
| [`deepseek-v4.1-flash-1017/`](./deepseek-v4.1-flash-1017/) | 585/588 | 66.0% (388/588) | 87.7% | 49.9% | `deepseek-v4-pro` (GT) |
| [`openPangu-v22-s2-pro/`](./openPangu-v22-s2-pro/) | 553/588 | 50.0% (294/588) | 84.4% | 39.5% | `deepseek-v4-pro` (GT) |


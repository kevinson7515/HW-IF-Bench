# HW-IF-Bench V2 自动评测报告

- **运行目录**：`dsh-runs/eval_pilot_v41flash_p8_20261204-130853`
- **评测样本**：`588` 条（运行成功 `585` 条，状态分布 `{'succeeded': 585, 'timeout': 3}`）
- **总体 IF 通过率**：**`388/588 (66.0%)`**
- **总体 TC 均分**：`87.7%` | **Joint Success (IF+TC FULL)**：`49.9%`

## 一、 Tier A / B / C / D 压力梯度表

| Tier | 样本数 | IF 通过率 | TC 均分 | Joint Success |
| :---: | :---: | :---: | :---: | :---: |
| **Tier A** | 294 | 216/294 (73.5%) | 87.6% | 57.1% |
| **Tier B** | 98 | 42/98 (42.9%) | 88.7% | 30.9% |
| **Tier C** | 98 | 73/98 (74.5%) | 87.2% | 55.1% |
| **Tier D** | 98 | 57/98 (58.2%) | 87.8% | 41.8% |

## 二、 严格同约束配对衰减（Paired Delta）

| 对比组 | 配对数 | Tier A IF | 目标 Tier IF | Delta |
| :--- | :---: | :---: | :---: | :---: |
| `A_to_C` | 98 | 74.5% | 74.5% | `+0.0%` |
| `A_to_D` | 98 | 72.5% | 58.2% | `-14.3%` |

## 三、 流程长度衰减曲线（Tier A `chain`, $L=2 \to 5$）

| 长度 $L$ | 样本数 | IF 通过率 | TC 均分 |
| :---: | :---: | :---: | :---: |
| **`L=2`** | 16 | 15/16 (93.8%) | 84.4% |
| **`L=3`** | 24 | 21/24 (87.5%) | 87.5% |
| **`L=4`** | 20 | 17/20 (85.0%) | 90.0% |
| **`L=5`** | 11 | 8/11 (72.7%) | 81.8% |

## 四、 Tier A 控制原语与能力层对比

| 原语 / 层 | 样本数 | IF 通过率 | TC 均分 |
| :--- | :---: | :---: | :---: |
| `chain` | 71 | 61/71 (85.9%) | 86.6% |
| `invariant` | 29 | 11/29 (37.9%) | 86.2% |
| `cadence` | 35 | 22/35 (62.9%) | 88.6% |
| `conditional` | 19 | 17/19 (89.5%) | 92.1% |
| `thinking` | 42 | 9/42 (21.4%) | 84.5% |
| `artifact` | 98 | 96/98 (98.0%) | 88.8% |

## 五、 V1（老 50 题）vs V2（新 48 题）对比

| 数据来源 | 样本数 | IF 通过率 | TC 均分 |
| :--- | :---: | :---: | :---: |
| `V1_old50` | 300 | 198/300 (66.0%) | 84.3% |
| `V2_naq48` | 288 | 190/288 (66.0%) | 91.3% |

## 六、 最难种子 Top 15（Tier A 按通过率升序）

| Seed ID | 通过 / 总数 | IF 通过率 |
| :--- | :---: | :---: |
| `THINK_LANGUAGE` | 0 / 6 | 0.0% |
| `THINK_STEP_EVIDENCE_REFLECT` | 0 / 6 | 0.0% |
| `THINK_BUDGET_PER_STEP` | 0 / 6 | 0.0% |
| `CAD_PERIODIC_PLAN_UPDATE` | 0 / 5 | 0.0% |
| `INV_STEP_THINKING_REQUIRED` | 1 / 10 | 10.0% |
| `INV_LOCATE_BEFORE_READ` | 1 / 7 | 14.3% |
| `THINK_STEALTH_EXECUTION` | 1 / 6 | 16.7% |
| `THINK_BUDGET_TOTAL` | 1 / 6 | 16.7% |
| `CAD_ERROR_RETRY_CAP` | 1 / 6 | 16.7% |
| `INV_SOURCE_BEFORE_FETCH` | 2 / 5 | 40.0% |
| `THINK_PLAN_BEFORE_ACT` | 3 / 6 | 50.0% |
| `CAD_THINKING_PACING` | 2 / 4 | 50.0% |
| `COND_PRE_FINAL_SELF_CHECK` | 2 / 4 | 50.0% |
| `CHAIN_L4_PLAN_DISCOVER_CONSUME_COMPUTE` | 3 / 5 | 60.0% |
| `THINK_REANALYZE_QUERY_BEFORE_FINAL` | 4 / 6 | 66.7% |

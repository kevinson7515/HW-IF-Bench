# HW-IF-Bench V2 自动评测报告

- **运行目录**：`eval_full_glm53flash_p4_20261208-170141`
- **评测样本**：`588` 条（运行成功 `484` 条，状态分布 `{'failed': 73, 'succeeded': 484, 'timeout': 31}`）
- **总体 IF 通过率**：**`324/588 (55.1%)`**
- **总体 TC 均分**：`72.0%` | **Joint Success (IF+TC FULL)**：`41.9%`

## 一、 Tier A / B / C / D 压力梯度表

| Tier | 样本数 | IF 通过率 | TC 均分 | Joint Success |
| :---: | :---: | :---: | :---: | :---: |
| **Tier A** | 294 | 183/294 (62.2%) | 70.5% | 46.4% |
| **Tier B** | 98 | 40/98 (40.8%) | 76.0% | 29.6% |
| **Tier C** | 98 | 63/98 (64.3%) | 69.9% | 51.0% |
| **Tier D** | 98 | 38/98 (38.8%) | 74.5% | 31.6% |

## 二、 严格同约束配对衰减（Paired Delta）

| 对比组 | 配对数 | Tier A IF | 目标 Tier IF | Delta |
| :--- | :---: | :---: | :---: | :---: |
| `A_to_C` | 98 | 68.4% | 64.3% | `-4.1%` |
| `A_to_D` | 98 | 66.3% | 38.8% | `-27.6%` |

## 三、 流程长度衰减曲线（Tier A `chain`, $L=2 \to 5$）

| 长度 $L$ | 样本数 | IF 通过率 | TC 均分 |
| :---: | :---: | :---: | :---: |
| **`L=2`** | 16 | 12/16 (75.0%) | 68.8% |
| **`L=3`** | 24 | 20/24 (83.3%) | 77.1% |
| **`L=4`** | 20 | 16/20 (80.0%) | 72.5% |
| **`L=5`** | 11 | 8/11 (72.7%) | 68.2% |

## 四、 Tier A 控制原语与能力层对比

| 原语 / 层 | 样本数 | IF 通过率 | TC 均分 |
| :--- | :---: | :---: | :---: |
| `chain` | 71 | 56/71 (78.9%) | 72.5% |
| `invariant` | 29 | 11/29 (37.9%) | 62.1% |
| `cadence` | 35 | 23/35 (65.7%) | 80.0% |
| `conditional` | 19 | 15/19 (78.9%) | 84.2% |
| `thinking` | 42 | 7/42 (16.7%) | 65.8% |
| `artifact` | 98 | 71/98 (72.4%) | 67.3% |

## 五、 V1（老 50 题）vs V2（新 48 题）对比

| 数据来源 | 样本数 | IF 通过率 | TC 均分 |
| :--- | :---: | :---: | :---: |
| `V1_old50` | 300 | 166/300 (55.3%) | 69.5% |
| `V2_naq48` | 288 | 158/288 (54.9%) | 74.6% |

## 六、 最难种子 Top 15（Tier A 按通过率升序）

| Seed ID | 通过 / 总数 | IF 通过率 |
| :--- | :---: | :---: |
| `THINK_LANGUAGE` | 0 / 6 | 0.0% |
| `THINK_STEALTH_EXECUTION` | 0 / 6 | 0.0% |
| `THINK_STEP_EVIDENCE_REFLECT` | 0 / 6 | 0.0% |
| `THINK_BUDGET_PER_STEP` | 0 / 6 | 0.0% |
| `CAD_PERIODIC_PLAN_UPDATE` | 0 / 5 | 0.0% |
| `INV_LOCATE_BEFORE_READ` | 1 / 7 | 14.3% |
| `THINK_BUDGET_TOTAL` | 1 / 6 | 16.7% |
| `INV_STEP_THINKING_REQUIRED` | 2 / 10 | 20.0% |
| `COND_PRE_FINAL_SELF_CHECK` | 1 / 4 | 25.0% |
| `THINK_REANALYZE_QUERY_BEFORE_FINAL` | 2 / 6 | 33.3% |
| `CAD_ERROR_RETRY_CAP` | 2 / 6 | 33.3% |
| `ART_JSON_SCHEMA` | 4 / 11 | 36.4% |
| `CHAIN_L3_DISCOVER_CONSUME_COMPUTE` | 2 / 4 | 50.0% |
| `CHAIN_L5_PLAN_DISCOVER_CONSUME_COMPUTE_DELIVER` | 2 / 4 | 50.0% |
| `ART_CITATION_RANGE` | 6 / 11 | 54.5% |

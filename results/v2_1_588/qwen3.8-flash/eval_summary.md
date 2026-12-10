# HW-IF-Bench V2 自动评测报告

- **运行目录**：`eval_full_qwen38flash_p4_20261208-170141`
- **评测样本**：`588` 条（运行成功 `492` 条，状态分布 `{'timeout': 23, 'failed': 73, 'succeeded': 492}`）
- **总体 IF 通过率**：**`333/588 (56.6%)`**
- **总体 TC 均分**：`74.2%` | **Joint Success (IF+TC FULL)**：`44.4%`

## 一、 Tier A / B / C / D 压力梯度表

| Tier | 样本数 | IF 通过率 | TC 均分 | Joint Success |
| :---: | :---: | :---: | :---: | :---: |
| **Tier A** | 294 | 183/294 (62.2%) | 73.1% | 49.3% |
| **Tier B** | 98 | 41/98 (41.8%) | 76.0% | 31.6% |
| **Tier C** | 98 | 63/98 (64.3%) | 76.5% | 51.0% |
| **Tier D** | 98 | 46/98 (46.9%) | 73.5% | 35.7% |

## 二、 严格同约束配对衰减（Paired Delta）

| 对比组 | 配对数 | Tier A IF | 目标 Tier IF | Delta |
| :--- | :---: | :---: | :---: | :---: |
| `A_to_C` | 98 | 62.2% | 64.3% | `+2.0%` |
| `A_to_D` | 98 | 63.3% | 46.9% | `-16.3%` |

## 三、 流程长度衰减曲线（Tier A `chain`, $L=2 \to 5$）

| 长度 $L$ | 样本数 | IF 通过率 | TC 均分 |
| :---: | :---: | :---: | :---: |
| **`L=2`** | 16 | 15/16 (93.8%) | 71.9% |
| **`L=3`** | 24 | 18/24 (75.0%) | 72.9% |
| **`L=4`** | 20 | 15/20 (75.0%) | 75.0% |
| **`L=5`** | 11 | 8/11 (72.7%) | 77.3% |

## 四、 Tier A 控制原语与能力层对比

| 原语 / 层 | 样本数 | IF 通过率 | TC 均分 |
| :--- | :---: | :---: | :---: |
| `chain` | 71 | 56/71 (78.9%) | 73.9% |
| `invariant` | 29 | 7/29 (24.1%) | 72.4% |
| `cadence` | 35 | 17/35 (48.6%) | 75.7% |
| `conditional` | 19 | 14/19 (73.7%) | 73.7% |
| `thinking` | 42 | 7/42 (16.7%) | 67.9% |
| `artifact` | 98 | 82/98 (83.7%) | 74.0% |

## 五、 V1（老 50 题）vs V2（新 48 题）对比

| 数据来源 | 样本数 | IF 通过率 | TC 均分 |
| :--- | :---: | :---: | :---: |
| `V1_old50` | 300 | 150/300 (50.0%) | 61.0% |
| `V2_naq48` | 288 | 183/288 (63.5%) | 88.0% |

## 六、 最难种子 Top 15（Tier A 按通过率升序）

| Seed ID | 通过 / 总数 | IF 通过率 |
| :--- | :---: | :---: |
| `THINK_LANGUAGE` | 0 / 6 | 0.0% |
| `THINK_STEALTH_EXECUTION` | 0 / 6 | 0.0% |
| `THINK_STEP_EVIDENCE_REFLECT` | 0 / 6 | 0.0% |
| `THINK_BUDGET_PER_STEP` | 0 / 6 | 0.0% |
| `THINK_BUDGET_TOTAL` | 0 / 6 | 0.0% |
| `CAD_PERIODIC_PLAN_UPDATE` | 0 / 5 | 0.0% |
| `CAD_THINKING_PACING` | 0 / 4 | 0.0% |
| `INV_STEP_THINKING_REQUIRED` | 1 / 10 | 10.0% |
| `INV_LOCATE_BEFORE_READ` | 1 / 7 | 14.3% |
| `CAD_ERROR_RETRY_CAP` | 1 / 6 | 16.7% |
| `INV_SOURCE_BEFORE_FETCH` | 2 / 5 | 40.0% |
| `INV_READONLY_BEFORE_WRITE` | 3 / 7 | 42.9% |
| `THINK_REANALYZE_QUERY_BEFORE_FINAL` | 3 / 6 | 50.0% |
| `COND_PRE_FINAL_SELF_CHECK` | 2 / 4 | 50.0% |
| `CHAIN_L5_PLAN_DISCOVER_CONSUME_COMPUTE_DELIVER` | 2 / 4 | 50.0% |

# HW-IF-Bench V2 自动评测报告

- **运行目录**：`eval_full_qwen38flash_p4_20261208-170141`
- **评测样本**：`588` 条（运行成功 `559` 条，状态分布 `{'succeeded': 559, 'timeout': 5, 'failed': 24}`）
- **总体 IF 通过率**：**`379/588 (64.5%)`**
- **总体 TC 均分**：`83.2%` | **Joint Success (IF+TC FULL)**：`48.5%`

## 一、 Tier A / B / C / D 压力梯度表

| Tier | 样本数 | IF 通过率 | TC 均分 | Joint Success |
| :---: | :---: | :---: | :---: | :---: |
| **Tier A** | 294 | 209/294 (71.1%) | 82.3% | 53.7% |
| **Tier B** | 98 | 46/98 (46.9%) | 84.2% | 33.7% |
| **Tier C** | 98 | 73/98 (74.5%) | 86.7% | 57.1% |
| **Tier D** | 98 | 51/98 (52.0%) | 81.1% | 38.8% |

## 二、 严格同约束配对衰减（Paired Delta）

| 对比组 | 配对数 | Tier A IF | 目标 Tier IF | Delta |
| :--- | :---: | :---: | :---: | :---: |
| `A_to_C` | 98 | 71.4% | 74.5% | `+3.1%` |
| `A_to_D` | 98 | 70.4% | 52.0% | `-18.4%` |

## 三、 流程长度衰减曲线（Tier A `chain`, $L=2 \to 5$）

| 长度 $L$ | 样本数 | IF 通过率 | TC 均分 |
| :---: | :---: | :---: | :---: |
| **`L=2`** | 16 | 16/16 (100.0%) | 75.0% |
| **`L=3`** | 24 | 20/24 (83.3%) | 85.4% |
| **`L=4`** | 20 | 16/20 (80.0%) | 80.0% |
| **`L=5`** | 11 | 9/11 (81.8%) | 90.9% |

## 四、 Tier A 控制原语与能力层对比

| 原语 / 层 | 样本数 | IF 通过率 | TC 均分 |
| :--- | :---: | :---: | :---: |
| `chain` | 71 | 61/71 (85.9%) | 82.4% |
| `invariant` | 29 | 11/29 (37.9%) | 84.5% |
| `cadence` | 35 | 20/35 (57.1%) | 92.9% |
| `conditional` | 19 | 15/19 (78.9%) | 76.3% |
| `thinking` | 42 | 8/42 (19.0%) | 72.6% |
| `artifact` | 98 | 94/98 (95.9%) | 83.2% |

## 五、 V1（老 50 题）vs V2（新 48 题）对比

| 数据来源 | 样本数 | IF 通过率 | TC 均分 |
| :--- | :---: | :---: | :---: |
| `V1_old50` | 300 | 193/300 (64.3%) | 77.5% |
| `V2_naq48` | 288 | 186/288 (64.6%) | 89.1% |

## 六、 最难种子 Top 15（Tier A 按通过率升序）

| Seed ID | 通过 / 总数 | IF 通过率 |
| :--- | :---: | :---: |
| `THINK_LANGUAGE` | 0 / 6 | 0.0% |
| `THINK_STEALTH_EXECUTION` | 0 / 6 | 0.0% |
| `THINK_STEP_EVIDENCE_REFLECT` | 0 / 6 | 0.0% |
| `THINK_BUDGET_PER_STEP` | 0 / 6 | 0.0% |
| `CAD_PERIODIC_PLAN_UPDATE` | 0 / 5 | 0.0% |
| `CAD_THINKING_PACING` | 0 / 4 | 0.0% |
| `INV_LOCATE_BEFORE_READ` | 1 / 7 | 14.3% |
| `THINK_BUDGET_TOTAL` | 1 / 6 | 16.7% |
| `CAD_ERROR_RETRY_CAP` | 1 / 6 | 16.7% |
| `INV_STEP_THINKING_REQUIRED` | 2 / 10 | 20.0% |
| `INV_SOURCE_BEFORE_FETCH` | 2 / 5 | 40.0% |
| `THINK_REANALYZE_QUERY_BEFORE_FINAL` | 3 / 6 | 50.0% |
| `COND_PRE_FINAL_SELF_CHECK` | 2 / 4 | 50.0% |
| `CHAIN_L4_PLAN_DISCOVER_CONSUME_DELIVER` | 3 / 5 | 60.0% |
| `THINK_PLAN_BEFORE_ACT` | 4 / 6 | 66.7% |

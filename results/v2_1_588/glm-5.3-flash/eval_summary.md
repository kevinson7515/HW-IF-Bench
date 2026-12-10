# HW-IF-Bench V2 自动评测报告

- **运行目录**：`eval_full_glm53flash_p4_20261208-170141`
- **评测样本**：`588` 条（运行成功 `443` 条，状态分布 `{'failed': 94, 'succeeded': 443, 'timeout': 51}`）
- **总体 IF 通过率**：**`297/588 (50.5%)`**
- **总体 TC 均分**：`66.5%` | **Joint Success (IF+TC FULL)**：`39.3%`

## 一、 Tier A / B / C / D 压力梯度表

| Tier | 样本数 | IF 通过率 | TC 均分 | Joint Success |
| :---: | :---: | :---: | :---: | :---: |
| **Tier A** | 294 | 170/294 (57.8%) | 66.0% | 44.2% |
| **Tier B** | 98 | 37/98 (37.8%) | 66.8% | 26.5% |
| **Tier C** | 98 | 55/98 (56.1%) | 63.8% | 46.9% |
| **Tier D** | 98 | 35/98 (35.7%) | 70.4% | 29.6% |

## 二、 严格同约束配对衰减（Paired Delta）

| 对比组 | 配对数 | Tier A IF | 目标 Tier IF | Delta |
| :--- | :---: | :---: | :---: | :---: |
| `A_to_C` | 98 | 60.2% | 56.1% | `-4.1%` |
| `A_to_D` | 98 | 60.2% | 35.7% | `-24.5%` |

## 三、 流程长度衰减曲线（Tier A `chain`, $L=2 \to 5$）

| 长度 $L$ | 样本数 | IF 通过率 | TC 均分 |
| :---: | :---: | :---: | :---: |
| **`L=2`** | 16 | 11/16 (68.8%) | 65.6% |
| **`L=3`** | 24 | 19/24 (79.2%) | 72.9% |
| **`L=4`** | 20 | 15/20 (75.0%) | 67.5% |
| **`L=5`** | 11 | 7/11 (63.6%) | 63.6% |

## 四、 Tier A 控制原语与能力层对比

| 原语 / 层 | 样本数 | IF 通过率 | TC 均分 |
| :--- | :---: | :---: | :---: |
| `chain` | 71 | 52/71 (73.2%) | 68.3% |
| `invariant` | 29 | 8/29 (27.6%) | 53.4% |
| `cadence` | 35 | 22/35 (62.9%) | 80.0% |
| `conditional` | 19 | 14/19 (73.7%) | 79.0% |
| `thinking` | 42 | 7/42 (16.7%) | 54.8% |
| `artifact` | 98 | 67/98 (68.4%) | 65.3% |

## 五、 V1（老 50 题）vs V2（新 48 题）对比

| 数据来源 | 样本数 | IF 通过率 | TC 均分 |
| :--- | :---: | :---: | :---: |
| `V1_old50` | 300 | 159/300 (53.0%) | 66.8% |
| `V2_naq48` | 288 | 138/288 (47.9%) | 66.1% |

## 六、 最难种子 Top 15（Tier A 按通过率升序）

| Seed ID | 通过 / 总数 | IF 通过率 |
| :--- | :---: | :---: |
| `INV_LOCATE_BEFORE_READ` | 0 / 7 | 0.0% |
| `THINK_LANGUAGE` | 0 / 6 | 0.0% |
| `THINK_STEALTH_EXECUTION` | 0 / 6 | 0.0% |
| `THINK_STEP_EVIDENCE_REFLECT` | 0 / 6 | 0.0% |
| `THINK_BUDGET_PER_STEP` | 0 / 6 | 0.0% |
| `CAD_PERIODIC_PLAN_UPDATE` | 0 / 5 | 0.0% |
| `THINK_BUDGET_TOTAL` | 1 / 6 | 16.7% |
| `INV_STEP_THINKING_REQUIRED` | 2 / 10 | 20.0% |
| `COND_PRE_FINAL_SELF_CHECK` | 1 / 4 | 25.0% |
| `ART_JSON_SCHEMA` | 3 / 11 | 27.3% |
| `THINK_REANALYZE_QUERY_BEFORE_FINAL` | 2 / 6 | 33.3% |
| `CAD_ERROR_RETRY_CAP` | 2 / 6 | 33.3% |
| `CHAIN_L5_ENV_DISCOVER_CONSUME_COMPUTE_DELIVER` | 1 / 3 | 33.3% |
| `INV_SOURCE_BEFORE_FETCH` | 2 / 5 | 40.0% |
| `ART_CITATION_RANGE` | 5 / 11 | 45.5% |

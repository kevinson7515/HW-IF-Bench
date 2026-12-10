# HW-IF-Bench V2 自动评测报告

- **运行目录**：`dsh-runs/eval_pilot_pangu_v22_s2_pro_p8_20261203-130610`
- **评测样本**：`588` 条（运行成功 `553` 条，状态分布 `{'succeeded': 553, 'timeout': 4, 'failed': 31}`）
- **总体 IF 通过率**：**`294/588 (50.0%)`**
- **总体 TC 均分**：`84.4%` | **Joint Success (IF+TC FULL)**：`39.5%`

## 一、 Tier A / B / C / D 压力梯度表

| Tier | 样本数 | IF 通过率 | TC 均分 | Joint Success |
| :---: | :---: | :---: | :---: | :---: |
| **Tier A** | 294 | 173/294 (58.8%) | 85.2% | 46.6% |
| **Tier B** | 98 | 27/98 (27.6%) | 83.2% | 19.4% |
| **Tier C** | 98 | 63/98 (64.3%) | 80.1% | 49.0% |
| **Tier D** | 98 | 31/98 (31.6%) | 87.2% | 28.6% |

## 二、 严格同约束配对衰减（Paired Delta）

| 对比组 | 配对数 | Tier A IF | 目标 Tier IF | Delta |
| :--- | :---: | :---: | :---: | :---: |
| `A_to_C` | 98 | 59.2% | 64.3% | `+5.1%` |
| `A_to_D` | 98 | 59.2% | 31.6% | `-27.6%` |

## 三、 流程长度衰减曲线（Tier A `chain`, $L=2 \to 5$）

| 长度 $L$ | 样本数 | IF 通过率 | TC 均分 |
| :---: | :---: | :---: | :---: |
| **`L=2`** | 16 | 10/16 (62.5%) | 75.0% |
| **`L=3`** | 24 | 17/24 (70.8%) | 87.5% |
| **`L=4`** | 20 | 11/20 (55.0%) | 85.0% |
| **`L=5`** | 11 | 9/11 (81.8%) | 90.9% |

## 四、 Tier A 控制原语与能力层对比

| 原语 / 层 | 样本数 | IF 通过率 | TC 均分 |
| :--- | :---: | :---: | :---: |
| `chain` | 71 | 47/71 (66.2%) | 84.5% |
| `invariant` | 29 | 11/29 (37.9%) | 84.5% |
| `cadence` | 35 | 17/35 (48.6%) | 90.0% |
| `conditional` | 19 | 11/19 (57.9%) | 92.1% |
| `thinking` | 42 | 6/42 (14.3%) | 85.7% |
| `artifact` | 98 | 81/98 (82.7%) | 82.7% |

## 五、 V1（老 50 题）vs V2（新 48 题）对比

| 数据来源 | 样本数 | IF 通过率 | TC 均分 |
| :--- | :---: | :---: | :---: |
| `V1_old50` | 300 | 149/300 (49.7%) | 85.2% |
| `V2_naq48` | 288 | 145/288 (50.3%) | 83.5% |

## 六、 最难种子 Top 15（Tier A 按通过率升序）

| Seed ID | 通过 / 总数 | IF 通过率 |
| :--- | :---: | :---: |
| `THINK_STEALTH_EXECUTION` | 0 / 6 | 0.0% |
| `THINK_STEP_EVIDENCE_REFLECT` | 0 / 6 | 0.0% |
| `THINK_BUDGET_PER_STEP` | 0 / 6 | 0.0% |
| `THINK_BUDGET_TOTAL` | 0 / 6 | 0.0% |
| `CAD_PERIODIC_PLAN_UPDATE` | 0 / 5 | 0.0% |
| `COND_PRE_FINAL_SELF_CHECK` | 0 / 4 | 0.0% |
| `INV_LOCATE_BEFORE_READ` | 1 / 7 | 14.3% |
| `THINK_LANGUAGE` | 1 / 6 | 16.7% |
| `CAD_THINKING_PACING` | 1 / 4 | 25.0% |
| `ART_ANSWER_LENGTH` | 3 / 11 | 27.3% |
| `INV_STEP_THINKING_REQUIRED` | 3 / 10 | 30.0% |
| `THINK_PLAN_BEFORE_ACT` | 2 / 6 | 33.3% |
| `CAD_ERROR_RETRY_CAP` | 2 / 6 | 33.3% |
| `COND_ERROR_BRANCH_PROTOCOL` | 2 / 6 | 33.3% |
| `CHAIN_L4_PLAN_ENV_DISCOVER_CONSUME` | 2 / 6 | 33.3% |

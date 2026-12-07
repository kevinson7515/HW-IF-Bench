#!/usr/bin/env bash
# 本地 / 登录节点运行 DSH 的环境变量模板
# 使用方式：复制为 scripts/env.local.sh（不要提交到 git）并填入你的网关与密钥覆盖项，
# 或直接通过 .secrets/ 目录下的单行密钥文件自动加载。

# 1. 模型提供方选择：company-deepseek（默认）| company-glm | company-qwen | company-minimax | pangu | pangu92b
export DSH_MODEL_PROVIDER="${DSH_MODEL_PROVIDER:-company-deepseek}"

# 2. 各模型 API_KEY 与 BASE_URL（导出环境变量的优先级高于 .secrets/ 文件）
# 统一 OpenAI-compatible 网关覆盖（glm-5.3-flash / qwen3.8-flash / MiniMax-M3 / deepseek 均可复用）：
# export COMPANY_GATEWAY_BASE_URL="http://YOUR_GATEWAY_HOST:PORT/v1"
# export COMPANY_GATEWAY_API_KEY="sk-..."

# 也可按模型单独覆盖 BASE_URL / API_KEY / CONTEXT_WINDOW / MAX_TOKENS：
# export COMPANY_DEEPSEEK_BASE_URL="https://api.deepseek.com/v1"
# export COMPANY_DEEPSEEK_API_KEY="sk-..."
# export COMPANY_GLM_BASE_URL="http://YOUR_GATEWAY_HOST:PORT/v1"
# export COMPANY_GLM_API_KEY="sk-..."
# export COMPANY_QWEN_BASE_URL="http://YOUR_GATEWAY_HOST:PORT/v1"
# export COMPANY_QWEN_API_KEY="sk-..."
# export COMPANY_MINIMAX_BASE_URL="http://YOUR_GATEWAY_HOST:PORT/v1"
# export COMPANY_MINIMAX_API_KEY="sk-..."

# 全局覆盖单个模型的上下文窗口与输出上限（也可在命令行传 --context-window / --max-tokens）：
# export DSH_MODEL_CONTEXT_WINDOW="131072"
# export DSH_MODEL_MAX_TOKENS="32768"

# 盘古路由（凭证可导出环境变量或放入 .secrets/*.yml）：
# export PANGU_BASE_URL="http://YOUR_PANGU_HOST:PORT/v1"
# export PANGU_API_KEY="..."
# export PANGU92B_BASE_URL="https://YOUR_APIGW_HOST/api/pangu/v1"
# export PANGU92B_API_KEY="Bearer 后面的真实 Key"
# export PANGU92B_HW_ID="YOUR_HW_ID"
# export PANGU92B_APP_KEY="YOUR_HW_APP_KEY"

# 3. 联网检索（Serper）与代码沙箱（E2B）
# 默认读取 .secrets/serper-api-key 与 .secrets/e2b-api-key；也可在此直接导出覆盖：
export SERPER_BASE_URL="${SERPER_BASE_URL:-https://yibuapi.com}"
export SERPER_AUTH_MODE="${SERPER_AUTH_MODE:-auto}" # 可选: auto | bearer | x-api-key
# export SERPER_API_KEY="..."
# export E2B_API_KEY="..."

# 4. 代理与内网直连设置
# run_naq_baseline_local.sh 默认将 DSH_HTTP_PROXY 设为空字符串（直连，不用原集群 174.0.250.13:3128）。
# 若当前节点需要临时走本地替代代理端口，改为填入你的代理地址即可：
export DSH_HTTP_PROXY=""
# export DSH_HTTP_PROXY="http://127.0.0.1:7890"
# 若走代理且公司模型网关是内网地址不走代理，设成 1：
# export DSH_COMPANY_API_NO_PROXY=1

# 5. 基线运行行为开关
export DSH_SIM_USER="${DSH_SIM_USER:-0}"           # 0=纯单轮基线（不调 Qwen 模拟用户）；1=启用模拟用户
export DSH_QUERY_CHECK="${DSH_QUERY_CHECK:-1}"     # 启动前先校对题目数和附件
export DSH_EXPECTED_TASKS="${DSH_EXPECTED_TASKS:-48}"


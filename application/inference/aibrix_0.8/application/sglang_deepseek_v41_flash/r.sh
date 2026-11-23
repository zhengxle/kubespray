#!/bin/bash
# start_router.sh — SGLang Router for PD Disaggregation
set -e

# ---- 网络接口（与 P/D 节点保持一致） ----
export GLOO_SOCKET_IFNAME=eno0
export MCCL_SOCKET_IFNAME=eno0

# ---- P / D 节点地址 ----
# Prefill 地址格式: http://<api_host>:<api_port> <bootstrap_port>
readonly PREFILL_1_ADDR="http://172.16.130.91:8002 8998"
readonly PREFILL_2_ADDR="http://172.16.130.91:8004 8999"
# Decode 地址格式: http://<api_host>:<api_port>
readonly DECODE_ADDR="http://172.16.130.92:8003"

# ---- Router 自身监听地址 ----
readonly ROUTER_HOST="0.0.0.0"
readonly ROUTER_PORT=30000

# ---- 路由策略（可按需调整） ----
# 默认 cache_aware；也可为 P/D 分别指定，例如：
# --prefill-policy cache_aware --decode-policy power_of_two
POLICY_ARGS="--policy cache_aware"

# ---- 日志 ----
SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
LOG_DIR="${SCRIPT_DIR}/server_logs/router_$(date '+%Y%m%d_%H%M%S')_$$"
mkdir -p "$LOG_DIR"
echo "Logs: $LOG_DIR"
log_file="${LOG_DIR}/router.log"

# ---- 启动 Router ----
python3 -m sglang_router.launch_router \
    --pd-disaggregation \
    --prefill ${PREFILL_1_ADDR} \
    --prefill ${PREFILL_2_ADDR} \
    --decode ${DECODE_ADDR} \
    --host ${ROUTER_HOST} \
    --port ${ROUTER_PORT} \
    ${POLICY_ARGS} \
    --log-level info \
    2>&1 | tee "$log_file"



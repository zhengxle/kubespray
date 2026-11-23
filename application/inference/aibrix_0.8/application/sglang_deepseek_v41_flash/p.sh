# export CUDA_VISIBLE_DEVICES=8,9,10,11,12,13,14,15
# export MACA_VISIBLE_DEVICES=8,9,10,11,12,13,14,15
export CUDA_VISIBLE_DEVICES=0,1,2,3,4,5,6,7
export MACA_VISIBLE_DEVICES=0,1,2,3,4,5,6,7
export model_path=/model/metax-tech/DeepSeek-V4.1-Flash-1017-W4A8/
export PATH=/opt/conda/bin:$PATH
export MACA_PATH=/opt/maca
export MACA_CLANG_PATH=${MACA_PATH}/mxgpu_llvm/bin
export MXSHMEM_LIB_PATH=/opt/maca/mxshmem
export LD_LIBRARY_PATH=${MXSHMEM_LIB_PATH}/lib:${MACA_PATH}/mxgdrcopy/lib/:${MACA_PATH}/lib:${MACA_PATH}/ompi/lib:${MACA_PATH}/mxgpu_llvm/lib
export NVSHMEM_DISABLE_CUDA_VMM=1
export NVSHMEM_SYMMETRIC_SIZE=221225472
export MXSHMEM_MEM_GRANULARITY=1g

readonly main_node=172.16.130.91
readonly mooncake_ib_device="mlx5_ib0"

export GLOO_SOCKET_IFNAME=eno0
export MCCL_SOCKET_IFNAME=eno0
export MXSHMEM_BOOTSTRAP_UID_SOCK_IFNAME=eno0
export MCCL_IB_HCA=mlx5_ib1,mlx5_ib2,mlx5_ib3,mlx5_ib4,mlx5_ib5,mlx5_ib6,mlx5_ib7


export SGLANG_DISAGGREGATION_BOOTSTRAP_TIMEOUT=600
export MACA_SMALL_PAGESIZE_ENABLE="1"
export TRITON_ENABLE_MACA_OPT_MOVE_DOT_OPERANDS_OUT_LOOP="1"
export TRITON_ENABLE_MACA_CHAIN_DOT_OPT="1"
export PYTORCH_ENABLE_PG_HIGH_PRIORITY_STREAM="1"
export MACA_QUEUE_SCHEDULE_POLICY="1"
export TORCH_CUDA_ARCH_LIST="8.0 8.6+PTX"
export MC_MACA_HOST_TRANSPORT=1

export LD_LIBRARY_PATH=/opt/maca/tools/cu-bridge/lib:$LD_LIBRARY_PATH
export SGLANG_DSV4_INDEX_CACHE_TYPE="int8"
export SGLANG_ENABLE_DSV41_ENGRAM_HOST_TABLE="true"
export SGLANG_DSV41_ENGRAM_HOST_TABLE_LAYOUT="per_rank"
export SGLANG_SKIP_SGL_KERNEL_VERSION_CHECK=1
export SGLANG_DSPARK_SEPARATE_EMBED_AND_LMHEAD=1
export MXSHMEM_IB_DISABLE_DMABUF=1
export SGLANG_ENABLE_JIT_DEEPGEMM=1
export SGLANG_DSV4_PD_SWA_BUDGET_FIX="1"

export MACA_EXT_DIRECT_DISPATCH=0

export MX_ENABLE_FUSE_MHC_PRE=1
export MX_ENABLE_FUSE_SILUMUL_QUANT=1
export MX_ENABLE_FUSE_RMSNORM_QUANT_PREFILL=1

# # 这个是mega mhc环境变量
# export SGLANG_OPT_DSV41_MEGA_MHC=1

args=(
    --model-path=$model_path
    --host=0.0.0.0
    --port=8002
    --dist-init-addr=$main_node:1099
    --nnodes=1
    --node-rank=0
    --trust-remote-code
    --disable-radix-cache
    --disable-chunked-prefix-cache
    --enable-decoder-swa-bounded-replay
    --mem-fraction-static=0.8
    --log-level=info
    --kv-cache-dtype=int8
    --soft-watchdog-timeout=3600
    --watchdog-timeout=3600
    --max-running-requests=32
    --chunked-prefill-size=32768
    --tp-size=8
    --pp-size=1
    --dp-size=1
    --disable-overlap-schedule
    --disable-shared-experts-fusion
    --cuda-graph-backend-prefill=disabled
    --enable-prefill-cp
    --cp-strategy=interleave
    --speculative-algorithm=DSPARK
)

args+=(
    --disaggregation-mode=prefill
    --disaggregation-ib-device="mlx5_ib0"
)
SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
LOG_DIR="${SCRIPT_DIR}/server_logs/prefill_$(date '+%Y%m%d_%H%M%S')_$$"
mkdir -p "$LOG_DIR"
echo "Logs: $LOG_DIR"

log_file="${LOG_DIR}/prefill_0.log"

python3 -m sglang.launch_server ${args[@]} 2>&1 | tee "$log_file"


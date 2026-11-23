export CUDA_VISIBLE_DEVICES=0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15
export MACA_VISIBLE_DEVICES=0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15
export model_path=/model/metax-tech/DeepSeek-V4.1-Flash-1017-W4A8/
export MACA_PATH=/opt/maca
export MACA_CLANG_PATH=${MACA_PATH}/mxgpu_llvm/bin
export MXSHMEM_LIB_PATH=/opt/maca/mxshmem
export LD_LIBRARY_PATH=${MXSHMEM_LIB_PATH}/lib:${MACA_PATH}/mxgdrcopy/lib/:${MACA_PATH}/lib:${MACA_PATH}/ompi/lib:${MACA_PATH}/mxgpu_llvm/lib
export NVSHMEM_DISABLE_CUDA_VMM=1
export NVSHMEM_SYMMETRIC_SIZE=221225472
export MXSHMEM_MEM_GRANULARITY=1g


readonly main_node=172.16.130.92

export GLOO_SOCKET_IFNAME=eno0

export MCCL_IB_HCA=mlx5_ib1,mlx5_ib2,mlx5_ib3,mlx5_ib4,mlx5_ib5,mlx5_ib6,mlx5_ib7
export MCCL_SOCKET_IFNAME=eno0
export MXSHMEM_BOOTSTRAP_UID_SOCK_IFNAME=eno0

# ============================================================================
# MC3-14527: mxshmem 必须显式指定 IB 网卡列表。
# 不设置时它会默认把 mlx5_2 / mlx5_8（前端以太网 / RoCE 口）也算进去，
# 在这些口上 ibv_modify_qp() 返回 EINVAL(22)，接着
# ep_connect -> mxshmemi_setup_connections -> mxshmemi_init_thread 全部失败；
# 其它 rank 因为连不上已经死掉的 rank，会刷 "Connection refused, retrying"。
# 这里只列 InfiniBand 计算口（mlx5_0 留给 mooncake 做 PD KV 传输）。
# 本机探测：bash /opt/maca/tools/communication/mxdeepep/get_ib_hcas.sh -v
# ============================================================================
export MXSHMEM_HCA_LIST=mlx5_ib1,mlx5_ib2,mlx5_ib3,mlx5_ib4,mlx5_ib5,mlx5_ib6,mlx5_ib7

readonly mooncake_ib_device="mlx5_ib0"

export SGLANG_DISAGGREGATION_BOOTSTRAP_TIMEOUT=600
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

export SGLANG_ENABLE_JIT_DEEPGEMM=1
export NVSHMEM_SYMMETRIC_SIZE=3g
export DEEPEP_MORE_EXPERTS=1
export SGLANG_DEEPEP_BF16_DISPATCH=1
export SGLANG_JIT_DEEPGEMM_PRECOMPILE=0
export SGLANG_DSPARK_NUM_PHYSICAL_EXPERTS=384
export SGLANG_DEEPEP_MAX_NUM_EXPERTS=384
#export SGLANG_ENABLE_DSV41_ENGRAM_MMAP=false

# 0.10镜像加上
export MX_ENABLE_FUSE_MHC_PRE=1
export MX_ENABLE_FUSE_SILUMUL_QUANT=1
export MX_ENABLE_FUSE_RMSNORM_QUANT=1
export MX_ENABLE_SBO_OVERLAP_DISPATCH=1

export MACA_EXT_DIRECT_DISPATCH=0

# # 这个是mega mhc环境变量
# export SGLANG_OPT_DSV41_MEGA_MHC=1

args=(
    --model-path=$model_path
    --host=0.0.0.0
    --port=8003
    --dist-init-addr=$main_node:1099
    --nnodes=1
    --node-rank=0
    --trust-remote-code
    --disable-radix-cache
    --disable-chunked-prefix-cache
    --mem-fraction-static=0.65
    --log-level=info
    --kv-cache-dtype=int8
    --soft-watchdog-timeout=3600
    --watchdog-timeout=3600
    --max-running-requests=128
    --cuda-graph-max-bs-decode=128
    --chunked-prefill-size=32768
    --tp-size=16
    --dp-size=16
    --cuda-graph-backend-prefill=disabled
    --enable-dp-lm-head
    --disable-overlap-schedule
    --enable-dp-attention
    --moe-a2a-backend=deepep
    --deepep-mode=low_latency
    --moe-runner-backend=deep_gemm
    --moe-dense-tp-size=1
    --speculative-algorithm=DSPARK
)


#args+=(
#    --disaggregation-mode=decode
#    --disaggregation-transfer-backend=fake
#)

args+=(
    --disaggregation-mode=decode
    --disaggregation-ib-device="mlx5_ib0"
)

# 这两个变量原脚本里没有定义，导致日志被写到 /server_logs 且文件名是 decode_.log
SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
node_id=${node_id:-0}

LOG_DIR="${SCRIPT_DIR}/server_logs/decode_$(date '+%Y%m%d_%H%M%S')_$$"
mkdir -p "$LOG_DIR"
echo "Logs: $LOG_DIR"

log_file="${LOG_DIR}/decode_${node_id}.log"

python3 -m sglang.launch_server ${args[@]} 2>&1 | tee "$log_file"



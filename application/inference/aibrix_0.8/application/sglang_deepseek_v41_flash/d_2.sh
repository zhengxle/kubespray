#!/bin/bash
set -x

readonly timestamp=$(date +%Y%m%d%H%M)
readonly script_dir="$(cd "$(dirname "$0")" && pwd)"
cd "$script_dir"
# export TIMESTAMP=$timestamp
# mkdir -p /sw_home/m00884/dump/${timestamp}

readonly node_rank=${1:-"0"}
readonly local_ip="$(ip route get 8.8.8.8 | grep -oP '(?<=src )\d+(\.\d+){3}')"
readonly ifname="$(ip route get 8.8.8.8 | grep -oP '(?<=dev )\S+')"
# readonly model_path=/mxstorage/pde_ai/models/model_quant_opt/DeepSeek/DeepSeek-V4-Flash_FlexSMQ-AWQ_W8A8/vllm_quant_model
# readonly model_path=/mxstorage/pde_ai/models/llm/DeepSeek/DeepSeek-V4-Flash-DSpark-W8A8-INT8/
# readonly model_path=/idfs/models/DeepSeek-V4-Flash_DSpark_W8A8/vllm_quant_model
# readonly model_path=/idfs/models/DeepSeek-V4-Flash_FlexSMQ-AWQ_W8A8/vllm_quant_model
readonly model_path=/idfs/models/DeepSeek-V4-Flash-0731-smq-w8a8/vllm_quant_model
# readonly model_path=/external/ai/models/LLM/DeepSeek/DeepSeek-V4-Flash-DSpark-W8A8-INT8/
# readonly model_path=/external/ai/models/LLM/DeepSeek/DeepSeek-V4-Flash_FlexSMQ-AWQ_W8A8/vllm_quant_model
readonly init_addr="$local_ip:5050"

export GLOO_SOCKET_IFNAME=$ifname
export LD_LIBRARY_PATH=/opt/maca/lib:$LD_LIBRARY_PATH
export MACA_QUEUE_SCHEDULE_POLICY=1
export MACA_SMALL_PAGESIZE_ENABLE=1
# export MCCL_IB_HCA=mlx5_1,mlx5_4,mlx5_5,mlx5_10
# export MCCL_IB_HCA=mlx5_0,mlx5_1,mlx5_4,mlx5_5,mlx5_6,mlx5_7,mlx5_9,mlx5_10
export MCCL_IB_HCA=mlx5_0,mlx5_1,mlx5_3,mlx5_4,mlx5_5,mlx5_6,mlx5_7,mlx5_10
# export MCCL_IB_HCA=mlx5_2
export MXSHMEM_PATH=/opt/maca
export MXSHMEM_DISABLE_CUDA_VMM=1
export MXSHMEM_IB_ENABLE_IBGDA=1
export MXSHMEM_IB_GID_INDEX=3
export MXSHMEM_HCA_LIST=${MCCL_IB_HCA}
export MXSHMEM_SYMMETRIC_SIZE=3g
export PYTHONFAULTHANDLER=1
export PYTORCH_ENABLE_PG_HIGH_PRIORITY_STREAM=1

export TRITON_DISABLE_MACA_OPT_MMA_PREFETCH=1
export TRITON_ENABLE_ELEMENTWISE_PK_FMA_OPT=True
export TRITON_ENABLE_MACA_CHAIN_DOT_OPT=1
export TRITON_ENABLE_MACA_COMPILER_INT8_OPT=1
export TRITON_ENABLE_MACA_OPT_MOVE_DOT_OPERANDS_OUT_LOOP=1
export SGLANG_DISAGGREGATION_WAITING_TIMEOUT=3600
export SGLANG_DEEPEP_NUM_MAX_DISPATCH_TOKENS_PER_RANK=128

# C588
# export MACA_VISIBLE_DEVICES=0,1,2,3,6,5,4,7,10,9,8,11,14,15,12,13
# C600
export MACA_VISIBLE_DEVICES=0,4,8,12,1,5,9,13,6,2,10,14,7,3,11,15
export SGLANG_ALLOW_OVERWRITE_LONGER_CONTEXT_LEN=1
export NOT_ALL_REDUCE_SCATTER=True
export ENABLE_MCTLASS_FUSED_MOE_PYTHON_API=1

export TORCH_CUDA_ARCH_LIST="8.0 8.6+PTX"
export MACA_GRAPH_OPTIMIZE_POLICY=0x1
export MACA_KERNEL_ARGS_POLICY=0x010E
export CLOSE_MEM_ALT_STREAM=1

export SGLANG_TORCH_PROFILER_DIR="./profiler/decode_${timestamp}"
mkdir -p $SGLANG_TORCH_PROFILER_DIR

export SGLANG_DSPARK_KERNEL_COMMIT_KV_PROJ="torch"
export SGLANG_ENABLE_JIT_DEEPGEMM=1
export SGLANG_DEEPEP_BF16_DISPATCH=1
export MX_ENABLE_FUSE_SILUMUL_QUANT=1
export MX_ENABLE_FUSE_RMSNORM_QUANT=1
export MX_DEEPEP_DISPATCH_PACK_ALIGN_SIZE=512
export USE_SGL_KERNEL_QUANT=False


TP=1
DP=16

args=(
    --dsa-decode-backend=flashmla_sparse
    --context-length=133120
    --mem-fraction-static=0.8
    # --disable-prefill-cuda-graph
    # --disable-decode-cuda-graph
    # --disable-overlap-schedule
    # --disable-shared-experts-fusion
    --disable-radix-cache
    --dist-init-addr=$init_addr
    --trust-remote-code

    --tp-size=$(($TP*$DP))
    --dp-size=$DP
    --ep-size=$(($TP*$DP))
    --dtype=auto
    --model-path=$model_path
    --host=$local_ip
    --port=7980
    --nnodes=1
    --node-rank=$node_rank

    --watchdog-timeout=3600
    --kv-cache-dtype=bf16
    --quantization=w8a8_int8
    --max-running-requests=$((20*$DP))
    --cuda-graph-max-bs-decode=20
    --chunked-prefill-size=$((256*$DP))
    --cuda-graph-bs-decode 1 2 3 4 5 6 7 8 10 12 14 16 18 20

    --moe-runner-backend=deep_gemm
    --moe-dense-tp-size=1
    --moe-a2a-backend=deepep
    --deepep-mode=low_latency
    --deepep-dispatcher-output-dtype=bf16

    --enable-dp-attention
    --enable-dp-lm-head

    --speculative-algorithm=DSPARK

    # --speculative-algo=EAGLE
    # --speculative-num-steps=2
    # --speculative-eagle-topk=1
    # --speculative-num-draft-tokens=3

    --disaggregation-ib-device=mlx5_2
    --disaggregation-mode=decode
    --disaggregation-transfer-backend=fake

    --tool-call-parser=deepseekv4
    --reasoning-parser=deepseek-v4    
)

output_dir="./logger/decode/${timestamp}"
log_file="${output_dir}/decode_${local_ip}-$node_rank.log"
mkdir -p "${output_dir}"

(set -x; export; python3 -m sglang.launch_server "${args[@]}") 2>&1 | tee "${log_file}"




#!/bin/bash
# 2024 - Modified by MetaX Integrated Circuits (Shanghai) Co., Ltd. All Rights Reserved.

export MACA_PATH=/opt/maca
export MACA_CLANG_PATH=${MACA_PATH}/mxgpu_llvm/bin
export MACA_CLANG=${MACA_PATH}/mxgpu_llvm
export DEVINFO_ROOT=${MACA_PATH}
export CUCC_PATH=${MACA_PATH}/tools/cu-bridge
export CUDA_PATH=${CUCC_PATH}
export PATH=${CUCC_PATH}:${MACA_PATH}/bin:${MACA_CLANG}/bin:${PATH}
export LD_LIBRARY_PATH=${MACA_PATH}/lib:${MACA_PATH}/mxgpu_llvm/lib:${LD_LIBRARY_PATH}

export CUDA_DEVICE_MAX_CONNECTIONS=1
export MACA_SMALL_PAGESIZE_ENABLE=1
export MCPYTORCH_DISABLE_PRINT=1
export MHA_USE_BLAS=ON
export MHA_BWD_NO_ATOMIC_F64=1
export MCCL_SOCKET_IFNAME="ens5f0np0"
export MCCL_MAX_NCHANNELS=16
export MCCL_P2P_LEVEL=SYS
export MCCL_IB_HCA=mlx5_0,mlx5_1
export MCCL_LIMIT_RING_LL_THREADTHRESHOLDS=1
export MCCL_ENABLE_FC=0
export FORCE_ACTIVATE_WAIT=1
export SET_DEVICE_NUMA_PREFERRED=1
export MAX_JOBS=20
export PYTORCH_ENABLE_SAME_RAND_A100=1
export PYTORCH_CUDA_ALLOC_CONF=expandable_segments:True
export NVTE_FLASH_ATTN=1
export NVTE_FUSED_ATTN=0

export NNODES=$NODE_NUM
GPUS_PER_NODE=8
GPU_NUM=$((${GPUS_PER_NODE}*${NNODES}))
WORLD_SIZE=$((${GPUS_PER_NODE}*${NNODES}))
export LAST_RANK=$((${WORLD_SIZE}-1))
export PYTHONPATH="/opt/conda"
export PATH=$PYTHONPATH/bin:${PATH}

DATA_PATH="/external/datasets/qwen-llava-bin/qwen-llava-output_text_document"
MODEL_PATH="/external/model/Qwen3.8-27B"

MBS=1
GBS=1024
ITERS=100
SEQ_LENGTH=8192
TP=4
PP=2
CP=1

CKPT_DIR="/external/ckpt/optim_27B-W${WORLD_SIZE}-TP${TP}-PP${PP}-CP${CP}"

param_count=$#
if [ $param_count -eq 1 ]; then
    MFU_ARGS="--device-tflops $1"
else
    MFU_ARGS=""
fi

# algorithm args (aligned to Qwen3.8-27B config.json)
GPT_ARGS=" \
    --num-layers 64 \
    --hidden-size 5120 \
    --ffn-hidden-size 17408 \
    --num-attention-heads 64 \
    --kv-channels 128 \
    --group-query-attention \
    --num-query-groups 4 \
    --seq-length ${SEQ_LENGTH} \
    --max-position-embeddings 131072 \
    --swiglu \
    --normalization RMSNorm \
    --position-embedding-type rope \
    --disable-bias-linear \
    --add-qkv-bias \
    --use-qkv-flash-attn \
    --norm-epsilon 1.0e-5 \
    --rotary-base 1000000 \
    --rotary-seq-len-interpolation-factor 1 \
    --attention-dropout 0.0 \
    --hidden-dropout 0.0 \
    --attention-softmax-in-fp32 \
    "

OPT_ARGS=" \
    --micro-batch-size ${MBS} \
    --global-batch-size ${GBS} \
    --lr 1.0e-5 \
    --train-iters ${ITERS} \
    --lr-decay-iters ${ITERS} \
    --lr-decay-style cosine \
    --min-lr 1.0e-6 \
    --lr-warmup-fraction 0.01 \
    --weight-decay 0.1 \
    --clip-grad 1.0 \
    --adam-beta1 0.9 \
    --adam-beta2 0.95 \
    --initial-loss-scale 4096 \
    --init-method-std 0.008 \
    --bf16 \
    "

OPTIMIZE_ARGS=" \
    --transformer-impl local \
    --use-distributed-optimizer \
    --use-flash-attn \
    --use-rotary-position-embeddings \
    --no-masked-softmax-fusion \
    --untie-embeddings-and-output-weights \
    --attention-backend flash \
    --accumulate-bf16 \
    "
    #--vocab-parallel-embedding-fusion \
    #--fuse-norm-wgrad-accumulation \
    #--use-flash-fusion \
    #--use-sdma-grad-comm \

MODEL_PARALLEL_ARGS=" \
    --tensor-model-parallel-size ${TP} \
    --pipeline-model-parallel-size ${PP} \
    --context-parallel-size ${CP} \
    --sequence-parallel \
    "

DATA_ARGS=" \
    --data-path ${DATA_PATH} \
    --tokenizer-type HuggingFaceTokenizer \
    --tokenizer-model ${MODEL_PATH} \
    --num-workers 8 \
    --split 998,1,1 \
    "

OUTPUT_ARGS=" \
    --save ${CKPT_DIR} \
    --load ${CKPT_DIR} \
    --eval-interval 80000 \
    --eval-iters -1 \
    --save-interval 10 \
    --log-interval 1 \
    "
    # 可按需开启以下参数：
    # --no-save-optim
    # --no-save-rng
    # --no-load-optim
    # --no-load-rng

DISTRIBUTED_ARGS=" \
    --nproc_per_node ${GPUS_PER_NODE} \
    --nnodes ${NNODES} \
    --node_rank ${NODE_RANK} \
    "

current_time=$(date "+%Y-%m-%d-%H-%M-%S")
logname="qwen3.8-27b_W${WORLD_SIZE}_TP${TP}_PP${PP}_CP${CP}_${current_time}.log"

/opt/conda/bin/pip3 install /external/model/dlrover/dlrover-0.6.1-py3-none-any.whl --no-deps
cd /workspace/Megatron-LM-0.16.0/examples
export TORCH_FORCE_NO_WEIGHTS_ONLY_LOAD=1

run_cmd="/opt/conda/bin/dlrover-run --max_restarts=3 \
    ${DISTRIBUTED_ARGS} ../pretrain_gpt.py \
    ${GPT_ARGS} \
    ${OPT_ARGS} \
    ${OPTIMIZE_ARGS} \
    ${MODEL_PARALLEL_ARGS} \
    ${DATA_ARGS} \
    ${OUTPUT_ARGS} \
    ${MFU_ARGS} \
    "

echo "${run_cmd}"
eval "${run_cmd}" 2>&1 | tee "${logname}"

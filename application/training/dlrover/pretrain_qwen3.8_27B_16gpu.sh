#! /bin/bash
# 2024 - Modified by MetaX Integrated Circuits (Shanghai) Co., Ltd. All Rights Reserved.
# Setting the environment variables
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
export MCCL_MAX_NCHANNELS=8
export MCCL_P2P_LEVEL=SYS
export MCCL_IB_HCA=mlx5_0,mlx5_1
export MCCL_LIMIT_RING_LL_THREADTHRESHOLDS=1
export FORCE_ACTIVATE_WAIT=1
export SET_DEVICE_NUMA_PREFERRED=1
export MAX_JOBS=20
export PYTORCH_ENABLE_SAME_RAND_A100=1
# Runs the "LLaMA3-8B" parameter model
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
ITERS=100
TP=1
PP=2


param_count=$#
if [ $param_count -eq 1 ]; then
    MFU_ARGS="--device-tflops $1"
else
    MFU_ARGS=""
fi


# algorithm args
MODEL_ARGS=" \
    --num-layers 28 \
    --hidden-size 3584 \
    --ffn-hidden-size 18944 \
    --num-attention-heads 28 \
    --group-query-attention \
    --num-query-groups 4 \
    --seq-length 4096 \
    --max-position-embeddings 131072 \
    --swiglu \
    --normalization RMSNorm \
    --position-embedding-type rope \
    --disable-bias-linear \
    --add-qkv-bias \
    --norm-epsilon 1.0e-5 \
    --rotary-base 1000000 \
    --rotary-seq-len-interpolation-factor 1 \
    --global-batch-size 1024 \
    --attention-dropout 0.0 \
    --hidden-dropout 0.0 \
    --attention-softmax-in-fp32 \
    --accumulate-bf16 \
    "

OPT_ARGS=" \
    --lr 1.0e-5 \
    --train-iters $ITERS \
    --lr-decay-iters $ITERS \
    --lr-decay-style cosine \
    --min-lr 1.0e-6 \
    --weight-decay 0.1 \
    --clip-grad 1.0 \
    --adam-beta1 0.9 \
    --adam-beta2 0.95 \
    --init-method-std 0.008"

ALGO_ARGS="$MODEL_ARGS $OPT_ARGS"


DATA_ARGS=" \
    --data-path $DATA_PATH \
    --tokenizer-type HuggingFaceTokenizer \
    --tokenizer-model $MODEL_PATH \
    --num-workers 8 \
    --split 998,1,1 \
"

DISTRIBUTED_ARGS="
    --nproc_per_node $GPUS_PER_NODE \
    --nnodes $NNODES \
    --node_rank $NODE_RANK
"

TRAINING_ARGS=" \
    --micro-batch-size $MBS \
    --tensor-model-parallel-size $TP \
    --pipeline-model-parallel-size $PP \
    --sequence-parallel \
    --bf16 \
    --transformer-impl local \
    --use-distributed-optimizer \
    --use-flash-attn \
    --untie-embeddings-and-output-weights \
    --use-qkv-flash-attn \
    --use-flash-fusion \
    --attention-backend flash \
    --vocab-parallel-embedding-fusion \
    --log-interval 1 \
"

CHECKPOINTING_ARGS=" \
    --save /external/ckpt/optim_27B-W${WORLD_SIZE}-TP${TP}-PP${PP} \
    --load /external/ckpt/optim_27B-W${WORLD_SIZE}-TP${TP}-PP${PP} \
    --eval-interval 80000 \
    --save-interval 10 
    "
      # --no-save-optim \
      # --no-save-rng \
      # --no-load-optim \
      # --no-load-rng \


/opt/conda/bin/pip3 install /external/model/dlrover/dlrover-0.6.1-py3-none-any.whl --no-deps
cd /workspace/Megatron-LM-0.16.0/examples
export TORCH_FORCE_NO_WEIGHTS_ONLY_LOAD=1
run_cmd="/opt/conda/bin/dlrover-run --max_restarts=3 \
    $DISTRIBUTED_ARGS ../pretrain_gpt.py \
    $ALGO_ARGS \
    $DATA_ARGS \
    $TRAINING_ARGS \
    $MFU_ARGS \
    $CHECKPOINTING_ARGS
    "

echo ${run_cmd}
eval ${run_cmd}

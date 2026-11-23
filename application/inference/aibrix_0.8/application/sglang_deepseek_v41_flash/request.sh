while sleep 1; do
curl -i -sS -X POST "http://10.233.50.140:80/v1/chat/completions" \
  -H "Content-Type: application/json" \
  -H "model: deepseek-v41-flash-w4a8" \
  -H "routing-strategy: pd" \
  -d '{
    "model": "deepseek-v41-flash-w4a8",
    "messages": [{"role": "user", "content": "你好，验证 IB 下的 PD 推理"}],
    "max_tokens": 32,
    "stream": false
  }'

done

while [[ true ]]; do
	echo "==============$(date)==================="
curl -s http://localhost:8081/v1/completions -H "Content-Type: application/json" -H "routing-strategy: pd" -d '{  "model": "deepseek-r1-distill-8b", "prompt": "San Francisco is a", "max_tokens": 100 }'
	echo -e "\n========================================"
done

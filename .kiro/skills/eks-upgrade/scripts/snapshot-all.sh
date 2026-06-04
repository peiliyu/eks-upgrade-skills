#!/usr/bin/env bash
# 用法: snapshot-all.sh <region> [pre|post]
# 批量盘点指定区所有 EKS 集群, 调用同目录 snapshot.sh
set -euo pipefail

REGION="${1:?需要 region, 例: cn-north-1 或 cn-northwest-1}"
PHASE="${2:-pre}"
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

for c in $(aws eks list-clusters --region "${REGION}" --query 'clusters' --output text); do
  echo "=== ${c} (${REGION}) ==="
  bash "${DIR}/snapshot.sh" "${c}" "${REGION}" "${PHASE}"
done

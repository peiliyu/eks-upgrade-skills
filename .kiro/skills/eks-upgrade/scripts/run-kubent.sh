#!/usr/bin/env bash
# 用法: run-kubent.sh <target-version>   例: run-kubent.sh 1.34
# 依赖: kubectl 已配置只读上下文; curl, tar
set -euo pipefail

TARGET="${1:?需要提供目标版本, 例: 1.34}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

# 查找 kubent: 本地目录 > PATH > 自动下载
if [[ -x "${SCRIPT_DIR}/kubent" ]]; then
  KUBENT="${SCRIPT_DIR}/kubent"
elif command -v kubent >/dev/null 2>&1; then
  KUBENT="kubent"
else
  echo "kubent 未找到，使用官方脚本安装到 ${SCRIPT_DIR} ..." >&2
  TARGET_DIR="${SCRIPT_DIR}" sh -c "$(curl -sSL https://git.io/install-kubent)"
  KUBENT="${SCRIPT_DIR}/kubent"
fi

# -t 指定目标版本, 扫描整段跨度内将被移除/废弃的 API
"${KUBENT}" -t "${TARGET}"

# 废弃 API 检查 (kubent)

## 关键点
- 按**最终目标版本**扫描，而非仅下一个小版本；跨多个版本时废弃 API 是累加的。
- kubent 基于运行中资源与 Helm release 检测，结果需结合 CI/GitOps 仓库二次核对。

## 执行
脚本：`scripts/run-kubent.sh <target-version>`
- 需本地已配置 kubectl 上下文（只读权限可用）；两区集群需先切到对应 kubeconfig 上下文。
- 输出按目标版本过滤的废弃/移除 API 列表。

## 结果解读
- REMOVED：目标版本已移除，升级前必须改。
- DEPRECATED：仍可用但应尽快迁移。
- 对每条定位来源（manifest / Helm chart / operator）并给出替换 apiVersion。

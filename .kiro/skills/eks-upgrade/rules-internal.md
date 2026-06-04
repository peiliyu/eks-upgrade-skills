# 公司内部升级规范

> 与 AWS 官方建议性做法不同的公司约定；不重复官方/通用内容。

## 节点组升级方式（蓝绿替换）
- **不做原地 update-nodegroup-version**，采用新建节点组替换：
  1. **新建**目标版本节点组（新 LT + 新节点组一起创建）：
     - 根据旧节点组的 Launch Template 信息，自动创建新 LT（目标版本 AMI + AL2023 + nodeadm userdata）。
     - 保留原 NG 的 labels、容量类型、tags、安全组、IMDS 配置等。
     - 新 LT 和新节点组在同一步骤中完成，不需要手工预先创建 LT。
  2. **检查点（需人工确认）**：新节点全部 Ready 后，验证以下项目再继续：
     - 节点 OS 为 AL2023、kubelet 版本正确。
     - IMDS HopLimit=2、HttpTokens 符合预期。
     - Labels/maxPods 与预期一致。
     - 等待人工确认"可以开始驱逐"的指令后，再执行下一步。
  3. 给旧节点组所有节点打 **NoSchedule taint**（`node.kubernetes.io/upgrade=pending:NoSchedule`），确保新 pod 不再调度到旧节点。
  4. 逐节点**驱逐**（cordon + drain），遵守 PDB，分批迁移 pod 到新节点组。
  5. **缩容前检查点（需人工确认）**：
     - 旧节点上无非 DaemonSet pod（排除 aws-node/kube-proxy 等 DS）。
     - 所有 pod 状态健康（Running/Completed），Deployment/StatefulSet 副本数达标。
     - 等待人工确认"可以缩容"的指令后，再执行下一步。
  6. 验证后**缩容旧节点组**到 0，保留作回退模板。
- 旧空节点组的生命周期：**下次升级控制面前删除**。
  - 升级控制面前检查是否存在已缩容为 0 的旧节点组，若有则删除（避免版本偏差阻塞升级）。
  - 每轮蓝绿替换结束后，当前旧组缩容到 0 保留；下次升级时删除，形成循环。

## 节点组命名规范
- 格式：`ng-<role>-v<version>`，如 `ng-middleware-v131`、`ng-middleware-v134`。
- 缩容保留的旧组保持原名，下次升级前删除。

## addon 升级时机
- 连升控制面期间，addon 若仍在兼容列表内**保持不动**。
- 所有控制面升完、**升节点组前统一升一次** addon。
- **可直接升到目标控制面版本对应的推荐版本**，不需要像控制面那样逐小版本 +1。
- **升级顺序（串行，等前一个 ACTIVE 再升下一个）**：
  1. **vpc-cni** — 网络基础，其他 addon pod 创建/ENI 分配依赖它。
  2. **kube-proxy** — 依赖网络就绪，负责 Service 转发规则。
  3. **coredns** — 依赖前两者正常，pod 创建需要 IP 分配和网络连通。
- update-addon 必须显式带 `--configuration-values`（从快照取）；`--resolve-conflicts`：
  - NONE（默认）遇冲突失败，勿用；
  - 无带外修改 → OVERWRITE + 显式 configuration-values；
  - 有带外修改 → PRESERVE。

## AL2→AL2023
- 时机：**随节点组升级（蓝绿替换）同步完成**——新建节点组用 AL2023 新 LT。
- 必改项与校验见 al2023-migration.md。

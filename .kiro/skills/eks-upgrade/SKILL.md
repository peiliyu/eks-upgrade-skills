---
name: eks-upgrade
description: EKS 集群版本升级的完整流程，包含预检、控制面升级、addon 升级、节点组蓝绿替换。当用户要规划或执行 EKS 升级、需要升级步骤、废弃 API 检查、AL2023 迁移、集群盘点时使用。
---

# EKS 升级

> 规则优先级：公司规范（rules-internal.md）优先，除非违反 AWS 官方硬性前提（rules-aws-official.md 中标注为"硬性"的条目）。

## 核心红线
- 控制面逐版本 +1，不可跳级，不可降级。
- 默认只读；任何写操作需用户显式确认。
- 升级前后各做一次集群快照并 diff。

## 流程编排

### 0. 前置
- 起始/目标版本、跨几个小版本（版本与 skew 规则见 rules-aws-official.md）。
- 目标版本可用性核对：`aws eks describe-cluster-versions --region <r>`，
  status=STANDARD_SUPPORT 且按 endOfStandardSupportDate 评估升级后支持窗口。
- **删除旧空节点组**：检查是否存在上轮升级遗留的缩容为 0 的旧节点组，若有则删除（避免版本偏差阻塞控制面升级）。

### 1. 预检（只读）
- 废弃 API 检查（详见 kubent-check.md）：按最终目标版本扫整段跨度。
- EKS Upgrade Insights：`aws eks list-insights --cluster-name <c> --region <r>`，
  逐版本升级时每升一次复查一次。
- addon 兼容矩阵：`aws eks describe-addon-versions --kubernetes-version <目标> --addon-name <addon> --region <r>`。
- 组件版本偏差：kube-proxy / kubelet 落后控制面 → 升级前先追平。
- **控制面升级硬性前提核对**（子网/安全组/IAM，详见 rules-aws-official.md）：
  `get_eks_vpc_config` 或 `aws ec2 describe-subnets`（AvailableIpAddressCount）。
- PDB、副本数核对。
- 节点组 AMI/LT/labels/taints/容量类型记录（详见 cluster-inventory.md）。
- **Launch Template endpoint 一致性检查**：解码现有 LT 的 UserData，确认其中
  `apiServerEndpoint` 和 `certificateAuthority` 与当前集群实际值一致；新建 LT 时
  必须从 `aws eks describe-cluster` 获取最新 endpoint/CA 写入 nodeadm 配置，
  避免控制面升级后 endpoint 变化导致新节点无法注册。
- AL2023 改造需求确认（详见 al2023-migration.md）。

### 2. 执行顺序
1. 控制面逐版本 +1 升级，连升至目标版本；每升一版复查 insights。
2. addon 升级时机以 rules-internal.md 为准（连升期间兼容则不动，升节点组前统一升一次）。
3. 节点组按 rules-internal.md 蓝绿替换（新建→检查点→污点→驱逐→检查点→缩容旧组→留空组）；
   AL2→AL2023 随新建节点组完成（详见 al2023-migration.md）。

### 3. 验证与回滚
- 验证点：节点 Ready、核心 addon 正常、关键工作负载健康。
- 升级前后 inventory diff，确认配置保留。
- 回滚：控制面不可降级；依赖蓝绿留下的旧节点组与工作负载层面回退预案。

## 写操作
默认只读。update-cluster / update-addon / 节点组操作等写动作，需用户显式确认。

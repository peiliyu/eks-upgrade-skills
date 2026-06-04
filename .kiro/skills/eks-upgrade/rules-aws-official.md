# AWS 官方 EKS 升级规则

> 来源：AWS 官方文档（update-cluster + best-practices/cluster-upgrades）。摘要，以官方最新为准。

## 控制面升级硬性前提
- 子网需有**≥5 可用 IP**（升级时新建集群 ENI）；不足需先 UpdateClusterConfiguration 增加子网。
- 相关子网**安全组须放通集群通信**（新 ENI 可能落在不同子网）。
- EKS 集群 **IAM 角色**仍存在且权限正常；若开启 secret 加密，需有 KMS key 权限。
- 核对：`aws ec2 describe-subnets`（AvailableIpAddressCount）。

## 版本与偏差
- 控制面**一次只能升一个小版本**，不可跳级。
- kubelet 与 apiserver：≥1.28 起最多落后 3 个小版本（之前为 2）。
- vpc-cni 若低于 1.8.0，升级前建议先升。

## 控制面升级行为
- **不可暂停/停止**；检查失败自动回滚到原版本，运行应用不受影响。
- 升级后**不可降级**。
- API server 端点 IP 会变，客户端须能重连（较新 kubectl 自动处理）。
- Insights 约 24h 刷新；废弃 API 用量按滚动 30 天窗口统计。

## addon
- 控制面升级**不会自动升级** addon。
- EKS Add-ons **可直接升到目标版本**（无逐版本硬性限制），但 vpc-cni 官方建议逐小版本升级（v1.12+ 需先到 v1.7）。
- 升级时可带 `--configuration-values` + `--resolve-conflicts`。
- **升级顺序**：vpc-cni（网络基础） → kube-proxy（Service 转发） → coredns（DNS 解析），串行等待前一个 ACTIVE。

## 废弃/移除 API
- 升控制面前必须识别并整改已移除 API（静态 manifest 扫描比 live 集群更准）。
- 工具：Cluster Insights、kubent、pluto；可监控 `apiserver_requested_deprecated_apis` 指标。

## 工作负载可用性
- 配置 **PDB** + **topologySpreadConstraints**，保证节点滚动期间工作负载平滑迁移。
- 升级前可备份集群（Velero；IAM 等 AWS 资源不在其范围）。

## 官方建议顺序（参考，公司可覆盖）
1. 预检（Insights + 废弃 API + 集群健康）。
2. 升控制面。
3. 升数据面（节点）。
4. 升集群应用（如 cluster-autoscaler）。
5. 升 EKS addon。
6. 升客户端（kubectl）。

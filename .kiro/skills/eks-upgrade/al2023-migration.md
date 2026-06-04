# AL2 → AL2023 迁移注意事项

> 执行时机：**随"升级节点组"一步一起完成**（节点组本就要更新 LT/AMI，顺势切 AL2023）。
> 改造需求（hop limit、userdata 等）须在**升级预检阶段先确认**，避免节点组升级时才发现。

## 必改项
- **IMDS hop limit**：AL2023 默认行为变化，容器内访问 IMDS 易失败；在 launch template 的
  metadata-options 显式设置（常见 hop limit=2，httpTokens 视需求）。
- **UserData 格式**：从 AL2 的 shell 脚本 bootstrap 改为 AL2023 的 **nodeadm YAML（MIME multipart）**；
  旧 userdata 不能直接复用。
- **kubelet/系统参数**：通过 nodeadm 的 config 传递，不再用命令行参数 bootstrap.sh。
- **AMI 选择**：SSM parameter / AMI family 改为 `amazon-linux-2023/...`。

## 校验
- 新节点 Ready 且能正常拉取镜像、访问 IMDS。
- DaemonSet / CNI / 日志代理在 AL2023 上正常。
- 对比迁移前后节点上的 kubelet 配置是否等价。

## Launch Template endpoint 一致性
- 控制面升级后 API server endpoint 可能变化；新建 LT 时**必须**从
  `aws eks describe-cluster` 实时获取 `endpoint` 和 `certificateAuthority.data`，
  写入 nodeadm 的 `spec.cluster.apiServerEndpoint` / `spec.cluster.certificateAuthority`。
- 预检阶段应解码现有 LT UserData，验证其中 endpoint 与集群当前值一致；
  不一致则需重建 LT，否则新节点将无法注册到集群。

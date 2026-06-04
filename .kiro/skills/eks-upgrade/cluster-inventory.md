# 集群盘点与快照

## 用途
- 升级前/后各生成一份快照，diff 验证配置保留是否生效。
- 快照是**数据**，输出到 `inventory/<region>/<cluster>/`，不写进 steering/skill。

## 采集内容（只读）
- 集群：K8s 版本、平台版本、状态。
- addon：名称、版本、configurationValues。
- 节点组：AMI type、launch template ID/版本、容量类型、标签、污点。
- 网络：VPC、子网。
- IRSA / 关键 IAM 角色。

## 执行
脚本：`scripts/snapshot.sh <cluster-name> <region> [pre|post]`
- region 必填，两区通用：`cn-north-1`（北京）/ `cn-northwest-1`（宁夏）。
- 使用本地只读凭证（AK/SK/SESSION_TOKEN）。
- 输出到 `inventory/<region>/<cluster>/<date>-<pre|post>.json`（按区分目录，避免同名集群冲突）。
- 仅依赖 aws cli 的 `--output json`，不依赖 jq 版本（旧版 jq 无 --argjson），末尾用 jq 校验合法性。
- diff：对 pre/post 两份做对比，重点看 addon configurationValues 与节点组 launch template。
- 批量盘点某区全部集群：`scripts/snapshot-all.sh <region> [pre|post]`。

## 已验证字段（cn-northwest-1 实跑）
- cluster: version / platformVersion / status
- addons: name / version / configurationValues（含 coredns 自定义 corefile、vpc-cni env 等，需原样保留）
- nodegroups: amiType / capacityType / launchTemplate(id+version) / labels / taints / version / releaseVersion
- 注意：CUSTOM AMI 类型的节点组，releaseVersion 为自定义 AMI ID，升级时须配合 launch template 处理。

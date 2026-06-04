# EKS 升级实践 - 总则

## 优先级
公司要求（eks-upgrade/rules-internal.md）优先，除非违反官方硬性前提（eks-upgrade/rules-aws-official.md 中标注为"硬性"的条目）。

## 核心红线
- 控制面逐版本 +1，不可跳级，不可降级。
- 默认只读；任何写操作需用户显式确认。
- 升级前后各做一次集群快照并 diff。

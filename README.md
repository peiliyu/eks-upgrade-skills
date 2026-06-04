# Kiro 辅助 EKS 集群升级 Skill

> 通过 Kiro（AI Agent）+ MCP Server + 编码化运维知识，实现 Amazon EKS 集群版本升级的半自动化执行。

## 概述

EKS 集群升级涉及控制面逐版本升级、Add-on 兼容矩阵、节点组蓝绿替换、AL2→AL2023 迁移等多个环节，每个环节都有版本约束和顺序依赖。本项目将升级流程编码为 Kiro 的 Steering（全局约束）和 Skill（领域知识），配合 MCP Server 赋予 Agent 直接操作 AWS / EKS 的能力，用户只需用自然语言描述意图即可驱动整个升级流程。

### 核心设计

| 设计决策 | 理由 |
|---------|------|
| 默认只读，写操作需确认 | 生产安全，防止误操作 |
| 控制面逐版本 +1 | AWS 硬性限制，不可跳级 |
| 企业规范优先于 AWS 建议 | 除非违反硬性前提 |
| 节点组蓝绿替换（非原地升级） | 可回退，可同步完成 AL2→AL2023 迁移 |
| Add-on 控制面升完后统一升 | 减少中间状态，兼容则不动 |
| 升级前后快照 + diff | 确保配置保留，可审计 |
| 关键步骤设人工检查点 | 驱逐前/缩容前暂停等待确认 |

---

## 前置依赖

| 工具 | 用途 | 安装参考 |
|------|------|----------|
| AWS CLI v2 | AWS API 操作 | [docs.aws.amazon.com/cli](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html) |
| kubectl | Kubernetes 操作 | [kubernetes.io/docs/tasks/tools](https://kubernetes.io/docs/tasks/tools/) |
| Kiro CLI | AI Agent 运行时 | [kiro.dev](https://kiro.dev/) |
| uv / uvx | MCP Server 运行 | [docs.astral.sh/uv](https://docs.astral.sh/uv/getting-started/installation/) |

### AWS 凭证配置

```bash
# 配置凭证（需 EKS/EC2/IAM/ASG 读写权限）
aws configure
# 中国区 region: cn-north-1（北京）或 cn-northwest-1（宁夏）

# 配置 kubeconfig
aws eks update-kubeconfig --name <cluster> --region <region>
```

---

## 项目结构

```
.kiro/
├── settings/
│   └── mcp.json                    # MCP Server 配置（autoApprove 仅含只读操作）
├── skills/
│   └── eks-upgrade/                # EKS 升级 Skill（启动仅加载元数据，内容按需加载）
│       ├── SKILL.md                # 升级流程主编排（前置→预检→执行→验证）
│       ├── rules-aws-official.md   # AWS 官方硬性规则（子网 IP/版本偏差/Add-on 顺序）
│       ├── rules-internal.md       # 企业内部规范（蓝绿替换/命名/Add-on 时机/AL2023）
│       ├── cluster-inventory.md    # 快照采集内容与输出规范
│       ├── kubent-check.md         # 废弃 API 扫描方法
│       ├── al2023-migration.md     # AL2→AL2023 迁移必改项与校验点
│       └── scripts/                # 配套脚本
│           ├── snapshot.sh         # 单集群快照（用法: snapshot.sh <cluster> <region> [pre|post]）
│           ├── snapshot-all.sh     # 批量快照某区全部集群
│           ├── run-kubent.sh       # kubent 包装脚本（首次运行自动下载二进制）
│           └── inventory/          # 快照输出目录（自动生成）
└── steering/
    ├── overview.md                 # 全局红线：规则优先级、默认只读、快照 diff
    └── china-region.md             # 中国区差异：分区、版本确认、文档 MCP 限制
```

---

## 使用方法

1. 克隆本项目到你的工作目录：

```bash
git clone https://github.com/peiliyu/eks-upgrade-skills.git
cd eks-upgrade-skills
```

2. 确保已安装前置依赖并配置好 AWS 凭证与 kubeconfig。

3. 在项目根目录启动 Kiro：

```bash
kiro chat
```

4. 用自然语言描述升级意图：

| 输入示例 | Agent 行为 |
|---------|-----------|
| `升级宁夏区 EKS 集群 my-cluster 到 1.34` | 完整规划：版本确认→预检→分步计划 |
| `先做升级前快照和预检` | 快照 + 废弃 API + 子网 + Insights |
| `开始控制面升级` | 逐版本 +1 连续升级 |
| `按顺序升级 add-on` | vpc-cni→kube-proxy→coredns 串行升级 |
| `新建 AL2023 节点组` | SSM 获取 AMI + nodeadm + 创建 LT/NG |
| `检查新节点，开始驱逐` | 检查点→taint→drain→检查点→缩容 |
| `做升级后快照并对比` | post 快照 + diff pre/post |

---

## 升级流程

```
阶段 0: 前置清理与预检
  升级前快照 → 删除旧空节点组 → 版本 GA 核对 → kubent → Insights → 子网/SG/IAM
  ↓
阶段 1: 控制面升级
  逐版本 +1 → 每升一版复查 Insights
  ↓
阶段 2: Add-on 升级
  vpc-cni → kube-proxy → coredns（串行，兼容则不动，保留 configurationValues）
  ↓
阶段 3: 节点组蓝绿替换
  新建(AL2023) → [检查点1] → taint → drain → [检查点2] → 缩容旧组
  ↓
阶段 4: 验证
  升级后快照 → diff pre/post → 确认工作负载健康
```

---

## MCP Server 配置

`.kiro/settings/mcp.json` 配置了三个 MCP Server：

| MCP Server | 用途 | autoApprove 策略 |
|------------|------|-----------------|
| eks-mcp-server | EKS/K8s 资源操作 | 只读操作自动批准，写操作需确认 |
| aws-documentation-mcp-server | 查阅 AWS 中国区文档 | 只读，全部自动批准 |
| aws-api-mcp-server | 执行 AWS CLI 命令 | 仅 suggest 自动批准，call_aws 需确认 |

---

## 定制

### 修改企业规范

编辑 `.kiro/skills/eks-upgrade/rules-internal.md`，常见自定义项：

| 配置项 | 默认值 | 说明 |
|--------|--------|------|
| 节点组升级方式 | 蓝绿替换 | 可改为原地 update-nodegroup-version |
| 节点组命名规范 | `ng-<role>-v<version>` | 可改为适合你团队的命名 |
| Add-on 升级时机 | 控制面升完后统一升 | 可改为每升一版就同步升 |
| AL2→AL2023 迁移 | 随蓝绿替换同步完成 | 可保持原 AMI 类型暂不迁移 |
| 旧节点组保留策略 | 缩容到 0 保留 | 可改为验证通过后立即删除 |
| 驱逐策略 | 逐节点 cordon+drain | 可调整并发度或超时时间 |

### 适配其他区域

编辑 `.kiro/steering/china-region.md`，或新增 steering 文件适配 Global 区域：
- Global 区域无需设置 `AWS_DOCUMENTATION_PARTITION`
- ARN 格式为 `arn:aws:...`（非 `arn:aws-cn:...`）

### 添加更多检查项

在 `rules-internal.md` 或 `SKILL.md` 的预检部分增加自定义检查，例如：
- Velero 备份
- Cluster Autoscaler / Karpenter 版本兼容性
- 容量预检（子网 IP、实例配额）
- 应用健康判定与自动确认标准

---

## 相关资源

- [Open Source MCP Servers for AWS](https://awslabs.github.io/mcp/)
- [eks-mcp-server](https://awslabs.github.io/mcp/servers/eks-mcp-server)
- [aws-api-mcp-server](https://awslabs.github.io/mcp/servers/aws-api-mcp-server)
- [EKS Kubernetes 版本生命周期](https://docs.amazonaws.cn/en_us/eks/latest/userguide/kubernetes-versions.html)
- [EKS 定价（含扩展支持）](https://www.amazonaws.cn/en/eks/pricing/)
- [Kiro](https://kiro.dev/)

---

## License

MIT

# AWS 中国区差异

## 分区
- `aws-cn`,ARN 形如 `arn:aws-cn:...`。
- 两区:`cn-north-1`(北京)/ `cn-northwest-1`(宁夏)。

## 多区操作
- 脚本/aws-api:命令带 `--region`,一份配置覆盖两区。
- eks-mcp-server:不接收 region 参数,跟随启动时 env;跨区读取走 aws-api/脚本。

## EKS 版本
- 中国区版本可用性可能滞后,目标版本须确认已 GA:`aws eks describe-cluster-versions --region <r>`。

## 文档 MCP
- 须设 `AWS_DOCUMENTATION_PARTITION=aws-cn`;中国区仅 `read_documentation`/`get_available_services` 可用。
- `search_documentation`/`read_sections`/`recommend` 为 global-only,中国区不可用。

#!/usr/bin/env bash
# 用法: snapshot.sh <cluster-name> <region> [pre|post]
# 只读采集 EKS 集群配置, 输出到 inventory/<cluster>/<date>-<phase>.json
# 仅依赖 aws cli (--output json), 不依赖 jq 版本
set -euo pipefail

CLUSTER="${1:?需要 cluster-name}"
REGION="${2:?需要 region, 例: cn-northwest-1}"
PHASE="${3:-pre}"

OUTDIR="inventory/${REGION}/${CLUSTER}"
OUTFILE="${OUTDIR}/$(date +%Y%m%d)-${PHASE}.json"
mkdir -p "${OUTDIR}"

q_cluster='cluster.{version:version,platformVersion:platformVersion,status:status}'
q_addon='addon.{name:addonName,version:addonVersion,configurationValues:configurationValues}'
q_ng='nodegroup.{name:nodegroupName,amiType:amiType,capacityType:capacityType,launchTemplate:launchTemplate,labels:labels,taints:taints,version:version,releaseVersion:releaseVersion}'

{
  echo '{'
  echo '  "cluster":'
  aws eks describe-cluster --name "${CLUSTER}" --region "${REGION}" --query "${q_cluster}" --output json
  echo '  ,"addons": ['
  first=1
  for a in $(aws eks list-addons --cluster-name "${CLUSTER}" --region "${REGION}" --query 'addons' --output text); do
    [ $first -eq 0 ] && echo ','
    aws eks describe-addon --cluster-name "${CLUSTER}" --addon-name "${a}" --region "${REGION}" --query "${q_addon}" --output json
    first=0
  done
  echo '  ],"nodegroups": ['
  first=1
  for n in $(aws eks list-nodegroups --cluster-name "${CLUSTER}" --region "${REGION}" --query 'nodegroups' --output text); do
    [ $first -eq 0 ] && echo ','
    aws eks describe-nodegroup --cluster-name "${CLUSTER}" --nodegroup-name "${n}" --region "${REGION}" --query "${q_ng}" --output json
    first=0
  done
  echo '  ]}'
} > "${OUTFILE}"

# 校验 JSON 合法性
jq . "${OUTFILE}" > /dev/null && echo "已写入并校验 ${OUTFILE}"

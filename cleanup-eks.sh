#!/bin/bash
set -e

CLUSTER_NAME="todo-staging"
REGION="eu-north-1"

echo "🚨 Cleaning up EKS cluster: $CLUSTER_NAME in $REGION"
echo "-----------------------------------------------"

# 1️⃣ Delete EKS cluster
echo "🗑 Deleting EKS cluster..."
eksctl delete cluster --name "$CLUSTER_NAME" --region "$REGION"

echo "⏳ Waiting 30s for AWS to settle..."
sleep 30

# 2️⃣ Delete Load Balancers created by Kubernetes
echo "🗑 Deleting orphaned Load Balancers..."
aws elbv2 describe-load-balancers --region "$REGION" \
  --query "LoadBalancers[?contains(LoadBalancerName, 'k8s')].LoadBalancerArn" \
  --output text | while read -r lb; do
    echo "  → Deleting LB: $lb"
    aws elbv2 delete-load-balancer --load-balancer-arn "$lb" --region "$REGION"
done

# 3️⃣ Delete unattached EBS volumes
echo "🗑 Deleting unattached EBS volumes..."
aws ec2 describe-volumes --region "$REGION" \
  --filters Name=status,Values=available \
  --query "Volumes[].VolumeId" \
  --output text | while read -r vol; do
    echo "  → Deleting Volume: $vol"
    aws ec2 delete-volume --volume-id "$vol" --region "$REGION"
done

# 4️⃣ Delete unused security groups (created by EKS)
echo "🗑 Cleaning up unused Security Groups..."
aws ec2 describe-security-groups --region "$REGION" \
  --query "SecurityGroups[?GroupName!='default'].GroupId" \
  --output text | while read -r sg; do
    aws ec2 delete-security-group --group-id "$sg" --region "$REGION" \
      || echo "  ⚠️ Skipped SG in use: $sg"
done

echo "✅ Cleanup completed successfully"

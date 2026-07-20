# ==============================================================================
# EKS Cluster Autoscaler 클러스터 출력 변수 정의 (개발 환경)
# ==============================================================================

output "cluster_endpoint" {
  value       = module.eks-cluster-autoscaler.cluster_endpoint
  description = "EKS 클러스터 API 접속 엔드포인트 주소"
}

output "cluster_security_group_id" {
  value       = module.eks-cluster-autoscaler.cluster_security_group_id
  description = "EKS 클러스터 제어 영역 및 노드 통신용 통합 보안 그룹 ID"
}

# ==============================================================================
# EKS Cluster Autoscaler 클러스터 출력 변수 정의
# ==============================================================================

# 생성된 EKS 클러스터의 API 엔드포인트 URL 출력
output "cluster_name" {
  value       = module.eks.cluster_name
  description = "EKS 클러스터 이름"
}

output "cluster_endpoint" {
  value       = module.eks.cluster_endpoint
  description = "EKS 클러스터 API 접속 엔드포인트 주소"
}

# 생성된 클러스터 보안 그룹 ID 출력
output "cluster_security_group_id" {
  value       = module.eks.cluster_security_group_id
  description = "EKS 클러스터 제어 영역 및 노드 통신용 통합 보안 그룹 ID"
}

output "cluster_certificate_authority_data" {
  value       = module.eks.cluster_certificate_authority_data
  description = "EKS 클러스터 CA 증명 데이터"
}

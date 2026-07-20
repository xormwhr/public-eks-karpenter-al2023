# ==============================================================================
# 개발(dev) 환경 VPC 출력 변수 정의 (다른 모듈의 Remote State 참조용)
# ==============================================================================

output "vpc_id" {
  value       = module.vpc.vpc_id
  description = "생성된 VPC의 고유 ID"
}

output "public_subnets" {
  value       = module.vpc.public_subnets
  description = "생성된 퍼블릭 서브넷 ID 목록"
}

output "private_subnets" {
  value       = module.vpc.private_subnets
  description = "생성된 프라이빗 서브넷 ID 목록"
}

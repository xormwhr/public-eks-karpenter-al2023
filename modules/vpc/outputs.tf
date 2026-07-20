# ==============================================================================
# VPC 출력 변수 정의 (Remote State 참조용)
# ==============================================================================

# 생성된 VPC의 고유 ID 출력
output "vpc_id" {
  value       = module.vpc.vpc_id
  description = "생성된 VPC의 ID 정보"
}

# 생성된 퍼블릭 서브넷 ID 목록 출력
output "public_subnets" {
  value       = module.vpc.public_subnets
  description = "생성된 퍼블릭 서브넷의 ID 목록"
}

# 생성된 프라이빗 서브넷 ID 목록 출력
output "private_subnets" {
  value       = module.vpc.private_subnets
  description = "생성된 프라이빗 서브넷의 ID 목록"
}

# ==============================================================================
# 개발(dev) 환경 VPC 모듈 호출
# ==============================================================================

module "vpc" {
  source = "../../../modules/vpc"

  # 공통 모듈에 입력 변수 전달
  project_name = var.project_name
  environment  = var.environment
  aws_region   = var.aws_region
  vpc_cidr     = var.vpc_cidr
}

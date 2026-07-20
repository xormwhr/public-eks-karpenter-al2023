# ==============================================================================
# 테라폼 및 AWS Provider 설정 (S3 백엔드 부트스트랩)
# ==============================================================================

terraform {
  # 테라폼 최소 요구 버전 설정
  required_version = "~> 1.10"

  # 초기 버킷 생성 전이므로 로컬 백엔드를 강제 지정하여 실행합니다.
  # 버킷 생성 완료 후 이 상태(State) 파일은 보존 또는 필요 시 관리합니다.
  backend "local" {}

  # 필수 AWS Provider 정의
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.45"
    }
  }
}

# 기본 AWS Provider 설정 (VPC/EKS 서울 리전 고정)
provider "aws" {
  region = var.aws_region
}

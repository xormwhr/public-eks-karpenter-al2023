# ==============================================================================
# 테라폼 및 AWS Provider 설정 (개발 환경 VPC)
# ==============================================================================

terraform {
  # 테라폼 최소 요구 버전 설정
  required_version = "~> 1.10"

  # S3 백엔드를 활용한 원격 상태(State) 관리 및 잠금 설정
  backend "s3" {
    bucket       = "won-terraform-state-eks"
    key          = "dev/01-vpc/terraform.tfstate" # 개발 환경 격리용 Key 지정
    region       = "ap-northeast-2"
    use_lockfile = true # Terraform 1.10 이상 버전부터 제공되는 S3 Native Lock 기능 사용
    encrypt      = true # 상태 파일 암호화 활성화
  }

  # 필수 AWS Provider 정의
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.81"
    }
  }
}

# 기본 AWS Provider 설정
provider "aws" {
  region = var.aws_region

  # 생성되는 모든 리소스에 공통으로 적용될 태그 정의
  default_tags {
    tags = {
      Project     = var.project_name
      Environment = var.environment
      ManagedBy   = "terraform"
    }
  }
}

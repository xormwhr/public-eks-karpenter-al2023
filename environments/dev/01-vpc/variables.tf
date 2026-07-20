# ==============================================================================
# VPC 인프라 입력 변수 정의 (개발 환경)
# ==============================================================================

variable "aws_region" {
  type        = string
  default     = "ap-northeast-2"
  description = "리소스가 배포될 AWS 리전"
}

variable "project_name" {
  type        = string
  default     = "public-eks-karpenter-al2023"
  description = "리소스 식별을 위한 프로젝트 이름 태그"
}

variable "environment" {
  type        = string
  default     = "dev"
  description = "인프라 환경 환경 구성 태그 (dev/prod 등)"
}

variable "vpc_cidr" {
  type        = string
  default     = "10.100.0.0/16"
  description = "VPC에 할당할 전체 CIDR 대역폭"
}

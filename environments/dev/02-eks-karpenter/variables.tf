# ==============================================================================
# EKS Karpenter 클러스터 변수 정의 (개발 환경)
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
  description = "인프라 환경 구성 태그"
}

variable "cluster_name" {
  type        = string
  default     = "eks-karpenter"
  description = "생성할 EKS 클러스터 이름"
}

variable "karpenter_version" {
  type        = string
  default     = "1.0.6"
  description = "설치할 Karpenter Helm 차트 버전"
}

# ==============================================================================
# 개발(dev) 환경 EKS Karpenter 모듈 호출
# ==============================================================================

module "eks-karpenter" {
  source = "../../../modules/eks-karpenter"

  # 공통 모듈에 입력 변수 전달
  project_name      = var.project_name
  environment       = var.environment
  aws_region        = var.aws_region
  cluster_name      = var.cluster_name
  karpenter_version = var.karpenter_version
}

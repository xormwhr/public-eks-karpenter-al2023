# ==============================================================================
# 개발(dev) 환경 EKS Cluster Autoscaler 모듈 호출
# ==============================================================================

module "eks-cluster-autoscaler" {
  source = "../../../modules/eks-cluster-autoscaler"

  # 공통 모듈에 입력 변수 전달
  project_name = var.project_name
  environment  = var.environment
  aws_region   = var.aws_region
  cluster_name = var.cluster_name
}

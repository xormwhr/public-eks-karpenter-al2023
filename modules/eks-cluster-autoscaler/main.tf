# ==============================================================================
# EKS Cluster Autoscaler 클러스터 및 오토스케일러 리소스 배포
# ==============================================================================

# 공통 VPC 네트워크 상태(State) 데이터 가져오기
data "terraform_remote_state" "vpc" {
  backend = "s3"
  config = {
    bucket = "won-terraform-state-eks"
    key    = "${var.environment}/01-vpc/terraform.tfstate"
    region = var.aws_region
  }
}

# 테라폼 실행 환경의 로컬 외부 공인 IP 획득 (EKS API 엔드포인트 보안용)
data "http" "local_ip" {
  url = "https://ipv4.icanhazip.com"
}

# AWS EKS 공식 모듈 호출을 통한 클러스터 생성
module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "~> 20.33.1"

  cluster_name    = var.cluster_name
  cluster_version = "1.36" # Kubernetes 최신 버전 반영

  # 로컬 kubeconfig를 활용한 제한적 퍼블릭 접근 및 VPC 프라이빗 엔드포인트 통신 제공
  cluster_endpoint_public_access       = true
  cluster_endpoint_private_access      = true
  cluster_endpoint_public_access_cidrs = ["${chomp(data.http.local_ip.response_body)}/32"]

  # Remote State로부터 획득한 VPC ID와 프라이빗 서브넷 바인딩
  vpc_id     = data.terraform_remote_state.vpc.outputs.vpc_id
  subnet_ids = data.terraform_remote_state.vpc.outputs.private_subnets

  # 클러스터 생성자에게 관리자 권한을 자동으로 매핑
  enable_cluster_creator_admin_permissions = true

  # EKS 기본 필수 4대 핵심 Managed Add-on 구성
  cluster_addons = {
    coredns = {
      # EKS 1.36 권장 기본 coredns 버전 지정
      addon_version               = "v1.14.2-eksbuild.4"
      resolve_conflicts_on_update = "OVERWRITE"
    }
    kube-proxy = {
      # EKS 1.36 권장 기본 kube-proxy 버전 지정
      addon_version               = "v1.36.0-eksbuild.7"
      resolve_conflicts_on_update = "OVERWRITE"
    }
    vpc-cni = {
      # EKS 1.36 권장 기본 vpc-cni 버전 지정
      addon_version               = "v1.21.2-eksbuild.2"
      resolve_conflicts_on_update = "OVERWRITE"
    }
    eks-pod-identity-agent = {
      # EKS 1.36 권장 기본 eks-pod-identity-agent 버전 지정
      addon_version               = "v1.3.10-eksbuild.3"
      resolve_conflicts_on_update = "OVERWRITE"
    }
  }

  # AL2023을 사용하는 EKS Managed Node Group 설정 (오토스케일링 대상 노드 그룹)
  eks_managed_node_groups = {
    main_nodes = {
      ami_type       = "AL2023_x86_64_STANDARD" # 노드 OS로 Amazon Linux 2023 지정
      instance_types = ["t3.medium"]

      min_size     = 2
      max_size     = 10 # 최대 10대 규모 확장 범위 지정
      desired_size = 2

      # Cluster Autoscaler가 Auto Scaling Group을 자동으로 발견할 수 있도록 태그 주입
      tags = {
        "k8s.io/cluster-autoscaler/enabled"             = "true"
        "k8s.io/cluster-autoscaler/${var.cluster_name}" = "owned"
      }
    }
  }
}

# Cluster Autoscaler 서비스 어카운트에 매핑할 EKS IRSA IAM Role 생성
module "cluster_autoscaler_irsa_role" {
  source  = "terraform-aws-modules/iam/aws//modules/iam-role-for-service-accounts-eks"
  version = "~> 5.48.0"

  role_name                        = "${var.cluster_name}-cluster-autoscaler"
  attach_cluster_autoscaler_policy = true
  cluster_autoscaler_cluster_ids   = [module.eks.cluster_name]

  oidc_providers = {
    main = {
      provider_arn               = module.eks.oidc_provider_arn
      namespace_service_accounts = ["kube-system:cluster-autoscaler-aws-cluster-autoscaler"]
    }
  }
}

# Helm을 이용한 Cluster Autoscaler 설치
resource "helm_release" "cluster_autoscaler" {
  namespace        = "kube-system"
  name             = "cluster-autoscaler"
  repository       = "https://kubernetes.github.io/autoscaler"
  chart            = "cluster-autoscaler"
  version          = "9.43.0" # EKS 1.30+에 대응하는 안전 버전 차트
  create_namespace = false

  # Helm 차트 값 주입
  values = [
    <<-EOT
    autoDiscovery:
      clusterName: ${module.eks.cluster_name}
    awsRegion: ${var.aws_region}
    rbac:
      create: true
      serviceAccount:
        create: true
        name: cluster-autoscaler-aws-cluster-autoscaler
        annotations:
          eks.amazonaws.com/role-arn: ${module.cluster_autoscaler_irsa_role.iam_role_arn}
    EOT
  ]
}

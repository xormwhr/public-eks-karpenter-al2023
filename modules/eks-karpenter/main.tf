# ==============================================================================
# EKS Karpenter 클러스터 및 Karpenter 리소스 배포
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

  # 시스템 포드 및 Karpenter Controller 구동을 위한 고정형 시스템 노드 그룹 생성
  eks_managed_node_groups = {
    karpenter_system = {
      ami_type       = "AL2023_x86_64_STANDARD" # 노드 OS로 Amazon Linux 2023 지정
      instance_types = ["t3.medium"]

      min_size     = 2
      max_size     = 3
      desired_size = 2

      labels = {
        "role" = "system"
      }
    }
  }

  # Karpenter가 노드 보안그룹을 발견할 수 있도록 태그 지정
  node_security_group_tags = {
    "karpenter.sh/discovery" = var.cluster_name
  }
}

# Karpenter 컨트롤러를 위한 AWS IAM 권한 및 Pod Identity 바인딩 서브모듈
module "karpenter" {
  source  = "terraform-aws-modules/eks/aws//modules/karpenter"
  version = "~> 20.31.0"

  cluster_name = module.eks.cluster_name

  enable_v1_permissions = true

  # EKS Pod Identity를 통한 안전하고 직관적인 서비스 계정 권한 바인딩 활성화
  enable_pod_identity             = true
  create_pod_identity_association = true
}

# OCI 공식 레지스트리를 통한 Karpenter Helm 차트 배포
resource "helm_release" "karpenter" {
  namespace        = "kube-system"
  name             = "karpenter"
  repository       = "oci://public.ecr.aws/karpenter"
  chart            = "karpenter"
  version          = var.karpenter_version
  create_namespace = false

  # Karpenter 설정 파라미터 매핑
  values = [
    <<-EOT
    settings:
      clusterName: ${module.eks.cluster_name}
      clusterEndpoint: ${module.eks.cluster_endpoint}
    EOT
  ]
}

# Karpenter EC2NodeClass 리소스 생성 (AL2023 OS 노드 프로파일)
resource "kubernetes_manifest" "karpenter_node_class" {
  manifest = {
    apiVersion = "karpenter.k8s.aws/v1"
    kind       = "EC2NodeClass"
    metadata = {
      name = "default"
    }
    spec = {
      amiFamily = "AL2023"
      amiSelectorTerms = [
        {
          alias = "al2023@latest"
        }
      ]
      role = module.karpenter.node_iam_role_name
      subnetSelectorTerms = [
        {
          tags = {
            "karpenter.sh/discovery" = var.cluster_name
          }
        }
      ]
      securityGroupSelectorTerms = [
        {
          tags = {
            "karpenter.sh/discovery" = var.cluster_name
          }
        }
      ]
    }
  }

  depends_on = [
    helm_release.karpenter
  ]
}

# Karpenter NodePool 리소스 생성 (노드 오토스케일링 제어 규칙)
resource "kubernetes_manifest" "karpenter_node_pool" {
  manifest = {
    apiVersion = "karpenter.sh/v1"
    kind       = "NodePool"
    metadata = {
      name = "default"
    }
    spec = {
      template = {
        spec = {
          nodeClassRef = {
            group = "karpenter.k8s.aws"
            kind  = "EC2NodeClass"
            name  = "default"
          }
          requirements = [
            {
              key      = "karpenter.sh/capacity-type"
              operator = "In"
              values   = ["on-demand", "spot"]
            },
            {
              key      = "kubernetes.io/arch"
              operator = "In"
              values   = ["amd64"]
            },
            {
              key      = "karpenter.k8s.aws/instance-category"
              operator = "In"
              values   = ["t", "c", "m"]
            }
          ]
        }
      }
      limits = {
        cpu    = "100"
        memory = "100Gi"
      }
      disruption = {
        consolidationPolicy = "WhenEmptyOrUnderutilized"
        consolidateAfter    = "1m"
      }
    }
  }

  depends_on = [
    kubernetes_manifest.karpenter_node_class
  ]
}

# ==============================================================================
# 테라폼 및 AWS/Kubernetes/Helm Provider 설정 (개발 환경 EKS Cluster Autoscaler)
# ==============================================================================

terraform {
  # 테라폼 최소 요구 버전 설정
  required_version = "~> 1.10"

  # S3 백엔드를 활용한 EKS Cluster Autoscaler 클러스터 상태(State) 파일 관리 (개발 환경 격리용 Key 지정)
  backend "s3" {
    bucket       = "won-terraform-state-eks"
    key          = "dev/03-eks-cluster-autoscaler/terraform.tfstate"
    region       = "ap-northeast-2"
    use_lockfile = true # S3 Native Lock 사용
    encrypt      = true # 상태 파일 암호화
  }

  # 필수 Provider 정의
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.81"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.35"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 2.17"
    }
    http = {
      source  = "hashicorp/http"
      version = "~> 3.4"
    }
  }
}

# 기본 AWS Provider 설정
provider "aws" {
  region = var.aws_region
}

# Helm/Kubernetes 연동을 위한 EKS 인증 데이터 획득용 데이터 소스
data "aws_eks_cluster_auth" "cluster" {
  name = module.eks-cluster-autoscaler.cluster_name
}

# Kubernetes Provider 설정 - 테라폼이 EKS API에 명령을 보낼 때 사용
provider "kubernetes" {
  host                   = module.eks-cluster-autoscaler.cluster_endpoint
  cluster_ca_certificate = base64decode(module.eks-cluster-autoscaler.cluster_certificate_authority_data)
  token                  = data.aws_eks_cluster_auth.cluster.token
}

# Helm Provider 설정 - 테라폼을 통해 Cluster Autoscaler 등의 Helm 차트를 설치할 때 사용
provider "helm" {
  kubernetes {
    host                   = module.eks-cluster-autoscaler.cluster_endpoint
    cluster_ca_certificate = base64decode(module.eks-cluster-autoscaler.cluster_certificate_authority_data)
    token                  = data.aws_eks_cluster_auth.cluster.token
  }
}

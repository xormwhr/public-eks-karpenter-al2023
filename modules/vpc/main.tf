# ==============================================================================
# VPC 네트워크 리소스 및 서브넷 구축
# ==============================================================================

module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 5.13.0"

  # VPC 기본 정보
  name = "${var.project_name}-vpc"
  cidr = var.vpc_cidr

  # 서울 리전의 3개 가용 영역 사용
  azs             = ["ap-northeast-2a", "ap-northeast-2b", "ap-northeast-2c"]
  
  # 퍼블릭 서브넷 대역 지정 (4,096개 IP씩 할당)
  public_subnets  = ["10.100.0.0/20", "10.100.16.0/20", "10.100.32.0/20"]
  
  # 프라이빗 서브넷 대역 지정 (16,384개 및 8,192개 IP 할당)
  private_subnets = ["10.100.64.0/18", "10.100.128.0/18", "10.100.192.0/19"]

  # 비용 절감을 위해 1개의 Single NAT Gateway 구성 (가용성 이중화 필요 시 설정을 변경할 수 있음)
  enable_nat_gateway = true
  single_nat_gateway = true

  # 퍼블릭 서브넷에 EKS 외부 로드밸런서(ALB/NLB) 자동 생성을 위한 태그 추가
  public_subnet_tags = {
    "kubernetes.io/role/elb" = "1"
  }

  # 프라이빗 서브넷에 EKS 내부 로드밸런서 자동 생성 및 Karpenter/CA 연동용 태그 추가
  private_subnet_tags = {
    "kubernetes.io/role/internal-elb"             = "1"
    "karpenter.sh/discovery"                     = "eks-karpenter" # Karpenter가 신규 노드를 생성할 서브넷 탐색용 태그
    "kubernetes.io/cluster/eks-karpenter"          = "shared"        # eks-karpenter 클러스터 공유 태그
    "kubernetes.io/cluster/eks-cluster-autoscaler" = "shared"        # eks-cluster-autoscaler 클러스터 공유 태그
  }
}

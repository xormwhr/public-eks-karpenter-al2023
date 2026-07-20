# AWS EKS AL2023 및 Karpenter 기반 인프라 구축 프로젝트 (Multi-Environment)

이 프로젝트는 Amazon Linux 2023(AL2023) AMI를 EKS Managed Node Group에 적용하고, Karpenter 및 Cluster Autoscaler(CA)를 활용하여 EKS 환경의 오토스케일링 인프라를 안정적으로 구축하기 위한 테라폼 코드베이스입니다.

재사용 가능한 모듈 구조(`modules/`)와 다중 격리 환경(`environments/`) 구조를 취하여 효율적인 환경 관리 및 확장성을 제공하며, 테라폼 원격 상태(State) 백엔드를 자체 구축하는 부트스트랩 구성이 포함되어 있습니다. (Terraform 1.10+ Native S3 Lock 및 DynamoDB Lock 모두 지원)

---

## 1. 프로젝트 디렉토리 구조 및 역할

인프라 구성 파일들은 역할에 따라 백엔드, 모듈 및 환경 폴더로 분리되어 관리됩니다.

```
public-eks-karpenter-al2023/
├── bootstrap/                       # S3 백엔드 및 DynamoDB 락 테이블 구축 (최상위)
│   ├── main.tf                      # S3 버킷 및 DynamoDB 생성 리소스 정의
│   ├── variables.tf                 # 백엔드 버킷 및 테이블명 정의 변수
│   ├── terraform.tfvars             # 버킷명 고정 주입 데이터
│   └── outputs.tf                   # 생성된 S3 버킷 및 DynamoDB ARN 출력
│
├── modules/                         # 공통 재사용 테라폼 모듈 (인프라 구성 정의)
│   ├── vpc/                         # VPC 네트워크 모듈
│   ├── eks-karpenter/               # EKS & Karpenter 연동 모듈
│   └── eks-cluster-autoscaler/      # EKS & CA 연동 모듈
│
├── environments/                    # 환경별 실행 설정 경로 (동작 파일)
│   ├── dev/                         # 개발(Development) 환경 (실행 파일 배치)
│   │   ├── 01-vpc/                  # dev VPC 배포 설정
│   │   ├── 02-eks-karpenter/        # dev EKS Karpenter 배포 설정
│   │   └── 03-eks-cluster-autoscaler/ # dev EKS CA 배포 설정
│   │
│   ├── stg/                         # 스테이징(Staging) 환경 (향후 확장용 구조)
│   │   └── .gitkeep
│   │
│   └── prd/                         # 운영(Production) 환경 (향후 확장용 구조)
│       └── .gitkeep
```

---

## 2. EKS 기본 Managed Add-on 버전 관리

EKS 클러스터의 핵심 에이전트는 무분별한 자동 업데이트에 따른 시스템 중단을 예방하기 위해 EKS 1.36 버전에 호환되는 기본 검증 버전(defaultVersion)으로 명시 고정하여 관리합니다.

* **CoreDNS**: `v1.14.2-eksbuild.4`
* **Kube-Proxy**: `v1.36.0-eksbuild.7`
* **VPC CNI**: `v1.21.2-eksbuild.2`
* **Pod Identity Agent**: `v1.3.10-eksbuild.3`
* **충돌 해결 정책**: 외부 수동 변경과의 마찰 방지를 위해 `resolve_conflicts_on_update = "OVERWRITE"` 옵션이 전역 적용되었습니다.

---

## 3. Terraform 및 GitOps (ArgoCD) 분리 아키텍처

인프라와 애플리케이션의 관리 및 배포 책임을 명확히 구분함으로써 운영의 안정성과 민첩성을 확보합니다.

```mermaid
graph TD
    subgraph aws_cloud ["AWS Cloud Level (Terraform)"]
        VPC[AWS VPC] --> EKS[EKS Cluster 1.36]
        EKS --> Addons[EKS Managed Add-ons]
        EKS --> IAM["IAM Roles for Service Accounts (IRSA)"]
    end

    subgraph k8s_cluster ["Kubernetes Cluster Level (ArgoCD GitOps)"]
        EKS --> Boot[ArgoCD Bootstrap]
        Boot --> RootApp["Root Application (App of Apps)"]
        
        RootApp --> PlatformApp[Platform Addons Application]
        RootApp --> ServiceApp[Business Service Application]
        
        PlatformApp --> KarpenterRes["Karpenter NodePool / EC2NodeClass"]
        PlatformApp --> Ingress["Ingress Nginx / Cert Manager"]
        
        ServiceApp --> Front[Frontend App]
        ServiceApp --> Back[Backend App]
    end
```

### 관리 경계 분리 가이드라인

* **Terraform의 R&R**: 
  * 클라우드 물리/네트워크 기초 리소스(VPC, Subnet, Routing Table, Security Group)를 프로비저닝합니다.
  * EKS Control Plane을 배포하고, 필수 AWS IAM 역할(OIDC Provider 연동)을 주입합니다.
  * EKS Managed Node Group 및 ArgoCD 구동을 위한 초기 시스템 노드 그룹을 프로비저닝합니다.
* **ArgoCD의 R&R**:
  * 쿠버네티스 컨트롤러 및 Custom Resource(Karpenter NodePool, EC2NodeClass)의 선언적 명세서를 관리합니다.
  * Ingress Controller, Cert Manager, Monitoring Stack 등의 헬름 컴포넌트들을 제어합니다.
  * 실시간 자가 치유(Self-Healing) 정책을 통해 수동 리소스 조작에 따른 아키텍처 드리프트를 차단합니다.

---

## 4. ArgoCD App of Apps 패턴 설계 및 연동

ArgoCD의 선언적 제어를 극대화하고 마이크로서비스 및 컴포넌트의 종속성을 구조적으로 통합하기 위해 **App of Apps** 패턴을 적용합니다.

### GitOps 리포지토리 구성 제안

ArgoCD가 바라보는 형상관리 리포지토리는 다음과 같이 분할 구성할 것을 권장합니다.

```
gitops-control-repo/
├── bootstrap/                   # EKS 배포 시점에 테라폼이 1회 배포하는 설정
│   └── root-application.yaml    # App of Apps 패턴을 트리거할 마스터 루트 앱
│
├── infrastructure/              # 클러스터 전역 플랫폼 애드온 구성 경로
│   ├── karpenter-resources/
│   │   ├── nodepool.yaml        # CPU/Memory 인스턴스 사양 및 가용성 영역 정의
│   │   └── ec2nodeclass.yaml    # AMI, 서브넷(Karpenter 태그 탐색), SG 매핑 정의
│   ├── ingress-nginx/
│   └── cert-manager/
│
└── applications/                # 비즈니스 서비스 배포 경로
    ├── frontend/
    └── backend/
```

---

## 5. 인프라 설치 및 배포 단계

안정적인 자원 프로비저닝을 위해 순차적으로 배포를 수행합니다.

### 0단계: 백엔드 부트스트랩 배포 (최초 1회만 실행)
다른 모든 인프라(VPC, EKS 등) 상태 파일을 안전하게 원격 보존하기 위한 S3 버킷 및 DynamoDB 잠금 테이블을 먼저 프로비저닝합니다.
```bash
cd bootstrap
terraform init
terraform apply
```
* **결과**: `won-terraform-state-eks` S3 버킷 및 `won-terraform-lock-eks` DynamoDB 테이블이 생성됩니다.

### 1단계: 개발 환경 VPC 네트워크 배포
```bash
cd ../environments/dev/01-vpc
terraform init
terraform apply
```
* 퍼블릭 서브넷(3개) 및 프라이빗 서브넷(3개)이 배포됩니다.
* 프라이빗 서브넷에는 로드밸런서 감지 및 Karpenter Subnet Discovery를 위한 전용 태그가 주입됩니다.
* 상태(State) 데이터는 부트스트랩을 통해 사전에 생성된 S3 백엔드의 `dev/01-vpc/terraform.tfstate`에 고유하게 격리 저장됩니다.

### 2단계: EKS 클러스터 및 기초 인프라 배포
이용하려는 오토스케일러 환경에 따라 해당 디렉토리로 이동하여 배포를 완료합니다.

**Karpenter 오토스케일링을 사용할 경우:**
```bash
cd ../environments/dev/02-eks-karpenter
terraform init
terraform apply
```

**Cluster Autoscaler를 사용할 경우:**
```bash
cd ../environments/dev/03-eks-cluster-autoscaler
terraform init
terraform apply
```

### 3단계: GitOps(ArgoCD) 활성화 및 App of Apps 동기화
1. 테라폼 배포 단계가 종료되면, 생성된 EKS 클러스터 컨텍스트에 접속합니다.
   ```bash
   aws eks update-kubeconfig --region ap-northeast-2 --name <클러스터명>
   ```
2. GitOps 리포지토리의 `bootstrap/root-application.yaml`을 최초로 적용하여 플랫폼 및 서비스 리소스를 일괄 배포합니다.
   ```bash
   kubectl apply -f bootstrap/root-application.yaml
   ```

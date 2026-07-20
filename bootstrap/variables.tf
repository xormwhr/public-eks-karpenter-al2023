# ==============================================================================
# S3 백엔드 부트스트랩 입력 변수 정의
# ==============================================================================

variable "aws_region" {
  type        = string
  default     = "ap-northeast-2"
  description = "리소스가 배포될 AWS 리전"
}

variable "bucket_name" {
  type        = string
  description = "테라폼 원격 상태(State)를 관리할 S3 버킷 이름 (글로벌 고유 필요)"
}

variable "dynamodb_table_name" {
  type        = string
  description = "동시 실행 방지 상태 잠금을 관리할 DynamoDB 테이블 이름"
}

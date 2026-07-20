# ==============================================================================
# S3 백엔드 및 DynamoDB 상태 잠금 테이블 생성
# ==============================================================================

# 1. 상태 저장용 S3 버킷 생성
resource "aws_s3_bucket" "state" {
  bucket        = var.bucket_name
  force_destroy = true # 상태 유실 방지를 위해 강제 삭제 비활성화
}

# 2. S3 버킷 버전 관리 활성화 (State 파일 이력 복구 지원)
resource "aws_s3_bucket_versioning" "state_versioning" {
  bucket = aws_s3_bucket.state.id
  versioning_configuration {
    status = "Enabled"
  }
}

# 3. S3 버킷 서버 측 기본 암호화 적용 (AWS 관리형 KMS 키 사용)
resource "aws_s3_bucket_server_side_encryption_configuration" "state_encryption" {
  bucket = aws_s3_bucket.state.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# 4. S3 퍼블릭 액세스 전면 차단 (보안 강화)
resource "aws_s3_bucket_public_access_block" "state_public_access_block" {
  bucket = aws_s3_bucket.state.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# 5. 테라폼 동시 실행 제어(State Locking)용 DynamoDB 테이블 생성
resource "aws_dynamodb_table" "lock" {
  name         = var.dynamodb_table_name
  billing_mode = "PAY_PER_REQUEST" # 초당 호출 기준 과금 (초기 비용 제거)
  hash_key     = "LockID"         # 테라폼 백엔드 요구 규격 키 명칭

  attribute {
    name = "LockID"
    type = "S"
  }
}

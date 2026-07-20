# ==============================================================================
# S3 백엔드 부트스트랩 출력 변수 정의
# ==============================================================================

output "s3_bucket_arn" {
  value       = aws_s3_bucket.state.arn
  description = "생성된 테라폼 원격 상태 관리용 S3 버킷 ARN"
}

output "dynamodb_table_name" {
  value       = aws_dynamodb_table.lock.name
  description = "생성된 테라폼 동시 실행 잠금용 DynamoDB 테이블명"
}

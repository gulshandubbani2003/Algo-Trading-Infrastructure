# S3 Buckets for client prefixed names
# S3 Buckets for client prefixed names

locals {
  client_s3_buckets = [
    "apt-user-logs-v9",
    "apt-broker-marketplace-v9",
    "apt-elasticbeanstalk-${var.aws_region}-${data.aws_caller_identity.current.account_id}-v9",
    "apt-historical-data-apt-v9",
    "apt-instruments-masters-v9",
    "apt-my-user-data-app-v9",
    "apt-temp-backup-restore-1212578998-v9",
    "apt-user-log-storage-apt-v9",
  ]
}

resource "aws_s3_bucket" "client" {
  for_each = toset(local.client_s3_buckets)

  bucket = each.value
  force_destroy = true

  tags = {
    Name        = each.value
    Environment = var.environment
  }
}

# Block all public access on each bucket
resource "aws_s3_bucket_public_access_block" "client" {
  for_each = toset(local.client_s3_buckets)

  bucket = aws_s3_bucket.client[each.value].id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Default encryption (SSE-S3) for each bucket
resource "aws_s3_bucket_server_side_encryption_configuration" "client" {
  for_each = toset(local.client_s3_buckets)

  bucket = aws_s3_bucket.client[each.value].id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}



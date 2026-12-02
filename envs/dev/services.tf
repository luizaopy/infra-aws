locals {
  prefix = "sentinela-dev"
}

module "raw_bucket" {
  source      = "../../modules/s3"
  bucket_name = "sentinela-raw-${data.aws_caller_identity.current.account_id}-us-east-2"
}

module "ingest_queue" {
  source = "../../modules/sqs"
  name   = "${local.prefix}-ingest"
}

module "results_table" {
  source = "../../modules/dynamodb"
  name   = "${local.prefix}-results"
}

module "processor" {
  source      = "../../modules/lambda"
  name        = "${local.prefix}-processor"
  queue_arn   = module.ingest_queue.queue_arn
  bucket_arn  = module.raw_bucket.bucket_arn
  bucket_name = module.raw_bucket.bucket_name
  table_arn   = module.results_table.table_arn
  table_name  = module.results_table.table_name
}

module "alarms" {
  source      = "../../modules/alarms"
  name        = local.prefix
  email       = "luizhenrique.py@gmail.com"
  dlq_name    = module.ingest_queue.dlq_name
  lambda_name = module.processor.function_name
}

output "queue_url" { value = module.ingest_queue.queue_url }
output "results_table" { value = module.results_table.table_name }
output "raw_bucket" { value = module.raw_bucket.bucket_name }

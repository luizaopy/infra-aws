# infra-aws

Infraestrutura AWS do projeto Sentinela, gerenciada com Terraform.

## Ordem de execução

1. `bootstrap/` — cria o bucket S3 do estado remoto (roda uma vez, estado local).
2. `envs/dev/` — infraestrutura do ambiente dev, com estado no bucket.

```powershell
aws login
cd bootstrap
terraform init
terraform plan
terraform apply

cd ..\envs\dev
terraform init
terraform plan
```

Região: `us-east-2`. Evite NAT Gateway, ALB e RDS para não consumir os créditos.
Ao terminar de testar: `terraform destroy` (o bucket do bootstrap tem `prevent_destroy`).

# infra-aws

[![terraform](https://github.com/luizaopy/infra-aws/actions/workflows/terraform.yml/badge.svg?branch=main)](https://github.com/luizaopy/infra-aws/actions/workflows/terraform.yml)

Infraestrutura do projeto Sentinela como código. O Terraform gerencia os serviços da AWS e também o painel, o SLO e os alertas no Grafana Cloud.

A aplicação fica no [sentinela-api](https://github.com/luizaopy/sentinela-api).

## Arquitetura

```mermaid
flowchart TB
    SQS[SQS] --> LAMBDA[Lambda]
    SQS -->|após 3 falhas| DLQ[Fila de erros]
    LAMBDA -->|dado bruto| S3[S3]
    LAMBDA -->|resultado| DDB[DynamoDB]
    DDB --> API[sentinela-api]
    DLQ --> CW[Alarmes do CloudWatch]
    LAMBDA --> CW
    CW --> SNS[E-mail via SNS]
    SONDA[Sonda em três regiões] --> API
    SONDA --> GRAFANA[SLO e alertas no Grafana]
    GRAFANA --> AVISOS[Discord e e-mail]
```

## Decisões técnicas

| Decisão | Motivo |
| :-- | :-- |
| GitHub Actions autenticado por OIDC | Nenhuma chave fixa da AWS guardada no repositório |
| Estado remoto no S3 com lock nativo | Evita aplicações simultâneas sem precisar de uma tabela extra |
| Fila de erros no SQS | A mensagem que falha três vezes é separada e gera um alarme |
| Permissões da Lambda por recurso | A função só acessa a fila, o bucket e a tabela que usa |
| `prevent_destroy` na tabela e no estado | Um `plan` errado não apaga os dados |
| Sem NAT Gateway, ALB e RDS | Mantém o custo dentro dos créditos da conta |

## SLO e alertas

A meta é **99,5% das verificações com sucesso em 14 dias**. Isso dá um orçamento de erro de cerca de 100 minutos. A sonda consulta, a cada 2 minutos, uma rota que passa pelo DynamoDB, a partir de São Paulo, Ohio e Frankfurt.

| Alerta | Quando dispara |
| :-- | :-- |
| API fora do ar | Falha em duas ou mais regiões por 3 minutos |
| Orçamento de erro acabando rápido | Consumo acima de 14,4 vezes o previsto |
| API sem métricas | 10 minutos sem receber métricas |
| Sonda parada | 10 minutos sem resultados da sonda |

## Pipeline

- **Pull request:** `fmt`, `validate` e `plan`.
- **Merge na `main`:** `apply`.

## Estrutura

```text
bootstrap/   bucket S3 do estado remoto (roda uma vez)
envs/dev/    ambiente dev: serviços, OIDC, painel, SLO e alertas
modules/     módulos s3, sqs, dynamodb, lambda e alarms
```

## Como executar

Requer Terraform 1.10 ou mais recente e acesso à AWS. Região: `us-east-2`.

1. Crie o bucket do estado remoto, uma única vez:

```powershell
aws login
cd bootstrap
terraform init
terraform plan
terraform apply
```

2. Defina as credenciais do Grafana e do Discord nas variáveis `GRAFANA_AUTH`, `GRAFANA_SM_ACCESS_TOKEN` e `TF_VAR_discord_webhook_url`. Depois, planeje o ambiente:

```powershell
cd ..\envs\dev
terraform init
terraform plan
```

O bucket do estado e a tabela do DynamoDB têm `prevent_destroy`. Por isso, um `terraform destroy` completo do ambiente é recusado até essa proteção ser retirada.

## Próximos passos

- Trocar a permissão ampla da role do GitHub Actions por uma política mínima
- Criar o coletor que alimenta a fila

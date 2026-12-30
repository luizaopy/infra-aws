# SLO da API: 99,5% das verificações da sonda com sucesso, em 14 dias.
# A janela é de 14 dias porque é o que o plano gratuito do Grafana guarda de histórico.
locals {
  slo_target   = 0.995
  error_budget = 1 - local.slo_target
  probe_job    = "sentinela-sonda"
  probe_places = ["SaoPaulo", "Ohio", "Frankfurt"]

  # Remove espaços dos nomes para não depender de como a API do Grafana os escreve.
  probe_ids = {
    for name, id in data.grafana_synthetic_monitoring_probes.all.probes :
    replace(name, " ", "") => id
  }

  # Proporção de verificações com falha na janela informada.
  probe_failures_1h = "(1 - avg(avg_over_time(probe_success{job=\"${local.probe_job}\"}[1h])))"
  probe_failures_5m = "(1 - avg(avg_over_time(probe_success{job=\"${local.probe_job}\"}[5m])))"

  # Gastar 14,4 vezes mais rápido que o previsto acaba com o orçamento de 14 dias em cerca de 1 dia.
  # O format evita dízimas como 7,1999... no texto e na consulta.
  fast_burn         = format("%.4f", 14.4 * local.error_budget)
  fast_burn_percent = format("%.1f", 14.4 * local.error_budget * 100)

  # Cada expressão resulta em um número. O alerta dispara quando ele é maior que zero.
  # titulo, resolvido e acao aparecem na mensagem do Discord (templates/discord.tmpl).
  alerts = {
    api_fora_do_ar = {
      title     = "Sentinela: API fora do ar"
      titulo    = "API FORA DO AR"
      resolvido = "API voltou ao ar"
      acao      = "Na VPS: `sudo docker ps -a` e `sudo docker logs --tail 50 sentinela-8001` (ou `sentinela-8002`)"
      queda     = "sim"
      summary   = "A sonda não consegue consultar a API a partir de 2 ou mais lugares."
      expr      = "(count(last_over_time(probe_success{job=\"${local.probe_job}\"}[5m]) == 0) or vector(0)) >= bool 2"
      for       = "3m"
    }
    orcamento_queimando = {
      title     = "Sentinela: orçamento de erro acabando rápido"
      titulo    = "API falhando demais"
      resolvido = "Falhas da API voltaram ao normal"
      acao      = "Confira se houve deploy recente e veja erros e latência no painel."
      queda     = "nao"
      summary   = "Mais de ${local.fast_burn_percent}% das verificações falharam na última hora e continuam falhando. Nesse ritmo, o orçamento de erro de 14 dias acaba em cerca de 1 dia."
      expr      = "(${local.probe_failures_1h} > bool ${local.fast_burn}) * (${local.probe_failures_5m} > bool ${local.fast_burn})"
      for       = "2m"
    }
    sem_metricas = {
      title     = "Sentinela: API parou de enviar métricas"
      titulo    = "API parou de enviar métricas"
      resolvido = "Métricas da API voltaram a chegar"
      acao      = "Se a API estiver no ar, confira o token em `/etc/sentinela/otel.env` na VPS."
      queda     = "nao"
      summary   = "Nenhuma métrica da API chegou nos últimos 10 minutos."
      expr      = "(count(present_over_time(http_server_request_duration_seconds_count{job=\"sentinela\", deployment_environment_name=\"dev\"}[10m])) or vector(0)) == bool 0"
      for       = "5m"
    }
    sonda_parada = {
      title     = "Sentinela: sonda parou"
      titulo    = "Monitoramento parado"
      resolvido = "Monitoramento voltou"
      acao      = "No Grafana, veja em Testing and Synthetics > Synthetics se a sonda está ativa."
      queda     = "nao"
      summary   = "A sonda não registra resultados há 10 minutos, então uma queda da API passaria despercebida."
      expr      = "(count(present_over_time(probe_success{job=\"${local.probe_job}\"}[10m])) or vector(0)) == bool 0"
      for       = "10m"
    }
  }
}

data "grafana_synthetic_monitoring_probes" "all" {}

# Consulta uma rota que passa pelo DynamoDB: o /health responde ok mesmo com o banco fora.
resource "grafana_synthetic_monitoring_check" "api" {
  job       = local.probe_job
  target    = "http://147.15.46.93/api/v1/results/teste"
  enabled   = true
  frequency = 120000 # a cada 2 minutos
  timeout   = 5000   # 5 segundos
  probes    = [for place in local.probe_places : local.probe_ids[place]]

  settings {
    http {
      method             = "GET"
      valid_status_codes = [200]
    }
  }
}

# Vem do secret DISCORD_WEBHOOK_URL, pela variável de ambiente TF_VAR_discord_webhook_url.
variable "discord_webhook_url" {
  description = "Webhook do canal #webhooks no Discord"
  type        = string
  sensitive   = true
}

resource "grafana_contact_point" "email" {
  name = "sentinela-email"

  email {
    addresses = ["luizhenrique.py@gmail.com"]
  }

  discord {
    url     = var.discord_webhook_url
    title   = "Ver alertas no Grafana"
    message = templatefile("${path.module}/templates/discord.tmpl", { painel = grafana_dashboard.api.url })
  }
}

resource "grafana_rule_group" "slo" {
  name             = "sentinela-slo"
  folder_uid       = grafana_folder.sentinela.uid
  interval_seconds = 60

  dynamic "rule" {
    for_each = local.alerts

    content {
      name           = rule.value.title
      for            = rule.value.for
      condition      = "B"
      no_data_state  = "OK" # a falta de dados tem alertas próprios
      exec_err_state = "Error"

      annotations = {
        summary   = rule.value.summary
        titulo    = rule.value.titulo
        resolvido = rule.value.resolvido
        acao      = rule.value.acao
        queda     = rule.value.queda
      }

      notification_settings {
        contact_point   = grafana_contact_point.email.name
        repeat_interval = "12h"
      }

      data {
        ref_id         = "A"
        datasource_uid = "grafanacloud-prom"

        relative_time_range {
          from = 600
          to   = 0
        }

        model = jsonencode({
          refId   = "A"
          expr    = rule.value.expr
          instant = true
          range   = false
        })
      }

      data {
        ref_id         = "B"
        datasource_uid = "__expr__"

        relative_time_range {
          from = 0
          to   = 0
        }

        model = jsonencode({
          refId      = "B"
          type       = "threshold"
          expression = "A"
          conditions = [{ evaluator = { type = "gt", params = [0] } }]
        })
      }
    }
  }
}

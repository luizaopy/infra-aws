# O token vem da variável de ambiente GRAFANA_AUTH, nunca do código.
provider "grafana" {
  url = "https://petitedeer2733.grafana.net"
}

resource "grafana_folder" "sentinela" {
  title = "Sentinela"
}

resource "grafana_dashboard" "api" {
  folder      = grafana_folder.sentinela.uid
  config_json = file("${path.module}/dashboards/sentinela-api.json")
}

output "dashboard_url" {
  value = grafana_dashboard.api.url
}

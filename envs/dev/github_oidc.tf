# Permite que o GitHub Actions assuma uma role na AWS sem chaves estáticas (OIDC).

variable "github_repository" {
  type        = string
  description = "Repositório no formato dono/nome (ex.: luiz/infra-aws)"
}

resource "aws_iam_openid_connect_provider" "github" {
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

data "aws_iam_policy_document" "github_assume" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]
    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github.arn]
    }
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }
    # Só este repositório: PRs (plan) e branch main (apply).
    condition {
      test     = "StringLike"
      variable = "token.actions.githubusercontent.com:sub"
      values = [
        "repo:${var.github_repository}:pull_request",
        "repo:${var.github_repository}:ref:refs/heads/main",
      ]
    }
  }
}

resource "aws_iam_role" "github_actions" {
  name               = "github-actions-terraform"
  assume_role_policy = data.aws_iam_policy_document.github_assume.json
}

# Para estudo: permissões amplas, restritas ao que o projeto usa.
# Quando os módulos estiverem prontos, trocar por uma política mínima.
resource "aws_iam_role_policy_attachment" "github_actions_admin" {
  role       = aws_iam_role.github_actions.name
  policy_arn = "arn:aws:iam::aws:policy/PowerUserAccess"
}

data "aws_iam_policy_document" "github_iam_scoped" {
  statement {
    actions   = ["iam:*"]
    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "github_iam" {
  name   = "iam-for-terraform"
  role   = aws_iam_role.github_actions.id
  policy = data.aws_iam_policy_document.github_iam_scoped.json
}

output "github_actions_role_arn" {
  value = aws_iam_role.github_actions.arn
}

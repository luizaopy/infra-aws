# Permite que o GitHub Actions assuma uma role na AWS sem chaves estáticas (OIDC).

# Este repositório usa subject personalizado, com os IDs numéricos do dono e do repositório
# (confirmado pelas claims do token). Formato: repo:<dono>@<id>/<repo>@<id>
variable "github_subject_prefix" {
  type        = string
  description = "Prefixo do claim sub do token OIDC do GitHub"
  default     = "repo:luizaopy@116910978/infra-aws@1481253177"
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
        "${var.github_subject_prefix}:pull_request",
        "${var.github_subject_prefix}:ref:refs/heads/main",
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

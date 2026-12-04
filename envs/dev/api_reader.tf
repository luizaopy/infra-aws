# Usuário usado pela API na VPS da Oracle para LER os resultados no DynamoDB.
# A chave de acesso NÃO é criada aqui (ficaria no estado do Terraform): é criada à mão,
# uma vez, com `aws iam create-access-key`.

resource "aws_iam_user" "api_reader" {
  name = "sentinela-api-reader"
}

data "aws_iam_policy_document" "api_reader" {
  statement {
    actions   = ["dynamodb:GetItem", "dynamodb:Query"]
    resources = [module.results_table.table_arn]
  }
}

resource "aws_iam_user_policy" "api_reader" {
  name   = "ler-resultados"
  user   = aws_iam_user.api_reader.name
  policy = data.aws_iam_policy_document.api_reader.json
}

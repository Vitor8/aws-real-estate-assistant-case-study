# Estudo ilustrativo: não aplicado. A Knowledge Base já deve existir.
terraform {
  required_version = ">= 1.6.0"
  required_providers {
    aws     = { source = "hashicorp/aws", version = "~> 6.0" }
    archive = { source = "hashicorp/archive", version = "~> 2.0" }
  }
}

variable "region" {
  description = "Região em que a base e o modelo estão disponíveis."
  type        = string
}

variable "knowledge_base_id" {
  description = "ID de uma Knowledge Base vetorial existente e sincronizada."
  type        = string
}

variable "model_arn" {
  description = "ARN de modelo ou perfil compatível com RetrieveAndGenerate."
  type        = string
}

provider "aws" {
  region = var.region
}

# 1. Identidade da função: o serviço Lambda pode assumir esta role.
resource "aws_iam_role" "chatbot" {
  name = "estudo-assistente-corretor"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "lambda.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

# 2. Logs com prazo explícito de retenção.
resource "aws_cloudwatch_log_group" "chatbot" {
  name              = "/aws/lambda/estudo-assistente-corretor"
  retention_in_days = 7
}

resource "aws_iam_role_policy" "chatbot" {
  role = aws_iam_role.chatbot.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = "bedrock:RetrieveAndGenerate"
        # Esta ação não suporta autorização por ARN da Knowledge Base.
        # O ID configurado no código NÃO é uma fronteira de autorização IAM.
        Resource  = "*"
        Condition = { StringEquals = { "aws:RequestedRegion" = var.region } }
      },
      {
        Effect   = "Allow"
        Action   = ["logs:CreateLogStream", "logs:PutLogEvents"]
        Resource = "${aws_cloudwatch_log_group.chatbot.arn}:*"
      }
    ]
  })
}

# 3. Empacotamento ilustrativo do único arquivo da aplicação.
# O exemplo usa o AWS SDK v3 incluído no runtime Node.js da Lambda.
data "archive_file" "chatbot" {
  type        = "zip"
  source_file = "${path.module}/handler.js"
  output_path = "${path.module}/handler.zip"
}

# 4. Função que faria a consulta. Sem URL pública ou gatilho neste recorte.
resource "aws_lambda_function" "chatbot" {
  function_name    = "estudo-assistente-corretor"
  role             = aws_iam_role.chatbot.arn
  runtime          = "nodejs24.x"
  handler          = "handler.handler"
  filename         = data.archive_file.chatbot.output_path
  source_code_hash = data.archive_file.chatbot.output_base64sha256
  timeout          = 30
  memory_size      = 256

  environment {
    variables = {
      KNOWLEDGE_BASE_ID = var.knowledge_base_id
      MODEL_ARN        = var.model_arn
    }
  }

  depends_on = [aws_iam_role_policy.chatbot]
}

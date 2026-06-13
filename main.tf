terraform {
    required_providers {
        aws = {
            source = "hashicorp/aws"
            version = "~> 5.0"
        }
    }
}

provider "aws" {
    region = "eu-north-1" 
}

resource "aws_s3_bucket" "document_bucket" {
    bucket = "achille-tf-processor-bucket-2026"
}

resource "aws_dynamodb_table" "metadata_table" {
    name         = "uploaded_documents-metadata-tf"
    billing_mode = "PAY_PER_REQUEST"
    hash_key     = "document_id"

    attribute {
        name = "document_id"
        type = "S"
    }
}

resource "aws_iam_role" "api_role" {
    name = "tf-fastapi-api-role"

    assume_role_policy = jsonencode({
        Version = "2012-10-17"
        Statement = [{
            Action = "sts:AssumeRole"
            Effect = "Allow"
            Principal = { Service = "lambda.amazonaws.com"}
        }]
    })
}

resource "aws_iam_role_policy" "api_s3_policy" {
    name = "tf-api-s3-upload-policy"
    role = aws_iam_role.api_role.id

    policy = jsonencode ({
        Version = "2012-10-17"
        Statement = [{
            Effect = "Allow"
            Action = ["s3:PutObject", "s3:PutObjectAcl"]
            Resource = "${aws_s3_bucket.document_bucket.arn}/*"
        }]
    })
}

resource "aws_iam_role" "worker_role" {
    name = "tf-document-worker-role"

    assume_role_policy = jsonencode ({
        Version = "2012-10-17"
        Statement = [{
            Action = "sts:AssumeRole"
            Effect = "Allow"
            Principal = {Service = "lambda.amazonaws.com"}
        }]
    })
}

resource "aws_iam_role_policy" "worker_dynamodb_policy" {
    name = "tf-worker-dynamodb-policy"
    role = aws_iam_role.worker_role.id

    policy = jsonencode ({
        Version = "2012-10-17"
        Statement = [{
            Effect = "Allow"
            Action = ["dynamodb:PutItem"]
            Resource = aws_dynamodb_table.metadata_table.arn
        },
        {
            Effect = "Allow"
            Action = ["s3:GetObject"]
            Resource = "${aws_s3_bucket.document_bucket.arn}/*"
        }
        ]
    })
}
resource "aws_iam_role_policy_attachment" "api_logs" {
    role             = aws_iam_role.api_role.name
    policy_arn       = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

resource "aws_iam_role_policy_attachment" "worker_logs" {
    role         = aws_iam_role.worker_role.name
    policy_arn   = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

resource "aws_lambda_function" "fastapi_api" {
    filename         = "api.zip"
    function_name    = "tf-fastapi-test-api"
    role             = aws_iam_role.api_role.arn
    handler          = "main.handler"
    runtime          = "python3.11"

    source_code_hash = filebase64sha256("api.zip")
}

resource "aws_lambda_function" "worker_lambda" {
    filename         = "worker.zip"
    function_name    = "tf-document-processor-worker"
    role             = aws_iam_role.worker_role.arn
    handler          = "lambda_function.lambda_handler"
    runtime          = "python3.11"

    source_code_hash = filebase64sha256("worker.zip")
}


resource "aws_apigatewayv2_api" "http_api" {
    name             = "tf-fastapi-gateway"
    protocol_type    = "HTTP"
}

resource "aws_apigatewayv2_stage" "default_stage" {
    api_id           = aws_apigatewayv2_api.http_api.id
    name             = "$default"
    auto_deploy      = true
}

resource "aws_apigatewayv2_integration" "lambda_integration" {
    api_id           = aws_apigatewayv2_api.http_api.id
    integration_type = "AWS_PROXY"

    integration_uri  = aws_lambda_function.fastapi_api.arn
    integration_method = "POST"
    payload_format_version = "2.0"
}

#resource "aws_apigatewayv2_route" "root_route" {
#    api_id       = aws_apigatewayv2_api.http_api.id
#    route_key    = "ANY /"
#    target       = "integrations/${aws_apigatewayv2_integration.lambda_integration.id}"
#}

resource "aws_apigatewayv2_route" "proxy_route" {
    api_id       = aws_apigatewayv2_api.http_api.id
    route_key    = "$default"
    target       = "integrations/${aws_apigatewayv2_integration.lambda_integration.id}"
}

resource "aws_lambda_permission" "api_gateway_permission" {
    statement_id = "AllowExecutionFromAPIGateway"
    action       = "lambda:InvokeFunction"
    function_name= aws_lambda_function.fastapi_api.function_name
    principal    = "apigateway.amazonaws.com"
    source_arn   = "${aws_apigatewayv2_api.http_api.execution_arn}/*/*"
}

resource "aws_lambda_permission" "s3_worker_permission" {
    statement_id     = "AllowExecutionFromS3Bucket"
    action           = "lambda:InvokeFunction"
    function_name    = aws_lambda_function.worker_lambda.function_name
    principal        = "s3.amazonaws.com"
    source_arn       = aws_s3_bucket.document_bucket.arn
}

resource "aws_s3_bucket_notification" "bucket_notification" {
    bucket = aws_s3_bucket.document_bucket.id

    lambda_function {
        lambda_function_arn = aws_lambda_function.worker_lambda.arn
        events              = ["s3:ObjectCreated:*"]
    }

    depends_on = [aws_lambda_permission.s3_worker_permission]
}

output "api_gateway_url" {
    value        = aws_apigatewayv2_stage.default_stage.invoke_url
    description   = "Die Live_URL deiner vollsatädig via terraform erstellten FastAPI-API"
}
output "function_name" {
  value = aws_lambda_function.this.function_name
}

output "function_url" {
  value = aws_lambda_function_url.this.function_url
}

output "function_url_hostname" {
  value = trimprefix(trimsuffix(aws_lambda_function_url.this.function_url, "/"), "https://")
}

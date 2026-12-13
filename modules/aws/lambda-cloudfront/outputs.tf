output "certificate_domain_validation_options" {
  value = aws_acm_certificate.this.domain_validation_options
}

output "cloudfront_domain_name" {
  value = aws_cloudfront_distribution.this.domain_name
}

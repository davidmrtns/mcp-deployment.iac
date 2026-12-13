output "alb_arn" { value = aws_lb.this.arn }
output "alb_dns_name" { value = aws_lb.this.dns_name }
output "alb_zone_id" { value = aws_lb.this.zone_id }
output "http_listener_arn" { value = try(aws_lb_listener.http[0].arn, try(aws_lb_listener.http_redirect[0].arn, "")) }
output "https_listener_arn" { value = try(aws_lb_listener.https[0].arn, "") }
output "alb_security_group_id" { value = aws_security_group.alb.id }

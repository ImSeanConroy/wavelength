output "public_ip" {
  description = "Public IP of the server (changes on stop/start or replacement)"
  value       = aws_instance.vpn.public_ip
}

output "instance_id" {
  description = "EC2 instance ID"
  value       = aws_instance.vpn.id
}

output "region" {
  description = "AWS region the server runs in"
  value       = var.region
}

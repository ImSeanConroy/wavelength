output "vpn_public_ip" {
  description = "Public IP of the VPN server (changes on stop/start or replacement)"
  value       = aws_instance.main.public_ip
}

output "server_public_key_command" {
  description = "Run on the server to print the WireGuard SERVER PUBLIC KEY"
  value       = "sudo cat /etc/wireguard/server_public.key"
}

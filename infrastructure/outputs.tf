output "vpn_servers" {
  description = "VPN servers by location: public IP, instance ID and region"
  value = {
    for location, server in module.vpn_server : location => {
      public_ip   = server.public_ip
      instance_id = server.instance_id
      region      = server.region
    }
  }
}

output "vpn_public_ips" {
  description = "Public IP of each VPN server, by location (changes on stop/start or replacement)"
  value       = { for location, server in module.vpn_server : location => server.public_ip }
}

output "server_public_key_command" {
  description = "Run on a server to print its WireGuard SERVER PUBLIC KEY"
  value       = "sudo cat /etc/wireguard/server_public.key"
}

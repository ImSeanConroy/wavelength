# === Security Group ===

resource "aws_security_group" "vpn" {
  region      = var.region
  name        = "${var.name}-vpn-sg"
  description = "SSH via EC2 Instance Connect, WireGuard from anywhere"

  tags = {
    Name = "${var.name}-vpn-sg"
  }
}

# AWS-managed IP range used by EC2 Instance Connect in the console
data "aws_ec2_managed_prefix_list" "instance_connect" {
  region = var.region
  name   = "com.amazonaws.${var.region}.ec2-instance-connect"
}

resource "aws_vpc_security_group_ingress_rule" "ssh_instance_connect" {
  region            = var.region
  security_group_id = aws_security_group.vpn.id
  description       = "SSH - EC2 Instance Connect (browser console)"
  ip_protocol       = "tcp"
  from_port         = 22
  to_port           = 22
  prefix_list_id    = data.aws_ec2_managed_prefix_list.instance_connect.id
}

resource "aws_vpc_security_group_ingress_rule" "wireguard_ipv4" {
  region            = var.region
  security_group_id = aws_security_group.vpn.id
  description       = "WireGuard"
  ip_protocol       = "udp"
  from_port         = 51820
  to_port           = 51820
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_ingress_rule" "wireguard_ipv6" {
  region            = var.region
  security_group_id = aws_security_group.vpn.id
  description       = "WireGuard (IPv6)"
  ip_protocol       = "udp"
  from_port         = 51820
  to_port           = 51820
  cidr_ipv6         = "::/0"
}

resource "aws_vpc_security_group_egress_rule" "all_ipv4" {
  region            = var.region
  security_group_id = aws_security_group.vpn.id
  description       = "Allow all outbound"
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_egress_rule" "all_ipv6" {
  region            = var.region
  security_group_id = aws_security_group.vpn.id
  description       = "Allow all outbound (IPv6)"
  ip_protocol       = "-1"
  cidr_ipv6         = "::/0"
}

# === EC2 Instance ===

# AMI IDs differ per region, so look it up in the server's region
data "aws_ami" "amazon_linux" {
  region      = var.region
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"] # standard AL2023 only (excludes minimal/ECS variants)
  }

  filter {
    name   = "architecture"
    values = ["x86_64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

resource "aws_instance" "vpn" {
  region        = var.region
  ami           = data.aws_ami.amazon_linux.id
  instance_type = var.instance_type # x86_64 - must match the AMI architecture

  associate_public_ip_address = true
  vpc_security_group_ids      = [aws_security_group.vpn.id]

  # Installs and configures WireGuard on first boot.
  # user_data only runs once, so a change to it rebuilds the instance (new IP, new keys).
  user_data                   = var.user_data
  user_data_replace_on_change = true

  tags = {
    Name = "${var.name}-ec2"
  }
}

data "aws_caller_identity" "current" {}

data "aws_region" "current" {}

# === S3 Bucket Configuration for Frontend ===


# === Security Group ===

resource "aws_security_group" "vpn" {
  name        = "${local.name_prefix}-vpn-sg"
  description = "SSH via EC2 Instance Connect, WireGuard from anywhere"

  tags = {
    Name = "${local.name_prefix}-vpn-sg"
  }
}

data "aws_ec2_managed_prefix_list" "instance_connect" {
  name = "com.amazonaws.${data.aws_region.current.region}.ec2-instance-connect"
}

resource "aws_vpc_security_group_ingress_rule" "ssh_instance_connect" {
  security_group_id = aws_security_group.vpn.id
  description       = "SSH - EC2 Instance Connect (browser console)"
  ip_protocol       = "tcp"
  from_port         = 22
  to_port           = 22
  prefix_list_id    = data.aws_ec2_managed_prefix_list.instance_connect.id
}

resource "aws_vpc_security_group_ingress_rule" "wireguard_ipv4" {
  security_group_id = aws_security_group.vpn.id
  description       = "WireGuard"
  ip_protocol       = "udp"
  from_port         = 51820
  to_port           = 51820
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_ingress_rule" "wireguard_ipv6" {
  security_group_id = aws_security_group.vpn.id
  description       = "WireGuard (IPv6)"
  ip_protocol       = "udp"
  from_port         = 51820
  to_port           = 51820
  cidr_ipv6         = "::/0"
}

resource "aws_vpc_security_group_egress_rule" "all_ipv4" {
  security_group_id = aws_security_group.vpn.id
  description       = "Allow all outbound"
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_egress_rule" "all_ipv6" {
  security_group_id = aws_security_group.vpn.id
  description       = "Allow all outbound (IPv6)"
  ip_protocol       = "-1"
  cidr_ipv6         = "::/0"
}

# === EC2 Instance ===

data "aws_ami" "amazon_linux" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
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

resource "aws_instance" "main" {
  ami           = data.aws_ami.amazon_linux.id
  instance_type = "t3.micro"

  associate_public_ip_address = true
  vpc_security_group_ids      = [aws_security_group.vpn.id]

  user_data                   = file("${path.module}/scripts/wireguard-setup.sh")
  user_data_replace_on_change = true

  tags = {
    Name = "${local.name_prefix}-ec2"
  }
}

variable "name" {
  type        = string
  description = "Name prefix for this server's resources, e.g. imseanconroy-wavelength-production-de"
}

variable "region" {
  type        = string
  description = "AWS region to deploy the server into, e.g. eu-central-1"
}

variable "instance_type" {
  type        = string
  description = "EC2 instance type (x86_64, to match the AMI)"
  default     = "t3.micro"
}

variable "user_data" {
  type        = string
  description = "First-boot script that installs and configures WireGuard"
}

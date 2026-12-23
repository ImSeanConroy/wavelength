variable "environment" {
  type        = string
  description = "Environment name for tagging resources"
}

variable "project_name" {
  type        = string
  description = "Project name for tagging resources"
}

variable "organisation_name" {
  type        = string
  description = "Organization name for tagging resources"
}

variable "vpn_locations" {
  description = "VPN server locations: key = short location code, region = AWS region"
  type = map(object({
    region        = string
    instance_type = optional(string, "t3.micro")
  }))

  default = {
    de = { region = "eu-central-1" }   # Germany - Frankfurt
    fr = { region = "eu-west-3" }      # France - Paris
    jp = { region = "ap-northeast-1" } # Japan - Tokyo
    us = { region = "us-east-1" }      # US - N. Virginia
  }
}

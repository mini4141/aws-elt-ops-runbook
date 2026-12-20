variable "project" {
  type    = string
  default = "aws-elt-ops-runbook"
}

variable "region" {
  type    = string
  default = "ap-southeast-2"
}

variable "allowed_cidr" {
  type        = string
  description = "The deployer's public IP as a /32. Only this address can open Airflow and Grafana."
}

variable "instance_type" {
  type    = string
  default = "t3.medium"
}

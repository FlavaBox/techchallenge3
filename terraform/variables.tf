variable "aws_region" {
  description = "AWS Region where the resources are created."
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Project name, used in resource names and tags."
  type        = string
  default     = "techchallenge3"
}

variable "environment" {
  description = "Environment name, used in tags."
  type        = string
  default     = "dev"
}

variable "vpc_cidr" {
  description = "Private IP range for the whole network."
  type        = string
  default     = "10.0.0.0/16"
}

variable "public_subnet_cidr" {
  description = "Part of the network range used by the public subnet."
  type        = string
  default     = "10.0.1.0/24"
}

variable "instance_type" {
  description = "Size of the web server."
  type        = string
  default     = "t3.micro"
}


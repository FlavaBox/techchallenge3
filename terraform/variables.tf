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
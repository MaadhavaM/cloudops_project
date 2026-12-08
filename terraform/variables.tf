variable "aws_region" {
  description = "AWS region where CloudOps Sentinel infrastructure is provisioned."
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Project identifier used for resource naming and tags."
  type        = string
  default     = "cloudops-sentinel"
}

variable "environment" {
  description = "Deployment environment name (dev, staging, or production)."
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "staging", "production"], var.environment)
    error_message = "Environment must be one of: dev, staging, production."
  }
}

variable "vpc_cidr" {
  description = "CIDR block for the CloudOps Sentinel VPC."
  type        = string
  default     = "10.20.0.0/16"
}

variable "public_subnet_cidr" {
  description = "CIDR block for the public subnet hosting the application EC2 instance."
  type        = string
  default     = "10.20.1.0/24"
}

variable "instance_type" {
  description = "EC2 instance type for running the Dockerized backend and frontend stack."
  type        = string
  default     = "t3.small"
}

variable "root_volume_size_gb" {
  description = "Root EBS volume size (GB) for Docker images, logs, and build cache."
  type        = number
  default     = 20
}

variable "ssh_allowed_cidr" {
  description = "CIDR block allowed to SSH (port 22) into the EC2 host. Restrict to your IP in production."
  type        = string
  default     = "0.0.0.0/0"
}

variable "app_allowed_cidr" {
  description = "CIDR block allowed to reach the dashboard (3000) and API (8000)."
  type        = string
  default     = "0.0.0.0/0"
}

variable "key_name" {
  description = "Existing AWS EC2 Key Pair name (optional if ssh_public_key is provided)."
  type        = string
  default     = null
}

variable "ssh_public_key" {
  description = "Optional SSH public key content to create a new AWS Key Pair."
  type        = string
  default     = ""
}

variable "ssh_private_key_path" {
  description = "Local path to the SSH private key written into the generated Ansible inventory."
  type        = string
  default     = "~/.ssh/cloudops-sentinel.pem"
}

variable "app_repo_url" {
  description = "Git repository URL cloned during bootstrap and Ansible deployment."
  type        = string
  default     = "https://github.com/MaadhavaM/cloudops_project.git"
}

variable "app_repo_branch" {
  description = "Git branch deployed by Ansible."
  type        = string
  default     = "main"
}

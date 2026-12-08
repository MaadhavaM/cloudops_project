locals {
  name_prefix        = "${var.project_name}-${var.environment}"
  effective_key_name = var.ssh_public_key != "" ? aws_key_pair.this[0].key_name : var.key_name
}

data "aws_availability_zones" "available" {
  state = "available"
}

data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

# ------------------------------------------------------------------------------
# Networking: VPC, Public Subnet, Internet Gateway, and Routing
# ------------------------------------------------------------------------------
resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "${local.name_prefix}-vpc"
  }
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${local.name_prefix}-igw"
  }
}

resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = var.public_subnet_cidr
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = true

  tags = {
    Name = "${local.name_prefix}-public-subnet"
  }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = {
    Name = "${local.name_prefix}-public-rt"
  }
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

# ------------------------------------------------------------------------------
# Security Group: SSH (22), Frontend Dashboard (3000), Backend API (8000)
# ------------------------------------------------------------------------------
resource "aws_security_group" "app_host" {
  name        = "${local.name_prefix}-sg"
  description = "Allow SSH, Frontend (3000), and Backend FastAPI (8000) traffic"
  vpc_id      = aws_vpc.main.id

  ingress {
    description = "SSH access for Ansible and administration"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.ssh_allowed_cidr]
  }

  ingress {
    description = "CloudOps Sentinel Frontend (Nginx)"
    from_port   = 3000
    to_port     = 3000
    protocol    = "tcp"
    cidr_blocks = [var.app_allowed_cidr]
  }

  ingress {
    description = "CloudOps Sentinel Backend (FastAPI / Swagger)"
    from_port   = 8000
    to_port     = 8000
    protocol    = "tcp"
    cidr_blocks = [var.app_allowed_cidr]
  }

  egress {
    description = "Allow all outbound traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${local.name_prefix}-sg"
  }
}

# ------------------------------------------------------------------------------
# IAM Role & Instance Profile (Least-Privilege Read-Only Telemetry Foundation)
# ------------------------------------------------------------------------------
resource "aws_iam_role" "ec2_telemetry" {
  name = "${local.name_prefix}-ec2-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
      }
    ]
  })
}

resource "aws_iam_role_policy" "telemetry_readonly" {
  name = "${local.name_prefix}-telemetry-readonly"
  role = aws_iam_role.ec2_telemetry.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "ReadOnlyCloudTelemetry"
        Effect = "Allow"
        Action = [
          "ec2:DescribeInstances",
          "ec2:DescribeInstanceStatus",
          "ecs:ListClusters",
          "ecs:DescribeClusters",
          "rds:DescribeDBInstances",
          "lambda:ListFunctions",
          "cloudwatch:GetMetricData",
          "cloudwatch:DescribeAlarms"
        ]
        Resource = "*"
      }
    ]
  })
}

resource "aws_iam_instance_profile" "ec2_telemetry" {
  name = "${local.name_prefix}-instance-profile"
  role = aws_iam_role.ec2_telemetry.name
}

# ------------------------------------------------------------------------------
# SSH Key Pair (Optional) & Ubuntu EC2 Host
# ------------------------------------------------------------------------------
resource "aws_key_pair" "this" {
  count      = var.ssh_public_key != "" ? 1 : 0
  key_name   = "${local.name_prefix}-key"
  public_key = var.ssh_public_key
}

resource "aws_instance" "app_host" {
  ami                         = data.aws_ami.ubuntu.id
  instance_type               = var.instance_type
  subnet_id                   = aws_subnet.public.id
  vpc_security_group_ids      = [aws_security_group.app_host.id]
  iam_instance_profile        = aws_iam_instance_profile.ec2_telemetry.name
  key_name                    = local.effective_key_name
  associate_public_ip_address = true

  root_block_device {
    volume_type           = "gp3"
    volume_size           = var.root_volume_size_gb
    delete_on_termination = true
  }

  user_data = <<-EOF
    #!/bin/bash
    set -euxo pipefail
    apt-get update -y
    apt-get install -y python3 python3-apt git curl
  EOF

  tags = {
    Name = "${local.name_prefix}-host"
    Role = "cloudops-sentinel-app"
  }
}

# ------------------------------------------------------------------------------
# Generate Ansible Inventory from Provisioned EC2 IP
# ------------------------------------------------------------------------------
resource "local_file" "ansible_inventory" {
  filename = "${path.module}/../ansible/inventory/hosts.ini"
  content  = <<-EOF
    # Auto-generated by Terraform — do not commit to Git
    [cloudops_hosts]
    ${aws_instance.app_host.public_ip} ansible_user=ubuntu ansible_ssh_private_key_file=${var.ssh_private_key_path}

    [cloudops_hosts:vars]
    ansible_python_interpreter=/usr/bin/python3
    app_repo_url=${var.app_repo_url}
    app_repo_branch=${var.app_repo_branch}
    simulation_region=${var.aws_region}
  EOF
}

output "vpc_id" {
  description = "ID of the provisioned VPC."
  value       = aws_vpc.main.id
}

output "instance_id" {
  description = "EC2 instance ID hosting CloudOps Sentinel."
  value       = aws_instance.app_host.id
}

output "public_ip" {
  description = "Public IPv4 address of the CloudOps Sentinel host."
  value       = aws_instance.app_host.public_ip
}

output "public_dns" {
  description = "Public DNS name of the CloudOps Sentinel host."
  value       = aws_instance.app_host.public_dns
}

output "frontend_url" {
  description = "URL for the CloudOps Sentinel React dashboard."
  value       = "http://${aws_instance.app_host.public_ip}:3000"
}

output "backend_api_url" {
  description = "URL for the CloudOps Sentinel FastAPI backend."
  value       = "http://${aws_instance.app_host.public_ip}:8000"
}

output "backend_docs_url" {
  description = "URL for the FastAPI Swagger documentation."
  value       = "http://${aws_instance.app_host.public_ip}:8000/docs"
}

output "ssh_command" {
  description = "SSH command to connect to the provisioned EC2 instance."
  value       = "ssh -i ${var.ssh_private_key_path} ubuntu@${aws_instance.app_host.public_ip}"
}

output "ansible_deploy_command" {
  description = "Command to configure Docker and deploy CloudOps Sentinel via Ansible."
  value       = "cd ../ansible && ansible-playbook playbooks/site.yml"
}

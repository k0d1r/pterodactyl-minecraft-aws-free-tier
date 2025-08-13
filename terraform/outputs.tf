output "instance_public_ip" {
  value       = aws_instance.panel.public_ip
  description = "Public IP address of the EC2 instance"
}

output "instance_public_dns" {
  value       = aws_instance.panel.public_dns
  description = "Public DNS of the EC2 instance"
}

output "security_group_id" {
  value       = aws_security_group.mc_sg.id
  description = "Security group ID"
}

output "ssh_command" {
  value       = "ssh -i ~/.ssh/id_rsa ubuntu@${aws_instance.panel.public_ip}"
  description = "Convenience SSH command"
}



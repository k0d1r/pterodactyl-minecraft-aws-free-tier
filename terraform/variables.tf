variable "aws_region" {
  description = "AWS region to deploy into"
  type        = string
  default     = "us-east-1"
}

variable "aws_profile" {
  description = "AWS CLI profile name"
  type        = string
  default     = ""
}

variable "ssh_key_name" {
  description = "AWS key pair name to create"
  type        = string
  default     = "mc-key"
}

variable "ssh_public_key_path" {
  description = "Path to your SSH public key (e.g., ~/.ssh/id_rsa.pub)"
  type        = string
}

variable "allowed_cidrs" {
  description = "CIDR blocks allowed to access services"
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "root_volume_size_gb" {
  description = "Root volume size in GB"
  type        = number
  default     = 30
}

variable "instance_name" {
  description = "EC2 örnek ad etiketi ve hostname"
  type        = string
  default     = "isen-panel"
}

variable "allow_wings_8080" {
  description = "Wings API portu 8080'u Security Group'ta ac"
  type        = bool
  default     = false
}



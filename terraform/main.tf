terraform {
  required_version = ">= 1.3.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region  = var.aws_region
  profile = var.aws_profile != "" ? var.aws_profile : null
}

data "aws_vpc" "default" {
  default = true
}

data "aws_ami" "ubuntu_2204" {
  most_recent = true

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }

  owners = ["099720109477"] # Canonical
}

resource "aws_key_pair" "mc_key" {
  key_name   = var.ssh_key_name
  public_key = file(var.ssh_public_key_path)

  tags = {
    Name    = var.ssh_key_name
    Proje   = "Pterodactyl Minecraft"
    Ortam   = "gelistirme"
    Aciklama = "SSH anahtar cifti"
  }
}

resource "aws_security_group" "mc_sg" {
  name        = "isen-panel-sg"
  description = "SSH HTTP HTTPS ve Minecraft icin izin"
  vpc_id      = data.aws_vpc.default.id

  dynamic "ingress" {
    for_each = var.allowed_cidrs
    content {
      description = "SSH"
      from_port   = 22
      to_port     = 22
      protocol    = "tcp"
      cidr_blocks = [ingress.value]
    }
  }

  dynamic "ingress" {
    for_each = var.allowed_cidrs
    content {
      description = "HTTP"
      from_port   = 80
      to_port     = 80
      protocol    = "tcp"
      cidr_blocks = [ingress.value]
    }
  }

  dynamic "ingress" {
    for_each = var.allowed_cidrs
    content {
      description = "HTTPS"
      from_port   = 443
      to_port     = 443
      protocol    = "tcp"
      cidr_blocks = [ingress.value]
    }
  }

  dynamic "ingress" {
    for_each = var.allowed_cidrs
    content {
      description = "Minecraft Java Server"
      from_port   = 25565
      to_port     = 25565
      protocol    = "tcp"
      cidr_blocks = [ingress.value]
    }
  }

  dynamic "ingress" {
    for_each = var.allow_wings_8080 ? var.allowed_cidrs : []
    content {
      description = "Wings API"
      from_port   = 8080
      to_port     = 8080
      protocol    = "tcp"
      cidr_blocks = [ingress.value]
    }
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
    ipv6_cidr_blocks = ["::/0"]
  }

  tags = {
    Name     = "isen-panel-sg"
    Proje    = "Pterodactyl Minecraft"
    Ortam    = "gelistirme"
    Aciklama = "Panel, Wings ve Minecraft icin guvenlik grubu"
  }
}

resource "aws_instance" "panel" {
  ami                         = data.aws_ami.ubuntu_2204.id
  instance_type               = "t2.micro"
  key_name                    = aws_key_pair.mc_key.key_name
  associate_public_ip_address = true
  vpc_security_group_ids      = [aws_security_group.mc_sg.id]

  root_block_device {
    volume_size           = var.root_volume_size_gb
    volume_type           = "gp2"
    delete_on_termination = true
  }

  user_data = <<-EOF
              #!/bin/bash
              set -eux
              apt-get update -y || true
              hostnamectl set-hostname ${var.instance_name}
              EOF

  tags = {
    Name    = var.instance_name
    Proje   = "Pterodactyl Minecraft"
    Ortam   = "gelistirme"
    Aciklama = "Pterodactyl Panel ve Wings - Free Tier t2.micro"
  }
}



terraform {
  required_version = ">= 1.5.0"
}

variable "image" {
  type = string
}

variable "public_key" {
  type = string
}

variable "role" {
  type    = string
  default = "web"
  validation {
    condition     = contains(["web", "dokku"], var.role)
    error_message = "Use web or dokku."
  }
}

resource "terraform_data" "vm" {
  input = {
    role = var.role
    home = pathexpand("~/.local/share/visits-${var.role}")
  }
  triggers_replace = [var.role, var.image, filemd5(var.public_key)]
  provisioner "local-exec" {
    command = "bash start.sh"
    environment = {
      VM_DIR = self.input.home
      ROLE   = var.role
      IMAGE  = abspath(var.image)
      PUB    = trimspace(file(var.public_key))
    }
  }
  provisioner "local-exec" {
    when    = destroy
    command = "bash stop.sh"
    environment = {
      VM_DIR = self.input.home
    }
  }
}

output "ssh_port" {
  value = var.role == "web" ? 2225 : 2221
}

terraform {
  required_version = "= 1.14.8"
}

variable "demo_message" {
  description = "Value stored in the harmless terraform_data resource for each reviewed run."
  type        = string
}

resource "terraform_data" "approval_demo" {
  input = var.demo_message
}

output "demo_message" {
  description = "The value applied by the human-approved HCP Terraform run."
  value       = terraform_data.approval_demo.output
}

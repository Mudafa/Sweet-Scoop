variable "region" {
  description = "AWS region. Must match the region this account is permitted to use; the Moonshot/sandbox account is restricted to us-east-2 by an SCP."
  type        = string
  default     = "us-east-2"
}

variable "instance_type" {
  description = "Needs ~2 vCPU / 4 GB for Docker + k3s"
  type        = string
  default     = "t3.medium"
}

variable "key_path" {
  description = "Where to save the generated SSH private key (Jenkins passes this)"
  type        = string
  default     = "./deploy-key.pem"
}

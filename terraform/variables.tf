variable "region" {
  description = "AWS region. Must match the region this account is permitted to use; the Moonshot/sandbox account is restricted to us-east-2 by an SCP."
  type        = string
  default     = "us-east-2"
}

variable "ami_id" {
  description = "Ubuntu 24.04 AMI in us-east-2 (hardcoded to skip DescribeImages under SCP)"
  type        = string
  default     = "ami-0404b608e1737b323"
}

variable "instance_type" {
  description = "Free-tier-eligible type required by the sandbox account's SCP. t3.micro has ~1 GB RAM, so setup-server.yml adds swap for k3s."
  type        = string
  default     = "t3.micro"
}

variable "key_path" {
  description = "Where to save the generated SSH private key (Jenkins passes this)"
  type        = string
  default     = "./deploy-key.pem"
}

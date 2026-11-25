variable "region" {
  description = "AWS region (Learner Lab allows us-east-1 / us-west-2)"
  type        = string
  default     = "us-east-1"
}

variable "ami_id" {
  description = "Ubuntu AMI in this region (hardcoded to skip DescribeImages under SCP)"
  type        = string
  default     = "ami-00c110ece1fb90c0f"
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

variable "region" {
  description = "AWS region (must match console + AMI)"
  type        = string
  default     = "us-east-2"
}

variable "ami_id" {
  description = "Ubuntu 24.04 AMI in us-east-2 (hardcoded to skip DescribeImages under SCP)"
  type        = string
  default     = "ami-0404b608e1737b323"
}

variable "instance_type" {
  description = "Free Tier eligible (t3.medium is blocked on Free Tier accounts)"
  type        = string
  default     = "t3.micro"
}

variable "key_path" {
  description = "Where to save the generated SSH private key (Jenkins passes this)"
  type        = string
  default     = "./deploy-key.pem"
}

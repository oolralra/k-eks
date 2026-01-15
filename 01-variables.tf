variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "ap-northeast-2"
}

variable "cluster_name" {
  description = "EKS cluster name"
  type        = string
  default     = "my-eks-cluster"
}

variable "vpc_cidr" {
  description = "VPC CIDR block"
  type        = string
  default     = "10.20.0.0/16"
}

variable "iam_user_name" {
  description = "IAM user name for cluster admin"
  type        = string
  default     = "oolralra"
}

variable "node_instance_type" {
  description = "EC2 instance type for EKS nodes"
  type        = string
  default     = "t3.small"
}

variable "node_min_size" {
  description = "Minimum number of nodes"
  type        = number
  default     = 1
}

variable "node_max_size" {
  description = "Maximum number of nodes"
  type        = number
  default     = 4
}

variable "use_existing_resources" {
  description = "Whether to use existing resources if they exist"
  type        = bool
  default     = true
}
variable "node_desired_size" {
  description = "Desired number of nodes"
  type        = number
  default     = 2
}
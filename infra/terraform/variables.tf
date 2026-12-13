variable "project_id" {
  description = "GCP project ID hosting ARTI Health services."
  type        = string
}

variable "region" {
  description = "GCP deployment region."
  type        = string
  default     = "asia-south1"
}

variable "environment" {
  description = "Deployment environment label (dev, staging, prod)."
  type        = string
  default     = "prod"

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "environment must be one of: dev, staging, prod."
  }
}

variable "backend_image" {
  description = "Container image URI for the Node.js nutrition proxy backend."
  type        = string
}

variable "web_image" {
  description = "Container image URI for the Flutter Web frontend."
  type        = string
}

variable "cors_origins" {
  description = "Comma-separated list of allowed CORS origins for backend_node."
  type        = string
  default     = "*"
}

variable "rate_limit_max" {
  description = "Maximum /analyze-meal requests per IP per rate limit window."
  type        = number
  default     = 60
}

variable "min_instances" {
  description = "Minimum Cloud Run instances."
  type        = number
  default     = 0
}

variable "max_instances" {
  description = "Maximum Cloud Run instances."
  type        = number
  default     = 5
}

variable "subscription_id" {
  type = string
}

variable "import_existing" {
  description = "True only when adopting the resources that already exist in Azure."
  type        = bool
  default     = false
}

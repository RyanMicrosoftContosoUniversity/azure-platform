variable "subscription_id" {
  type = string
}

variable "import_existing" {
  description = "True only when adopting an explicitly approved existing disposable scope."
  type        = bool
  default     = false
}

variable "location" {
  type    = string
  default = "eastus2"
}

variable "storage_account_name" {
  type = string

  validation {
    condition     = length(var.storage_account_name) >= 3 && length(var.storage_account_name) <= 24 && can(regex("^[a-z0-9]+$", var.storage_account_name))
    error_message = "storage_account_name must contain 3-24 lowercase letters or numbers."
  }
}

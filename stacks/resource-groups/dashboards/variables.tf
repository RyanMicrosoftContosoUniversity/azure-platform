variable "subscription_id" {
  description = "Subscription containing the dashboard resource group."
  type        = string
  nullable    = false
}

variable "import_existing" {
  description = "False when creating the resources again after a destroy."
  type        = bool
  default     = true
}

variable "data_factory_resource_id" {
  description = "Resource ID of the Data Factory referenced by the dashboard."
  type        = string
  nullable    = false

  validation {
    condition     = can(regex("(?i)^/subscriptions/[0-9a-f-]{36}/resourcegroups/[^/]+/providers/microsoft[.]datafactory/factories/[^/]+$", var.data_factory_resource_id))
    error_message = "Provide a Data Factory resource ID."
  }
}

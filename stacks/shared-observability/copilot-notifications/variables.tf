variable "subscription_id" {
  type     = string
  nullable = false
}

variable "location" {
  description = "Region for new resources. Must match the workspace region."
  type        = string
  default     = "eastus"
}

variable "resource_group_name" {
  type    = string
  default = "rg-copilot-notify-eus"
}

variable "create_resource_group" {
  type    = bool
  default = true
}

variable "workspace_name" {
  type    = string
  default = "Fabric-LAW"
}

variable "workspace_resource_group_name" {
  type    = string
  default = "fabric-rg"
}

variable "create_workspace" {
  description = "Create the workspace instead of reusing an existing one."
  type        = bool
  default     = false
}

variable "data_collection_rule_name" {
  type    = string
  default = "dcr-copilot-notify"
}

variable "existing_action_group_id" {
  description = "Reuse this action group instead of creating one."
  type        = string
  default     = null
}

variable "action_group_name" {
  type    = string
  default = "ag-copilot-notify"
}

variable "action_group_short_name" {
  description = "Appears in the SMS text."
  type        = string
  default     = "Copilot"

  validation {
    condition     = length(var.action_group_short_name) <= 12
    error_message = "Action group short names are limited to 12 characters."
  }
}

variable "sms_country_code" {
  type    = string
  default = "1"
}

variable "sms_phone_number" {
  description = "Recipient number, digits only."
  type        = string
  default     = null
  sensitive   = true

  validation {
    condition     = var.sms_phone_number == null ? var.existing_action_group_id != null : can(regex("^[0-9]{7,15}$", var.sms_phone_number))
    error_message = "Set sms_phone_number to digits only, without the country code."
  }
}

variable "alert_evaluation_frequency" {
  description = "One minute is not offered because ingestion-time filtering is unreliable."
  type        = string
  default     = "PT5M"

  validation {
    condition     = contains(["PT5M", "PT10M", "PT15M"], var.alert_evaluation_frequency)
    error_message = "Use PT5M, PT10M or PT15M."
  }
}

variable "alert_window_duration" {
  description = "Look-back that tolerates late rows."
  type        = string
  default     = "PT15M"

  validation {
    condition = (
      contains(["PT10M", "PT15M", "PT30M"], var.alert_window_duration) &&
      tonumber(trimsuffix(trimprefix(var.alert_window_duration, "PT"), "M")) > tonumber(trimsuffix(trimprefix(var.alert_evaluation_frequency, "PT"), "M"))
    )
    error_message = "Use PT10M, PT15M or PT30M, longer than alert_evaluation_frequency."
  }
}

variable "titled_repositories" {
  description = "Repository names that get repository-specific alert titles."
  type        = list(string)
  default     = ["azure-platform", "csa-administrative-portal"]

  validation {
    condition     = alltrue([for name in var.titled_repositories : can(regex("^[A-Za-z0-9._-]+$", name))])
    error_message = "Use repository names without the owner."
  }
}

variable "application_name" {
  type    = string
  default = "copilot-cli-notify"
}

variable "certificate_pem_path" {
  description = "Public certificate written by the notification installer."
  type        = string
  default     = "client-cert.pem"
}

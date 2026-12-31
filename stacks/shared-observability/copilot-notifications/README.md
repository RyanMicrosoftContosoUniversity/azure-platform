# Copilot CLI notifications

This is the canonical repository location for the Copilot notification infrastructure.
It manages the `CopilotNotify_CL` table and the data collection, alert, action-group,
client identity and role-assignment resources used by GitHub Copilot CLI hooks.

The workspace `Fabric-LAW` remains shared and is not owned or recreated by this root.
The notification resource group `rg-copilot-notify-eus` is dedicated to the non-workspace
support resources.

The existing deployed state remains in
`external-needs-home/copilot-notifications.tfstate`. This location preserves that existing
state key; it does not migrate or modify state.

Private inputs remain local to the notification workstation:

- `terraform.tfvars`
- `client-cert.pem`

These files must not be committed. The public certificate and phone number are protected
inputs and the phone number is stored in Terraform state. A real apply requires review,
scope verification and the protected foundation pipeline; it is not authorized by this
source-file consolidation.

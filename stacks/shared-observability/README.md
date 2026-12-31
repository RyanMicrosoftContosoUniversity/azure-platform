# Shared observability root

`recovery-candidates\workspaces.tf.txt` contains 21 exported workspace candidates,
including Fabric-LAW, with `prevent_destroy`. They are inert review material, not active
Terraform configuration. The isolated AzureRM 4.80.0 preview proposed 21 creates; it did
not demonstrate a successful recreation. Confirm ownership and service management before
promoting any candidate. Its proposed independent key is
`foundation/observability.tfstate`; it is not configured or approved. Verify existing-state
ownership and key availability before backend initialization or any import. Do not manage
existing observability resources without the required review.

Group references and tags are protected inputs declared in
`recovery-candidates\inputs.tf.txt`. Their current values are private session artifacts,
not a durable recovery store. Retain reviewed inputs in approved protected storage and
verify access before relying on recovery.

## Copilot notification infrastructure

The canonical Terraform source for the Copilot notification deployment is under
`copilot-notifications`. It reuses `Fabric-LAW` and keeps the dedicated
`rg-copilot-notify-eus` support resources outside the Fabric-LAW workspace lifecycle.
The existing state key remains
`external-needs-home/copilot-notifications.tfstate`; no state migration or Azure apply is
authorized by this source consolidation.

# Dashboards stack

## 2026-12-31 validation status

Terraform formatting and backend-free validation passed for this stack. The isolated
local recreation preview remains non-deployable evidence and no target-state apply or
post-import no-change plan has been performed.

This draft is based on an isolated Azure Export for Terraform HCL-only export of the
existing dashboard and resource group. It uses AzureRM 4.80.0 and Terraform 1.13.4. The
stack is marked disposable, so the [workload lifecycle pipeline](../../../pipelines/README.md)
can destroy and recreate it; Data Factory references remain outside this stack. Automatic
Azure resource-provider registration is disabled. The older reviewed-dashboard import workflow
pins source hashes that do not match these files, so it refuses them.

The dashboard layout, charts and settings are in `dashboard-properties.json`. Supply
`subscription_id` and the external `data_factory_resource_id` separately; the template
uses that ID and its resource name without committing the private reference. The Data
Factory itself is outside this stack. Review the reconstructed properties and the exact
plan before deployment.

The backend reuses the existing account and container; its key remains intentionally
unset. The import blocks describe the intended adoption but do not perform it. Verify
existing state ownership, dependencies and an unused key before import. An isolated
export-derived local preview proposed two imports with no resource changes; it was not an
apply and does not establish target-state acceptance. Use the reviewed Azure DevOps
workflow for the import-only apply, then record a no-change plan before subsequent applies.
In the lifecycle pipeline, the factory ID comes from the secret variable
`dashboardsDataFactoryId`.

## Recreation plan

This is a recovery outline, not an approved deployable plan. An isolated empty-state
preview of this configuration proposed:

1. Create `azurerm_resource_group.resource_group` in `eastus2`.
2. Create `azurerm_portal_dashboard.dashboard` in that group with the Git-stored layout,
   using the existing Data Factory resource ID for its chart references and title.

The preview reported **2 to add, 0 to change, 0 to destroy**. It did not create resources
or prove dashboard availability. The Data Factory and its permissions must already exist;
this stack neither creates nor restores the factory or its data.

For a real recovery, restore the reviewed Git revision and provider lock, Terraform 1.13.4,
the subscription and external Data Factory IDs, and the correct backend state and access.
If the original state is available, retain it and review the plan for the actual missing
resources. If state is lost, first reconcile Azure ownership and recover state from a
verified backup where possible; do not overwrite another state. Import blocks are for
existing resources and are not suitable for resources that no longer exist. Any recovery
configuration or new state must be separately reviewed. Generate and approve the exact
plan through the protected Azure DevOps workflow before apply, and check the dashboard
and its external references afterward. That deployment workflow is not yet implemented.

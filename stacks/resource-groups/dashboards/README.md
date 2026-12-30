# Dashboards stack

This draft describes the existing resource group and dashboard with AzAPI. The group
has `prevent_destroy` because deleting it also deletes resources outside Terraform state.
The dashboard uses direct AzAPI rather than the dashboard Azure Verified Module: the
module does not expose a way to disable schema validation, and the published schema
rejects this existing dashboard's GUID name and chart and clock tiles. The captured
properties must still be checked in a real no-change plan before adoption. Only the
provider's `schema_validation_enabled` setting is ignored to avoid an import-time drift;
dashboard property changes remain visible in plans.

Terraform is pinned to 1.13.4 and AzAPI to 2.14.0; the committed provider lock selects
AzAPI 2.14.0. The backend key remains intentionally unspecified. No draft correction or
backend initialization is required for the initial review.

The dashboard template contains resource references and is not committed to this public
repository. Supply its protected location using `dashboard_template_path`, and supply
`subscription_id` separately. A local captured copy is ignored by Git; the template must
also be retained in approved protected storage for future operators and pipelines. A clone
of this repository alone cannot reconstruct the dashboard without that private template.

The backend key is intentionally unset. The import blocks describe the intended adoption
but do not perform it. Verify all existing state ownership and choose an unused key before
configuring the backend or importing either resource. Import addresses are
`azapi_resource.resource_group` and `azapi_resource.dashboard`; neither is authorized for
import until its ownership and dependencies have been reviewed. Use the reviewed Azure
DevOps workflow for the import-only apply, then verify a no-change plan before any
subsequent apply.

# Dashboards stack

This draft is based on an isolated Azure Export for Terraform HCL-only export of the
existing dashboard and resource group. It uses AzureRM 4.80.0 and Terraform 1.13.4. The
group has `prevent_destroy`; Data Factory references remain outside this stack. Automatic
Azure resource-provider registration is disabled.

The exported dashboard properties contain resource references and remain outside Git.
Supply their protected JSON file using `dashboard_template_path`, and supply
`subscription_id` separately. The existing ignored AzAPI-era template has not been
approved as the input for this revised configuration. Before pipeline use, retain the
reviewed AzureRM input in approved durable protected storage and bind its identity to the
reviewed plan.

The backend reuses the existing account and container; its key remains intentionally
unset. The import blocks describe the intended adoption but do not perform it. Verify
existing state ownership, dependencies and an unused key before import. An isolated
export-derived local preview proposed two imports with no resource changes; it was not an
apply and does not establish target-state acceptance. Use the reviewed Azure DevOps
workflow for the import-only apply, then record a no-change plan before subsequent applies.

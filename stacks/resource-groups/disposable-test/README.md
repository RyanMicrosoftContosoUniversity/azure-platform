# Disposable test workload candidate

This directory is a **proposed, inactive recovery candidate**. It does not contain a
`disposable.json` marker and must not be added to the workload lifecycle pipeline until
the scope is separately approved.

## Proposed scope

- Resource group: `disposable-test-rg`
- Resources:
  - `azurerm_resource_group.disposable`
  - one empty `azurerm_storage_account.disposable`
- State key: `resource-groups/disposable-test-rg.tfstate`
- Storage account name: supplied through `storage_account_name`
- Owner: no owner is approved until the dedicated review is recorded
- Recovery: create and recreate only the empty storage account; no application data,
  database, private endpoint, shared network, Fabric capacity or production reference
  is included

## Safety

- This candidate is outside the lifecycle pick list.
- It does not authorize resource creation.
- The storage account name must be globally unique and cannot be selected by default.
- Shared resources, the Terraform state account/container, policy, networking, DNS,
  Fabric-LAW and all production data remain outside the stack.
- Cleanup must enumerate actual group contents and dependencies before removal.

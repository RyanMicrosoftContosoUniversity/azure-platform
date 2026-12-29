# Research: Terraform Foundation

## State Isolation and Inventory

**Decision**: Use one resource-group stack as the initial workload grouping, except for
the proposed shared stacks and external resources. Split or combine groups when verified
lifecycles require it. Keep the existing backend external and use only distinct, verified
unused keys for new stacks. Retain unresolved resources outside import and destroy.

**Rationale**: Shared resources and workload resources can coexist in one group or cross
group boundaries. A key is not safe merely because its name is unique in this document;
existing state membership and key collisions require verification.

**Alternatives considered**: One state for the subscription, rejected for blast radius;
automatic ownership or teardown by resource group, rejected because group and lifecycle
boundaries need not coincide; provisioning a new backend, prohibited by the specification.

**Evidence and open execution prerequisites**: Read-only discovery found 80 resource
groups in both Resource Graph and ARM. The refreshed Resource Graph inventory contained
669 resources, and every ARM-listed resource was present in that snapshot. Fourteen
resource identities changed in a likely service-managed group between checks. The
backend exists and the current identity can now list its container. Five state documents
there contained no exact pilot resource-instance IDs, and the example key was absent at
the time of checking. Other state locations, child-resource coverage, inherited controls,
ownership, key collisions, and relationships remain to be verified before import.

## AzAPI, Azure Verified Modules, and Export

**Decision**: Use Microsoft AzAPI for Azure resources and compatible Azure Verified
Modules where suitable. Review each module's provider requirements and defaults; obtain
user approval before introducing the HashiCorp AzureRM resource provider. Where no
compatible module fits, a reviewed direct AzAPI resource is the fallback.

**Rationale**: Azure Verified Modules are reusable Terraform modules, not a provider.
New AVM Terraform module specifications use AzAPI for control-plane resources, although
individual module versions and transitive dependencies must be checked. Terraform's
Azure Storage backend is separate from the AzureRM resource provider.

**Existing resources**: Azure Export for Terraform can generate configuration and state
from live Azure resources, but that is not retrieval of an existing Terraform state and
does not guarantee an AVM module configuration or a zero-change plan. HCL-only export to
a new empty private directory is a candidate for later review. The normal exporter and
remote-backend modes can write or merge state; do not use them against existing state.
Inspect skipped resources, secrets, write-only properties, dependencies and module defaults.
Verify a pilot's supported AzAPI/AVM module and its internal resource addresses before
import. Import only into an approved new isolated state and require the
post-import no-change plan.

**Alternatives considered**: Use AzureRM resource provider by default, rejected in favor
of the user's AzAPI selection; append exports to existing state, prohibited by the spec;
assume generated HCL automatically matches AVM inputs, rejected without verification.

**References**:

- [Azure Verified Modules Terraform specifications](https://azure.github.io/Azure-Verified-Modules/specs/tf/)
- [Azure Export for Terraform: HCL-only export](https://learn.microsoft.com/en-us/azure/developer/terraform/azure-export-for-terraform/export-resources-hcl)
- [Azure Export for Terraform: state and remote backends](https://learn.microsoft.com/en-us/azure/developer/terraform/azure-export-for-terraform/export-advanced-scenarios)
- [Terraform Azure Storage backend](https://developer.hashicorp.com/terraform/language/backend/azurerm)

## Candidate Pilot and Disposable Exercise

**Decision**: The user selected the discovered portal dashboard and its resource group
as the workload pilot, and chose one additional existing shared resource as a separate
pilot to be selected after review. A draft workload stack and isolated local import test
now exist; actual adoption of either pilot remains conditional on ownership, state-key,
dependency and pipeline checks. Propose a separate new test resource group and minimal
empty storage account for a disposable exercise, subject to approval. Use real isolated
representative tests when suitable and non-destructive previews or mocks otherwise.

**Rationale**: An existing dashboard may be a small import surface; it is not automatically
low-risk. A new isolated test workload avoids selecting a real data-bearing service for
destruction. Separate state keys do not replace ownership and dependency checks.

**Alternatives considered**: Importing networking, DNS, Bastion, Fabric-LAW, policy,
backend, or provider-managed resources as a pilot; destroying an existing workload with
unknown ownership or data. Both are rejected as unsafe.

**Pilot findings**: The dashboard references Data Factory resources outside the stack.
The dashboard AVM's embedded schema rejects the existing GUID name and chart and clock
tiles, without an option to disable validation. Direct AzAPI disables that validation;
only the provider validation setting is ignored to prevent an import-time drift, not the
dashboard body. A temporary local import and post-import plan showed no changes, and a
modified dashboard body produced a planned update. The temporary state was removed; the
real backend has not been imported. The private dashboard template needs durable protected
storage and trusted pipeline access before this result can be reproduced in CI.

## Saved Plan Review and Azure DevOps Deployment

**Decision**: A trusted PR pipeline creates an environment-specific saved plan and a
human-readable rendering as access-controlled artifacts. Bind an explicit approval to
the plan digest, run, source revision/tree, stack, state and environment. The deployment
pipeline uses the same artifact after the required merge and fails closed on mismatch or
staleness. Feature PRs may target production; the current subscription is production.
After import, automatically record a no-change verification before subsequent applies.

**Rationale**: An ordinary `terraform apply` can generate a different plan. Saved plans
and plan renderings can contain sensitive data. A merge can change the PR's resulting
tree; a post-merge plan is not automatically the reviewed PR plan. State locks reduce
concurrency but do not reserve a plan throughout review, nor guarantee absence of
out-of-band drift. Apply from a compatible execution context and regenerate/reapprove
on mismatch or stale state.

**Alternatives considered**: Replan automatically at apply time, rejected because it is
not the reviewed artifact; store plan files in Git, rejected for sensitive content;
independent production approval of a development plan, rejected because approval is
environment-specific.

**References**:

- [Terraform in automation](https://developer.hashicorp.com/terraform/tutorials/automation/automate-terraform)
- [Terraform apply and saved plans](https://developer.hashicorp.com/terraform/cli/commands/apply)
- [Sensitive data in Terraform](https://developer.hashicorp.com/terraform/language/manage-sensitive-data)
- [Azure Pipelines artifacts](https://learn.microsoft.com/en-us/azure/devops/pipelines/artifacts/pipeline-artifacts?view=azure-devops)
- [Azure Pipelines approvals and checks](https://learn.microsoft.com/en-us/azure/devops/pipelines/process/approvals?view=azure-devops)
- [Azure Pipelines security](https://learn.microsoft.com/en-us/azure/devops/pipelines/security/overview?view=azure-devops)

Azure DevOps artifact evaluation checks are not a general Terraform plan verifier;
explicit artifact identity verification and restricted access are required. The exact
GitHub-to-Azure DevOps connection and agent implementation are deferred until the owner
links the project. Resource administrator bypass privileges require governance.

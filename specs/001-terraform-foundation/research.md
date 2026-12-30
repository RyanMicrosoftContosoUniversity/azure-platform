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
backend exists and the owner identified it as the sole Terraform state account. Read-only
discovery found one container. Five state documents were checked for exact pilot IDs, but
opaque managed-instance identities leave strict ownership unresolved. Child-resource
coverage, inherited controls, key collisions and relationships remain to be verified.

## Export-First Adoption and Provider Selection

**Decision**: Begin existing-resource adoption with `aztfexport` HCL-only mode in a new,
private, empty directory, using explicitly selected resource IDs and AzureRM by default.
Review its mapping, skipped resources and generated HCL; document and review an alternative
when export cannot represent a required resource. Permit direct generated resources rather
than forcing module conversion. Justify and review a different provider, including AzAPI
where AzureRM lacks the required support or an existing AzAPI configuration is retained.
For other configurations, use compatible AVMs where required and inspect dependencies.

**Rationale**: The exporter derives configuration from the deployed resources and reduces
hand-written inventory and configuration work. Its resource-scoped command avoids treating
an entire resource group as one ownership boundary. Terraform's Azure Storage backend is
separate from either resource provider. Output is a starting point, not proof of complete
coverage, safe ownership, or a zero-change plan.

**Version and safety evidence**: Local `aztfexport` reports v0.20.0; its help lists
AzureRM 4.80.0 as its default, resource-scoped selection, `--hcl-only`, and an optional
import-block generator. Terraform 1.13.4 is installed. Use these as initial pinned
candidates and validate compatibility with the actual exported pilot before adoption;
no export or AzureRM pilot test was performed during planning. Produce reviewed import
blocks from verified mappings and use the pipeline's reviewed import-only plan; do not
run state-writing export modes, `--append`, or `--overwrite` against existing state.
Review secrets, write-only properties, hard-coded values and external dependencies.

**Alternatives considered**: Requiring AzAPI and AVM conversion for all imports, rejected
by the revised constitution; state-writing export to an existing backend, prohibited;
assuming generated HCL is complete or drift-free, rejected without verification.

**References**:

- [Azure Verified Modules Terraform specifications](https://azure.github.io/Azure-Verified-Modules/specs/tf/)
- [Azure Export for Terraform: HCL-only export](https://learn.microsoft.com/en-us/azure/developer/terraform/azure-export-for-terraform/export-resources-hcl)
- [Azure Export for Terraform: concepts and limitations](https://learn.microsoft.com/en-us/azure/developer/terraform/azure-export-for-terraform/export-terraform-concepts)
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
An earlier direct-AzAPI draft passed an isolated local import and no-change test, but it
predates the revised provider approach and is not target-state acceptance. Export the
selected IDs in HCL-only mode and review actual AzureRM coverage and generated inputs;
justify any fallback. Existing sensitive template material needs durable protected storage
only if the revised configuration still requires it. No actual backend import has occurred.

## Saved Plan Review and Azure DevOps Deployment

**Decision**: A trusted PR pipeline creates an environment-specific saved plan and a
human-readable rendering as access-controlled artifacts. Bind an explicit approval to
the plan digest, run, source revision/tree, stack, state and environment. The deployment
pipeline uses the same artifact after the required merge and fails closed on mismatch or
staleness. Feature PRs may target production; the current subscription is production.
After import, automatically record a no-change verification before subsequent applies.
Prefer built-in Azure DevOps resource permissions, checks, approvals, artifacts and
exclusive locks where they satisfy these requirements; use a small additional verifier
only for guarantees the built-in controls do not establish. The approved reviewer must
bind the exact run, plan and baseline digests to the authenticated approval; validate the
run-to-approval association and approval-step evidence before treating this as implemented.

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
explicit artifact identity verification and restricted access are required. ADO approvals
expose approval-step comments, but an approval alone does not bind a plan digest or prove
its relationship to a run. Verify those bindings and reviewer authorization in the actual
protected workflow. Configure an exclusive lock with sequential behavior for each state
boundary and retain Terraform backend locking; the ADO lock does not cover outside writers.
Use a protected durable import-event ledger and test retention, complete enumeration and
failure recovery before enabling applies; pipeline artifacts are a candidate only if they
meet those conditions. The service connections exist, but no new pipeline is authorized
or created. Resource administrator bypass privileges require governance.

**Additional references**:

- [Approvals and checks](https://learn.microsoft.com/en-us/azure/devops/pipelines/process/approvals?view=azure-devops)
- [Approval REST response and step comments](https://learn.microsoft.com/en-us/rest/api/azure/devops/approvalsandchecks/approvals/get?view=azure-devops-rest-7.1)
- [Sequential exclusive locks](https://learn.microsoft.com/en-us/azure/devops/release-notes/2021/sprint-190-update)

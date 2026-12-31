# Implementation Plan: Terraform Foundation

**Branch**: `feature/terraform-foundation` | **Date**: 2026-12-29 | **Spec**: [spec.md](./spec.md)

## Summary

Use the owner-decided private stack map with resource groups as the default workload
grouping, reconcile remaining inventory gaps read-only, and implement separate roots and
state keys for shared and workload resources. Start adoption with Azure Export for Terraform
(`aztfexport`, formerly Terrafy) in an isolated HCL-only export, prefer AzureRM for exported
resources, and retain reviewed direct configuration rather than forcing module conversion.
Prefer built-in Azure DevOps controls wherever they satisfy the required gates, and retire
redundant custom automation only after its responsibilities are covered and reviewed.
Keep the existing shared-stack proposals separate, and adjust any default grouping when
ownership, dependencies, or independent lifecycles require a different boundary.
Reuse the existing state backend without changing any pre-existing state. The dashboard
and its resource group are the provisional pilot; confirm the selection after inventory
and stack-map review, subject to the remaining ownership, state-key and dependency checks.
Select one existing shared resource as a separate pilot
under the same ownership, import-only and post-import no-change gates. A separate new
isolated test workload remains a proposed disposable exercise. Azure DevOps CI must produce a saved plan per affected stack and
environment for each infrastructure PR; the deployment pipeline must apply the exact
approved plan. Treat the single existing subscription and its resources as production.
The longer-term goal is incremental Terraform coverage for existing infrastructure, not
wholesale adoption in this feature. Subscription vending is not part of this feature. This document proposes
work; it does not authorize an import, resource change, or deployment.

On 2026-12-30 the owner additionally requested subscription-wide HCL-only recovery
exports and allocation to the proposed stacks before the dashboard import is proven.
Keep raw exports private and put only reviewed, sanitized candidates in Git. This expands
recovery preparation, not authorization to import, deploy, or own service-managed items.

## Technical Context

**Language/Version**: Terraform HCL. Initial candidates are installed Terraform 1.13.4,
`aztfexport` v0.20.0 and its AzureRM 4.80.0 default. Pin these for the first isolated
export and validate compatibility, generated resource coverage and provider locks before
adoption. The existing AzAPI 2.14.0 dashboard draft predates this change and is not the
revised pilot. Use matching tested Terraform/provider versions for planning and apply.

**Primary Dependencies**: Azure Export for Terraform, AzureRM for exported resources,
AzAPI where justified, compatible Azure Verified Modules where required, Azure CLI with
Resource Graph for discovery, GitHub, and Azure DevOps Pipelines with workload identity
federation. Validate provider support and generated configuration before adoption.

**Storage**: Existing Azure Storage account `terraformsaeheus2`, resource group
`terraform-foundation-rg`, blob container `tf-state-container`. The owner authorized a
one-time direct move from `terraform-rg`; scoped role assignments were restored and state
blob metadata was unchanged. Verify effective access and remaining consumers. Distinct new state blob keys are
proposals only; do not overwrite, migrate, or otherwise modify existing states.

**Testing**: Inventory reconciliation, formatting and configuration validation, plan
policy checks, pipeline artifact/approval checks, and gated real-environment acceptance
tests. A no-change post-import plan and a protected-resource-safe teardown are required.
Prefer real isolated representative tests where practical; otherwise use non-destructive
recreation previews or mocks. A no-change plan alone does not establish recovery capability.

**Target Platform**: The selected Azure subscription and Azure DevOps pipeline agents.

**Project Type**: Infrastructure-as-code foundation and CI/CD pipeline design.

**Performance Goals**: No latency target; every discovered resource and control must
have a proposed owner, explicit exception, or unresolved entry before review.

**Constraints**: Public repository; detailed inventory and state contents stay out of
Git. Existing backend, networking, DNS, Bastion, Fabric-LAW, and policies are protected.
No Azure changes, Terraform initialization, state modifications, or deployment occur
while producing this plan. No workload teardown may change shared resources.

**Scale/Scope**: One production subscription; one existing workload pilot, one existing
shared-resource pilot and one proposed disposable workload. The latest review snapshot recorded 670 Resource Graph resource records, including one
authorization lock, 80 resource groups, 27 policy metadata entries and 396 role
assignments. The 1,470 policy-state
entries are observations, not separate managed resources.

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Design gate |
|-----------|-------------|
| I. State separation | PASS for design: shared, pilot, and disposable workloads use separate proposed keys; verify collisions before use. Dedicated state per subscription is required if vending is later introduced. |
| II. Secrets out of Git | PASS for design: no state, detailed inventory, credentials, or plan artifacts in Git. |
| III. Reviewed plan | PASS for design: Azure DevOps CI generates a protected plan per affected stack/environment; approval binds the revision, state, run and digest to the exact deployment. |
| IV. No-change import | PASS for design: ownership checks and a reviewed import-only plan precede import; a zero-change plan is required before any subsequent apply. |
| V. Shared protection | PASS for design: protected resources are excluded from workload ownership and destruction; enforce fail-closed plan checks. |
| VI. GitFlow | PASS for branch ancestry at review: `feature/terraform-foundation` descended from remote `develop`; recheck and merge via a reviewed PR. |
| VII. Azure DevOps | The scoped `fabric-sc` exception remains subject to maintainer review. Prefer built-in controls where they satisfy the gates; verify effective access and protected pipeline controls before use. |
| VIII. Export and providers | Design target: start with an isolated HCL-only export, prefer AzureRM, permit reviewed direct generated resources, and justify and review other providers. Export support and provider compatibility remain to be verified. |
| IX. Subscription vending | NOT APPLICABLE to this feature: no subscriptions are vended; any later vending implementation must satisfy the conditional controls in the spec. |

**Revised design status**: Constitution v4.0.0 retains the scoped `fabric-sc` exception
subject to maintainer review and authorizes no new permissions. The user confirmed ownership
of subscription resources and identified the existing account as the sole Terraform state
account; read-only discovery found one container. Five state documents were checked, but
opaque managed-instance identities remain unresolved and the proposed key must be rechecked.
The earlier AzAPI pilot and isolated local test predate the exporter-first approach and do
not establish the new configuration or target-state verification. Complete the remaining
state, dependency, control and key reviews, protect any required inputs, and establish the
Azure DevOps integration before an actual import. The map decision does not itself approve
imports. The design is conditionally consistent with the constitution; protected controls,
export compatibility and maintainer review are not yet verified. Tasks have been regenerated
for this revision and remain to be implemented.

## Proposed Stack Boundaries and Adoption Order

The owner has decided the grouping recorded in the private CSV, not to import all resources. Start with one
workload stack per resource group for resources not already assigned to a shared stack or
an external classification. These are review defaults, not automatic state boundaries:
split or combine them when independent lifecycles, cross-group workloads, ownership or
dependencies require it. Candidate membership remains unresolved until a reviewer
confirms each resource's owner, lifecycle, dependencies, and existing state membership.
Each stack has its own Terraform root and one distinct state key; a key below is an
example, not authorization to create a blob.

| Order | Stack or classification | Proposed key or treatment | Boundaries and dependencies |
|-------|-------------------------|---------------------------|-----------------------------|
| 0 | Existing backend (not a stack) | External and protected; no new backend | Existing account/container remain outside workload ownership; review existing state ownership and key names first. |
| 1 | Governance | `foundation/governance.tfstate` | Propose discovered role assignments and existing policy candidates for governance, regardless of scope; verify their scope, owner and service management before adoption. No wholesale import. |
| 2 | Shared networking | `foundation/shared-networking.tfstate` | Shared networks, DNS links/zones and Bastion may span groups; protect pending ownership review. Workloads consume approved references, not ownership. |
| 3 | Shared observability | `foundation/observability.tfstate` | Propose all Log Analytics workspaces, including Fabric-LAW; verify ownership, service-managed status, consumers and lifecycle before adoption. |
| 3a | Shared-resource pilot | A verified unused key for its selected shared root | Select one existing shared resource after owner, lifecycle, dependency and existing-state review; approve an import-only plan and verify no changes afterward. |
| 4 | Resource-group workload roots | `resource-groups/<resource-group>.tfstate` per reviewed group | Default unassigned resources to their group stack, except protected and external items. Unresolved candidates remain unapproved and outside import and destroy; split or combine when lifecycle review requires it. |
| 5 | Pilot import | A verified unused key for the selected pilot root | The dashboard and its resource group are the provisional pilot. Confirm selection after inventory and stack-map review; complete owner, reference, permission, existing-state and risk checks before approval. |
| 6 | Disposable test workload | A different verified unused key for the test root | Create a new isolated test-only resource group and a minimal empty storage account, if approved; exclude shared resources and production data. |

The private session artifact `resource-stack-proposal-by-resource-group-20261229.csv`
records the owner-decided resource-by-resource map and supersedes the earlier broad stack
proposal where they conflict. Its snapshot records 80 resource-group stacks and three
shared stacks: 83 in total. The backend is external, and 11 subscription-scoped policy
versions remain unallocated. The map decision is not approved per-resource ownership or a
commitment to import all stacks. The later recovery-export request permits provisional
candidate directories, but does not make them active stack ownership. Earlier dependency exports remain review
clues, not a complete dependency graph. Detailed resource identities and review files must
remain outside this public repository.

### Shared Services First: Current Review

Review three shared stack candidates alongside the resource-group defaults:

| Candidate | Existing items proposed for review | Review boundary |
|----------|------------------------------------|-----------------|
| `governance` | 16 policy definitions/sets/assignments and all 396 discovered role assignments | Verify individual ownership, scope, principals, existing state and whether each item is provider-managed before adoption. |
| `shared-networking` | 53 protected DNS/Bastion candidates and 76 other conditional network candidates | Verify that each network resource is shared rather than workload-specific; five uncertain private endpoints are held out. |
| `shared-observability` | All 21 currently discovered Log Analytics workspaces, plus Fabric-LAW's related alert and solution | Workspaces span multiple resource groups and environments. Verify ownership, service-managed status, existing state, consumers and retention before adopting each one. |

The earlier private shared-service map retains evidence and uncertainty, but the newer
resource-group review CSV supersedes its assignments where they differ. Potentially
service-managed workspaces remain blocked from import until ownership and manageability
are confirmed. A Terraform-related vault and non-workspace Fabric telemetry resources are
resource-group defaults pending ownership review, not approved imports. No fourth shared
stack is assumed. The backend remains external storage, not a stack. None of these
candidates may be imported or changed before the state, ownership and dependency gates pass.

A resource group may contain resources assigned to several states or classified as
external. Assigning the group to a proposed workload stack does not authorize managing or
deleting the group itself. Before adopting the group or planning its deletion, enumerate
its actual contents and dependencies; block deletion when it would affect shared, external,
unresolved, service-managed or otherwise out-of-scope resources. In particular, never
delete the resource group containing the protected state backend as a workload teardown.

The sample keys must be checked against **all** existing state locations and selected
only after ownership verification; distinct state keys alone do not prove isolation.
Do not import provider-managed resources, unresolved resources, or resources already
owned by another state. Use read-only references or explicit approved inputs for shared
dependencies, with no workload ownership of them. Provider-managed groups and resources
remain pending until confirmed rather than being inferred solely from their names.

The existing backend is the storage location for Terraform state, not an infrastructure
stack: the existing `terraformsaeheus2` account in `terraform-foundation-rg` and its
`tf-state-container` container. Each proposed stack would use a separate, verified unused
state blob key in that container. If environments require separate states, give each its
own stack root and key. Reusing the backend does not require provisioning another
backend or migrating, overwriting, or changing any pre-existing state. Terraform's built-in
`azurerm` backend for Azure Storage is distinct from the AzureRM resource provider and can
store state for resources managed by either AzureRM or AzAPI.

### Export-First Existing Resource Adoption

- Begin each existing-resource pilot with `aztfexport` HCL-only mode in a new, empty,
  private directory without the existing backend. Review generated properties, mappings,
  unsupported or skipped resources, and dependencies; document and review alternatives
  where export cannot represent the required resource. Sanitize output before committing.
- Select only the verified pilot resource IDs with the exporter's `resource` command rather
  than adopting a whole resource group by default. From the reviewed mapping, prepare
  explicit import blocks for the selected addresses. The exporter is not used to write the
  target state; Azure DevOps applies the reviewed import-only plan to the approved new key.
- Prefer AzureRM for exported resources; justify and review any other provider. AzAPI may
  be used where AzureRM lacks required support or to maintain existing AzAPI configurations.
  Direct generated resources are acceptable for adoption even when an AVM exists. For other
  configurations, use compatible AVMs when required by the constitution, inspecting module
  dependencies and lifecycle behavior before adoption.
- Exported HCL is a starting point, not proof of complete coverage or safe import. Protect
  generated configuration, plans and other artifacts that may contain sensitive values.
- First verify resource ownership in all existing states, confirm an unused new state key,
  compatible module/provider support and complete dependencies. Only after explicit approval
  may the pilot be imported into its new isolated state. Then produce the required no-change
  verification plan before any subsequent apply. Never append to, migrate, or modify existing state;
  some exporter modes can write directly to state, so they are not authorized for discovery.

### Selected Dashboard Pilot: Current Status

- The draft root is `stacks\resource-groups\dashboards`; it declares the dashboard and
  its resource group, with separate import blocks. The group has `prevent_destroy`.
  Referenced Data Factory resources remain outside this stack. Confirm all dependencies,
  governance controls and group ownership before approving either import. It predates the
  revised exporter-first approach and must be reassessed against freshly generated HCL.
- The earlier dashboard AVM evaluation and direct AzAPI fallback addressed its schema
  limitations. They do not establish that the revised AzureRM export is suitable; inspect
  export coverage, resource attributes, provider support and the group deletion protection.
- The configuration passed formatting and validation. In a separate temporary local
  state, both resources were imported and the subsequent plan reported no changes; a
  deliberately changed dashboard property produced an update in a separate preview.
  The temporary state and plans were removed. These tests did not modify existing remote
  state or Azure resources and do not satisfy the required target-backend verification.
- The earlier dashboard template contains resource references and is Git-ignored locally;
  a repository clone cannot recreate that draft from source alone. Determine whether the
  revised configuration needs a private input. If it does, retain the reviewed input in
  approved protected storage, provide it only to trusted jobs, and bind its identity to
  plan review. The target backend key remains unset.
- After all ownership and key checks, Azure DevOps must produce a reviewed import-only
  plan: two imports, zero resource creates, updates or deletes. Applying that exact
  approved plan records the imports in a new state. Then run and record a no-change plan
  against that target state before any subsequent apply; a preview in temporary state is
  not a substitute. No actual backend import or deployment has been performed.

### Inventory Findings and Gaps

- A read-only refresh on 2026-12-30 reconciled 1,162 current inventory records with
  prior evidence: 1,189 distinct records, including 27 prior-only records held unresolved.
  The private reconciliation records 547 unresolved entries, 83 distinct proposed keys,
  and all 21 discovered Log Analytics workspaces proposed for shared observability.
  The keys are not yet checked against existing states. Fifteen differences from the
  owner-decided proposals remain explicit external or unresolved exceptions. Dependency
  references remain unverified clues; inherited controls, provider children and data-plane
  coverage remain incomplete. Detailed evidence is in the protected session file
  `foundation-reconciliation-reviewed-20261230-093235.json` and requires durable protected retention.
- A later read-only refresh reconciled 1,174 current or previously discovered records
  against the decided private map and generated 83 distinct proposed keys. Twenty-seven
  prior records were not present in the refreshed scope and remain unresolved; 51 groups
  have mixed shared/workload proposals, and four workspace records remain on hold.
  Inherited or built-in controls and provider-specific child and data-plane coverage still
  require review. The proposed keys have not been checked against all existing states.
  None of these classifications authorizes import or teardown.
- The dashboard review found one resource in its group through both Resource Graph and a
  scoped ARM listing. Scoped role, policy and lock listings and dependency clues are held
  in the private review record. The user confirmed ownership; inherited-control effects,
  opaque state identities, current key availability and durable protected input access
  remain unverified.
- Resource Graph and ARM both reported 80 resource groups. An initial ARM-only disk
  disappeared from the discrepancy on refresh, when every ARM-listed resource was in
  the Resource Graph snapshot. Fourteen resource identities changed in a likely
  service-managed group; recheck this churn and coverage before approval.
- The latest private review CSV accounts for 669 resource records, 80 resource-group
  records, and 424 governance-control records. It proposes resource-group defaults without
  resolving ownership or provider-managed status; the backend remains external. An earlier
  discovery also recorded 1,470 policy-state observations, which are not managed resources.
  The owner has decided the stack map; individual candidate ownership, control and adoption
  scope remain subject to review and are not approved merely by that decision.
- The relationship export records 317 selected references, including 54 whose targets
  match only an inventoried ancestor. These are review clues, not a complete or verified
  dependency graph. Check the exact target and lifecycle before approving a boundary.
- Counts include child types visible to Resource Graph, but do not prove complete child,
  data-plane, provider-managed, inherited policy, lock, role, or cross-subscription
  coverage. Perform provider-specific read-only checks and record gaps and exceptions.
- The current identity listed eight blobs in the backend container. Five state documents
  were checked for exact pilot IDs; some managed-instance identities are opaque or non-ARM,
  so the strict ownership review remains incomplete. The user identified this as the only
  Terraform state account, and container discovery found one container. Recheck ownership
  and the selected key before import; never use account keys to bypass access.
- Detailed resource identities and the provisional map are held outside the repository
  in the current session's files directory; only sanitized summaries belong in this public
  repository. Confirm their secure retention before relying on them for implementation.
- The test pause application's Application Insights component was switched directly to
  Fabric-LAW and its former test workspace deleted. Existing application Terraform still
  references the former workspace; reconcile this drift during approved baseline work
  before any apply can recreate it or restore the old association. Do not modify its
  existing state as part of this plan.

### Azure DevOps Plan and Approval Flow

1. Connect the GitHub repository to the selected Azure DevOps `Fabric` project when the owner is ready. Protect pipeline
   definitions, service connections, environments, agent pools and artifact access. Use
   managed identity or OIDC for Azure authentication, with least privilege except for the
   scoped `fabric-sc` exception in constitution principle VII; untrusted PR code
   must not receive secrets or deployment-capable credentials. Use a protected, trusted
   planning path with protected pipeline definitions and service connections, allowing
   credentials and private inputs only for explicitly trusted code and revisions; do not
   trust a branch name alone. An authenticated GitHub code review of the exact PR revision
   establishes trust before planning; a changed revision requires a new code review. This
   is separate from review of the resulting plan. Run untrusted PR validation without them. If a PR cannot be
   safely planned, block it rather than bypassing CI or exposing credentials to untrusted code.
   Prefer built-in Azure DevOps permissions, checks, approvals and artifacts wherever they
   demonstrably meet each gate; retain custom code only for otherwise unmet requirements.
2. On every PR changing Terraform-managed infrastructure, Azure DevOps CI runs validation
   and generates a saved plan for each affected stack and target environment. Feature PRs
   may target production; feature and release PRs identify their target environment. The
   existing subscription and dashboard target production.
   Publish the sensitive binary plan and human-readable rendering as restricted artifacts;
   never commit them. Bind review to PR revision, commit/tree, stack, environment, state
   identity, pipeline run and plan digest.
3. An authorized reviewer approves that exact plan for that environment. That approval is
   deployment authorization; automatic integrity, branch, staleness and safety checks may
   still block deployment but must not silently replace the plan or require a second manual
   approval for the same plan. A native approval by itself does not identify a plan digest.
   Record a digest-bearing reviewer decision, authenticate the approval and its relationship
   to the plan run, and verify those bindings before enabling deployment.
4. After the required branch transition, the deployment pipeline retrieves the exact
   approved run's artifact, verifies its digest and that the approved content matches the
   promoted revision and target, and applies that saved file. If merge content differs,
   the plan is stale, or any verification fails, stop and obtain a new plan and approval.
   Do not rely on a separately generated post-merge plan as if it were the reviewed one.
5. Use a protected Azure DevOps exclusive lock with sequential behavior per state and retain
   Terraform backend locking. Protect the lock configuration outside PR-controlled YAML and
   include verification under the same lock. Neither lock covers out-of-band Azure changes.
   Preserve compatible Terraform/provider
   versions and an appropriately protected execution environment between plan and apply.
   Drift outside Terraform may not invalidate a saved plan. Before apply, use read-only
   refresh/comparison against the approved plan's baseline for the relevant resources;
   block if drift is detected or required checks cannot establish freshness. A successful
   check cannot eliminate a later race. Never silently replace the approved plan. The
   deployment pipeline must invoke workload-ownership checks for every applicable apply
   and enumerate current group contents and dependencies immediately before a group
   deletion. Block shared, protected, unresolved, foreign-owned or out-of-scope actions.
6. Before each import-only apply, write a protected pending event tied to the approved plan
   and target state. Automatically run a no-change verification plan afterward and record
   the result. Block later applies while any event is unverified or its evidence cannot be
   trusted, including after an interrupted run. Verification does not ask for a second
   approval of the same import plan. Native artifacts are a candidate ledger only if
   protected retention, complete history, deletion detection and recovery are verified;
   otherwise use a minimal protected ledger that meets those requirements. Do not enable
   applies until the selected mechanism is demonstrated fail-closed.

For recovery confidence, retain required configuration, protected inputs and state recovery
information outside Git, and identify workload data and external dependencies separately.
Use non-destructive recreation previews where practical and real isolated representative
tests when suitable and separately approved. Creation, teardown and recreation each use a
reviewed Azure DevOps plan. Never destroy existing resources to perform these checks.

Subscription vending is outside this feature: do not create subscriptions or vending
pipelines as part of this foundation. If added later, follow spec FR-016, including
request approval, reviewed secret-free per-subscription parameters, dedicated subscription
state and the applicable governance, budget and networking configuration before handoff.

## Project Structure

### Documentation (this feature)

```text
specs/001-terraform-foundation/
  spec.md
  plan.md
  research.md
  data-model.md
  contracts/pipeline-review.md
  quickstart.md
```

### Source Code (repository root)

```text
stacks\
  governance\              # Proposed shared root
  shared-networking\       # Proposed shared root
  shared-observability\    # Proposed shared root
  resource-groups\
    <resource-group>\      # One proposed workload root per group by default
modules\                  # Reusable configuration without state ownership
pipelines\                # Proposed Azure DevOps pipeline definitions
```

**Structure Decision**: The dashboard root is a draft; the other roots and pipeline
definitions in the tree are proposed. Each stack root contains its own Terraform
configuration and backend settings; modules are reusable code and do not own state.
Do not scaffold all 83 by default. Directory separation is not itself a state boundary;
each root must use a distinct verified key in the existing backend.

## Complexity Tracking

Constitution v4.0.0 retains the exception permitting the existing broad roles of `fabric-sc`
for this feature only, subject to the required maintainer review.
Its observed roles are documented in `pipelines\README.md`; no role changes or pipeline
authorization have been made. Deployment and import remain blocked until the other
prerequisites in the Constitution Check are resolved. Existing custom scripts and the old
AzAPI pilot require review for the revised design; this document does not delete or replace
them, and built-in controls must not be assumed to bind approvals to an artifact digest.

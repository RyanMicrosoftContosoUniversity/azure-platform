# Implementation Plan: Terraform Foundation

**Branch**: `feature/terraform-foundation` | **Date**: 2026-12-29 | **Spec**: [spec.md](./spec.md)

## Summary

Use the owner-decided private stack map with resource groups as the default workload
grouping, reconcile remaining inventory gaps read-only, and implement separate roots and state keys for
shared and workload resources using Microsoft AzAPI and compatible Azure Verified Modules.
Keep the existing shared-stack proposals separate, and adjust any default grouping when
ownership, dependencies, or independent lifecycles require a different boundary.
Reuse the existing state backend without changing any pre-existing state. The dashboard
and its resource group are selected as the pilot, subject to the remaining ownership,
state-key and dependency checks. Select one existing shared resource as a separate pilot
under the same ownership, import-only and post-import no-change gates. A separate new
isolated test workload remains a proposed disposable exercise. Azure DevOps CI must produce a saved plan per affected stack and
environment for each infrastructure PR; the deployment pipeline must apply the exact
approved plan. Treat the single existing subscription and its resources as production.
The longer-term goal is incremental Terraform coverage for existing infrastructure, not
wholesale adoption in this feature. Subscription vending is not part of this feature. This document proposes
work; it does not authorize an import, resource change, or deployment.

## Technical Context

**Language/Version**: Terraform HCL. The draft dashboard root pins Terraform 1.13.4 and
Microsoft AzAPI 2.14.0 and records the provider lock. Pin selected Azure Verified Modules
to tested compatible versions, and use matching versions for planning and apply.

**Primary Dependencies**: Microsoft AzAPI provider, compatible Azure Verified Modules,
Azure CLI with Resource Graph for discovery, GitHub repository, and Azure DevOps Pipelines
with workload identity federation. Azure Export for Terraform is an optional discovery
tool, not required for the drafted pilot; introducing the HashiCorp AzureRM resource
provider requires user approval.

**Storage**: Existing Azure Storage account `terraformsaeheus2`, resource group
`terraform-rg`, blob container `tf-state-container`. Distinct new state blob keys are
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
| IV. No-change import | PASS for design: import is conditional on ownership checks and followed by a zero-change plan before any subsequent apply. |
| V. Shared protection | PASS for design: protected resources are excluded from workload ownership and destruction; enforce fail-closed plan checks. |
| VI. GitFlow | PASS for branch ancestry at review: `feature/terraform-foundation` descended from remote `develop`; recheck and merge via a reviewed PR. |
| VII. Azure DevOps | The v3.0.0 amendment permits this feature to use the existing `fabric-sc` roles as a scoped exception, subject to the constitution's required maintainer review. Verify authentication, effective access and protected pipeline controls before use; keep untrusted PR code away from deployment credentials. |
| VIII. AzAPI and AVM | PASS for design: AzAPI is the resource provider; use modules meeting resource, lifecycle and import requirements and inspect their dependencies. |
| IX. Subscription vending | NOT APPLICABLE to this feature: no subscriptions are vended; any later vending implementation must satisfy the conditional controls in the spec. |

**Phase 1 re-check**: Subject to required maintainer review, constitution v3.0.0 permits
the existing `fabric-sc` roles for this feature only; it does not authorize new permissions.
The actual pilot import is not yet
approved or performed. The selected dashboard root has been drafted and tested against
a temporary isolated local state, not the target backend. The current identity can now
read the existing container; checks there found no matching pilot resource IDs in five
state documents and no collision for the example pilot key at that time. Complete the
remaining per-resource review, including other known state locations, ownership,
dependencies and the final key. The owner has decided the private CSV stack map; its
classifications do not establish verified ownership or authorize imports. Arrange protected template access and Azure DevOps
integration before an actual import or further workload scaffolding.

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
| 5 | Pilot import | A verified unused key for the selected pilot root | The selected dashboard and its resource group form the pilot. Complete owner, reference, permission, existing-state and risk checks before approval. |
| 6 | Disposable test workload | A different verified unused key for the test root | Create a new isolated test-only resource group and a minimal empty storage account, if approved; exclude shared resources and production data. |

The private session artifact `resource-stack-proposal-by-resource-group-20261229.csv`
records the owner-decided resource-by-resource map and supersedes the earlier broad stack
proposal where they conflict. Its snapshot records 80 resource-group stacks and three
shared stacks: 83 in total. The backend is external, and 11 subscription-scoped policy
versions remain unallocated. The map decision is not approved per-resource ownership or a
commitment to scaffold or import all stacks. Earlier dependency exports remain review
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
stack: the existing `terraformsaeheus2` account in `terraform-rg` and its
`tf-state-container` container. Each proposed stack would use a separate, verified unused
state blob key in that container. If environments require separate states, give each its
own stack root and key. Reusing the backend does not require provisioning another
backend or migrating, overwriting, or changing any pre-existing state. Terraform's built-in
`azurerm` backend for Azure Storage is distinct from the AzureRM resource provider; it can
store state for resources managed with AzAPI.

### AzAPI, Azure Verified Modules, and Existing Resource Adoption

- Use Microsoft AzAPI as the Azure resource provider. Use Azure Verified Modules when they
  support the resource and meet its lifecycle and import requirements; verify their provider
  dependencies, supported features, defaults, resource addresses and pinned versions before
  adoption. If no compatible module exists, use a reviewed AzAPI resource directly. Do not
  silently add the HashiCorp AzureRM resource provider; obtain user approval first.
- Existing Terraform state is stored in the backend; AzAPI and modules do not retrieve a
  pre-existing state from an Azure resource. Azure Export for Terraform can derive HCL and,
  depending on mode, generate state from live resources. Its output is not assumed to be
  directly usable as an Azure Verified Module configuration.
- If using the exporter for a future approved pilot, evaluate HCL-only mode in a new,
  empty, private directory with no configured existing backend. Review the generated
  properties, skipped resources and mapping; translate to the chosen AVM inputs and AzAPI
  addresses as needed. Exported configuration may contain sensitive information and must
  be reviewed before any content is committed. It is not required for the drafted pilot.
- First verify resource ownership in all existing states, confirm an unused new state key,
  compatible module/provider support and complete dependencies. Only after explicit approval
  may the pilot be imported into its new isolated state. Then produce the required no-change
  verification plan before any subsequent apply. Never append to, migrate, or modify existing state;
  some exporter modes can write directly to state, so they are not authorized for discovery.

### Selected Dashboard Pilot: Current Status

- The draft root is `stacks\resource-groups\dashboards`; it declares the dashboard and
  its resource group, with separate import blocks. The group has `prevent_destroy`.
  Referenced Data Factory resources remain outside this stack. Confirm all dependencies,
  governance controls and group ownership before approving either import.
- The dashboard AVM was evaluated but cannot disable its embedded schema validation;
  that schema rejects this existing dashboard's GUID name and chart and clock tiles. The
  draft therefore uses direct AzAPI with schema validation disabled for the dashboard.
  It ignores only the provider's `schema_validation_enabled` setting to avoid import-time
  drift; dashboard properties are not ignored. The resource group uses direct AzAPI to
  enforce `prevent_destroy`.
- The configuration passed formatting and validation. In a separate temporary local
  state, both resources were imported and the subsequent plan reported no changes; a
  deliberately changed dashboard property produced an update in a separate preview.
  The temporary state and plans were removed. These tests did not modify existing remote
  state or Azure resources and do not satisfy the required target-backend verification.
- The captured dashboard template contains resource references and is Git-ignored locally;
  a repository clone cannot recreate the dashboard from source alone. Before CI, retain
  the reviewed template in approved protected storage and provide it only to trusted jobs,
  binding the exact input to the plan review. The target backend key remains unset.
- After all ownership and key checks, Azure DevOps must produce a reviewed import-only
  plan: two imports, zero resource creates, updates or deletes. Applying that exact
  approved plan records the imports in a new state. Then run and record a no-change plan
  against that target state before any subsequent apply; a preview in temporary state is
  not a substitute. No actual backend import or deployment has been performed.

### Inventory Findings and Gaps

- A later read-only refresh reconciled 1,174 current or previously discovered records
  against the decided private map and generated 83 distinct proposed keys. Twenty-seven
  prior records were not present in the refreshed scope and remain unresolved; 51 groups
  have mixed shared/workload proposals, and four workspace records remain on hold.
  Inherited or built-in controls and provider-specific child and data-plane coverage still
  require review. The proposed keys have not been checked against all existing states.
  None of these classifications authorizes import or teardown.
- The dashboard review found one resource in its group through both Resource Graph and a
  scoped ARM listing. Scoped role, policy and lock listings and dependency clues are held
  in the private review record. The owner, inherited controls, other state locations,
  current key availability and durable protected template access remain unverified.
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
- The current identity was granted blob data-reader access and listed eight blobs in the
  backend container. Five parsed Terraform state documents contained no exact pilot group
  or dashboard resource instance IDs; the example pilot key was absent at that check.
  This does not establish ownership across other state locations. Recheck all known
  locations and the selected key before import; never use account keys to bypass access.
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
   approval for the same plan.
4. After the required branch transition, the deployment pipeline retrieves the exact
   approved run's artifact, verifies its digest and that the approved content matches the
   promoted revision and target, and applies that saved file. If merge content differs,
   the plan is stale, or any verification fails, stop and obtain a new plan and approval.
   Do not rely on a separately generated post-merge plan as if it were the reviewed one.
5. Use locking and serialize operations per state. Preserve compatible Terraform/provider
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
   approval of the same import plan.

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

The v3.0.0 constitution amendment permits the existing broad roles of `fabric-sc` for this
feature only, subject to the required maintainer review.
Its observed roles are documented in `pipelines\README.md`; no role changes or pipeline
authorization have been made. Deployment and import remain blocked until the other
prerequisites in the Constitution Check are resolved.

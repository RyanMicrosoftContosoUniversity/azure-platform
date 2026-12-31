# Feature Specification: Terraform Foundation

**Feature Branch**: `feature/terraform-foundation`

**Created**: 2026-12-29

**Status**: Draft

**Input**: User description: "Build the Terraform foundation for managing Azure infrastructure in separate stacks. Make it possible to import one low-risk pilot workload without changing it and to destroy and recreate a disposable workload without affecting shared infrastructure"

**Revision**: Use Azure Export for Terraform (formerly Terrafy) as the starting point for
existing resources and favor built-in controls over unnecessary custom automation.

## User Scenarios & Testing *(mandatory)*

### First Milestone - Inventory the Subscription and Define Stacks (Priority: P1)

As a platform operator, I need a read-only inventory of the entire target Azure
subscription and a reviewed stack map before scaffolding workload stacks. Resource
groups are a starting point for discovery, not automatic state boundaries: group
resources by what must be deployed, changed, and retired together.

**Independent Test**: Reconcile the inventory against the stack map. Every discovered
resource has exactly one proposed owning stack or is explicitly marked existing
external, provider-managed, or pending classification, with a reason. Each proposed
stack has a distinct state key, a lifecycle classification, and documented dependencies.

**Acceptance Scenarios**:

1. **Given** read access to the target subscription, **When** discovery runs, **Then**
   it inventories all resource groups and visible resources, including relevant child
   resources and subscription-scoped controls, and records coverage gaps that require
   additional provider-specific checks.
2. **Given** the inventory, **When** stack boundaries are reviewed, **Then** the map
   identifies shared, persistent, and disposable resources, their cross-stack
   dependencies, and the order in which stacks can be adopted or retired.
3. **Given** a proposed pilot, **When** it is approved, **Then** its ownership and
   dependencies are resolved and no resource is already managed by another state.
4. **Given** the repository is public, **When** inventory findings are documented,
   **Then** the detailed subscription export stays outside Git and only a sanitized
   stack summary is eligible for publication.

---

### User Story 1 - Separate Shared and Workload Lifecycles (Priority: P1)

As a platform operator, I need shared Azure infrastructure and disposable workloads to
have separate management boundaries so that routine workload changes cannot affect
services used by other workloads.

**Why this priority**: Safe lifecycle boundaries are a prerequisite for importing or
tearing down any workload.

**Independent Test**: Review the ownership inventory and the planned actions for a
workload-only change. Confirm each resource has one lifecycle owner and shared resources
are outside the workload's change set.

**Acceptance Scenarios**:

1. **Given** shared infrastructure and a disposable workload are in scope, **When** the
   foundation is prepared, **Then** each resource has an explicit shared or workload
   lifecycle owner and the two owners are managed independently.
2. **Given** a workload-only change is planned, **When** an operator reviews its planned
   actions, **Then** no shared infrastructure resource is included for change or deletion.
3. **Given** an apply is proposed, **When** it is approved for execution, **Then** it uses
   the exact reviewed plan and any changed plan is reviewed again.
4. **Given** a change requires a secret or credential, **When** the change is prepared,
   **Then** the secret is not present in Git or any Git-tracked artifact.
5. **Given** the foundation is configured for state storage, **When** it is initialized,
   **Then** it reuses the existing Azure Storage account `terraformsaeheus2` in
   `terraform-foundation-rg` and the `tf-state-container` blob container without
   provisioning another backend or modifying existing state.
6. **Given** an Azure resource is brought under the foundation, **When** its Terraform
   configuration is selected, **Then** existing resources start with a reviewed,
   isolated HCL-only export, AzureRM is preferred, and direct generated configuration is
   permitted without requiring conversion to a module.
7. **Given** a pull request changes Terraform-managed infrastructure, **When** CI runs,
   **Then** Azure DevOps generates a saved plan for each affected stack and target
   environment, with the metadata needed to review and approve that exact plan.
8. **Given** an approved plan, **When** deployment is attempted, **Then** only the exact
   approved CI-generated plan is applied by Azure DevOps after its identity, target, and
   promoted configuration are verified; mismatches or stale plans block deployment.
9. **Given** the resource inventory contains Log Analytics workspaces, **When** the stack
   map is reviewed, **Then** every workspace is proposed for `shared-observability`, with
   unresolved or service-managed ownership held for review before any import.
10. **Given** one separately selected existing shared resource, **When** ownership,
    dependencies and a new shared state key are verified, **Then** a reviewed import-only
    plan can bring it into its shared stack without changing the Azure resource; a fresh
    no-change plan is recorded before further applies to that stack.
11. **Given** built-in Azure DevOps controls can satisfy a required gate, **When** the
    pipeline is designed, **Then** those controls are preferred to custom automation.

---

### User Story 2 - Import a Pilot Without Changes (Priority: P1)

As a platform operator, I need to bring one existing low-risk pilot workload under
management without altering its Azure resources so that the foundation can be validated
against a real workload safely.

**Why this priority**: A no-change pilot proves the ownership boundary before broader
workload adoption.

**Independent Test**: Review an import-only plan for the selected pilot, apply that exact
approved plan, and verify a subsequent plan reports no changes before any later apply.

**Acceptance Scenarios**:

1. **Given** an existing low-risk pilot and its resource inventory are selected, **When**
   the pilot is imported into its workload boundary, **Then** its Azure resources are not
   created, replaced, updated, or deleted.
2. **Given** the import is complete, **When** the verification plan is reviewed, **Then**
   it reports no changes for the pilot and no subsequent apply is allowed if it proposes any.
3. **Given** the pilot is not already managed by another state, **When** adoption starts,
   **Then** an isolated HCL-only export is reviewed and sanitized before it is committed;
   unsupported resources require a documented, reviewed alternative.

---

### User Story 3 - Recreate a Disposable Workload Safely (Priority: P2)

As a platform operator, I need to destroy and recreate a disposable workload without
affecting shared infrastructure so that workload lifecycle operations remain contained.

**Why this priority**: Recreating a disposable workload demonstrates that state and
resource ownership boundaries work in both directions, beyond a no-change import.

**Independent Test**: Review and execute a teardown and recreation cycle for a disposable
workload; verify the workload is restored and protected shared resources are unchanged.

**Acceptance Scenarios**:

1. **Given** a disposable workload and its shared dependencies are managed separately,
   **When** the workload teardown is planned, **Then** only workload-owned resources are
   eligible for deletion and no protected shared resource is included.
2. **Given** the disposable workload is torn down, **When** it is recreated, **Then** the
   workload is available again and shared infrastructure remains unchanged.

### Edge Cases

- If a post-import plan proposes any pilot resource change, the import is not complete and
  no subsequent apply proceeds until the discrepancy is resolved and a no-change plan is obtained.
- If an export omits or cannot represent a required resource or its dependencies, adoption
  remains blocked until the omission and an alternative are reviewed.
- If workload teardown includes a shared resource, networking, DNS, Bastion, Fabric-LAW,
  policies, or the state backend, the teardown must be stopped before execution.
- If a workload depends on shared infrastructure, that dependency remains owned by the
  shared boundary and is not included in workload import, deletion, or recreation.
- If a required secret would be stored in a Git-tracked file, the change must be blocked
  until the secret is supplied through an approved out-of-repository mechanism.
- If CI cannot safely generate a plan, or plan approval, artifact integrity, target,
  promoted content, or freshness cannot be verified, deployment must be blocked.
- If a resource changes outside Terraform after plan generation, the approved plan must
  not be applied when relevant drift is detected or freshness cannot be established.
- Untrusted pull request code must not receive deployment-capable credentials, even when
  a plan is required; lack of a trusted planning path must not be bypassed.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The foundation MUST manage shared infrastructure and disposable workloads
  in separate Terraform states (stacks) with independent lifecycle boundaries.
- **FR-002**: Every in-scope resource MUST have one explicit lifecycle owner; a workload
  boundary MUST NOT own shared infrastructure resources.
- **FR-003**: The foundation MUST support importing one selected low-risk existing pilot
  workload without creating, replacing, updating, or deleting its Azure resources.
- **FR-004**: After pilot import, a verification plan MUST report zero proposed changes
  before the import is accepted or any subsequent apply is allowed.
- **FR-005**: A disposable workload MUST be destroyable and recreatable without changing
  shared infrastructure.
- **FR-006**: Workload teardown MUST NOT destroy shared networking, DNS, Bastion,
  Fabric-LAW, policies, or the state backend.
- **FR-007**: Every apply MUST use the exact CI-generated plan reviewed and approved for
  that stack and target environment; any change to the plan requires another review.
- **FR-008**: Secrets and credentials MUST NOT be committed to Git or stored in
  Git-tracked artifacts.
- **FR-009**: The foundation MUST reuse the existing Azure Storage account
  `terraformsaeheus2` in `terraform-foundation-rg` and blob container `tf-state-container`
  as its Terraform backend. Required access MUST be preserved. It MUST NOT provision
  another backend or migrate, overwrite, or otherwise modify existing state.
- **FR-010**: Before scaffolding workload stacks or selecting the pilot, the operator
  MUST complete a read-only subscription inventory and review a proposed stack map.
  Discovery MUST NOT initialize Terraform state or change Azure resources.
- **FR-011**: The stack map MUST assign a unique proposed state key to each stack,
  document lifecycle ownership, cross-stack dependencies, and adoption order, and
  record resources whose ownership is external, provider-managed, or unresolved.
  Unresolved resources MUST NOT be imported or included in a destroy plan.
- **FR-012**: Exported resources SHOULD use AzureRM for consistency; use of another provider
  MUST be justified and reviewed. AzAPI MAY be used when AzureRM lacks required support or
  to maintain existing AzAPI configurations. Direct generated resources MAY be retained
  for adoption without conversion to Azure Verified Modules. Other configurations MUST use
  compatible modules when they satisfy the resource and lifecycle requirements; otherwise,
  direct resources MAY be used. Module provider dependencies MUST be checked before adoption.
- **FR-013**: For every pull request changing Terraform-managed infrastructure, Azure
  DevOps CI MUST generate a saved plan for each affected stack and target environment.
  Each access-controlled review record MUST identify the source revision, stack, target
  environment, state, pipeline run, and plan digest. Plan artifacts MUST NOT be in Git.
- **FR-014**: All deployments MUST run through Azure DevOps. Before apply, the deployment
  pipeline MUST verify the approved plan's digest and target and that promoted configuration
  matches the approved revision. A pull request change, content mismatch, or stale plan
  invalidates approval and requires a newly generated and approved plan. Feature pull
  requests may target production; feature and release pull requests identify their target
  environment. Approval of the exact plan authorizes deployment after the required merge
  without a second approval for that same plan.
- **FR-015**: Azure-authenticated pipeline identities MUST use managed identity or OpenID
  Connect with least-privilege permissions, except for the scoped `fabric-sc` exception in
  constitution principle VII. Untrusted pull request code MUST NOT receive deployment-capable
  credentials; if trusted planning is unavailable, deployment MUST stop.
- **FR-016**: If subscription vending is introduced later, each request MUST be traceable,
  validated and approved before provisioning and have a dedicated, reviewed, secret-free
  parameter file. Pull request validation MUST check its parameters. Each workload landing
  zone subscription MUST have state dedicated to it, not shared with another workload landing
  zone subscription, with additional states where needed for shared and workload lifecycles.
  The Azure DevOps deployment pipeline MUST configure ownership, management group placement,
  governance, budget, and networking as applicable before handoff. This feature does not
  provision subscriptions.
- **FR-017**: The stack map MUST propose all discovered Log Analytics workspaces for the
  `shared-observability` stack. This proposal MUST NOT authorize importing workspaces whose
  ownership, existing state, dependencies, or service-managed status is unresolved.
- **FR-018**: This feature MUST select and adopt one existing shared resource into its
  separate shared state only after owner, dependency, existing-state and unused-key checks,
  an approved import-only plan with no Azure resource changes, and post-import no-change
  verification. This does not authorize adoption of the remaining shared resources.
- **FR-019**: The foundation MUST support non-destructive configuration and recreation
  previews for existing workloads where practical. For suitable resources, it MUST support
  separately approved real isolated representative tests. Plans alone do not prove a full
  recovery; recovery dependencies, protected inputs, state and workload data MUST be
  identified without putting secrets or detailed inventory in Git.
- **FR-020**: The deployment pipeline MUST automatically record a no-change verification
  for each import and block subsequent applies for the affected stack until that import is
  verified. Workload safety and current resource-group contents MUST be checked immediately
  before applicable deployment; detected drift or unverifiable freshness MUST block apply.
- **FR-021**: Adoption of existing resources MUST begin with Azure Export for Terraform
  (`aztfexport`, formerly Terrafy) in HCL-only mode in an isolated directory. The exported
  configuration MUST be reviewed and sanitized before committing; unsupported resources
  MUST have documented, reviewed alternatives. Discovery MUST NOT modify existing state.
- **FR-022**: Azure DevOps built-in controls MUST be preferred over custom automation when
  they satisfy the required review, authorization, integrity and safety gates. Replacing
  existing automation MUST NOT waive those gates or authorize deployment by itself.
- **FR-023**: Each adopted stack MUST retain its complete non-secret infrastructure
  configuration in Git, with private resource references supplied as parameters and secrets
  supplied from an approved credentials store. Identify external dependencies and verify
  both import-only and recreation previews before applying the approach to further stacks.

### Key Entities *(include if data involved)*

- **Resource inventory**: The subscription-wide discovery record, with resource
  identity, scope, type, known ownership, and coverage gaps.
- **Stack map**: The inventory-to-stack mapping, with lifecycle boundaries, state
  keys, dependencies, and resources intentionally outside Terraform management.
- **Shared infrastructure**: Resources used across workloads and protected from
  workload-level changes and teardown.
- **Disposable workload**: A workload whose resources may be independently destroyed
  and recreated without changing shared infrastructure.
- **Pilot workload**: The single selected, existing low-risk workload used to verify
  import and no-change behavior.
- **Reviewed plan**: A CI-generated saved plan and its protected review record, binding
  the actions to the revision, stack, state, environment, pipeline run, and plan digest.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: 100% of in-scope resources in the pilot inventory have exactly one
  documented lifecycle owner before workload changes are applied.
- **SC-002**: One existing low-risk pilot workload is imported with zero proposed creates,
  updates, or deletes in its verification plan.
- **SC-003**: One disposable workload completes a destroy-and-recreate cycle with zero
  changes or deletions to protected shared resources.
- **SC-004**: 100% of applies use a reviewed plan, and zero secrets or credentials are
  present in Git-tracked artifacts.
- **SC-005**: Before execution, an operator can distinguish workload-owned actions from
  shared-resource actions by reviewing resource ownership and the planned actions.
- **SC-006**: Before pilot selection, 100% of discovered inventory entries are accounted
  for in the reviewed stack map or an explicit exception or unresolved list. Every
  proposed stack has a unique state key; the pilot has no unresolved dependencies or
  ownership conflicts before import.
- **SC-007**: For each infrastructure change, 100% of affected stack/environment pairs
  have a saved plan and complete review record; deployment is blocked
  when the approved artifact, target, promoted content, or freshness cannot be verified.
- **SC-008**: 100% of discovered Log Analytics workspaces appear in the proposed
  `shared-observability` stack, with unresolved adoption gates identified.
- **SC-009**: One approved shared-resource pilot is imported into a distinct new shared
  state with no Azure resource changes and a recorded no-change verification plan.
- **SC-010**: For both existing-resource pilots, 100% of selected resources have a reviewed
  configuration from an isolated export or a documented, reviewed alternative before
  import; no existing state is changed during discovery.

## Assumptions

- The operator has access to an Azure environment and the permissions required to manage
  the selected resources.
- A platform owner reviews the subscription inventory and stack map, then selects a
  low-risk pilot with verified ownership and dependencies.
- Existing shared infrastructure remains outside the pilot workload's lifecycle boundary.
- The first release supports one pilot workload; onboarding the remaining workload
  portfolio is outside this feature's scope.
- The long-term goal is Terraform coverage for existing subscription infrastructure,
  delivered incrementally. This feature includes one shared pilot, one workload pilot and
  an isolated disposable test, not wholesale adoption of the subscription.
- Treat the existing subscription, including the dashboard pilot, as production. Test-only
  resources remain isolated and contain no real data, even in this subscription.
- The owner has decided the stack map recorded in the private resource-group proposal CSV;
  that decision does not establish per-resource ownership, state membership or import approval.
- The specified existing state backend is available for use; backend migration and
  changes to existing state are outside this feature's scope.
- Subscription vending and new subscription creation are outside this feature's scope;
  the vending requirements apply if a later feature introduces that capability.
